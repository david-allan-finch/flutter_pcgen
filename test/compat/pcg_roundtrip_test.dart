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

// FP-6 part 2: PCG round trip through the app's real reader and writer.
//
// For each of upstream's test characters (pcgen-java code/testsuite/PCGfiles,
// read in place; FP_PCGEN_JAVA sets where pcgen-java is):
//   1. load the sources named on its CAMPAIGN lines, in its GAMEMODE, with the
//      app's SourceFileLoader (as the app does when sources are picked);
//   2. read the file with PCGCharacterIO.read(content, dataset:) (what
//      CharacterFileIO.load calls) and write it with CharacterFileIO.saveText
//      (what every save writes: campaign names synced, then PCGCharacterIO.write);
//   3. compare the written file with the original, line by line.
// The written files and sheets go to a new temp folder this run makes, named
// with the process id (fp6_pcg_<pid>_...); its path is in the report JSON
// ("outputDir") and printed, so runs going at once never get mixed (FP-70).
// Nothing else is written except the report (build/compat, or FP_COMPAT_OUT).
//
// Ignored in the comparison:
//   * blank lines;
//   * trailing whitespace, and CR/CRLF/LF line ends (Java writes LF, no
//     trailing spaces; FP-3);
//   * FLUTTERPCG_* lines (the port's own extension tags; Java skips them).
// VERSION is compared as it is. Before FP-10 the port wrote 8.00.00, which
// made Java skip its migrations; since FP-10 it writes the VERSION it read
// (none if the file had none; 6.09.08.RC1 for a new character).
// Marked, not ignored: a changed line whose only differing |-fields are ones
// Java 6.09.08 may recompute on save (COST, WT, FEATPOOL, SKILLSREMAINING:
// only a different number written in the same format; DESC: any text).
// Unverified until Java re-saves the fixtures (golden files).
//
// FP-201 (David Q31 A): the round-trip baseline is the written file against
// Java 798's own re-save of the original (testdata/java-resave/<set>/<path>,
// FP_JAVA_RESAVE): Java's lines the port's has, in order, of Java's lines,
// per file and per set ("javaResave" in the JSON). A file with no re-save is
// "no Java re-save", not a failure. The measure against the original, above,
// stays for information. FP_RT_SETS picks the sets: pcgfiles (default),
// examples, companions, dragons-delve (FP_TESTDATA), or all. Every figure
// before FP-201 (the tables, "files" in the JSON) stays of pcgfiles; the
// other sets' rows are "otherSets", with no lines, and Dragon's Delve files
// (its set, companions/dd) numbered, never named. FP_RT_ROOT: a merged root
// (system/ and data/, e.g. tools/dd-compare/work/<worktree>/root) to load
// the other sets' game modes and sources from (Bahamut35e, the DD and WotC
// sources are not in the port's data); pcgfiles always loads the worktree's.
// R1: a file with a re-save that the port cannot load counts 0 equal of all
// its Java lines; the port's lines not in Java's are counted apart
// ("portOnly").
//
// Run:  flutter test --tags compat test/compat/pcg_roundtrip_test.dart

