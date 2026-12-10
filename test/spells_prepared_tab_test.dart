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

// FP-68 point 3: the spell tab's Prepared view (Java's Prepared Spells tab):
// a spell is prepared from the Available (or Known) tab, listed by prepared
// list, class and spell level with the count against the spells per day,
// and taken off one at a time. Small data in memory: nothing is saved.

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
  testWidgets('FP-68 point 3: a Cleric prepares Bless twice from the Available '
      'tab; the Prepared tab lists it x2 under its list, class and level, '
      'and Remove one takes one off', (tester) async {
    final tmp = Directory.systemTemp.createTempSync('fp68_prep_tab_');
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
      ..setCastSlots(1, [3, 1]);
    final ds = DataSet()
      ..addClass(cleric)
      ..addSpell(spell('Light', 'Cleric=0'))
      ..addSpell(spell('Bless', 'Cleric=1'));
    final c = CharacterManager.createNewCharacter(null, ds) as CharacterFacadeImpl
      ..restoreFromDataset(ds)
      ..addCharacterLevels([cleric]);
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
    await tester.tap(find.text('Prepared'));
    await tester.pumpAndSettle();
    expect(find.text('No prepared spells.'), findsOneWidget);

    await tester.tap(find.text('Available'));
    await tester.pumpAndSettle();
    final prepareBless = find.descendant(
        of: find.ancestor(of: find.text('Bless'), matching: find.byType(ListTile)),
        matching: find.byTooltip('Prepare'));
    await tester.tap(prepareBless);
    await tester.pumpAndSettle();
    await tester.tap(prepareBless);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Prepared'));
    await tester.pumpAndSettle();
    expect(find.text('Prepared Spells'), findsOneWidget);
    expect(find.text('Cleric'), findsOneWidget);
    expect(find.text('Bless'), findsOneWidget);
    expect(find.text('x2'), findsOneWidget);
    expect(find.text('Level 1  (2 of 1 per day)'), findsOneWidget,
        reason: 'two prepared against the one level-1 slot of a level-1 Cleric (WIS 10)');

    await tester.tap(find.byTooltip('Remove one'));
    await tester.pumpAndSettle();
    expect(find.text('x2'), findsNothing);
    expect(find.text('Level 1  (1 of 1 per day)'), findsOneWidget);
    expect((c.toJson()['preparedSpells'] as List).single['times'], 1);
    expect(c.isDirty(), isTrue, reason: 'review N3: a change asks to be saved');
  });
}
