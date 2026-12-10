// FP-212 part 0: the token-sheet measure's own rules (test/compat/
// token_sheet_measure.dart): the driver log, the line count, the masks and
// the group choice.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'compat/token_sheet_measure.dart';

void main() {
  test('the driver log: the sheet folder and each export, party ones apart', () {
    final run = JavaRun.parse([
      'BUILD export sources 3 mode 35e',
      r'BUILD export mode 35e sheets 3 in P:\x\outputsheets\d20\fantasy',
      'BUILD SHEET c09-monk htmlxml/csheet_fantasy_rpol.htm true 120ms',
      'BUILD SHEET c09-monk text/csheet_plain.TXT false 3ms',
      'BUILD PROBLEM export c09-monk csheet_plain.TXT: boom',
      'BUILD SHEET _party htmlxml/psheet_fantasy_std.htm true',
      'some other line',
    ].join('\r\n'));
    expect(run.base, r'P:\x\outputsheets\d20\fantasy');
    expect(run.sheets.map((s) => '${s.stem}|${s.type}|${s.name}|${s.ok}|${s.party}'), [
      'c09-monk|htmlxml|csheet_fantasy_rpol.htm|true|false',
      'c09-monk|text|csheet_plain.TXT|false|false',
      '_party|htmlxml|psheet_fantasy_std.htm|true|true',
    ]);
  });

  test('lines: trimmed, empty ones dropped, dates and times masked (Java reads the clock)', () {
    expect(sheetLines('  <td>Jo</td>  \r\n\r\n\t\nExported 2026-12-10 at 01:02:03.456\nat 23:59\nAC 10:20'),
        ['<td>Jo</td>', 'Exported <date> at <time>', 'at <time>', 'AC <time>']);
  });

  test('the count is a multiset: each Java line matched once; the rest lost or added', () {
    final c = compareSheet('a\nb\nb\nc\n', 'b\na\nx\nb\nb\n');
    expect(c.toJson(), {'pairs': 1, 'portFailed': 0, 'javaLines': 4, 'equal': 3, 'lost': 1, 'added': 2});
    final none = compareSheet('a\nb\n', null);
    expect(none.toJson(), {'pairs': 1, 'portFailed': 1, 'javaLines': 2, 'equal': 0, 'lost': 2, 'added': 0});
    final sum = SheetCount()
      ..add(c)
      ..add(none);
    expect(sum.toJson(), {'pairs': 2, 'portFailed': 1, 'javaLines': 6, 'equal': 3, 'lost': 3, 'added': 2});
    expect(compareSheet('Date 2026-12-10', 'Date 2000-01-01').equal, 1, reason: 'masked on both sides');
  });

  test('groups: each output folder with its log; a run without assertions only when it did more', () {
    final tmp = Directory.systemTemp.createTempSync('fp212_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final out = Directory(p.join(tmp.path, 'out'))..createSync();
    final log = Directory(p.join(tmp.path, 'log'))..createSync();
    void group(String name, List<bool> oks) {
      Directory(p.join(out.path, name)).createSync();
      File(p.join(log.path, '$name.log')).writeAsStringSync([
        'BUILD export mode m sheets 1 in /b',
        for (final (i, ok) in oks.indexed) 'BUILD SHEET s htmlxml/csheet_$i.htm $ok',
      ].join('\n'));
    }

    group('b-two', [true, false]);
    group('b-two.noea', [true, true]);
    group('a-one', [true]);
    group('a-one.noea', [false]);
    Directory(p.join(out.path, 'no-log')).createSync();
    final g = javaGroups(out.path);
    expect(g.keys, ['a-one', 'b-two']);
    expect(p.basename(g['a-one']!.$1.path), 'a-one');
    expect(p.basename(g['b-two']!.$1.path), 'b-two.noea');
  });
}