@Tags(['compat'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/io/freemarker/character_export_action.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/migration/migration_utils.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/system/campaign_match.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';

/// |-fields Java 6.09.08 may recompute when it saves (FP-3, section 6; not
/// yet verified against golden files).
const Set<String> javaRecomputes = {'COST', 'WT', 'FEATPOOL', 'SKILLSREMAINING', 'DESC'};

List<String> normalise(String content) {
  final out = <String>[];
  for (final raw in content.split(RegExp(r'\r\n?|\n'))) {
    final line = raw.trimRight();
    if (line.trim().isEmpty) continue;
    if (line.startsWith('FLUTTERPCG_')) continue;
    out.add(line);
  }
  return out;
}

String _fieldName(String f) {
  final i = f.indexOf(':');
  return i < 0 ? f : f.substring(0, i);
}

final RegExp _number = RegExp(r'^-?[0-9]+(?:[.]([0-9]+))?$');

/// True if [x] and [y] are both numbers written in the same format (same
/// number of decimals), so 45200 vs 45200.0 is not accepted.
bool _sameNumberFormat(String x, String y) {
  final mx = _number.firstMatch(x), my = _number.firstMatch(y);
  if (mx == null || my == null) return false;
  return (mx.group(1)?.length ?? -1) == (my.group(1)?.length ?? -1);
}

/// True if [a] and [b] have the same |-fields in the same order and differ
/// only in fields Java may recompute: a number in COST, WT, FEATPOOL or
/// SKILLSREMAINING written in the same format, or any DESC text.
bool onlyRecomputed(String a, String b) {
  final fa = a.split('|'), fb = b.split('|');
  if (fa.length != fb.length) return false;
  var differs = false;
  for (var i = 0; i < fa.length; i++) {
    if (fa[i] == fb[i]) continue;
    final na = _fieldName(fa[i]), nb = _fieldName(fb[i]);
    if (na != nb || !javaRecomputes.contains(na)) return false;
    if (na != 'DESC') {
      final va = fa[i].substring(na.length + 1), vb = fb[i].substring(nb.length + 1);
      if (!_sameNumberFormat(va, vb)) return false;
    }
    differs = true;
  }
  return differs;
}

/// FP-109: the |-field names of each line of [orig] that the written line
/// with the same head (the text before the first |) lacks, counted as
/// `TAG.FIELD`. A [...] part counts as one field. The line counts above miss
/// this: a line that lost a field is only "changed", like one whose cost
/// moved (Save As dropped CUSTOMIZATION from every customised item).
/// FP-111 fix: ABILITY lines pair by category and KEY (all ability lines
/// share the head `ABILITY:<category>`, so a reordered line showed as
/// lost fields: 19 APPLIEDTO and 2 SAVE on the samples, none real).
String _hk(String l, int i) {
  final m = RegExp(r'\|KEY:([^|]*)').firstMatch(l);
  return l.startsWith('ABILITY:') && m != null ? '${l.substring(0, i)}#${m.group(1)}' : l.substring(0, i);
}

Map<String, int> fieldsLost(List<String> orig, List<String> written) {
  final byHead = <String, List<String>>{};
  for (final l in written) {
    final i = l.indexOf('|');
    if (i > 0) (byHead[_hk(l, i)] ??= []).add(l);
  }
  Set<String> names(String l) => {
        for (final p in l.replaceAll(RegExp(r'\[[^\]]*\]'), '[]').split('|').skip(1)) _fieldName(p),
      };
  final lost = <String, int>{};
  for (final l in orig) {
    final i = l.indexOf('|');
    if (i <= 0) continue;
    final list = byHead[_hk(l, i)];
    if (list == null || list.isEmpty) continue;
    final w = list.removeAt(0);
    final tag = _fieldName(l.substring(0, i));
    for (final n in names(l).difference(names(w))) {
      lost['$tag.$n'] = (lost['$tag.$n'] ?? 0) + 1;
    }
  }
  return lost;
}

/// Lines of [b] not matched by a line of [a] (a multiset difference).
int linesNotIn(List<String> a, List<String> b) {
  final count = <String, int>{};
  for (final l in a) {
    count[l] = (count[l] ?? 0) + 1;
  }
  var off = 0;
  for (final l in b) {
    final n = count[l] ?? 0;
    if (n > 0) {
      count[l] = n - 1;
    } else {
      off++;
    }
  }
  return off;
}

class PcgRow {
  final String file;
  String version = '', gameMode = '';
  final List<String> campaigns = [];
  final List<String> missingCampaigns = [];
  bool loaded = false;
  String error = '';
  int origLines = 0, outLines = 0, equal = 0, changed = 0, changedRecomputeOnly = 0;
  int lost = 0, added = 0;
  bool stable = false;
  // FP-109: fields lost by the save, and the export of the character read
  // back from the written file against the export before the save.
  Map<String, int> fieldsLostByTag = {};
  int reloadSheetLines = 0, reloadSheetOff = 0;
  String reloadError = '';
  // Part 3: export with base-xml.ftl against csheets/<name>.xml.
  bool hasSheet = false;
  String sheetError = '';
  int sheetLines = 0, sheetEqual = 0, sheetChanged = 0, sheetLost = 0, sheetAdded = 0;
  Map<String, int> lostByTag = {}, addedByTag = {}, changedByTag = {};
  List<String> samples = [];
  // FP-167a: the sheet's WEAPONPROFS line against Java's: as exported, and
  // from the computed list alone (without the PCG's WEAPONPROF list).
  bool weaponProfsInSheet = false, weaponProfsEqual = false;
  // FP-201: the set the file is from, and the written file against Java
  // 798's own re-save of it (testdata/java-resave/<set>/<path>).
  String set = 'pcgfiles';
  ResaveMeasure resave = ResaveMeasure(null);
  bool get javaResave => resave.hasJavaResave;
  int get resaveLines => resave.lines;
  int get resaveEqual => resave.equal;
  int get resavePortOnly => resave.portOnly;
  PcgRow(this.file);

  bool get is6x => version.startsWith('6.');

  Map<String, dynamic> toJson() => {
        'file': file, 'version': version, 'gameMode': gameMode, 'campaigns': campaigns,
        'missingCampaigns': missingCampaigns, 'loaded': loaded, 'error': error,
        'origLines': origLines, 'outLines': outLines, 'equal': equal, 'changed': changed,
        'changedRecomputeOnly': changedRecomputeOnly, 'lost': lost, 'added': added,
        'stable': stable, 'lostByTag': lostByTag, 'addedByTag': addedByTag,
        'changedByTag': changedByTag, 'samples': samples, 'hasSheet': hasSheet,
        'sheetError': sheetError, 'sheetLines': sheetLines, 'sheetEqual': sheetEqual,
        'sheetChanged': sheetChanged, 'sheetLost': sheetLost, 'sheetAdded': sheetAdded,
        'fieldsLost': fieldsLostByTag, 'reloadSheetLines': reloadSheetLines,
        'reloadSheetOff': reloadSheetOff, 'reloadError': reloadError,
        'weaponProfsInSheet': weaponProfsInSheet, 'weaponProfsEqual': weaponProfsEqual,
        'set': set, 'javaResave': javaResave, 'resaveLines': resaveLines, 'resaveEqual': resaveEqual,
        'resavePortOnly': resavePortOnly,
      };
}

void main() {
  test('PCG round trip of upstream test characters', () async {
    // FP-201: the sets to read (FP_RT_SETS; upstream's PCGfiles by default)
    // and each file's path in its set, which is where its Java re-save is.
    final sets = roundTripSets();
    final setDirs = roundTripSetDirs();
    for (final s in sets) {
      expect(Directory(setDirs[s]!).existsSync(), isTrue,
          reason: '${setDirs[s]} not found (set FP_PCGEN_JAVA or FP_TESTDATA)');
    }
    final work = <(String, String)>[
      for (final s in sets)
        for (final rel in pcgFilesIn(setDirs[s]!)) (s, rel),
    ];

    final printed = <String>[], refused = <String>[];
    // rows: upstream's PCGfiles (every figure before FP-201 is of these);
    // allRows: every set read.
    final rows = <PcgRow>[], allRows = <PcgRow>[];
    final privateCount = <String, int>{};
    final tmp = Directory.systemTemp.createTempSync('fp6_pcg_${pid}_');
    expect(isForbiddenPath(tmp.path), isFalse);

    final dataRoot = roundTripDataRoot();
    if (dataRoot != null) {
      expect(Directory('$dataRoot/system/gameModes').existsSync(), isTrue, reason: 'FP_RT_ROOT $dataRoot has no system/gameModes');
    }

    await guardedZone(() async {
      // R1 N3: upstream's PCGfiles load from the worktree's data, as before
      // FP-201, so FP_RT_ROOT cannot change their figures; the root's game
      // modes and sources are loaded when the first other set starts.
      var onRoot = false;
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();

      for (final (set, rel) in work) {
        if (dataRoot != null && set != 'pcgfiles' && !onRoot) {
          onRoot = true;
          ConfigurationSettings.getInstance()
            ..setProperty(ConfigurationSettings.systemsDir, '$dataRoot${Platform.pathSeparator}system')
            ..setProperty(ConfigurationSettings.pccFilesDir, '$dataRoot${Platform.pathSeparator}data');
          Globals.emptyLists(); // the campaign list: the root's copies, not the worktree's
          await GameModeFileLoader().run();
          await CampaignFileLoader().run();
        }
        final f = File('${setDirs[set]}/$rel');
        // Dragon's Delve characters: numbered, never named (counts only).
        final private = isPrivateRoundTripFile(set, rel);
        final name = set == 'pcgfiles'
            ? rel
            : private
                ? '$set#${privateCount[set] = (privateCount[set] ?? 0) + 1}'
                : '$set/$rel';
        final row = PcgRow(name)..set = set;
        allRows.add(row);
        if (set == 'pcgfiles') rows.add(row);
        final javaResave = javaResaveFor(set, rel);
        // R1 F1: Java's lines count before the load, so a file the port
        // cannot load is 0 equal of them, not left out of the set's total
        // ([ResaveMeasure], tested in fp201_resave_measure_test).
        row.resave = ResaveMeasure(javaResave == null ? null : normalise(javaResave.readAsStringSync()));
        final content = f.readAsStringSync();
        for (final l in content.split(RegExp(r'\r\n?|\n'))) {
          if (l.startsWith('VERSION:')) row.version = l.substring(8).trim();
          if (l.startsWith('GAMEMODE:')) row.gameMode = l.substring(9).trim();
          if (l.startsWith('CAMPAIGN:')) {
            row.campaigns.addAll(l.trim().substring(9).split('|CAMPAIGN:').map((s) => s.trim()));
          }
        }
        // The character's own sources, as the app opens it and as Java's
        // test run loads them (PCGVer2Parser.getCampaignList): by KEY, after
        // the game mode's SOURCE migration rules for the file's VERSION
        // (FP-53 matchFileCampaigns). FP-66: before, a plain key or display
        // name lookup missed the old Pathfinder names (pf_Rogue opened with
        // no Core Rulebook, so no Halfling). Names not found are listed.
        final match = matchFileCampaigns(row.campaigns, row.gameMode, Globals.getCampaignList(),
            pcgVersion: MigrationUtils.convertVersionToNumber(row.version));
        final List<Campaign> camps = match.found;
        row.missingCampaigns.addAll(match.missing);
        final gm = SystemCollections.getGameModeNamed(row.gameMode);
        if (gm == null) {
          row.error = 'game mode ${row.gameMode} not loaded';
          continue;
        }
        try {
          if (camps.isNotEmpty) {
            final loader = SourceFileLoader(NullDelegate(), camps, row.gameMode);
            await loader.run();
            loadedDataSet.value = loader.getDataSetFacade();
          } else {
            loadedDataSet.value = null;
          }
          // The other sets: with the file's own path and folder, as the app
          // opens a file, so a FOLLOWER's file beside it is found (FP-63).
          // Upstream's files as before FP-201.
          final character = set == 'pcgfiles'
              ? PCGCharacterIO.read(content, dataset: loadedDataSet.value)
              : PCGCharacterIO.read(content, dataset: loadedDataSet.value, path: f.path, pcgDir: f.parent.path);
          row.loaded = true;
          final written = CharacterFileIO.saveText(character);
          (set == 'pcgfiles'
                  ? File('${tmp.path}/${row.file}')
                  : File('${tmp.path}/$set/${private ? '${privateCount[set]}.pcg' : rel}'))
            ..parent.createSync(recursive: true)
            ..writeAsStringSync(written);
          final reloaded = PCGCharacterIO.read(written, dataset: loadedDataSet.value);
          final again = CharacterFileIO.saveText(reloaded);
          row.stable = normalise(again).join('\n') == normalise(written).join('\n');

          final a = normalise(content), b = normalise(written);
          row.origLines = a.length;
          row.outLines = b.length;
          final d = diffLines(a, b, maxSamples: 15);
          row.equal = d.equal;
          row.changed = d.changed;
          row.lost = d.lost;
          row.added = d.added;
          row.lostByTag = d.lostByTag;
          row.addedByTag = d.addedByTag;
          row.changedByTag = d.changedByTag;
          row.samples = d.samples;
          row.fieldsLostByTag = fieldsLost(a, b);
          // The sample sets other than upstream's: no lines in the report.
          if (set != 'pcgfiles') row.samples = [];
          // FP-201: the written file against Java 798's re-save of the
          // original, when there is one (else "no Java re-save").
          row.resave.portWrote(b);
          // FP-109: "stable" compares the second write with the first, so a
          // field both drop is not seen. Export the character as read and
          // as read back from the written file: every line should be equal.
          try {
            List<String> export(dynamic c) => CharacterExportAction(c, dataset: loadedDataSet.value)
                .executeFromTemplate('${pcgenJavaDir()}/code/testsuite/base-xml.ftl')
                .split(RegExp(r'\r\n?|\n'))
                .map((l) => l.trim())
                .where((l) => l.isNotEmpty)
                .toList();
            final before = export(character), after = export(reloaded);
            row.reloadSheetLines = before.length;
            row.reloadSheetOff = linesNotIn(before, after);
          } catch (e) {
            row.reloadError = e.toString().split('\n').first;
          }
          // How many changed lines differ only in fields Java recomputes.
          final dd = diffLines(a, b, maxSamples: 100000);
          for (final s in dd.samples.where((s) => s.startsWith('~ '))) {
            final parts = s.substring(2).split('\n  => ');
            if (parts.length == 2 && onlyRecomputed(parts[0], parts[1])) row.changedRecomputeOnly++;
          }

          // Part 3: the export path against upstream's expected sheet.
          final sheet = File('${pcgenJavaDir()}/code/testsuite/csheets/${row.file.replaceAll('.pcg', '.xml')}');
          if (set == 'pcgfiles' && sheet.existsSync()) {
            row.hasSheet = true;
            try {
              final xml = CharacterExportAction(character, dataset: loadedDataSet.value)
                  .executeFromTemplate('${pcgenJavaDir()}/code/testsuite/base-xml.ftl');
              List<String> trimmed(String s) => s
                  .split(RegExp(r'\r\n?|\n'))
                  .map((l) => l.trim())
                  .where((l) => l.isNotEmpty)
                  .toList();
              File('${tmp.path}/${row.file.replaceAll('.pcg', '.xml')}').writeAsStringSync(xml);
              final e = trimmed(sheet.readAsStringSync()), g = trimmed(xml);
              final sd = diffLines(e, g, maxSamples: 0);
              row.sheetLines = e.length;
              row.sheetEqual = sd.equal;
              row.sheetChanged = sd.changed;
              row.sheetLost = sd.lost;
              row.sheetAdded = sd.added;
              // FP-167a: the weapon proficiency line, as exported and computed alone.
              final javaProfs = RegExp(r'<weapon_proficiencies>([^<]*)</weapon_proficiencies>')
                  .firstMatch(sheet.readAsStringSync())
                  ?.group(1)
                  ?.replaceAll('&#39;', "'")
                  .replaceAll('&quot;', '"')
                  .replaceAll('&lt;', '<')
                  .replaceAll('&gt;', '>')
                  .replaceAll('&amp;', '&');
              if (javaProfs != null) {
                row.weaponProfsInSheet = true;
                String token() => PcgenTokenContext(character, loadedDataSet.value).pcstring('WEAPONPROFS');
                // FP-167b: the list is worked out only (no read fallback).
                row.weaponProfsEqual = token() == javaProfs.trim();
              }
            } catch (e) {
              row.sheetError = '$e';
            }
          }
        } catch (e, st) {
          row.error = '$e ${st.toString().split('\n').take(2).join(' / ')}';
        }
      }
    }, printed: printed, refused: refused);

    expect(refused, isEmpty, reason: 'the check touched a real user folder');

    // ---- Report -------------------------------------------------------
    final out = reportDir();
    String pct(int a, int b) => b == 0 ? '-' : '${(100 * a / b).toStringAsFixed(1)}%';
    final md = StringBuffer()
      ..writeln('# FP-6 PCG round trip (made by test/compat/pcg_roundtrip_test.dart)')
      ..writeln()
      ..writeln('Inputs: ${inputsLine()}. Written with `CharacterFileIO.saveText` (the text every save writes).')
      ..writeln()
      ..writeln('Compared after dropping blank lines, trailing whitespace, line-end differences and FLUTTERPCG_* lines. '
          'VERSION is compared as written. '
          '"Changed" pairs a lost and an added line with the same tag; "may be recomputed" counts changed lines '
          'whose only differing |-fields are a number in the same format in COST, WT, FEATPOOL or SKILLSREMAINING, '
          'or DESC text: fields Java 6.09.08 may recompute on save (unverified until golden files exist).')
      ..writeln();
    final tagLost = <String, int>{}, tagAdded = <String, int>{}, tagChanged = <String, int>{};
    for (final group in [
      ('Saved by PCGen 6.x', rows.where((r) => r.is6x).toList()),
      ('Saved by older versions', rows.where((r) => !r.is6x).toList()),
    ]) {
      final g = group.$2;
      int sum(int Function(PcgRow) f) => g.fold(0, (a, r) => a + f(r));
      md
        ..writeln('## ${group.$1}: ${g.length} files')
        ..writeln()
        ..writeln('Loaded ${g.where((r) => r.loaded).length}; all sources found for '
            '${g.where((r) => r.missingCampaigns.isEmpty).length}; second write equal to first for '
            '${g.where((r) => r.stable).length}. Lines: ${sum((r) => r.origLines)} in the originals, '
            '${sum((r) => r.equal)} equal (${pct(sum((r) => r.equal), sum((r) => r.origLines))}), '
            '${sum((r) => r.changed)} changed (of which ${sum((r) => r.changedRecomputeOnly)} only in fields Java may recompute), '
            '${sum((r) => r.lost)} lost, ${sum((r) => r.added)} added.')
        ..writeln()
        ..writeln('| File | Version | Game mode | Sources missing | Loaded | Lines | Equal | Changed (only in fields Java may recompute) | Lost | Added | Stable |')
        ..writeln('|---|---|---|---|---|---|---|---|---|---|---|');
      for (final r in g) {
        md.writeln('| ${r.file} | ${r.version} | ${r.gameMode} | ${r.missingCampaigns.length} | '
            '${r.loaded ? 'yes' : '**no** ${r.error}'} | ${r.origLines} | ${r.equal} (${pct(r.equal, r.origLines)}) | '
            '${r.changed} (${r.changedRecomputeOnly}) | ${r.lost} | ${r.added} | ${r.stable ? 'yes' : 'no'} |');
        if (r.is6x) {
          r.lostByTag.forEach((k, v) => tagLost[k] = (tagLost[k] ?? 0) + v);
          r.addedByTag.forEach((k, v) => tagAdded[k] = (tagAdded[k] ?? 0) + v);
          r.changedByTag.forEach((k, v) => tagChanged[k] = (tagChanged[k] ?? 0) + v);
        }
      }
      md.writeln();
    }
    // FP-201: the measure against Java 798's own re-save (the round-trip
    // baseline); the one against the original, above, is for information.
    final resave = <String, Map<String, int>>{};
    {
      md
        ..writeln("## Against Java 798's re-save (FP-201)")
        ..writeln()
        ..writeln("Each written file against Java 798's own re-save of the same original "
            '(`${javaResaveDir().replaceAll('\\', '/')}/<set>/<path>`), normalised as above: the lines of Java\'s '
            "re-save that the port's has, in order, of all Java's lines. A file with no re-save yet is "
            '"no Java re-save", not a failure; a file the port could not load counts 0 equal of all its Java lines. '
            "Port-only lines: the written file's lines not in Java's re-save (the share does not count them). "
            "Dragon's Delve files are numbered, not named. "
            '${dataRoot == null ? "Game modes and sources: the worktree's only (no FP_RT_ROOT): the sets other than pcgfiles miss David's extra sources." : "Game modes and sources: the worktree's for pcgfiles; FP_RT_ROOT `${dataRoot.replaceAll('\\', '/')}` for the other sets."}')
        ..writeln()
        ..writeln('| Set | Files | With a Java re-save | Loaded (of those) | Lines equal / Java lines | Port-only lines | Against the original: equal / lines |')
        ..writeln('|---|---|---|---|---|---|---|');
      for (final s in sets) {
        final g = allRows.where((r) => r.set == s).toList();
        int sum(Iterable<PcgRow> x, int Function(PcgRow) f) => x.fold(0, (a, r) => a + f(r));
        final t = resaveSetTotals([for (final r in g) (loaded: r.loaded, resave: r.resave)]);
        resave[s] = {
          'files': g.length,
          'withJavaResave': t['withJavaResave']!,
          'noJavaResave': g.length - t['withJavaResave']!,
          'loaded': t['loaded']!,
          'lines': t['lines']!,
          'equal': t['equal']!,
          'portOnly': t['portOnly']!,
          'origLines': sum(g, (r) => r.origLines),
          'origEqual': sum(g, (r) => r.equal),
        };
        final m = resave[s]!;
        md.writeln('| $s | ${m['files']} | ${m['withJavaResave']} | ${m['loaded']} | '
            '${m['equal']} / ${m['lines']} (${pct(m['equal']!, m['lines']!)}) | ${m['portOnly']} | '
            '${m['origEqual']} / ${m['origLines']} (${pct(m['origEqual']!, m['origLines']!)}) |');
      }
      md
        ..writeln()
        ..writeln('| Set | File | Lines equal / Java lines | Port-only lines | Against the original: equal / lines |')
        ..writeln('|---|---|---|---|---|');
      for (final r in allRows) {
        final vs = !r.javaResave
            ? 'no Java re-save'
            : r.loaded
                ? '${r.resaveEqual} / ${r.resaveLines} (${pct(r.resaveEqual, r.resaveLines)})'
                : '**not loaded** ${r.error}: 0 / ${r.resaveLines}';
        final only = r.javaResave && r.loaded ? '${r.resavePortOnly}' : '';
        md.writeln('| ${r.set} | ${r.file} | $vs | $only | ${r.equal} / ${r.origLines} |');
      }
      md.writeln();
    }
    {
      final loaded = rows.where((r) => r.loaded).toList();
      final same = loaded.where((r) => r.reloadSheetOff == 0 && r.reloadError.isEmpty).length;
      md
        ..writeln('## Save and read back (FP-109)')
        ..writeln()
        ..writeln('Each loaded file exported with base-xml.ftl as read and as read back from the written file. '
            'Same export after the reload: $same of ${loaded.length} files; '
            '${loaded.fold<int>(0, (a, r) => a + r.reloadSheetOff)} lines differ in all.')
        ..writeln()
        ..writeln('| File | Export lines | Lines that differ after the reload | |-fields lost by the save |')
        ..writeln('|---|---|---|---|');
      for (final r in loaded.where((r) => r.reloadSheetOff > 0 || r.reloadError.isNotEmpty || r.fieldsLostByTag.isNotEmpty)) {
        final f = (r.fieldsLostByTag.entries.toList()..sort((x, y) => y.value.compareTo(x.value)))
            .map((e) => '${e.key} ${e.value}')
            .join(', ');
        md.writeln('| ${r.file} | ${r.reloadSheetLines} | ${r.reloadError.isEmpty ? r.reloadSheetOff : r.reloadError} | $f |');
      }
      final lostAll = <String, int>{};
      for (final r in loaded) {
        r.fieldsLostByTag.forEach((k, v) => lostAll[k] = (lostAll[k] ?? 0) + v);
      }
      md
        ..writeln()
        ..writeln('|-fields lost by the save, all files: ${lostAll.values.fold<int>(0, (a, v) => a + v)} '
            '(${(lostAll.entries.toList()..sort((x, y) => y.value.compareTo(x.value))).map((e) => '${e.key} ${e.value}').join(', ')}).')
        ..writeln();
    }
    final withSheet = rows.where((r) => r.hasSheet).toList();
    md
      ..writeln('## Export with base-xml.ftl against csheets/*.xml: ${withSheet.length} files')
      ..writeln()
      ..writeln('Lines trimmed, blank lines dropped. "Changed" pairs a lost and an added line with the same text before the first ":" (for XML that is usually the whole line, so most differences count as lost plus added).')
      ..writeln()
      ..writeln('| File | Version | Expected lines | Equal | Changed | Lost | Added | Error |')
      ..writeln('|---|---|---|---|---|---|---|---|');
    for (final r in withSheet) {
      md.writeln('| ${r.file} | ${r.version} | ${r.sheetLines} | ${r.sheetEqual} (${pct(r.sheetEqual, r.sheetLines)}) | '
          '${r.sheetChanged} | ${r.sheetLost} | ${r.sheetAdded} | ${r.sheetError.isEmpty ? '' : r.sheetError.split('\n').first} |');
    }
    {
      final se = withSheet.fold<int>(0, (a, r) => a + r.sheetEqual);
      final st = withSheet.fold<int>(0, (a, r) => a + r.sheetLines);
      md
        ..writeln()
        ..writeln('Total: $se of $st expected lines equal (${pct(se, st)}).')
        ..writeln();
    }
    md
      ..writeln('## By tag, 6.x files')
      ..writeln()
      ..writeln('| Tag | Lost | Changed | Added |')
      ..writeln('|---|---|---|---|');
    final tags = {...tagLost.keys, ...tagAdded.keys, ...tagChanged.keys}.toList()
      ..sort((a, b) => ((tagLost[b] ?? 0) + (tagChanged[b] ?? 0) + (tagAdded[b] ?? 0))
          .compareTo((tagLost[a] ?? 0) + (tagChanged[a] ?? 0) + (tagAdded[a] ?? 0)));
    for (final t in tags) {
      md.writeln('| $t | ${tagLost[t] ?? 0} | ${tagChanged[t] ?? 0} | ${tagAdded[t] ?? 0} |');
    }
    md
      ..writeln()
      ..writeln('## Missing sources')
      ..writeln();
    for (final r in rows.where((r) => r.missingCampaigns.isNotEmpty)) {
      md.writeln('- ${r.file}: ${r.missingCampaigns.join('; ')}');
    }
    md
      ..writeln()
      ..writeln('## Samples (first 15 differences per 6.x file)')
      ..writeln();
    for (final r in rows.where((r) => r.is6x && r.samples.isNotEmpty)) {
      md
        ..writeln('### ${r.file}')
        ..writeln()
        ..writeln('```')
        ..writeln(r.samples.map((s) => s.length > 300 ? '${s.substring(0, 300)}...' : s).join('\n'))
        ..writeln('```')
        ..writeln();
    }
    File('$out${Platform.pathSeparator}FP-6-pcg-roundtrip.md').writeAsStringSync(md.toString());
    File('$out${Platform.pathSeparator}pcg_roundtrip.json').writeAsStringSync(
        const JsonEncoder.withIndent(' ').convert({
      'inputs': compatInputs(),
      'outputDir': tmp.path,
      'weaponProfs': {
        for (final g in ['35e_', '3e_', 'pf_'])
          g.substring(0, g.length - 1): {
            'sheets': rows.where((r) => r.file.startsWith(g) && r.weaponProfsInSheet).length,
            'equal': rows.where((r) => r.file.startsWith(g) && r.weaponProfsEqual).length,
          },
      },
      'files': [for (final r in rows) r.toJson()],
      // FP-201: per set, against Java 798's re-save; and the files of the
      // sets other than upstream's.
      'javaResaveDir': javaResaveDir().replaceAll('\\', '/'),
      'dataRoot': dataRoot?.replaceAll('\\', '/'),
      'javaResave': resave,
      'otherSets': [for (final r in allRows.where((r) => r.set != 'pcgfiles')) r.toJson()],
    }));
    final six = rows.where((r) => r.is6x).toList();
    final eq = six.fold<int>(0, (a, r) => a + r.equal), tot = six.fold<int>(0, (a, r) => a + r.origLines);
    // ignore: avoid_print
    print('PCG round trip: ${rows.length} files (${six.length} 6.x); 6.x loaded '
        '${six.where((r) => r.loaded).length}, lines equal $eq/$tot (${pct(eq, tot)}); '
        'same export after a reload: ${rows.where((r) => r.loaded && r.reloadSheetOff == 0 && r.reloadError.isEmpty).length} '
        'of ${rows.where((r) => r.loaded).length}; fields lost: '
        '${rows.fold<int>(0, (a, r) => a + r.fieldsLostByTag.values.fold<int>(0, (x, v) => x + v))}. Report: $out. Written files and sheets: ${tmp.path}');
    for (final e in resave.entries) {
      // ignore: avoid_print
      print("Against Java 798's re-save, ${e.key}: ${e.value['withJavaResave']} of ${e.value['files']} files have one; "
          'lines equal ${e.value['equal']}/${e.value['lines']} (${pct(e.value['equal']!, e.value['lines']!)}); '
          'port-only lines ${e.value['portOnly']}; loaded ${e.value['loaded']}; no Java re-save: ${e.value['noJavaResave']}.');
    }
  }, timeout: Timeout(Duration(minutes: 30 * roundTripSets().length)));
}
