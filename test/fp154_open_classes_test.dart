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

// FP-154 (FP-136 block app check N4): the start list and File > Open show a
// character's classes as Java's CLASSLIST token does (ClassListToken
// .getClassListToken: each class, or its subclass, then its level, joined by
// a space): "Sorcerer9 Rogue3". Before, "Sorcerer 12" (the highest class
// with the total level).
//
// The character files are written to a temp folder; nothing real is read.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/pc_gen_frame.dart';
import 'package:flutter_pcgen/src/gui2/ui_context.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/system/character_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _multi = 'PCGVERSION:2.0\n'
    'CHARACTERNAME:Merla\n'
    'GAMEMODE:35e\n'
    'CLASS:Sorcerer|SUBCLASS:None|LEVEL:9|SKILLPOOL:0\n'
    'CLASS:Rogue|LEVEL:3|SKILLPOOL:0\n';

void main() {
  test("the header's classList: every class with its level, a subclass by name", () {
    expect(PCGCharacterIO.peekHeader(_multi)['classList'], 'Sorcerer9 Rogue3');
    expect(
        PCGCharacterIO.peekHeader('PCGVERSION:2.0\nCLASS:Wizard|SUBCLASS:Evoker|LEVEL:5\n')['classList'],
        'Evoker5');
  });

  test('every open list uses one class line: classList, else the highest class and total', () {
    expect(characterClassLine(PCGCharacterIO.peekHeader(_multi)), 'Sorcerer9 Rogue3');
    expect(characterClassLine({'primaryClass': 'Warrior', 'totalLevel': '2'}), 'Warrior 2',
        reason: 'a JSON file has no classList');
    expect(characterClassLine(null), '');
  });

  testWidgets('the start list shows "Sorcerer9 Rogue3", not "Sorcerer 12"', (tester) async {
    final tmp = Directory.systemTemp.createTempSync('fp154_');
    CharacterFileIO.charDirForTest = tmp.path;
    File(p.join(tmp.path, 'Merla.pcg')).writeAsStringSync(_multi);
    currentCharacter.value = null;
    loadedDataSet.value = null;
    CharacterManager.getCharacters().clearContents();
    addTearDown(() {
      CharacterFileIO.charDirForTest = null;
      CharacterManager.getCharacters().clearContents();
      try {
        tmp.deleteSync(recursive: true);
      } on FileSystemException {/* a header read may still hold the file */}
    });
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: PCGenFrame(UIContext())));
    await tester.pump(const Duration(milliseconds: 400)); // the start list opens
    final row = find.textContaining('Sorcerer9 Rogue3');
    for (var i = 0; i < 40 && row.evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(row, findsWidgets);
    expect(find.textContaining('Sorcerer 12'), findsNothing);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpWidget(const SizedBox());
  });
}
