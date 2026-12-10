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

// FP-159 phase 2b: the modifiers whose choice is a spell (CHOOSE:
// EQBUILDER.SPELL: potions, scrolls, wands), an item (EQUIPMENT) or an
// ability (ABILITY, FEAT), as Java's customiser:
// - SpellBuilderFacadeImpl: the casters (classes with spells of the type,
//   by name, then domains), the levels (a potion's capped by the settings),
//   the spells the item can hold (Spell.isAllowed: ITEM), the caster levels
//   (from the first level that casts the spell level);
// - EqModSpellInfo.setSpellInfo: the association; EqModNameOpt.SPELL: the
//   name; getNumCharges: the charges;
// - EquipmentChoice.addSelectableEquipment / addSelectableAbilities;
// - ChooseLst: only the equipment modifier CHOOSE kinds set CHOICE_STRING.
// Tiny data in a temp folder, nothing saved.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/analysis/eq_mod_spell_choice.dart';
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
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP159Spell';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _files = <String, String>{
  'FILE_CLASS': '''
CLASS:Wizard\tHD:4\tTYPE:Base.PC\tFACT:SpellType|Arcane
1\tCAST:3,1
2\tCAST:4,2
3\tCAST:4,2,1
CLASS:Cleric\tHD:8\tTYPE:Base.PC\tFACT:SpellType|Divine
1\tCAST:3,1
3\tCAST:4,2,1
CLASS:Fighter\tHD:10\tTYPE:Base.PC
''',
  'FILE_DOMAIN': '''
Fire
''',
  'FILE_SPELL': '''
Magic Missile\tCLASSES:Wizard=1
Burning Hands\tCLASSES:Wizard=1\tDOMAINS:Fire=1
Scorching Ray\tCLASSES:Wizard=2\tITEM:Potion
Cure Light Wounds\tCLASSES:Cleric=1\tITEM:Potion
Bless\tCLASSES:Cleric=1\tITEM:[Scroll]
Light\tCLASSES:Wizard,Cleric=0\tITEM:Potion
''',
  'FILE_ABILITY_CATEGORY': '''
ABILITYCATEGORY:FEAT\tVISIBLE:YES\tEDITABLE:YES\tEDITPOOL:YES\tCATEGORY:FEAT
''',
  'FILE_FEAT': '''
Power Attack\tCATEGORY:FEAT\tTYPE:Combat
Weapon Focus\tCATEGORY:FEAT\tTYPE:Combat\tCHOOSE:WEAPONPROFICIENCY|ALL
Alertness\tCATEGORY:FEAT\tTYPE:General
''',
  'FILE_EQUIP_MOD': '''
|Spell Effect (Single Use/Use Activated)\tKEY:SPL_1USE\tNAMEOPT:SPELL\tTYPE:Potion\tCOST:(50*(max(%SPELLLEVEL,(1/2)))*%CASTERLEVEL)+%SPELLCOST+(5*%SPELLXPCOST)\tVISIBLE:QUALIFY\tITYPE:Enhancement.Magic.Consumable\tCHOOSE:EQBUILDER.SPELL
|Spell Effect (Charged)\tKEY:SPL_CHRG\tNAMEOPT:SPELL\tTYPE:Wand\tCOST:(15*%SPELLLEVEL*%CASTERLEVEL*%CHARGES)\tCHOOSE:EQBUILDER.SPELL\tCHARGES:1|50
|Spell Effect (Scroll)\tKEY:SPL_SCROLL\tNAMEOPT:SPELL\tTYPE:Scroll\tCOST:(25*%SPELLLEVEL*%CASTERLEVEL)\tCHOOSE:EQBUILDER.SPELL|Arcane|0|9
Weapon Bond\tKEY:WBOND\tTYPE:Charm\tCOST:10\tCHOOSE:EQUIPMENT|TYPE=Weapon
Feat Charm\tKEY:FCHARM\tTYPE:Charm\tCOST:20\tCHOOSE:ABILITY|FEAT|TYPE=Combat
Odd Charm\tKEY:OCHARM\tTYPE:Charm\tCOST:30\tCHOOSE:WEAPONPROFICIENCY|TYPE=Exotic
''',
  'FILE_EQUIP': '''
Potion\tTYPE:Potion.Consumable\tCOST:0\tWT:0\tMODS:REQUIRED
Wand\tTYPE:Wand\tCOST:0\tWT:0\tMODS:REQUIRED
Scroll\tTYPE:Scroll.Consumable\tCOST:0\tWT:0\tMODS:REQUIRED
Charm\tTYPE:Charm\tCOST:0\tWT:0\tMODS:REQUIRED
Longsword\tTYPE:Weapon.Melee\tCOST:15\tWT:4
''',
};

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp159b_');
    final c = Campaign()
      ..setName('FP159 Spell')
      ..setKeyName('FP159 Spell');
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
        'CHARACTERNAME:FP159b',
        'GAMEMODE:$_mode',
        'ALLOWDEBT:N',
        'MONEY:$money',
      ].join('\n'), dataset: ds)
        ..restoreFromDataset(ds);
  List<String> names(List<dynamic> l) => [for (final x in l) x is SpellCaster ? x.key : (x as dynamic).getKeyName() as String];
  String assoc(String spell, String caster, String type, int level, int cl, [int charges = -1]) =>
      EqModSpellChoice.association(
          spell: spell, caster: caster, spellType: type, level: level, casterLevel: cl, charges: charges);

  test("ChooseLst: only the equipment modifier kinds keep a CHOICE_STRING, without NUMCHOICES=", () {
    expect(eqModChoiceString('EQBUILDER.SPELL|Arcane|0|9'), 'EQBUILDER.SPELL|Arcane|0|9');
    expect(eqModChoiceString('EQUIPMENT|TYPE=Weapon'), 'EQUIPMENT|TYPE=Weapon');
    expect(eqModChoiceString('NUMCHOICES=2|SKILL|TYPE=Knowledge'), 'SKILL|TYPE=Knowledge');
    expect(eqModChoiceString('NOCHOICE'), 'NOCHOICE');
    for (final v in ['WEAPONPROFICIENCY|TYPE=Exotic', 'USERINPUT|TITLE=x', 'Select desired TYPE(s)|TYPE=ALL',
        'NUMCHOICES=2|SKILLSNAMED|TYPE.Knowledge']) {
      expect(eqModChoiceString(v), isNull, reason: v);
    }
  });

  group('the spell (SpellBuilderFacadeImpl)', () {
    test('a potion: every caster with spells (classes by name, then domains), levels 0 to 3', () {
      final sc = character().spellChoiceFor(item('Potion'), mod('SPL_1USE'))!;
      expect(names(sc.casters()), ['Cleric', 'Wizard', 'Fire']);
      expect(sc.casters().map((c) => c.spellType), ['Divine', 'Arcane', 'Divine']);
      expect(sc.levels(), [0, 1, 2, 3], reason: 'maxPotionSpellLevel 3');
      expect(sc.itemType, 'POTION');
    });

    test('a scroll of |Arcane|0|9: the arcane classes only, no domains; levels 0 to 9', () {
      final sc = character().spellChoiceFor(item('Scroll'), mod('SPL_SCROLL'))!;
      expect(names(sc.casters()), ['Wizard']);
      expect(sc.levels(), List.generate(10, (i) => i));
    });

    test("the spells the item can hold: a potion only those with ITEM:Potion; [Scroll] forbids a scroll", () {
      final c = character();
      final potion = c.spellChoiceFor(item('Potion'), mod('SPL_1USE'))!;
      SpellCaster caster(EqModSpellChoice sc, String k) => sc.casters().firstWhere((x) => x.key == k);
      expect(names(potion.spellsFor(caster(potion, 'Cleric'), 1)), ['Cure Light Wounds']);
      expect(potion.spellsFor(caster(potion, 'Wizard'), 1), isEmpty, reason: 'no ITEM:Potion');
      expect(names(potion.spellsFor(caster(potion, 'Wizard'), 2)), ['Scorching Ray']);
      expect(names(potion.spellsFor(caster(potion, 'Cleric'), 0)), ['Light']);
      final wand = c.spellChoiceFor(item('Wand'), mod('SPL_CHRG'))!;
      expect(names(wand.spellsFor(caster(wand, 'Wizard'), 1)), ['Burning Hands', 'Magic Missile']);
      expect(names(wand.spellsFor(caster(wand, 'Cleric'), 1)), ['Bless', 'Cure Light Wounds']);
      expect(names(wand.spellsFor(caster(wand, 'Fire'), 1)), ['Burning Hands']);
      final bless = ds.spells.firstWhere((s) => s.getKeyName() == 'Bless');
      expect(EqModSpellChoice.parse('EQBUILDER.SPELL', ['Scroll'], classes: [], domains: [], spells: []).canCreate(bless),
          isFalse);
    });

    test('the caster levels: from the first level that casts that spell level (a domain as the Cleric) to 20', () {
      final sc = character().spellChoiceFor(item('Wand'), mod('SPL_CHRG'))!;
      SpellCaster caster(String k) => sc.casters().firstWhere((x) => x.key == k);
      expect(sc.casterLevels(caster('Wizard'), 1).first, 1);
      expect(sc.casterLevels(caster('Wizard'), 2).first, 3);
      expect(sc.casterLevels(caster('Wizard'), 2).last, 20);
      expect(sc.casterLevels(caster('Fire'), 2).first, 3, reason: "the Cleric's CAST");
    });

    test("the association, the name and the cost as Java's", () {
      final c = character();
      final a = assoc('Cure Light Wounds', 'Cleric', 'Divine', 1, 1);
      expect(a, 'SPELLNAME[Cure Light Wounds] CASTER[Cleric] SPELLTYPE[Divine] SPELLLEVEL[1] CASTERLEVEL[1] ');
      expect(c.customisedName(item('Potion'), mod('SPL_1USE'), a), 'Potion (Cure Light Wounds/Cleric/1st)');
      expect(c.customisedCost(item('Potion'), mod('SPL_1USE'), a), 50);
      expect(c.customisedCost(item('Potion'), mod('SPL_1USE'), assoc('Light', 'Cleric', 'Divine', 0, 1)), 25);
      final w = assoc('Magic Missile', 'Wizard', 'Arcane', 1, 3, 50);
      expect(w, endsWith('CASTERLEVEL[3] CHARGES[50] '));
      expect(c.customisedName(item('Wand'), mod('SPL_CHRG'), w), 'Wand (Magic Missile/Wizard/3rd)');
      expect(c.customisedCost(item('Wand'), mod('SPL_CHRG'), w), 15 * 1 * 3 * 50);
      expect([1, 2, 3, 4, 11, 12, 13, 21, 22, 23].map(EqModSpellChoice.ordinal),
          ['1st', '2nd', '3rd', '4th', '11th', '12th', '13th', '21st', '22nd', '23rd']);
    });

    test('the charges: CHARGES min to max when min is above 0', () {
      final c = character();
      expect(c.chargesRange(mod('SPL_CHRG')), (1, 50));
      expect(c.chargesRange(mod('SPL_1USE')), isNull);
    });
  });

  group('buying a spell item', () {
    test('a potion of Cure Light Wounds: bought, named, priced, read back', () {
      final c = character('60.00');
      final a = assoc('Cure Light Wounds', 'Cleric', 'Divine', 1, 1);
      expect(c.buyCustomised(item('Potion'), mod('SPL_1USE'), a, 1), isNull);
      expect(c.getFunds(), 10);
      final back = PCGCharacterIO.read(PCGCharacterIO.write(c), dataset: ds)..restoreFromDataset(ds);
      final g = (back.toJson()['gear'] as List).single as Map;
      expect([g['name'], g['baseItem'], g['eqmodArgs']],
          ['Potion (Cure Light Wounds/Cleric/1st)', 'Potion', {'SPL_1USE': a}]);
    });

    test('refused: a spell the item cannot hold, a caster level not offered, charges missing or too many', () {
      final c = character();
      expect(c.buyCustomised(item('Potion'), mod('SPL_1USE'), assoc('Magic Missile', 'Wizard', 'Arcane', 1, 1), 1),
          startsWith('No choice'));
      expect(c.buyCustomised(item('Potion'), mod('SPL_1USE'), assoc('Scorching Ray', 'Wizard', 'Arcane', 2, 1), 1),
          startsWith('No choice'), reason: 'caster level 1 does not cast level 2');
      expect(c.buyCustomised(item('Potion'), mod('SPL_1USE'), assoc('Cure Light Wounds', 'Cleric', 'Arcane', 1, 1), 1),
          startsWith('No choice'), reason: "the Cleric's type is Divine");
      expect(c.buyCustomised(item('Wand'), mod('SPL_CHRG'), assoc('Magic Missile', 'Wizard', 'Arcane', 1, 1), 1),
          startsWith('No choice'), reason: 'the wand asks for charges');
      expect(c.buyCustomised(item('Wand'), mod('SPL_CHRG'), assoc('Magic Missile', 'Wizard', 'Arcane', 1, 1, 51), 1),
          startsWith('No choice'));
      expect(c.buyCustomised(item('Wand'), mod('SPL_CHRG'), assoc('Magic Missile', 'Wizard', 'Arcane', 1, 1, 50), 1),
          isNull);
      expect(c.buyCustomised(item('Potion'), mod('SPL_1USE'), assoc('Light', 'Cleric', 'Divine', 4, 7), 1),
          startsWith('No choice'), reason: 'level 4 is above the potion cap');
    });
  });

  group('an item or an ability as the choice', () {
    test('EQUIPMENT|TYPE=Weapon: the weapons by name; ABILITY|FEAT|TYPE=Combat: those without a CHOOSE', () {
      final c = character();
      expect(c.customChoiceFor(mod('WBOND'))!.options, ['Longsword']);
      expect(c.customChoiceFor(mod('FCHARM'))!.options, ['Power Attack']);
      expect(c.customisedName(item('Charm'), mod('WBOND'), 'Longsword'), 'Charm (Weapon Bond (Longsword))');
    });

    test('a WEAPONPROFICIENCY choice is no choice for a modifier, as in Java', () {
      final c = character();
      expect(names(c.customChoiceMods(item('Charm'))), ['FCHARM', 'OCHARM', 'WBOND']);
      expect(c.customChoiceFor(mod('OCHARM')), isNull);
      expect(c.buyCustomised(item('Charm'), mod('OCHARM'), '', 1), isNull);
      expect(((c.toJson()['gear'] as List).single as Map)['name'], 'Charm (Odd Charm)');
    });
  });

  testWidgets('Add to Gear on a potion asks for the spell, then buys it', (tester) async {
    final c = character();
    addTearDown(() {
      loadedDataSet.value = null;
      currentCharacter.value = null;
    });
    loadedDataSet.value = ds;
    currentCharacter.value = c;
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: InventoryInfoTab())));
    await tester.enterText(find.byType(TextField), 'Potion');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Potion').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to Gear'));
    await tester.pumpAndSettle();
    // The first caster (Cleric), level 0, its first spell (Light), the
    // lowest caster level (1).
    expect(find.text('Potion (Light/Cleric/1st): 25.00 gp'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('spellLevel')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1').last);
    await tester.pumpAndSettle();
    expect(find.text('Potion (Cure Light Wounds/Cleric/1st): 50.00 gp'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(((c.toJson()['gear'] as List).single as Map)['name'], 'Potion (Cure Light Wounds/Cleric/1st)');
  });
}
