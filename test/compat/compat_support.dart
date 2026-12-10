// Copyright 2026 (C) William de'Lara
//
// This library is free software; you can redistribute it and/or modify it under
// the terms of the GNU Lesser General Public License as published by the Free
// Software Foundation; either version 2.1 of the License, or (at your option)
// any later version.
//
// This library is distributed in the hope that it will be useful, but WITHOUT
// ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
// FOR A PARTICULAR PURPOSE. See the GNU Lesser General Public License for more
// details.
//
// You should have received a copy of the GNU Lesser General Public License
// along with this library; if not, write to the Free Software Foundation, Inc.,
// 59 Temple Place, Suite 330, Boston, MA 02111-1307 USA

// FP-6: shared support for the compatibility check (test/compat).
//
// Safety: the app saves characters to David's real folder
// (%USERPROFILE%\...\Documents\PCGen\characters). Everything here runs inside
// [guardedZone], which refuses to create any File, Directory or Link object
// whose path is under a "Documents\PCGen" folder or under the user profile
// (except the system temp folder). The check writes only to a temp folder it
// makes itself, and never calls CharacterFileIO.save or the migrate action.

import 'dart:async';
import 'dart:io';

import 'package:flutter_pcgen/src/facade/core/chooser_facade.dart';
import 'package:flutter_pcgen/src/facade/core/equipment_builder_facade.dart';
import 'package:flutter_pcgen/src/facade/core/spell_builder_facade.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';

/// Where upstream Java PCGen is checked out (read only). Set FP_PCGEN_JAVA to
/// change it; the default is the team's clone next to this worktree.
String pcgenJavaDir() {
  final env = Platform.environment['FP_PCGEN_JAVA'];
  if (env != null && env.isNotEmpty) return env;
  return '${Directory.current.parent.path}${Platform.pathSeparator}pcgen-java';
}

/// Where the reports are written. Set FP_COMPAT_OUT to change it; the default
/// is build/compat inside the worktree (ignored by git).
String reportDir() {
  final env = Platform.environment['FP_COMPAT_OUT'];
  final dir = (env != null && env.isNotEmpty)
      ? env
      : '${Directory.current.path}${Platform.pathSeparator}build${Platform.pathSeparator}compat';
  Directory(dir).createSync(recursive: true);
  return dir;
}

String _git(String dir, List<String> args) {
  try {
    final r = Process.runSync('git', ['-C', dir, ...args]);
    return r.exitCode == 0 ? (r.stdout as String).trim() : '?';
  } catch (_) {
    return '?';
  }
}

Map<String, String>? _inputs;

/// What a run read, so runs can be compared: the pcgen-java commit, the port
/// commit, and git tree ids of the port's data/ and system/ (a hash of their
/// content), each marked "+changes" if the working tree differs from it. No
/// dates, timings or absolute paths. Worked out once, before the guard.
Map<String, String> compatInputs() {
  return _inputs ??= (() {
    final java = pcgenJavaDir(), port = Directory.current.path;
    String dirty(String dir, List<String> paths) =>
        _git(dir, ['status', '--porcelain', '--', ...paths]).isEmpty ? '' : ' +changes';
    return {
      'pcgenJavaCommit': _git(java, ['rev-parse', 'HEAD']) + dirty(java, ['code/testsuite']),
      'portCommit': _git(port, ['rev-parse', 'HEAD']) + dirty(port, ['lib', 'test', 'pubspec.yaml']),
      'portDataTree': _git(port, ['rev-parse', 'HEAD:data']) + dirty(port, ['data']),
      'portSystemTree': _git(port, ['rev-parse', 'HEAD:system']) + dirty(port, ['system']),
    };
  })();
}

/// [compatInputs] as one line for a report.
String inputsLine() =>
    compatInputs().entries.map((e) => '${e.key} `${e.value}`').join(', ');

String _norm(String p) => p.replaceAll('\\', '/').toLowerCase();

// Worked out once, outside the guard (making a File or Directory inside the
// guard would call the guard again).
final String _cwd = _norm(Directory.current.absolute.path);
final String _temp = _norm(Directory.systemTemp.absolute.path);
final String? _profile = (() {
  final p = Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'];
  return (p == null || p.isEmpty) ? null : _norm(p);
})();

