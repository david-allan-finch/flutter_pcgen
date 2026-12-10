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

// FP-26: a spell's CLASSES token is read as Java's spell ClassesToken
// (plugin/lsttokens/spell/ClassesToken.java): `|` separates levels, `,` the
// classes at one level, a trailing [PRE] applies to every entry, level -1
// takes a class off, .CLEARALL empties the list. A class's spell list is
// built from those entries, and offers only the levels the class casts.

import 'dart:io';

import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/spell/spell.dart';
import 'package:flutter_pcgen/src/core/spell/spell_lists.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/load_drop_report.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_test/flutter_test.dart';

late Directory tmp;

/// A spell made by the loader from [tokens], as a .lst line gives them.
Spell spell(String name, List<String> tokens) {
  final s = Spell()..setName(name);
  final f = File('${tmp.path}/spells.lst')..writeAsStringSync('');
  final src = CampaignSourceEntry(Campaign(), Uri.file(f.path).toString());
  final loader = GenericLoader<Spell>(() => Spell());
  for (final t in tokens) {
    loader.processToken(RuntimeLoadContext(), s, src, t);
  }
  return s;
}

List<String> entries(Spell s) => s.getClassLevels().map((e) => e.toString()).toList();

void main() {
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp26_test_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  group('CLASSES as Java reads it', () {
    test('"," separates the classes at one level, "|" the levels', () {
      final clw = spell('Cure Light Wounds', ['CLASSES:Bard,Cleric,Druid,Paladin=1|Ranger=2']);
      expect(entries(clw), ['Bard=1', 'Cleric=1', 'Druid=1', 'Paladin=1', 'Ranger=2']);
      expect(entries(clw).where((e) => e.contains(',')), isEmpty,
          reason: 'no joined "Bard,Cleric,Druid,Paladin" class');
    });

    test('Wizard=3|Sorcerer=3 is on both lists', () {
      final s = spell('Fireball', ['CLASSES:Wizard=3|Sorcerer=3']);
      expect(spellLevelForClass(s, 'Wizard'), 3);
      expect(spellLevelForClass(s, 'Sorcerer'), 3);
      expect(spellLevelForClass(s, 'Cleric'), isNull);
    });

    test('a second CLASSES token (a .MOD line) adds; -1 takes a class off; '
        '.CLEARALL empties the list', () {
      final s = spell('Bless', ['CLASSES:Cleric=1', 'CLASSES:Paladin=1']);
      expect(entries(s), ['Cleric=1', 'Paladin=1']);
      GenericLoader<Spell>(() => Spell()).processToken(RuntimeLoadContext(), s,
          CampaignSourceEntry(Campaign(), Uri.file('${tmp.path}/spells.lst').toString()), 'CLASSES:Cleric=-1');
      expect(entries(s), ['Paladin=1']);
      s.applyClassesToken('.CLEARALL');
      expect(entries(s), isEmpty);
    });

    test('a trailing [PRE] goes with every entry of the token, and such an '
        'entry is not on the plain class list', () {
      final s = spell('Sunburst', ['CLASSES:Cleric,Druid=0|Paladin,Ranger=1[PREDEITY:1,Sarenrae]']);
      expect(s.getClassLevels().map((e) => e.prereq).toSet(), {'PREDEITY:1,Sarenrae'});
      expect(spellLevelForClass(s, 'Cleric'), isNull);
    });

    test('malformed values are refused and reported, as Java fails the token', () {
      final drops = <String>[];
      LoadDropReport.listener = (kind, detail) => drops.add('$kind: $detail');
      addTearDown(() => LoadDropReport.listener = null);
      for (final bad in ['Wizard', 'Wizard=1=2', 'Wizard=x', 'Wizard=-2',
          'Wizard=-1[PRECLASS:1,Wizard=1]', 'Wizard=1[PREVARGT:X,1', 'Wizard=1[PREVAR:X,1]|Cleric=1']) {
        final s = spell('Bad', ['CLASSES:$bad']);
        expect(s.getClassLevels(), isEmpty, reason: bad);
      }
      expect(drops, hasLength(7));
      expect(drops.first, startsWith('Spell CLASSES: Bad:'));
    });

    test('ALL is on every list; the lowest level wins; a display name matches', () {
      final s = spell('Wish', ['CLASSES:Wizard=8', 'CLASSES:ALL=9']);  // the lower level first
      expect(spellLevelForClass(s, 'Cleric'), 9);
      expect(spellLevelForClass(s, 'Wizard'), 8);
      final n = spell('Named', ['CLASSES:Sorcerer=1']);
      expect(spellLevelForClass(n, 'SorcererKey', 'Sorcerer'), 1);
    });
  });

  group('a class is offered the levels it casts', () {
    PCClass cleric() => PCClass()
      ..setName('Cleric')
      ..setCastSlots(1, [3, 1])
      ..setCastSlots(2, [4, 2])
      ..setCastSlots(3, [4, 2, 1]);

    test('maxSpellLevelAt reads the CAST row for the level (or the one before)', () {
      final c = cleric();
      expect(c.maxSpellLevelAt(1), 1);
      expect(c.maxSpellLevelAt(2), 1);
      expect(c.maxSpellLevelAt(3), 2);
      expect(c.maxSpellLevelAt(10), 2);
      expect(PCClass().maxSpellLevelAt(5), -1);
    });

    test('a KNOWN row longer than CAST counts (spontaneous casters)', () {
      final s = PCClass()
        ..setCastSlots(1, [5, 3])
        ..setKnownSlots(1, [4, 2, 0]);
      expect(s.maxSpellLevelAt(1), 2);
    });

    test('a level-2 Cleric is offered spell levels 0 and 1 only', () {
      final spells = [
        spell('Light', ['CLASSES:Cleric=0']),
        spell('Bless', ['CLASSES:Cleric,Paladin=1']),
        spell('Aid', ['CLASSES:Cleric=2']),
        spell('Fireball', ['CLASSES:Sorcerer,Wizard=3']),
      ];
      final list = classSpellList(spells, 'Cleric', maxLevel: cleric().maxSpellLevelAt(2));
      expect(list.keys.toSet(), {0, 1});
      expect(list[1]!.map((s) => s.getDisplayName()), ['Bless']);
    });
  });
}
