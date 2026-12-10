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

// FP-212 part 0: the token-sheet measure's own rules (test/compat/
// token_sheet_measure.dart): the driver log, the line count, the masks and
// the group choice.
import 'dart:io';
import 'dart:math';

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

  test('the version is masked by its exact value on each side, wherever it is; nothing else (R2)', () {
    const java = 'Created using <a href="x">PCGen</a> 6.09.08.RC1 on 2026-12-10\n<root pcgenversion="6.09.08.RC1">\nv 6.09.08';
    const port = 'Created using <a href="x">PCGen</a> 7.0.0-alpha on 2000-01-01\n<root pcgenversion="7.0.0-alpha">\nv 6.09.08';
    expect(sheetLines(java, version: '6.09.08.RC1'),
        ['Created using <a href="x">PCGen</a> <version> on <date>', '<root pcgenversion="<version>">', 'v 6.09.08']);
    expect(sheetLines(port, version: '7.0.0-alpha'), sheetLines(java, version: '6.09.08.RC1'),
        reason: 'a near value (6.09.08 without .RC1) is not the version: kept');
    expect(sheetLines(java), ['Created using <a href="x">PCGen</a> 6.09.08.RC1 on <date>', '<root pcgenversion="6.09.08.RC1">', 'v 6.09.08'],
        reason: 'no value given: nothing masked');
    expect(compareSheet(java, port, const {}, javaVersion: '6.09.08.RC1', portVersion: '7.0.0-alpha').equal, 3);
    expect(versionKinds(java, '6.09.08.RC1'), {
      'Created using <a href="x">PCGen</a> <version> on <date>': 1,
      '<root pcgenversion="<version>">': 1,
    });
  });

  test('Java\'s version is read from its own output through the template', () {
    const template = '<p>\n<i>Created using PCGen |EXPORT.VERSION| on |EXPORT.DATE|</i>\n<v>|EXPORT.VERSION|</v>\n';
    expect(versionFromOutput(template, '<p>\n<i>Created using PCGen 6.09.08.RC1 on 2026-12-10</i>\n'), '6.09.08.RC1');
    expect(versionFromOutput('<v>|EXPORT.VERSION|</v>', '<v>6.1</v>'), '6.1');
    expect(versionFromOutput('|NAME| |EXPORT.VERSION|', 'Jo 6.1'), isNull, reason: 'a token before it: not used');
    expect(versionFromOutput('<p>|NAME|</p>', '<p>Jo</p>'), isNull);
  });

  test('the count: each Java line matched once (equal), in Java\'s order (ordered); the rest lost or added', () {
    final c = compareSheet('a\nb\nb\nc\n', 'b\na\nx\nb\nb\n', const {});
    expect(c.toJson(), {
      'pairs': 1, 'portFailed': 0, 'tokenLines': 4, 'tokenEqual': 3, 'tokenOrdered': 3, 'unstable': 0, //
      'javaLines': 4, 'equal': 3, 'ordered': 3, 'lost': 1, 'added': 2,
    });
    final none = compareSheet('a\nb\n', null, const {});
    expect(none.toJson(), {
      'pairs': 1, 'portFailed': 1, 'tokenLines': 2, 'tokenEqual': 0, 'tokenOrdered': 0, 'unstable': 0, //
      'javaLines': 2, 'equal': 0, 'ordered': 0, 'lost': 2, 'added': 0,
    });
    final sum = SheetCount()
      ..add(c)
      ..add(none);
    expect(sum.toJson(), {
      'pairs': 2, 'portFailed': 1, 'tokenLines': 6, 'tokenEqual': 3, 'tokenOrdered': 3, 'unstable': 0, //
      'javaLines': 6, 'equal': 3, 'ordered': 3, 'lost': 3, 'added': 2,
    });
    expect(compareSheet('Date 2026-12-10', 'Date 2000-01-01', const {}).equal, 1, reason: 'masked on both sides');
  });

  test('unstable: a Java line not the same in every Java run is left out of the token lines, not masked', () {
    // Java run to run: bonus parts in another order, a weight summed in
    // another order (seen at 798 for c09-monk and p3-pfkit).
    const run1 = 'Name Jo\nJump +8[A] +2[B]\nLoad 14.98 lbs.\nAC 15\nAC 15\n';
    const run2 = 'Name Jo\nJump +2[B] +8[A]\nLoad 14.97 lbs.\nAC 15\nAC 15\n';
    expect(stableLines(sheetLines(run1), [sheetLines(run2)]), ['Name Jo', 'AC 15', 'AC 15']);
    final c = compareSheet(run1, run1, const {}, otherRuns: [run2]);
    expect([c.javaLines, c.unstable, c.tokenLines, c.tokenEqual, c.equal], [5, 2, 3, 3, 5]);
    final d = compareSheet(run1, run2, const {}, otherRuns: [run2]);
    expect(d.tokenEqual, 3, reason: 'the port writing either run\'s variant costs nothing on the main figure');
    expect(compareSheet(run1, run1, const {}).unstable, 0, reason: 'one run: nothing is unstable');
  });

  test('in order: a list in the wrong order or values swapped between rows is not all equal (R1 F1)', () {
    final java = ['STR 18', 'DEX 12', 'CON 14', 'Skill A', 'Skill B', 'Skill C'].join('\n');
    final swapped = ['DEX 12', 'STR 18', 'CON 14', 'Skill C', 'Skill B', 'Skill A'].join('\n');
    final c = compareSheet(java, swapped, const {});
    expect(c.equal, 6, reason: 'as a multiset all match');
    expect(c.ordered, 3, reason: 'in order: STR or DEX, CON, one skill');
    expect(lcsLength(['a', 'b', 'c', 'b', 'd', 'a', 'b'], ['b', 'd', 'c', 'a', 'b', 'a']), 4);
    expect(lcsLength([], ['a']), 0);
    // Past one 32-bit word, and a long equal run.
    final long = [for (var i = 0; i < 100; i++) 'l${i % 7}'];
    expect(lcsLength(long, long), 100);
    expect(lcsLength(long, long.reversed.toList()), lessThan(100));
    // Against the plain O(n*m) table, on random lines over a small alphabet,
    // lengths across several 32-bit words (the carry between words counts).
    int table(List<String> a, List<String> b) {
      var prev = List<int>.filled(b.length + 1, 0);
      for (final x in a) {
        final cur = List<int>.filled(b.length + 1, 0);
        for (var k = 0; k < b.length; k++) {
          cur[k + 1] = x == b[k] ? prev[k] + 1 : (prev[k + 1] > cur[k] ? prev[k + 1] : cur[k]);
        }
        prev = cur;
      }
      return prev[b.length];
    }

    final rnd = Random(212);
    for (var t = 0; t < 60; t++) {
      final a = [for (var i = 0; i < 20 + rnd.nextInt(180); i++) 'x${rnd.nextInt(4)}'];
      final b = [for (var i = 0; i < 20 + rnd.nextInt(180); i++) 'x${rnd.nextInt(4)}'];
      expect(lcsLength(a, b), table(a, b), reason: 'trial $t (${a.length} x ${b.length})');
    }
  });

  test('token lines: the template\'s fixed text is left out; a port that copies only it scores 0 (R1 F1)', () {
    const template = '<html>\n<td>|NAME|</td>\n<tr>\n|FOR.0,3,1,<li>\\SKILL.%\\</li>,,1|\n</tr>\n</html>\n';
    final fixed = templateTextLines(template);
    expect(fixed, {'<html>', '<tr>', '</tr>', '</html>'});
    const java = '<html>\n<td>Jo</td>\n<tr>\n<li>Climb</li>\n<li>Jump</li>\n</tr>\n</html>\n';
    final copy = compareSheet(java, fixed.join('\n'), fixed);
    expect(copy.tokenLines, 3);
    expect(copy.tokenEqual, 0, reason: 'the template\'s text alone earns nothing on the main figure');
    expect(copy.tokenOrdered, 0);
    expect(copy.equal, 4, reason: 'the all-lines figure counts it');
    final real = compareSheet(java, java, fixed);
    expect([real.tokenEqual, real.tokenOrdered], [3, 3]);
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