bool _isAbsolute(String p) =>
    p.startsWith('/') || RegExp(r'^[a-z]:/').hasMatch(p) || p.startsWith('//');

/// True if [path] must never be touched by the check.
bool isForbiddenPath(String path) => isForbiddenPathWith(path, profile: _profile, temp: _temp);

/// The rule of [isForbiddenPath] with the profile and temp folders given, so
/// a test can check the profile rule with a made-up profile (FP-74 review
/// N5: the test runs have USERPROFILE under temp, where the rule is moot).
bool isForbiddenPathWith(String path, {required String? profile, required String temp}) {
  var abs = _norm(path);
  if (abs.startsWith('file:')) abs = _norm(Uri.parse(path).toFilePath());
  if (!_isAbsolute(abs)) abs = '$_cwd/$abs';
  if (abs.contains('/documents/pcgen')) return true;
  final p = profile == null ? null : _norm(profile);
  if (p != null && (abs == p || abs.startsWith('$p/')) && !abs.startsWith(_norm(temp))) {
    return true;
  }
  return false;
}

/// Call once before [guardedZone] so the cached paths are made outside it.
void initGuard() {
  // Touch the lazy finals.
  _cwd.length + _temp.length + (_profile?.length ?? 0);
  compatInputs();
}

class ForbiddenPathError extends Error {
  final String path;
  ForbiddenPathError(this.path);
  @override
  String toString() => 'FP-6 safety: refused to touch $path (real user folder)';
}

final class _Guard extends IOOverrides {
  final List<String> refused;
  _Guard(this.refused);

  void _check(String path) {
    if (isForbiddenPath(path)) {
      refused.add(path);
      throw ForbiddenPathError(path);
    }
  }

  @override
  File createFile(String path) {
    _check(path);
    return super.createFile(path);
  }

  @override
  Directory createDirectory(String path) {
    _check(path);
    return super.createDirectory(path);
  }

  @override
  Link createLink(String path) {
    _check(path);
    return super.createLink(path);
  }
}

/// Runs [body] with the path guard on and every print() captured into
/// [printed]. Paths the guard refused are added to [refused].
Future<T> guardedZone<T>(Future<T> Function() body,
    {required List<String> printed, required List<String> refused}) {
  initGuard();
  return IOOverrides.runWithIOOverrides(
    () => runZoned(body,
        zoneSpecification: ZoneSpecification(
            print: (self, parent, zone, line) => printed.add(line))),
    _Guard(refused),
  );
}

/// A UI delegate that answers every question with "no" and records messages.
class NullDelegate implements UIDelegate {
  final List<String> messages = [];
  @override
  bool showWarningConfirm(String title, String message) {
    messages.add('confirm: $message');
    return false;
  }

  @override
  void showWarningMessage(String title, String message) => messages.add('warning: $message');
  @override
  void showErrorMessage(String title, String message) => messages.add('error: $message');
  @override
  void showInfoMessage(String title, String message) => messages.add('info: $message');
  @override
  void showLevelUpInfo(dynamic character, int oldLevel) {}
  @override
  bool showGeneralChooser(ChooserFacade chooserFacade) => false;
  @override
  CustomEquipResult showCustomEquipDialog(dynamic character, EquipmentBuilderFacade equipBuilder) =>
      CustomEquipResult.cancelled;
  @override
  bool showCustomSpellDialog(SpellBuilderFacade spellBuilderFacade) => false;
}

/// The result of comparing two files line by line.
class LineDiff {
  int equal = 0;
  int changed = 0;
  int lost = 0;
  int added = 0;
  final Map<String, int> lostByTag = {};
  final Map<String, int> addedByTag = {};
  final Map<String, int> changedByTag = {};
  final List<String> samples = [];
}

/// The tag of a PCG line: the text before the first ':' (or the whole line).
String pcgTag(String line) {
  final i = line.indexOf(':');
  return i < 0 ? line : line.substring(0, i);
}

