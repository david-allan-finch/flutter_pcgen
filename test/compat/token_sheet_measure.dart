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

// FP-212 part 0: the token-sheet measure. Java 798's output of a token
// output sheet (made by auditor-work/FP-212/run212.py, a copy of the FP-148
// driver with an EXPORT mode) against the port's output of the same sheet for
// the same character.
//
// Both outputs are split into lines, trimmed, empty lines dropped, and the
// clock and the program's version masked (see [sheetLines]). Then, per pair:
//
//   - token lines (the main figure, R1 F1): the Java lines that are not a
//     line of the template's own fixed text (a template line with no '|').
//     About 60% of Java's lines are fixed text (over 90% on party sheets),
//     which an engine that only copied the template would match, so they are
//     left out of the main figure.
//       tokenEqual: Java's token lines the port also wrote, each matched once
//       (a multiset: order not considered);
//       tokenOrdered: the longest run of them the port wrote in Java's order
//       (the LCS of Java's token lines and the port's lines that are not
//       fixed text).
//   - all lines (secondary): equal (multiset), ordered (LCS), lost, added.
//   - unstable: Java's lines that are not the same in every Java run given
//     (Java's own run-to-run variance: hash order of bonus parts, a weight
//     summed in another order; see the part 0 report). They are left out of
//     the token lines, not masked, and counted here.
//
// The LCS is the bit-parallel one (Allison-Dix / Hyyro): O(n*m/32), so all
// 1,613 pairs run in seconds whatever the port writes.

import 'dart:io';

/// One Java export the driver logged: `BUILD SHEET <stem> <rel> <ok> [ms]`.
class JavaSheet {
  JavaSheet(this.stem, this.rel, this.ok);
  final String stem; // the character's file stem, or `_party`
  final String rel; // the sheet's path in the game mode's folder, `/`
  final bool ok;
  bool get party => stem == '_party';

  /// The sheet's type folder (`htmlxml`, `text`).
  String get type => rel.split('/').reversed.skip(1).first;
  String get name => rel.split('/').last;
}

/// What one driver log says: the game mode's sheet folder and the exports.
class JavaRun {
  JavaRun(this.base, this.sheets);
  final String? base;
  final List<JavaSheet> sheets;

  static final _mode = RegExp(r'^BUILD export mode .* sheets \d+ in (.+)$');

  static JavaRun parse(String log) {
    String? base;
    final sheets = <JavaSheet>[];
    for (final l in log.split(RegExp(r'\r\n?|\n'))) {
      final m = _mode.firstMatch(l);
      if (m != null) base = m.group(1)!.trim();
      if (!l.startsWith('BUILD SHEET ')) continue;
      final f = l.substring('BUILD SHEET '.length).split(' ');
      if (f.length < 3) continue;
      sheets.add(JavaSheet(f[0], f[1], f[2] == 'true'));
    }
    return JavaRun(base, sheets);
  }
}

final _date = RegExp(r'\b\d{4}-\d{2}-\d{2}\b');
final _time = RegExp(r'\b\d{2}:\d{2}(:\d{2}(\.\d{1,9})?)?\b');
/// [line] trimmed, with the export date and time masked (Java reads the
/// clock; this also covers a `$Date$` keyword and the `LastSaveDate` node,
/// R1 N1).
String maskLine(String line) => line.trim().replaceAll(_date, '<date>').replaceAll(_time, '<time>');

/// The placeholder for the program's version (EXPORT.VERSION).
const versionMask = '<version>';

/// [text] as the measure compares it: lines masked ([maskLine]), empty ones
/// dropped, and [version] (that side's exact EXPORT.VERSION value: Java's
/// from its own output, [versionFromOutput]; the port's from its token)
/// replaced by [versionMask] wherever it is (R2: by value, not by place; the
/// report lists where it applied, [versionKinds]).
List<String> sheetLines(String text, {String? version}) => [
      for (final l in text.split(RegExp(r'\r\n?|\n')))
        if (l.trim().isNotEmpty)
          version == null || version.isEmpty ? maskLine(l) : maskLine(l).replaceAll(version, versionMask),
    ];

