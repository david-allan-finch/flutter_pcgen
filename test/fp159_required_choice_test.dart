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

// FP-159 phase 2: an item with MODS:REQUIRED (Hat, Headband, Amulet, a
// gem...) is bought with the one modifier Java's customiser needs on it, and
// that modifier's choice:
// - the modifiers offered: EquipmentBuilderFacadeImpl.refreshAvailList
//   (TYPE ALL or one of the item's types, visible on it), less the base
//   materials (hasBeenAdjusted does not count them) and the kinds of choice
//   left for phase 2b (EQBUILDER.SPELL...);
// - the choice: EquipmentChoice (NUMBER, STRING, STATBONUS, SKILLBONUS,
//   SKILL), kept as Java's association ("STR|+2");
// - the name: Equipment.getItemNameFromModifiers with EqModNameOpt;
// - the cost: Equipment.getCost with the modifier.
// The modifiers are the 3.5e RSRD's (rsrd_equipmods.lst; descriptions and
// pages left out). Tiny data in a temp folder, nothing saved.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/analysis/eq_mod_choice.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/eq_mod_equipment.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/tabs/inventory_info_tab.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP159Choice';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _enh = 'PREMULT:1,[PREMULT:2,[PRETYPE:1,Enhancement],[PRETYPE:1,Armor,Shield,Weapon]],'
    '[PRETYPE:1,Amulet,Belt,Bracer,Cape,Glove,Headgear,Instrument,Mantle,Ring,Robe,Shirt,Eyegear,Boot,Staff,Rod]';
const _slots = 'Armor.Shield.Weapon.Amulet.Belt.Bracer.Cape.Glove.Headgear.Instrument.Mantle.Ring.Robe.Shirt.Eyegear.Boot.Staff.Rod';

