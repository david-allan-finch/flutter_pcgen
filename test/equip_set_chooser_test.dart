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

// FP-45 criterion 4: the equip tab lists the character's sets from its file,
// and choosing one makes it the active set.
// The character is copied from the test fixtures (pcgen-java's own file) into
// a temp folder; the real characters folder is never touched.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/tabs/equip_info_tab.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  final src = File(p.join('test', 'fixtures', 'pcgen_java', '35e_Quasvin.pcg'));
  late Directory tmp;
  CharacterFacadeImpl? c;

  setUpAll(() async {
    if (!src.existsSync()) return;
    tmp = Directory.systemTemp.createTempSync('fp45_ui_');
    final text = src.readAsStringSync().replaceFirst(
        RegExp(r'\r?\nCALCEQUIPSET:0\.1'),
        '\nEQUIPSET:Unarmored|ID:0.2|USETEMPMODS:Y'
        '\nEQUIPSET:Primary Hand|ID:0.2.1|VALUE:Shortspear|QUANTITY:1.0|USETEMPMODS:Y'
        '\nCALCEQUIPSET:0.1');
    final f = File(p.join(tmp.path, 'Two.pcg'))..writeAsStringSync(text);
    c = await CharacterFileIO.load(f.path);
  });
  tearDownAll(() {
    currentCharacter.value = null;
    if (c != null) tmp.deleteSync(recursive: true);
  });

  testWidgets('the set chooser shows the file\'s sets and switches the active set',
      (tester) async {
    expect(c, isNotNull, reason: 'fixture missing: ${src.path}');
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    currentCharacter.value = c;
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: EquipInfoTab())));

    final chooser = find.byKey(const ValueKey('equip_set_chooser'));
    expect(chooser, findsOneWidget);
    expect(find.descendant(of: chooser, matching: find.text('Default Set')), findsOneWidget);
    expect((c!.toJson()['equippedSlots'] as Map).containsKey('Armor'), isTrue);

    await tester.tap(chooser);
    await tester.pumpAndSettle();
    expect(find.text('Unarmored').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Unarmored').hitTestable());
    await tester.pumpAndSettle();

    expect(c!.getEquippedItems().toString(), 'Unarmored');
    expect((c!.toJson()['equippedSlots'] as Map).containsKey('Armor'), isFalse);
    expect(find.descendant(of: chooser, matching: find.text('Unarmored')), findsOneWidget);
  });

  testWidgets('the set bar adds, renames and removes a set', (tester) async {
    expect(c, isNotNull, reason: 'fixture missing: ${src.path}');
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    currentCharacter.value = c;
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: EquipInfoTab())));
    final before = c!.getEquipmentSets().length;

    await tester.tap(find.byKey(const ValueKey('equip_set_add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('equip_set_name')), 'Swim');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(c!.getEquipmentSets().length, before + 1);
    expect(c!.getEquippedItems().toString(), 'Swim', reason: 'the new set is made active');

    await tester.tap(find.byKey(const ValueKey('equip_set_rename')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('equip_set_name')), 'Dive');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(c!.getEquippedItems().toString(), 'Dive');
    expect(CharacterFileIO.saveText(c!), contains('EQUIPSET:Dive|ID:0.3|USETEMPMODS:Y'));

    await tester.tap(find.byKey(const ValueKey('equip_set_remove')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(c!.getEquipmentSets().map((s) => s.toString()), isNot(contains('Dive')));
    expect(c!.getEquipmentSets().length, before);
  });
}