/// The EXPORT.VERSION value in Java's output [javaText] of [template]: for a
/// template line with `|EXPORT.VERSION|` and only fixed text before it, the
/// Java line that starts with that text gives the value, up to the fixed text
/// after the token (or the line end). Null when the template has no such line.
String? versionFromOutput(String template, String javaText) {
  const tok = '|EXPORT.VERSION|';
  final lines = [for (final l in javaText.split(RegExp(r'\r\n?|\n'))) l.trim()];
  for (final t in template.split(RegExp(r'\r\n?|\n'))) {
    final at = t.indexOf(tok);
    if (at < 0) continue;
    final before = t.substring(0, at).trimLeft();
    if (before.contains('|')) continue;
    final rest = t.substring(at + tok.length);
    final bar = rest.indexOf('|');
    final after = bar < 0 ? rest.trimRight() : rest.substring(0, bar);
    for (final l in lines) {
      if (!l.startsWith(before)) continue;
      final end = after.isEmpty ? l.length : l.indexOf(after, before.length);
      if (end > before.length) return l.substring(before.length, end);
    }
  }
  return null;
}

/// Where [version] is in [text]: each line kind (the line with the version
/// masked, digits as '#', cut to 100) and how many lines of it.
Map<String, int> versionKinds(String text, String? version) {
  final out = <String, int>{};
  if (version == null || version.isEmpty) return out;
  for (final l in text.split(RegExp(r'\r\n?|\n'))) {
    if (!l.contains(version)) continue;
    var k = maskLine(l).replaceAll(version, versionMask).replaceAll(RegExp(r'[0-9]+'), '#');
    if (k.length > 100) k = k.substring(0, 100);
    out[k] = (out[k] ?? 0) + 1;
  }
  return out;
}

/// The template's fixed text: its lines with no '|' (no token, no block),
/// masked as the outputs are.
Set<String> templateTextLines(String template) => {
      for (final l in template.split(RegExp(r'\r\n?|\n')))
        if (l.trim().isNotEmpty && !l.contains('|')) maskLine(l),
    };

/// The counts for one sheet, or a sum of them.
class SheetCount {
  int pairs = 0, portFailed = 0;
  int javaLines = 0, equal = 0, ordered = 0, lost = 0, added = 0;
  int tokenLines = 0, tokenEqual = 0, tokenOrdered = 0, unstable = 0;

  void add(SheetCount o) {
    unstable += o.unstable;
    pairs += o.pairs;
    portFailed += o.portFailed;
    javaLines += o.javaLines;
    equal += o.equal;
    ordered += o.ordered;
    lost += o.lost;
    added += o.added;
    tokenLines += o.tokenLines;
    tokenEqual += o.tokenEqual;
    tokenOrdered += o.tokenOrdered;
  }

  Map<String, int> toJson() => {
        'pairs': pairs,
        'portFailed': portFailed,
        'tokenLines': tokenLines,
        'tokenEqual': tokenEqual,
        'tokenOrdered': tokenOrdered,
        'unstable': unstable,
        'javaLines': javaLines,
        'equal': equal,
        'ordered': ordered,
        'lost': lost,
        'added': added,
      };
}

/// How many of [want] the lines [have] match, each matched once.
int _multisetEqual(List<String> want, List<String> have) {
  final left = <String, int>{};
  for (final l in want) {
    left[l] = (left[l] ?? 0) + 1;
  }
  var n = 0;
  for (final l in have) {
    final k = left[l] ?? 0;
    if (k > 0) {
      left[l] = k - 1;
      n++;
    }
  }
  return n;
}