const _files = <String, String>{
  'FILE_STAT': '''
Strength\tSORTKEY:1\tABB:STR\tKEY:STR\tSTATMOD:floor(SCORE/2)-5
Dexterity\tSORTKEY:2\tABB:DEX\tKEY:DEX\tSTATMOD:floor(SCORE/2)-5
''',
  'FILE_SKILL': '''
Climb\tKEYSTAT:STR\tTYPE:Strength
Hide\tKEYSTAT:DEX\tTYPE:Dexterity
''',
  'FILE_EQUIP_MOD': '''
Steel\tKEY:STEEL\tNAMEOPT:NORMAL\tTYPE:BaseMaterial.Mundane.Ammunition.Armor.Shield.Weapon.Instruments.Tools.Goods\tCOST:0\tVISIBLE:QUALIFY\tITYPE:Metal\tPREMULT:1,[PRETYPE:1,EQMOD=STEEL],[!PRETYPE:1,EQMODTYPE=Mundane]\t!PRETYPE:1,Wooden
|Ability Bonus (Enhancement)\tKEY:BNS_ENHC_AB\tNAMEOPT:NONAME\tTYPE:$_slots\tCOST:(1000*%CHOICE*%CHOICE)\tVISIBLE:QUALIFY\tITYPE:Enhancement.Magic\t$_enh\tBONUS:STAT|%CHOICE|TYPE=Enhancement\tCHOOSE:STATBONUS|MIN=-6|MAX=6|TITLE=Ability
|AC Bonus (Deflection)\tKEY:BNS_AC_DEFL\tTYPE:$_slots\tCOST:(2000*%CHOICE*%CHOICE)\tVISIBLE:QUALIFY\tITYPE:Enhancement.Magic\t$_enh\tCHOOSE:NUMBER|MIN=1|MAX=5|TITLE=Deflection Bonus
|Skill Bonus (Competence)\tKEY:BNS_SKL_CMP\tTYPE:$_slots.Tools\tCOST:(100*%CHOICE*%CHOICE)\tVISIBLE:QUALIFY\tITYPE:Enhancement.Magic\t$_enh\tBONUS:SKILL|%CHOICE|TYPE=Competence\tCHOOSE:SKILLBONUS|MIN=1|MAX=30|TITLE=Skill Bonus
|Spell Effect (Single Use/Use Activated)\tKEY:SPL_1USE\tNAMEOPT:SPELL\tTYPE:Potion\tCOST:(50*(max(%SPELLLEVEL,(1/2)))*%CASTERLEVEL)+%SPELLCOST+(5*%SPELLXPCOST)\tVISIBLE:QUALIFY\tITYPE:Enhancement.Magic.Consumable\tCHOOSE:EQBUILDER.SPELL
Gem Value\tKEY:GEM\tNAMEOPT:NOTHING\tTYPE:Gem\tCOST:0\tVISIBLE:QUALIFY\tPRETYPE:1,Gem\tBONUS:ITEMCOST|TYPE.GEM|%CHOICE\tCHOOSE:NUMBER|MIN=1|MAX=8000|TITLE=Gem Value
Bane\tKEY:BANE_A\tTYPE:Ammunition\tPLUS:1\tVISIBLE:QUALIFY\tPRETYPE:2,Enhancement,Ammunition\tCHOOSE:STRING|Aberrations|Animals
Hidden Charm\tKEY:HIDDEN_CHARM\tTYPE:Headgear\tCOST:5\tVISIBLE:NO
Front Charm\tKEY:FRONT_CHARM\tTYPE:Headgear\tCOST:7\tFORMATCAT:FRONT
Odd Bonus\tKEY:ODD_AB\tTYPE:Headgear\tCOST:(10+%CHOICE)\tCHOOSE:STATBONUS|MIN=1|MAX=3|TITLE=Ability
''',
  'FILE_EQUIP': '''
Hat\tTYPE:Clothing.Headgear\tCOST:0\tWT:0\tMODS:REQUIRED
Gem (Azurite)\tSORTKEY:Gem_Random\tOUTPUTNAME:[NAME]\tTYPE:Goods.Gem\tCOST:0\tWT:0\tMODS:REQUIRED
Potion\tTYPE:Potion.Consumable\tCOST:0\tWT:0\tMODS:REQUIRED
Torch\tTYPE:Goods\tCOST:1\tWT:1
Circlet\tTYPE:Clothing.Headgear\tCOST:0\tWT:0\tMODS:REQUIRED\tEQMOD:FRONT_CHARM
''',
};

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp159_');
    final c = Campaign()
      ..setName('FP159 Choice')
      ..setKeyName('FP159 Choice');
    c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), _mode);
    var n = 0;
    for (final e in _files.entries) {
      final f = File(p.join(tmp.path, 'f${n++}.lst'))..writeAsStringSync(e.value);
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, f.uri.toString()));
    }
    final l = SourceFileLoader(_QuietDelegate(), [c], _mode);
    await l.run();
    ds = l.getDataSetFacade() as DataSet;
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  Equipment item(String name) => ds.equipment.firstWhere((e) => e.getKeyName() == name && e is! EqModEquipment);
  EqModEquipment mod(String key) =>
      ds.equipment.whereType<EqModEquipment>().firstWhere((e) => e.getKeyName() == key);
  CharacterFacadeImpl character([String money = '100000.00']) => PCGCharacterIO.read([
        'PCGVERSION:2.0',
        'CHARACTERNAME:FP159',
        'GAMEMODE:$_mode',
        'ALLOWDEBT:N',
        'MONEY:$money',
      ].join('\n'), dataset: ds)
        ..restoreFromDataset(ds);
  List<String> keys(List<Equipment> l) => [for (final m in l) m.getKeyName()];

  group("Java's choice (EquipmentChoice)", () {
    test('STATBONUS: every stat, then -6 to +6 without 0; kept as "STR|+2"', () {
      final c = EqModChoice.parse('STATBONUS|MIN=-6|MAX=6|TITLE=Ability', stats: ['STR', 'DEX'])!;
      expect(c.title, 'Ability');
      expect(c.options, ['STR', 'DEX']);
      expect(c.numbers, ['-6', '-5', '-4', '-3', '-2', '-1', '+1', '+2', '+3', '+4', '+5', '+6']);
      expect(c.association('STR', '+2'), 'STR|+2');
      expect(c.accepts('STR|+2'), isTrue);
      expect(c.accepts('STR|0'), isFalse);
      expect(c.accepts('STR'), isFalse, reason: 'the number is asked too');
    });

    test('NUMBER: MIN to MAX signed, or the numbers as written; one step', () {
      final r = EqModChoice.parse('NUMBER|MIN=1|MAX=5|TITLE=Deflection Bonus')!;
      expect(r.options, ['+1', '+2', '+3', '+4', '+5']);
      expect(r.numbers, isEmpty);
      expect(r.association('+3'), '+3');
      expect(EqModChoice.parse('NUMBER|MIN=-1|MAX=1')!.options, ['-1', '0', '+1']);
      expect(EqModChoice.parse('NUMBER|MIN=-1|MAX=1|SKIPZERO')!.options, ['-1', '+1']);
      expect(EqModChoice.parse('NUMBER|MIN=1|MAX=3|NOSIGN')!.options, ['1', '2', '3']);
      expect(EqModChoice.parse('NUMBER|MIN=0|MAX=6|INCREMENT=3')!.options, ['0', '+3', '+6']);
      expect(EqModChoice.parse('NUMBER|0|1|2|3|MULTIPLE|TITLE=Spell Level')!.options, ['0', '1', '2', '3']);
    });

    test('STRING: the entries as written', () {
      final c = EqModChoice.parse('STRING|Aberrations|Animals|TITLE=Foe')!;
      expect([c.title, ...c.options], ['Foe', 'Aberrations', 'Animals']);
    });

    test('SKILL and SKILLBONUS: the skills (of TYPE=x), SKILL with neither gives none, as Java', () {
      const skills = [('Climb', ['Strength']), ('Hide', ['Dexterity'])];
      expect(EqModChoice.parse('SKILLBONUS|MIN=1|MAX=3', skills: skills)!.options, ['Climb', 'Hide']);
      expect(EqModChoice.parse('SKILLBONUS|TYPE=Dexterity|MIN=1|MAX=3', skills: skills)!.options, ['Hide']);
      expect(EqModChoice.parse('SKILLBONUS|MIN=1|MAX=3', skills: skills)!.numbers, ['+1', '+2', '+3']);
      expect(EqModChoice.parse('SKILL|TYPE=Strength', skills: skills)!.options, ['Climb']);
      expect(EqModChoice.parse('SKILL|TYPE=ALL', skills: skills)!.options, ['Climb', 'Hide']);
      expect(EqModChoice.parse('SKILL|TITLE=Skill Bonus', skills: skills)!.options, isEmpty);
    });

    test('other kinds have their own step (EQBUILDER.SPELL) or none here', () {
      for (final cs in ['EQBUILDER.SPELL', 'NOCHOICE', 'WEAPONPROFICIENCY', 'USERINPUT']) {
        expect(EqModChoice.parse(cs), isNull, reason: cs);
      }
    });
  });

  group('the modifiers offered', () {
    test("a Hat: the visible modifiers of its types, not materials, not another item's", () {
      final c = character();
      expect(keys(c.customChoiceMods(item('Hat'))),
          ['FRONT_CHARM', 'ODD_AB', 'BNS_ENHC_AB', 'BNS_AC_DEFL', 'BNS_SKL_CMP'],
          reason: "sorted by name (the RSRD's names start with '|'); Hidden Charm is VISIBLE:NO; Steel a material; Bane and Gem Value of other types");
    });

    test('a gem: Gem Value; a potion: its spell modifier (phase 2b); an item without MODS:REQUIRED: none', () {
      final c = character();
      expect(keys(c.customChoiceMods(item('Gem (Azurite)'))), ['GEM']);
      expect(keys(c.customChoiceMods(item('Potion'))), ['SPL_1USE']);
      expect(c.buyEquipment(item('Potion'), 1), CharacterFacadeImpl.mustCustomizeMessage, reason: 'as it is');
      expect(c.customChoiceMods(item('Torch')), isEmpty);
    });

    test('an item with MODS:REQUIRED its data already customises: none, bought as it is', () {
      final c = character();
      expect(c.customChoiceMods(item('Circlet')), isEmpty);
      expect(c.buyEquipment(item('Circlet'), 1), isNull);
    });

    test("the choice uses the data set's stats and skills", () {
      final c = character();
      expect(c.customChoiceFor(mod('BNS_ENHC_AB'))!.options, ['STR', 'DEX']);
      expect(c.customChoiceFor(mod('BNS_SKL_CMP'))!.options, ['Climb', 'Hide']);
      expect(c.customChoiceFor(mod('FRONT_CHARM')), isNull, reason: 'no CHOOSE');
    });
  });

  group("Java's name and cost", () {
    test('NONAME: the choice; NORMAL: the name and (choice); NOTHING: nothing; FRONT before the name', () {
      final c = character();
      expect(c.customisedName(item('Hat'), mod('BNS_ENHC_AB'), 'STR|+2'), 'Hat (STR +2)');
      expect(c.customisedName(item('Hat'), mod('BNS_AC_DEFL'), '+3'), 'Hat (AC Bonus (Deflection) (+3))');
      expect(c.customisedName(item('Hat'), mod('BNS_SKL_CMP'), 'Climb|+5'), 'Hat (Skill Bonus (Competence) (Climb +5))');
      expect(c.customisedName(item('Gem (Azurite)'), mod('GEM'), '+500'), 'Gem (Azurite)');
      expect(c.customisedName(item('Hat'), mod('FRONT_CHARM'), ''), 'Front Charm Hat');
    });

    test('the name: the parentheses of the base name, and a hidden modifier left out', () {
      expect(CharacterFacadeImpl.customisedNameFor('Longbow (Composite)', [(mod('BNS_ENHC_AB'), ['DEX|+1'])]),
          'Longbow (Composite/DEX +1)');
      expect(CharacterFacadeImpl.customisedNameFor('Hat', [(mod('HIDDEN_CHARM'), [])]), 'Hat');
    });

    test("the cost is Java's with the choice (%CHOICE: the number after the last '|')", () {
      final c = character();
      expect(c.customisedCost(item('Hat'), mod('BNS_ENHC_AB'), 'STR|+2'), 4000);
      expect(c.customisedCost(item('Hat'), mod('BNS_AC_DEFL'), '+3'), 18000);
      expect(c.customisedCost(item('Hat'), mod('BNS_SKL_CMP'), 'Climb|+5'), 2500);
      expect(c.customisedCost(item('Gem (Azurite)'), mod('GEM'), '+500'), 500);
      // One association "STR|+2", not two ("STR" and "+2"): 10 + 2.
      expect(c.customisedCost(item('Hat'), mod('ODD_AB'), 'STR|+2'), 12);
    });
  });

  group('buying', () {
    test('a Hat with +2 Strength: named, priced and kept as a customised item', () {
      final c = character('5000.00');
      expect(c.buyCustomised(item('Hat'), mod('BNS_ENHC_AB'), 'STR|+2', 1), isNull);
      expect(c.getFunds(), 1000);
      final g = (c.toJson()['gear'] as List).single as Map;
      expect([g['name'], g['baseItem'], g['cost'], g['eqmods'], g['eqmodArgs']],
          ['Hat (STR +2)', 'Hat', 4000, ['BNS_ENHC_AB'], {'BNS_ENHC_AB': 'STR=+2'}]);
      // Review F1: Java's getEqModifierString writes the association with
      // '=' for its '|' ("STR=+2"); its load splits the associations at '|'.
      expect(g['customization'], 'BASEITEM:Hat|DATA:NAME=Hat (STR +2)\$EQMOD=BNS_ENHC_AB&pipe;STR=+2');
    });

    test('review F1: a stat bonus is saved and read back as one association, and its bonus applies', () {
      final c = character();
      expect(c.buyCustomised(item('Hat'), mod('BNS_ENHC_AB'), 'STR|+2', 1), isNull);
      final back = PCGCharacterIO.read(PCGCharacterIO.write(c), dataset: ds)..restoreFromDataset(ds);
      final g = (back.toJson()['gear'] as List).single as Map;
      expect([g['name'], g['eqmodArgs']], ['Hat (STR +2)', {'BNS_ENHC_AB': 'STR=+2'}]);
      for (final pc in [c, back]) {
        pc
          ..equipItem('Head', 'Hat (STR +2)')
          ..rebuildBonuses(ds);
        expect(pc.bonusTotalForTest('STAT', 'STR'), 2, reason: 'BONUS:STAT|%CHOICE with STR|+2');
        expect(pc.bonusTotalForTest('STAT', '+2'), 0, reason: 'not two associations STR and +2');
      }
    });

    test('a gem of 500 gp', () {
      final c = character('600.00');
      expect(c.buyCustomised(item('Gem (Azurite)'), mod('GEM'), '+500', 1), isNull);
      expect(c.getFunds(), 100);
    });

    test('refused: a choice not offered, a modifier not offered, too little gold', () {
      final c = character('100.00');
      expect(c.buyCustomised(item('Hat'), mod('BNS_ENHC_AB'), 'STR|0', 1), startsWith('No choice'));
      expect(c.buyCustomised(item('Hat'), mod('BNS_ENHC_AB'), 'STR', 1), startsWith('No choice'));
      expect(c.buyCustomised(item('Hat'), mod('GEM'), '+5', 1), CharacterFacadeImpl.mustCustomizeMessage);
      expect(c.buyCustomised(item('Torch'), mod('FRONT_CHARM'), '', 1), CharacterFacadeImpl.mustCustomizeMessage);
      expect(c.buyCustomised(item('Hat'), mod('BNS_AC_DEFL'), '+1', 1),
          'Insufficient funds for purchase of 1 Hat (AC Bonus (Deflection) (+1))');
      expect(c.toJson()['gear'] ?? const [], isEmpty);
    });

    test('the bought item is read back from its CUSTOMIZATION', () {
      final c = character();
      expect(c.buyCustomised(item('Hat'), mod('BNS_AC_DEFL'), '+2', 1), isNull);
      final back = PCGCharacterIO.read(PCGCharacterIO.write(c), dataset: ds)..restoreFromDataset(ds);
      final g = (back.toJson()['gear'] as List).single as Map;
      expect([g['name'], g['baseItem'], g['eqmodArgs']], ['Hat (AC Bonus (Deflection) (+2))', 'Hat', {'BNS_AC_DEFL': '+2'}]);
    });
  });

  testWidgets('Add to Gear on a Hat asks for the modifier and its choice, then buys it', (tester) async {
    final c = character();
    addTearDown(() {
      loadedDataSet.value = null;
      currentCharacter.value = null;
    });
    loadedDataSet.value = ds;
    currentCharacter.value = c;
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: InventoryInfoTab())));
    await tester.enterText(find.byType(TextField), 'Hat');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hat').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to Gear'));
    await tester.pumpAndSettle();
    expect(find.text('Customize Hat'), findsOneWidget);
    // The first modifier: Front Charm, no choice.
    expect(find.text('Front Charm Hat: 7.00 gp'), findsOneWidget);
    // Ability Bonus: STR, then the first number (-6).
    await tester.tap(find.byKey(const ValueKey('customMod')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('|Ability Bonus (Enhancement)').last);
    await tester.pumpAndSettle();
    expect(find.text('Hat (STR -6): 36000.00 gp'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(((c.toJson()['gear'] as List).single as Map)['name'], 'Hat (STR -6)');
  });
}