/// Compares [before] with [after] by longest common subsequence. Lines in
/// [before] that are not matched are "lost"; lines in [after] not matched are
/// "added". A lost and an added line with the same tag are paired as one
/// "changed" line.
LineDiff diffLines(List<String> before, List<String> after, {int maxSamples = 12}) {
  final n = before.length, m = after.length;
  // LCS table, rows of Uint16 would overflow for big files; use int lists.
  final dp = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
  for (var i = n - 1; i >= 0; i--) {
    for (var j = m - 1; j >= 0; j--) {
      dp[i][j] = before[i] == after[j]
          ? dp[i + 1][j + 1] + 1
          : (dp[i + 1][j] >= dp[i][j + 1] ? dp[i + 1][j] : dp[i][j + 1]);
    }
  }
  final lostLines = <String>[], addedLines = <String>[];
  final d = LineDiff();
  var i = 0, j = 0;
  while (i < n && j < m) {
    if (before[i] == after[j]) {
      d.equal++;
      i++;
      j++;
    } else if (dp[i + 1][j] >= dp[i][j + 1]) {
      lostLines.add(before[i++]);
    } else {
      addedLines.add(after[j++]);
    }
  }
  while (i < n) {
    lostLines.add(before[i++]);
  }
  while (j < m) {
    addedLines.add(after[j++]);
  }
  final addedByTag = <String, List<String>>{};
  for (final a in addedLines) {
    (addedByTag[pcgTag(a)] ??= []).add(a);
  }
  for (final l in lostLines) {
    final t = pcgTag(l);
    final pool = addedByTag[t];
    if (pool != null && pool.isNotEmpty) {
      final a = pool.removeAt(0);
      d.changed++;
      d.changedByTag[t] = (d.changedByTag[t] ?? 0) + 1;
      if (d.samples.length < maxSamples) d.samples.add('~ $l\n  => $a');
    } else {
      d.lost++;
      d.lostByTag[t] = (d.lostByTag[t] ?? 0) + 1;
      if (d.samples.length < maxSamples) d.samples.add('- $l');
    }
  }
  for (final e in addedByTag.entries) {
    for (final a in e.value) {
      d.added++;
      d.addedByTag[e.key] = (d.addedByTag[e.key] ?? 0) + 1;
      if (d.samples.length < maxSamples) d.samples.add('+ $a');
    }
  }
  return d;
}

// ---- FP-201: the round trip against Java 798's own re-save -----------------

/// The team's test data (the sample sets and their Java re-saves). Set
/// FP_TESTDATA to change it; the default is `testdata` two folders above this
/// worktree (teamPersonal/testdata).
String teamTestdataDir() {
  final env = Platform.environment['FP_TESTDATA'];
  if (env != null && env.isNotEmpty) return env;
  return '${Directory.current.parent.parent.path}${Platform.pathSeparator}testdata';
}

/// Where Java 798's re-saves are: `<dir>/<set>/<path>`, the path of the
/// original in its set. Set FP_JAVA_RESAVE to change it; the default is
/// [teamTestdataDir]/java-resave.
String javaResaveDir() {
  final env = Platform.environment['FP_JAVA_RESAVE'];
  if (env != null && env.isNotEmpty) return env;
  return '${teamTestdataDir()}${Platform.pathSeparator}java-resave';
}

/// The round-trip sets, in order: their name (the java-resave folder) and
/// where the originals are.
Map<String, String> roundTripSetDirs() => {
      'pcgfiles': '${pcgenJavaDir()}/code/testsuite/PCGfiles',
      'examples': '${teamTestdataDir()}/examples',
      'companions': '${teamTestdataDir()}/companions',
      'dragons-delve': '${teamTestdataDir()}/dragons-delve',
    };

/// The sets this run reads: FP_RT_SETS, a comma list of set names or `all`;
/// the default is `pcgfiles` only (upstream's test characters, as before).
List<String> roundTripSets([String? value]) {
  final v = (value ?? Platform.environment['FP_RT_SETS'] ?? '').trim();
  final known = roundTripSetDirs().keys.toList();
  if (v.isEmpty) return ['pcgfiles'];
  if (v.toLowerCase() == 'all') return known;
  final want = v.split(',').map((s) => s.trim().toLowerCase()).where((s) => s.isNotEmpty).toSet();
  final unknown = want.difference(known.toSet());
  if (unknown.isNotEmpty) throw ArgumentError('FP_RT_SETS: unknown set(s) ${unknown.join(', ')}; known: ${known.join(', ')}, all');
  return [for (final k in known) if (want.contains(k)) k];
}