/// The length of the longest common subsequence of [a] and [b]
/// (bit-parallel, Hyyro 2004: V' = (V + (V & M)) | (V & ~M), the zeros of V
/// after the last line are the LCS), in 32-bit words.
int lcsLength(List<String> a, List<String> b) {
  final n = a.length;
  if (n == 0 || b.isEmpty) return 0;
  final words = (n + 31) >> 5;
  const mask32 = 0xFFFFFFFF;
  final masks = <String, List<int>>{};
  for (var i = 0; i < n; i++) {
    (masks[a[i]] ??= List<int>.filled(words, 0))[i >> 5] |= 1 << (i & 31);
  }
  final v = List<int>.filled(words, mask32);
  final lastBits = n & 31;
  if (lastBits != 0) v[words - 1] = (1 << lastBits) - 1;
  for (final line in b) {
    final m = masks[line];
    if (m == null) continue; // V & M = 0: V unchanged
    var carry = 0;
    for (var w = 0; w < words; w++) {
      final vw = v[w], u = vw & m[w];
      final sum = vw + u + carry;
      carry = sum >> 32;
      v[w] = ((sum & mask32) | (vw & ~m[w] & mask32)) & mask32;
    }
    if (lastBits != 0) v[words - 1] &= (1 << lastBits) - 1;
  }
  var ones = 0;
  for (final w in v) {
    var x = w;
    while (x != 0) {
      x &= x - 1;
      ones++;
    }
  }
  return n - ones;
}

/// The lines of [lines] that each of [others] also has (as a multiset): the
/// lines Java wrote the same in every run; the rest are unstable.
List<String> stableLines(List<String> lines, List<List<String>> others) {
  if (others.isEmpty) return lines;
  final counts = [
    for (final o in others)
      () {
        final m = <String, int>{};
        for (final l in o) {
          m[l] = (m[l] ?? 0) + 1;
        }
        return m;
      }(),
  ];
  final out = <String>[];
  for (final l in lines) {
    if (counts.every((m) => (m[l] ?? 0) > 0)) {
      for (final m in counts) {
        m[l] = m[l]! - 1;
      }
      out.add(l);
    }
  }
  return out;
}

/// Java's [java] output against the port's [port] (null: the port could not
/// export it, so every Java line is lost), with the template's fixed text
/// [template] ([templateTextLines]). [otherRuns]: the same sheet from other
/// Java runs; a line not in all of them is unstable ([stableLines]) and is
/// not a token line.
SheetCount compareSheet(String java, String? port, Set<String> template,
    {List<String> otherRuns = const [], String? javaVersion, String? portVersion}) {
  final j = sheetLines(java, version: javaVersion);
  final stable = stableLines(j, [for (final o in otherRuns) sheetLines(o, version: javaVersion)]);
  final jt = [for (final l in stable) if (!template.contains(l)) l];
  final c = SheetCount()
    ..pairs = 1
    ..javaLines = j.length
    ..unstable = j.length - stable.length
    ..tokenLines = jt.length;
  if (port == null) {
    c
      ..portFailed = 1
      ..lost = j.length;
    return c;
  }
  final g = sheetLines(port, version: portVersion);
  final gt = [for (final l in g) if (!template.contains(l)) l];
  c
    ..equal = _multisetEqual(j, g)
    ..ordered = lcsLength(j, g)
    ..tokenEqual = _multisetEqual(jt, gt)
    ..tokenOrdered = lcsLength(jt, gt);
  c
    ..lost = j.length - c.equal
    ..added = g.length - c.equal;
  return c;
}

/// The groups of a Java output folder: `<out>/<group>` with its log
/// `<out>/../log/<group>.log`. A group Java ran again with assertions off
/// (`<group>.noea`, FP-206) is taken instead when it exported more sheets.
Map<String, (Directory, JavaRun)> javaGroups(String out) {
  final logs = Directory(out).parent.uri.resolve('log/').toFilePath();
  final runs = <String, (Directory, JavaRun)>{};
  for (final d in Directory(out).listSync().whereType<Directory>()) {
    final name = d.uri.pathSegments.where((s) => s.isNotEmpty).last;
    final log = File('$logs$name.log');
    if (!log.existsSync()) continue;
    final run = JavaRun.parse(log.readAsStringSync());
    final group = name.endsWith('.noea') ? name.substring(0, name.length - 5) : name;
    final have = runs[group];
    if (have == null || run.sheets.where((s) => s.ok).length > have.$2.sheets.where((s) => s.ok).length) {
      runs[group] = (d, run);
    }
  }
  return Map.fromEntries(runs.entries.toList()..sort((a, b) => a.key.compareTo(b.key)));
}
