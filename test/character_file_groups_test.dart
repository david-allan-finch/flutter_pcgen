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

// FP-30 R1: a folder with a Java foo.pcg and the port's foo.pcgft lists both,
// labelled, in the Open Character dialog and the start list (one grouping).
import 'dart:io';

import 'package:flutter_pcgen/src/gui2/character_file_groups.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('fp30_groups_'));
  tearDown(() => tmp.deleteSync(recursive: true));

  Map<String, Map<String, String>?> headersOf(List<File> files) => {
        for (final f in files) f.path: PCGCharacterIO.peekHeader(f.readAsStringSync())
      };

  test('a real foo.pcg and its port save foo.pcgft: two rows, both openable', () async {
    final javaDir = Platform.environment['FP_PCGEN_JAVA'] ??
        'P:/projects/personal/teamPersonal/wt/pcgen-java';
    final src = File(p.join(javaDir, 'code', 'testsuite', 'PCGfiles', '35e_Bard.pcg'));
    if (!src.existsSync()) return markTestSkipped('pcgen-java not found');
    final pcg = File(p.join(tmp.path, 'Bard.pcg'))..writeAsBytesSync(src.readAsBytesSync());
    final c = await CharacterFileIO.load(pcg.path);
    final ft = File(p.join(tmp.path, 'Bard.pcgft'))
      ..writeAsStringSync(CharacterFileIO.saveText(c!));

    final files = [pcg, ft];
    final g = groupCharacterFiles(files, headersOf(files));
    final name = c.getName();
    expect(g.keys, ['$name (PCGen)', '$name (PCGenApp)']);
    expect(g['$name (PCGen)'], [pcg]);
    expect(g['$name (PCGenApp)'], [ft]);
    // Every file is reachable from some row.
    expect(g.values.expand((v) => v).toSet(), files.toSet());
  });

  test('the order of the files does not matter; nothing is dropped', () {
    final pcg = File(p.join(tmp.path, 'S.pcg'))..writeAsStringSync('x');
    final ft = File(p.join(tmp.path, 'S.pcgft'))..writeAsStringSync('y');
    final headers = <String, Map<String, String>?>{
      pcg.path: {'name': 'Sorcerer', 'race': 'Human', 'firstClass': 'Sorcerer'},
      ft.path: {'name': 'Sorcerer', 'race': 'Human', 'firstClass': 'Sorcerer',
          'charUuid': 'u1', 'saveVersion': '3'},
    };
    for (final files in [[pcg, ft], [ft, pcg]]) {
      final g = groupCharacterFiles(files, headers);
      expect(g.keys, ['Sorcerer (PCGen)', 'Sorcerer (PCGenApp)']);
    }
  });

  test('saves of one character group together, newest first', () {
    File f(String n) => File(p.join(tmp.path, n))..writeAsStringSync(n);
    final v1 = f('T.pcgft'), v2 = f('T_2.pcgft');
    final headers = <String, Map<String, String>?>{
      v1.path: {'name': 'Tordek', 'charUuid': 'u', 'saveVersion': '1'},
      v2.path: {'name': 'Tordek', 'charUuid': 'u', 'saveVersion': '2'},
    };
    expect(groupCharacterFiles([v1, v2], headers), {'Tordek (PCGenApp)': [v2, v1]});
  });

  test('two different characters with one name get distinct labels', () {
    File f(String n) => File(p.join(tmp.path, n))..writeAsStringSync(n);
    final a = f('A.pcgft'), b = f('B.pcgft'), c = f('C.pcg'), d = f('D.pcg');
    final headers = <String, Map<String, String>?>{
      a.path: {'name': 'Bob', 'charUuid': 'u1'},
      b.path: {'name': 'Bob', 'charUuid': 'u2'},
      c.path: {'name': 'Bob', 'race': 'Elf'},
      d.path: {'name': 'Bob', 'race': 'Dwarf'},
    };
    final g = groupCharacterFiles([a, b, c, d], headers);
    expect(g, hasLength(4));
    expect(g.keys.toSet(), {'Bob (PCGenApp)', 'Bob (PCGenApp) 2', 'Bob (PCGen)', 'Bob (PCGen) 2'});
  });

  test('the search filters on the name', () {
    File f(String n) => File(p.join(tmp.path, n))..writeAsStringSync(n);
    final a = f('A.pcg'), b = f('B.pcgft');
    final headers = <String, Map<String, String>?>{
      a.path: {'name': 'Alice'},
      b.path: {'name': 'Bob', 'charUuid': 'u'},
    };
    expect(groupCharacterFiles([a, b], headers, query: 'ali').keys, ['Alice (PCGen)']);
  });
}