/// The .pcg files of a set folder, as paths relative to it ('/'-separated),
/// sorted ignoring case.
List<String> pcgFilesIn(String setDir) {
  final root = Directory(setDir);
  if (!root.existsSync()) return const [];
  final base = root.absolute.path.replaceAll('\\', '/');
  final out = <String>[
    for (final f in root.listSync(recursive: true).whereType<File>())
      if (f.path.toLowerCase().endsWith('.pcg'))
        f.absolute.path.replaceAll('\\', '/').substring(base.length).replaceFirst(RegExp('^/+'), ''),
  ]..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return out;
}

/// FP-201: a folder holding `system/` and `data/` to load the game modes
/// and sources from instead of the worktree's (FP_RT_ROOT), or null. The
/// sample sets other than upstream's need David's extra sources
/// (testdata/extra-sources: Bahamut35e, the Dragon's Delve and WotC books);
/// the dd tool's merged root (`tools/dd-compare/work/<name>/root`, the
/// worktree's data and system with the extra sources copied in) is one.
String? roundTripDataRoot() {
  final env = Platform.environment['FP_RT_ROOT'];
  return env == null || env.isEmpty ? null : env;
}

/// Java's re-save of [rel] in [set], or null when there is none yet.
File? javaResaveFor(String set, String rel, [String? dir]) {
  final f = File('${dir ?? javaResaveDir()}/$set/$rel');
  return f.existsSync() ? f : null;
}

/// Whether a file of [set] is a Dragon's Delve character (the set itself, and
/// companions/dd): reports give counts only for those, never names or lines.
bool isPrivateRoundTripFile(String set, String rel) =>
    set == 'dragons-delve' || (set == 'companions' && rel.toLowerCase().startsWith('dd/'));

/// FP-201: the port's re-save [port] against Java's re-save [java] (both
/// normalised): the lines of Java's that the port's has (in order, by
/// longest common subsequence), and Java's line count. FP-201 R1: [port]
/// null (the port could not load or write the file) is 0 equal of all
/// Java's lines (review F1); [portOnly] is the port's lines not in Java's
/// (review N1), which the share does not show.
({int equal, int total, int portOnly}) againstJavaResave(List<String>? port, List<String> java) {
  if (port == null) return (equal: 0, total: java.length, portOnly: 0);
  final equal = diffLines(java, port, maxSamples: 0).equal;
  return (equal: equal, total: java.length, portOnly: port.length - equal);
}

/// FP-201 (blind check gap): one file's measure against its Java re-save.
/// Made from Java's re-save lines (null: there is none) before the port
/// loads the file, so Java's lines are counted from the start: a file the
/// port cannot load or write stays 0 equal of all of them (R1 F1), and is
/// not left out of its set's total. [portWrote] counts the port's written
/// lines against them.
class ResaveMeasure {
  /// Java's re-save, normalised; null when there is none.
  final List<String>? java;
  int lines = 0, equal = 0, portOnly = 0;

  ResaveMeasure(this.java) {
    final j = java;
    if (j != null) lines = againstJavaResave(null, j).total;
  }

  bool get hasJavaResave => java != null;

  /// The port's written file [port] (normalised).
  void portWrote(List<String> port) {
    final j = java;
    if (j == null) return;
    final r = againstJavaResave(port, j);
    lines = r.total;
    equal = r.equal;
    portOnly = r.portOnly;
  }
}

/// FP-201: a set's totals against Java's re-saves: the files with one, those
/// the port loaded, and the lines (Java's, equal, port-only) of every file
/// with one, loaded or not.
Map<String, int> resaveSetTotals(Iterable<({bool loaded, ResaveMeasure resave})> files) {
  final w = files.where((f) => f.resave.hasJavaResave).toList();
  int sum(int Function(ResaveMeasure) f) => w.fold(0, (a, x) => a + f(x.resave));
  return {
    'withJavaResave': w.length,
    'loaded': w.where((f) => f.loaded).length,
    'lines': sum((m) => m.lines),
    'equal': sum((m) => m.equal),
    'portOnly': sum((m) => m.portOnly),
  };
}
