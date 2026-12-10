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

// FP-26: the spell tab's Available list, for a level-2 Cleric: the spells on
// the Cleric list (CLASSES split as Java's ClassesToken) at the levels the
// class casts, 0 and 1; and with "Show all classes", one heading per class,
// never a joined "Sorcerer,Wizard". Small data in memory.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/spell/spell.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/tabs/spells_info_tab.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_pcgen/src/system/character_manager.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a level-2 Cleric is offered Cleric spells of levels 0 and 1; '
      'other classes each get their own heading', (tester) async {
    final tmp = Directory.systemTemp.createTempSync('fp26_tab_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final src = CampaignSourceEntry(
        Campaign(), Uri.file((File('${tmp.path}/s.lst')..writeAsStringSync('')).path).toString());
    Spell spell(String name, String classes) {
      final s = Spell()..setName(name);
      GenericLoader<Spell>(() => Spell())
          .processToken(RuntimeLoadContext(), s, src, 'CLASSES:$classes');
      return s;
    }

    final cleric = PCClass()
      ..setName('Cleric')
      ..setCastSlots(1, [3, 1])
      ..setCastSlots(3, [4, 2, 1]);
    final ds = DataSet()
      ..addClass(cleric)
      ..addSpell(spell('Light', 'Cleric,Wizard=0'))
      ..addSpell(spell('Bless', 'Cleric,Paladin=1'))
      ..addSpell(spell('Cure Light Wounds', 'Bard,Cleric,Druid,Paladin=1|Ranger=2'))
      ..addSpell(spell('Aid', 'Cleric=2'))
      ..addSpell(spell('Fireball', 'Sorcerer,Wizard=3'));
    final c = CharacterManager.createNewCharacter(null, ds) as CharacterFacadeImpl
      ..restoreFromDataset(ds)
      ..addCharacterLevels([cleric, cleric]);
    addTearDown(() {
      currentCharacter.value = null;
      loadedDataSet.value = null;
      CharacterManager.closeCharacter(c);
    });
    loadedDataSet.value = ds;
    currentCharacter.value = c;

    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SpellsInfoTab())));
    await tester.tap(find.text('Available'));
    await tester.pumpAndSettle();

    expect(find.text('Cleric'), findsOneWidget);
    expect(find.text('(3 spells)'), findsOneWidget);
    expect(find.text('Cantrips / Orisons  (1)'), findsOneWidget);
    expect(find.text('Level 1  (2)'), findsOneWidget);
    expect(find.text('Level 2  (1)'), findsNothing, reason: 'a level-2 Cleric casts levels 0 and 1');

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(find.text('Sorcerer'), findsOneWidget);
    expect(find.text('Wizard'), findsOneWidget);
    expect(find.textContaining(','), findsNothing, reason: 'no joined class heading');
  });
}
