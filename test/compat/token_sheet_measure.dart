// FP-212 part 0: the token-sheet measure. Java 798's output of a token
// output sheet (made by auditor-work/FP-212/run212.py, a copy of the FP-148
// driver with an EXPORT mode) against the port's output of the same sheet for
// the same character.
//
// The comparison is by lines, as a multiset: both outputs are split into
// lines, trimmed, empty lines dropped, and the export date and time masked
// (Java's EXPORT.DATE/EXPORT.TIME read the clock). "equal" is the number of
// Java lines the port also wrote (each line matched once), "lost" the Java
// lines it did not write, "added" the port lines Java did not write. A
// multiset, not a line-by-line diff, because the sheets run to thousands of
// lines and an LCS of each pair is too slow for hundreds of pairs; the
// FP-206 check measured the same way.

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

/// [text] as the measure compares it: lines trimmed, empty ones dropped,
/// dates and times masked.
List<String> sheetLines(String text) => [
      for (final l in text.split(RegExp(r'\r\n?|\n')))
        if (l.trim().isNotEmpty) l.trim().replaceAll(_date, '<date>').replaceAll(_time, '<time>'),
    ];

/// The counts for one sheet, or a sum of them.
class SheetCount {
  int javaLines = 0, equal = 0, lost = 0, added = 0, pairs = 0, portFailed = 0;

  void add(SheetCount o) {
    javaLines += o.javaLines;
    equal += o.equal;
    lost += o.lost;
    added += o.added;
    pairs += o.pairs;
    portFailed += o.portFailed;
  }

  Map<String, int> toJson() =>
      {'pairs': pairs, 'portFailed': portFailed, 'javaLines': javaLines, 'equal': equal, 'lost': lost, 'added': added};
}

/// Java's [java] output against the port's [port] (null: the port could not
/// export it, so every Java line is lost).
SheetCount compareSheet(String java, String? port) {
  final j = sheetLines(java);
  final c = SheetCount()
    ..pairs = 1
    ..javaLines = j.length;
  if (port == null) {
    c
      ..portFailed = 1
      ..lost = j.length;
    return c;
  }
  final left = <String, int>{};
  for (final l in j) {
    left[l] = (left[l] ?? 0) + 1;
  }
  for (final l in sheetLines(port)) {
    final n = left[l] ?? 0;
    if (n > 0) {
      left[l] = n - 1;
      c.equal++;
    } else {
      c.added++;
    }
  }
  c.lost = j.length - c.equal;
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
