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

// FP-96 part 2: an item's price as Java's Equipment.getCost, with its
// EQMODs' costs (EqModCost: the ITEMCOST bonuses, the COST formulas with
// their choices, the pluses, the material per piece, double cost for an item
// with no fixed place), and buying at that price. The data is the 3.5e
// RSRD's (rsrd_equipmods.lst, rsrd_equip*.lst). Also the FP-147 loader
// cases its ac-check found no test for. Tiny data in a temp folder, nothing
// saved.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/map_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/core/analysis/item_cost.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/eq_mod_equipment.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/core/settings_handler.dart';
import 'package:flutter_pcgen/src/core/size_adjustment.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/tabs/inventory_info_tab.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/rules/formula_evaluator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP96Cost';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

// The modifiers as the RSRD writes them (names, descriptions and source
// pages left out).
const _files = <String, String>{
  'FILE_EQUIP_MOD': '''
Steel\tKEY:STEEL\tTYPE:BaseMaterial.Mundane.Ammunition.Armor.Shield.Weapon\tCOST:0\tITYPE:Metal
Masterwork\tKEY:MWORKW\tTYPE:MasterworkQuality.Ammunition.Weapon\tCOST:0\tITYPE:Masterwork\tBONUS:ITEMCOST|TYPE=Ammunition|6\tBONUS:ITEMCOST|TYPE=Weapon|300
+1 (Enhancement to Weapon or Ammunition)\tKEY:PLUS1W\tTYPE:Ammunition.Weapon\tPLUS:1\tITYPE:Masterwork.Enhancement.Magic.Plus1\tBONUS:ITEMCOST|TYPE=Ammunition|40*PLUSTOTAL*PLUSTOTAL\tBONUS:ITEMCOST|TYPE=Weapon|2000*HEADPLUSTOTAL*HEADPLUSTOTAL\tBONUS:ITEMCOST|TYPE=Ammunition|6|!PRETYPE:1,EQMODTYPE=MasterworkQuality\tBONUS:ITEMCOST|TYPE=Weapon|300|!PRETYPE:1,EQMODTYPE=MasterworkQuality
Flaming\tKEY:FLM_M\tTYPE:Weapon.Melee.Thrown\tPLUS:1\tPRETYPE:2,Enhancement,Weapon\tPRETYPE:1,Melee,Thrown
Magical Enhancment Cost\tKEY:MAGIC_COST\tCOST:%CHOICE
Cold Iron\tKEY:C_IRON\tTYPE:BaseMaterial.Ammunition.Weapon\tCOST:(BASECOST)\tITYPE:Metal.ColdIron\tBONUS:ITEMCOST|TYPE.Enhancement.Ammunition|40\tBONUS:ITEMCOST|TYPE.Enhancement.Weapon|2000
Alchemical Silver (FIM)\tKEY:FIM_ALCHM\tTYPE:BaseMaterial.Ammunition.Weapon\tCOST:0\tITYPE:Metal.Silver\tBONUS:ITEMCOST|TYPE.Ammunition|2\tBONUS:ITEMCOST|TYPE.Weapon|20|PREWIELD:1,Light\tBONUS:ITEMCOST|TYPE.Weapon|90|PREWIELD:1,OneHanded\tBONUS:ITEMCOST|TYPE.Weapon|180|PREWIELD:1,TwoHanded
Ability Bonus (Enhancement)\tKEY:BNS_ENHC_AB\tTYPE:Armor.Shield.Weapon.Amulet.Belt.Bracer.Cape.Glove.Headgear.Ring.Wondrous\tCOST:(1000*%CHOICE*%CHOICE)\tITYPE:Enhancement.Magic\tBONUS:STAT|%CHOICE|TYPE=Enhancement
Spell Effect (50 Charges/Spell Trigger)\tKEY:SPL_CHRG\tTYPE:Wand\tCOST:((15*(max(%SPELLLEVEL,(1/2)))*%CASTERLEVEL)+%SPELLCOST+(5*%SPELLXPCOST))*%CHARGES\tITYPE:Enhancement.Magic
Plain Plus\tKEY:PLAINPLUS\tTYPE:Weapon\tPLUS:2
Wood\tKEY:WOOD\tNAMEOPT:NORMAL\tTYPE:BaseMaterial.Mundane.Ammunition.Armor.Shield.Weapon.Instruments.Tools.Goods\tCOST:0\tVISIBLE:QUALIFY\tITYPE:Wooden\tPREMULT:1,[PRETYPE:1,EQMOD=WOOD],[!PRETYPE:1,EQMODTYPE=Mundane]\t!PRETYPE:1,Metal\tASSIGNTOALL:YES
Bow_STR\tKEY:BOWSTR\tNAMEOPT:NONAME\tTYPE:Bow.Composite\tCOST:0\tVISIBLE:QUALIFY\tPRETYPE:1,Composite\tBONUS:ITEMCOST|TYPE.Shortbow|75*%CHOICE|PREVARGT:%CHOICE,0\tBONUS:ITEMCOST|TYPE.Longbow|100*%CHOICE|PREVARGT:%CHOICE,0\tBONUS:WEAPON|TOHIT|-2|PREVARGT:%CHOICE,STR\tBONUS:WEAPON|DAMAGE|min(%CHOICE,STR)\tSPROP:STR bonus to damage\tCHOOSE:NUMBER|MIN=-5|MAX=100|TITLE=STR mod\tCHOOSE:NUMBER|MIN=-5|MAX=100|TITLE=STR mod\tASSIGNTOALL:YES
Composite Bow Strength Rating\tKEY:Special Quality ~ Composite Bow Strength Rating\tNAMEOPT:NONAME\tTYPE:Bow.Composite\tCOST:0\tVISIBLE:QUALIFY\tITYPE:StrengthRating\tPRETYPE:2,Composite,Bow\tBONUS:ITEMCOST|TYPE.SHORTBOW|75*%CHOICE|PREVARGT:%CHOICE,0\tBONUS:ITEMCOST|TYPE.LONGBOW|100*%CHOICE|PREVARGT:%CHOICE,0\tCHOOSE:NUMBER|MIN=1|MAX=100|TITLE=Strength rating\tASSIGNTOALL:YES
Spear Sling Strength Rating\tKEY:Special Quality ~ Spear Sling Strength Rating\tNAMEOPT:NONAME\tTYPE:SpearSling.Composite\tCOST:0\tVISIBLE:QUALIFY\tITYPE:StrengthRating\tPRETYPE:2,Composite,SpearSling\tBONUS:ITEMCOST|TYPE.SpearSling|50*%CHOICE|PREVARGT:%CHOICE,0\tCHOOSE:NUMBER|MIN=1|MAX=100|TITLE=Strength rating\tASSIGNTOALL:YES
''',
  'FILE_EQUIP': '''
Longsword\tTYPE:Weapon.Melee.Martial.Standard.Slashing.Sword\tCOST:15\tWT:4\tEQMOD:STEEL\tWIELD:OneHanded\tSIZE:M
Dagger\tTYPE:Weapon.Melee.Simple.Standard.Piercing\tCOST:2\tWT:1\tEQMOD:STEEL\tWIELD:Light\tSIZE:M
Longsword +1\tTYPE:Magic.Weapon.Melee.Martial.Slashing.Sword\tCOST:15\tWT:4\tEQMOD:PLUS1W.STEEL\tWIELD:OneHanded
Longsword +1 lc\tTYPE:Magic.Weapon.Melee.Martial.Slashing.Sword\tCOST:15\tWT:4\tEQMOD:plus1w.steel\tWIELD:OneHanded
+1 Flaming Longsword\tTYPE:Magic.Weapon.Melee.Martial.Slashing.Sword\tCOST:15\tWT:4\tEQMOD:FLM_M.PLUS1W.STEEL\tWIELD:OneHanded
Rod of Lordly Might Flaming Longsword\tTYPE:Magic.Enhancement.Weapon.Melee.Martial.Specific.Slashing.Sword\tCOST:15\tWT:4\tEQMOD:FLM_M.MAGIC_COST|-8315.PLUS1W.STEEL\tWIELD:OneHanded\tMODS:NO
Masterwork Cold Iron Longsword\tTYPE:Weapon.Melee.Martial.Specific.Slashing.Sword\tCOST:15\tWT:4\tEQMOD:C_IRON.MWORKW\tWIELD:OneHanded
Cold Iron Longsword +1\tTYPE:Magic.Weapon.Melee.Martial.Slashing.Sword\tCOST:15\tWT:4\tEQMOD:C_IRON.PLUS1W\tWIELD:OneHanded
Negative Thing\tTYPE:Goods\tCOST:-100\tEQMOD:STEEL
Demon Armor Claw Attack\tTYPE:Magic.Weapon.Melee.Simple.Unarmed.Piercing.Slashing\tCOST:-2300\tEQMOD:MWORKW.PLUS1W.STEEL
Alchemical Silver Longsword\tTYPE:Weapon.Melee.Martial.Slashing.Sword\tCOST:15\tWT:4\tEQMOD:FIM_ALCHM\tWIELD:OneHanded
Alchemical Silver Dagger\tTYPE:Weapon.Melee.Simple.Piercing\tCOST:2\tWT:1\tEQMOD:FIM_ALCHM\tWIELD:Light
Arrows (20)\tTYPE:Ammunition.Arrow\tCOST:1\tWT:3\tBASEQTY:20\tEQMOD:STEEL
Arrows +1 (20)\tTYPE:Magic.Ammunition.Arrow\tCOST:1\tWT:3\tBASEQTY:20\tEQMOD:PLUS1W.STEEL
Cold Iron Arrows (20)\tTYPE:Ammunition.Arrow\tCOST:1\tWT:3\tBASEQTY:20\tEQMOD:C_IRON
Circlet of Charisma +2\tTYPE:Magic.Headgear\tCOST:0\tWT:1\tEQMOD:BNS_ENHC_AB|CHA=+2
Stone of Charisma +2\tTYPE:Magic.Wondrous\tCOST:0\tWT:0\tEQMOD:BNS_ENHC_AB|CHA=+2
Belt of Health and Might +2\tTYPE:Magic.Belt\tCOST:0\tWT:1\tEQMOD:BNS_ENHC_AB|STR=+2|CON=+2
Wand of Magic Missile\tTYPE:Magic.Wand\tCOST:0\tEQMOD:SPL_CHRG|SPELLNAME[Magic Missile]SPELLLEVEL[1]CASTERLEVEL[1]CHARGES[50]
Wand of Stoneskin\tTYPE:Magic.Wand\tCOST:0\tEQMOD:SPL_CHRG|SPELLNAME[Stoneskin]SPELLLEVEL[4]CASTERLEVEL[7]CHARGES[50]
Plain +2 Sword\tTYPE:Magic.Weapon.Melee\tCOST:10\tEQMOD:PLAINPLUS
Ring of Spell Storing\tTYPE:Magic.Ring\tCOST:0\tMODS:REQUIRED\tEQMOD:STEEL
Ring of Spell Storing (Filled)\tTYPE:Magic.Ring\tCOST:0\tMODS:REQUIRED\tEQMOD:BNS_ENHC_AB|CHA=+1
Backpack\tTYPE:Goods.Container\tCOST:2\tWT:2\tSIZE:M
Longbow (Composite)\tOUTPUTNAME:[NAME] Longbow STR\tPROFICIENCY:WEAPON|Longbow\tTYPE:Weapon.Martial.Ranged.Standard.Piercing.Container.Projectile.Bow.Longbow.Composite\tCOST:100\tWT:3\tCRITMULT:x3\tCRITRANGE:1\tDAMAGE:1d8\tEQMOD:WOOD\tWIELD:TwoHandsOnly\tMODS:REQUIRED\tRANGE:110\tBONUS:WEAPON|DAMAGE|min(STR,0)
Shortbow (Composite)\tOUTPUTNAME:[NAME] Shortbow STR\tPROFICIENCY:WEAPON|Shortbow\tTYPE:Weapon.Martial.Ranged.Standard.Piercing.Container.Projectile.Bow.Shortbow.Composite\tCOST:75\tWT:2\tCRITMULT:x3\tCRITRANGE:1\tDAMAGE:1d6\tEQMOD:WOOD\tWIELD:TwoHandsOnly\tMODS:REQUIRED\tRANGE:70\tBONUS:WEAPON|DAMAGE|min(STR,0)
Hat\tTYPE:Clothing.Headgear\tCOST:0\tWT:0\tMODS:REQUIRED
Torch (Pine)\tTYPE:Goods\tCOST:1\tWT:1\tOUTPUTNAME:[NAME] Torch
Pebble\tTYPE:Goods\tCOST:0\tWT:0
Sword (Bastard/Masterwork)\tTYPE:Weapon.Melee\tCOST:335\tWT:6\tOUTPUTNAME:[NAME] Sword
Cap (Felt)\tTYPE:Clothing\tCOST:1\tWT:0\tOUTPUTNAME:[BASE]
Great Composite Bow\tTYPE:Weapon.Ranged.Bow.Longbow.Composite\tCOST:400\tWT:3\tEQMOD:WOOD\tWIELD:TwoHandsOnly
Spear-Sling STR\tPROFICIENCY:WEAPON|Spear-Sling\tTYPE:Weapon.Resizable.Ranged.Martial.Projectile.Standard.Piercing.Composite.Crossbow.SpearSling\tCOST:50\tWT:2\tCRITMULT:x3\tCRITRANGE:1\tDAMAGE:1d8\tWIELD:TwoHandsOnly\tMODS:REQUIRED\tRANGE:20\tSIZE:M
Composite Longbow\tKEY:Composite Longbow (Base)\tPROFICIENCY:WEAPON|Longbow\tTYPE:Weapon.Resizable.Ranged.Martial.Container.Projectile.Piercing.Bow.Longbow.Composite\tCOST:100\tWT:3\tCRITMULT:x3\tCRITRANGE:1\tDAMAGE:1d8\tWIELD:TwoHandsOnly\tMODS:REQUIRED\tSIZE:M
Odd Sword\tTYPE:Weapon.Melee\tCOST:10\tEQMOD:NONE.STEEL._WEIGHTADD|2,5._DAMAGE|2d6\tQUALITY:Aura|Faint|Strong\tQUALITY:|Empty\tQUALITY:Bulk|
''',
  // rsrd__size.lst's item lines.
  'FILE_SIZE': '''
Small\tABB:S\tDISPLAYNAME:Small\tBONUS:ITEMCOST|TYPE=Ammunition,TYPE=Armor,TYPE=Shield,TYPE=Weapon|1
S.MOD\tBONUS:ITEMWEIGHT|TYPE=Ammunition,TYPE=Armor,TYPE=Shield,TYPE=Weapon|0.5\tBONUS:ITEMWEIGHT|TYPE=Goods|0.25
S.MOD\tBONUS:ITEMCAPACITY|TYPE=Goods|0.25
Medium\tABB:M\tDISPLAYNAME:Medium\tBONUS:ITEMCOST|TYPE=Ammunition,TYPE=Armor,TYPE=Shield,TYPE=Weapon|1
M.MOD\tBONUS:ITEMWEIGHT|TYPE=Ammunition,TYPE=Armor,TYPE=Shield,TYPE=Weapon|1\tBONUS:ITEMWEIGHT|TYPE=Goods|1
M.MOD\tBONUS:ITEMCAPACITY|TYPE=Goods|1\tISDEFAULTSIZE:Y
Large\tABB:L\tDISPLAYNAME:Large\tBONUS:ITEMCOST|TYPE=Ammunition,TYPE=Armor,TYPE=Shield,TYPE=Weapon|2
L.MOD\tBONUS:ITEMWEIGHT|TYPE=Ammunition,TYPE=Armor,TYPE=Shield,TYPE=Weapon|2\tBONUS:ITEMWEIGHT|TYPE=Goods|1
L.MOD\tBONUS:ITEMCAPACITY|TYPE=Goods|1
''',
  'FILE_SPELL': '''
Magic Missile\tTYPE:Arcane\tCLASSES:Wizard=1
Stoneskin\tTYPE:Arcane\tCLASSES:Wizard=4\tCOST:250
''',
};

void main() {
  late Directory tmp;
  late DataSet ds;
  late ItemCost ic;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp96_cost_');
    final c = Campaign()
      ..setName('FP96 Cost')
      ..setKeyName('FP96 Cost');
    c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), _mode);
    var n = 0;
    for (final e in _files.entries) {
      final f = File(p.join(tmp.path, 'f${n++}.lst'))..writeAsStringSync(e.value);
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, f.uri.toString()));
    }
    final l = SourceFileLoader(_QuietDelegate(), [c], _mode);
    await l.run();
    ds = l.getDataSetFacade() as DataSet;
    ic = ItemCost.of(ds);
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  Equipment item(String key) => ds.equipment.firstWhere((e) => e is! EqModEquipment && e.getKeyName() == key);
  double cost(String key) => ic.getCost(item(key));

  test('weapons: masterwork, +1 (2000 x plus squared), a flaming +1 counts as +2, as the RSRD prices them', () {
    expect(cost('Longsword'), 15);
    expect(cost('Longsword +1'), 2315, reason: '15 + 2000 + 300 masterwork');
    expect(cost('Longsword +1 lc'), 2315, reason: 'a modifier key in lower case (Java ignores the case)');
    expect(cost('+1 Flaming Longsword'), 8315, reason: '15 + 2000 x 2 x 2 + 300');
    expect(cost('Masterwork Cold Iron Longsword'), 330, reason: '15 + cold iron 15 + 300: Java 330');
    expect(cost('Cold Iron Longsword +1'), 4330, reason: '15 + 15 + 2300 + 2000 for magic cold iron');
  });

  test('review N2: a negative COST is brought back by the EQMOD costs; MAGIC_COST|-8315 cancels them', () {
    expect(cost('Demon Armor Claw Attack'), 0, reason: '-2300 + 300 + 2000');
    expect(cost('Rod of Lordly Might Flaming Longsword'), 0, reason: '15 + 8300 - 8315');
    expect(cost('Negative Thing'), 0, reason: 'never below 0 when the modifiers cost nothing');
  });

  test('a bonus PREWIELD is judged on the item: alchemical silver +90 one-handed, +20 light', () {
    expect(cost('Alchemical Silver Longsword'), 105);
    expect(cost('Alchemical Silver Dagger'), 22);
  });

  test('ammunition: the batch of BASEQTY, material per piece', () {
    expect(cost('Arrows (20)'), 1);
    expect(cost('Arrows +1 (20)'), 921, reason: '1 + 20 x (40 + 6)');
    expect(cost('Cold Iron Arrows (20)'), 2, reason: 'BASECOST/20 per arrow, times 20');
  });

  test('wondrous items: a slotless item costs double, a slotted one adds its second power again', () {
    expect(cost('Circlet of Charisma +2'), 4000, reason: '1000 x 2 x 2 (%CHOICE of CHA=+2)');
    expect(cost('Stone of Charisma +2'), 8000, reason: 'no fixed place: double');
    expect(cost('Belt of Health and Might +2'), 12000, reason: '4000 + 4000, the cheaper once more');
  });

  test('a wand: %SPELLLEVEL, %CASTERLEVEL, %CHARGES and %SPELLCOST from the spell', () {
    expect(cost('Wand of Magic Missile'), 750, reason: '15 x 1 x 1 x 50');
    expect(cost('Wand of Stoneskin'), (15 * 4 * 7 + 250) * 50);
  });

  test('the game mode PLUSCOST for the first item type that has one, else ANY', () {
    expect(cost('Plain +2 Sword'), 10, reason: 'no PLUSCOST: the plus costs nothing');
    final withPlus = ItemCost.of(ds, plusCosts: {'Weapon': '(2000*PLUS*PLUS)+(2000*ALTPLUS*ALTPLUS)'});
    expect(withPlus.getCost(item('Plain +2 Sword')), 8010);
    expect(ItemCost.of(ds, plusCosts: {'ANY': '100*PLUS'}).getCost(item('Plain +2 Sword')), 210);
  });

  test("a customised item's own EQMODs replace the data's", () {
    expect(ic.getCost(item('Longsword'), eqModInfo: ['STEEL', 'PLUS1W']), 2315);
    expect(ic.getCost(item('Longsword'), eqModInfo: ['MWORKW']), 315);
  });

  test('the size lines: ITEMCOST, ITEMWEIGHT and ITEMCAPACITY as Java getSizeBonusTo', () {
    final s = ic.sizeNamed('S'), m = ic.sizeNamed('Medium'), l = ic.sizeNamed('L');
    expect([s, m, l].map((z) => z?.getDisplayName()), ['Small', 'Medium', 'Large']);
    expect(ic.sizeNamed('Huge'), isNull);
    // A game mode's sizes (SIZENAME:Huge) have the name as the key: an
    // item's SIZE:H finds it by its letter.
    final gmSizes = DataSet()..sizeAdjustments.add(SizeAdjustment()..setName('Huge'));
    expect(ItemCost(const {}, dataSet: gmSizes).sizeNamed('H')?.getKeyName(), 'Huge');
    final sword = item('Longsword'), pack = item('Backpack');
    expect(ItemCost.sizeBonusTo(l, 'ITEMCOST', ic.typeList(sword), 1), 2);
    expect(ItemCost.sizeBonusTo(l, 'ITEMCOST', ic.typeList(pack), 1), 1, reason: 'no Goods line: the default');
    expect(ItemCost.sizeBonusTo(null, 'ITEMCOST', ic.typeList(sword), 7), 7);
    // A Large longsword costs double and weighs double; a Small one weighs half.
    expect(ic.costSizeMultiplier(sword, l, m), 2);
    expect(ic.costSizeMultiplier(sword, s, m), 1);
    expect(ic.costSizeMultiplier(sword, m, l), 0.5, reason: 'a Large one made Medium');
    expect(ic.weightSizeMultiplier(sword, l, m), 2);
    expect(ic.weightSizeMultiplier(sword, s, m), 0.5);
    expect(ic.weightSizeMultiplier(sword, m, s), 2, reason: 'back from Small');
    // A Small backpack weighs and holds a quarter.
    expect(ic.weightSizeMultiplier(pack, s, m), 0.25);
    expect(ic.capacitySizeMultiplier(pack, s), 0.25);
    expect(ic.capacitySizeMultiplier(pack, l), 1);
    expect(ic.capacitySizeMultiplier(sword, s), 1, reason: 'no Weapon capacity line');
  });

  group('buying at the Java price', () {
    CharacterFacadeImpl character(String money) => PCGCharacterIO.read([
          'PCGVERSION:2.0',
          'CHARACTERNAME:FP96 Cost',
          'GAMEMODE:$_mode',
          'ALLOWDEBT:N',
          'MONEY:$money',
        ].join('\n'), dataset: ds)
          ..restoreFromDataset(ds);

    test('a +1 longsword costs 2315 gp; the gear keeps that price', () {
      final c = character('2314.00');
      expect(c.itemCost(item('Longsword +1')), 2315);
      expect(c.buyEquipment(item('Longsword +1'), 1), 'Insufficient funds for purchase of 1 Longsword +1');
      c.adjustFunds(1);
      expect(c.buyEquipment(item('Longsword +1'), 1), isNull);
      expect(c.getFunds(), 0);
      expect(((c.toJson()['gear'] as List).single as Map)['cost'], 2315);
      expect(c.getWealth(), 2315);
    });

    // FP-96 part 1 ac-check: Java's canAfford compares the cost with the
    // funds, so a 0 gp item is bought with no money and no debt allowed.
    test('a free (0 gp) item is bought with no funds, not refused', () {
      final c = character('0.00');
      expect(c.itemCost(item('Pebble')), 0);
      expect(c.buyEquipment(item('Pebble'), 3), isNull);
      expect(c.getFunds(), 0);
      expect(((c.toJson()['gear'] as List).single as Map)['qty'], 3);
    });

    test('review N2: buying the Demon Armor Claw Attack (COST:-2300) adds no gold', () {
      final c = character('0.00');
      expect(c.buyEquipment(item('Demon Armor Claw Attack'), 1), isNull);
      expect(c.getFunds(), 0);
    });

    test('review N3: MODS:REQUIRED is refused until a modifier other than its material is on it', () {
      final c = character('100000.00');
      expect(c.buyEquipment(item('Ring of Spell Storing'), 1), CharacterFacadeImpl.mustCustomizeMessage);
      expect(c.toJson()['gear'], isEmpty);
      expect(c.buyEquipment(item('Ring of Spell Storing (Filled)'), 1), isNull);
      expect(c.getFunds(), 100000 - 1000);
    });

    // FP-96 part 2 review N1, David's choice: the one choice Java's
    // customiser asks a composite bow (BOWSTR, CHOOSE:NUMBER MIN=-5
    // MAX=100), brought forward from FP-159. Java's test character has
    // "COST:500.0" for a +4 composite longbow (35e_L10(fighter-human).pcg).
    test("review N1: a composite bow is bought with its strength rating, at Java's cost and name", () {
      final c = character('1000.00');
      final longbow = item('Longbow (Composite)'), shortbow = item('Shortbow (Composite)');
      expect(c.buyEquipment(longbow, 1), CharacterFacadeImpl.mustCustomizeMessage, reason: 'as it is, still refused');
      // JEP reads a unary plus: 100*%CHOICE with "+4" is 400.
      expect(FormulaEvaluator.evaluate('100*+4', const FormulaContext()), 400);
      final ratings = c.strengthRatingChoices(longbow);
      // FP-191, David's Q28 follow-up: -5 to +20, where Java lists to MAX=100.
      expect(ratings.length, 26);
      expect([ratings.first, ratings[5], ratings[9], ratings.last], ['-5', '0', '+4', '+20'],
          reason: "Java's SignedInteger: +4, 0, -5");
      // Other MODS:REQUIRED items stay refused until FP-159.
      expect(c.strengthRatingChoices(item('Hat')), isEmpty);
      expect(c.strengthRatingChoices(item('Longsword')), isEmpty);
      expect(c.strengthRatingChoices(item('Great Composite Bow')), isEmpty, reason: 'no MODS:REQUIRED: bought as it is');
      expect(c.buyWithStrengthRating(item('Hat'), '+1', 1), CharacterFacadeImpl.mustCustomizeMessage);
      expect(c.buyWithStrengthRating(longbow, '+21', 1), isNotNull, reason: 'above the Q28 cap of +20');
      expect(c.buyWithStrengthRating(longbow, '+100', 1), isNotNull, reason: "Java's MAX, but above the Q28 cap");
      expect(c.buyWithStrengthRating(longbow, '+101', 1), isNotNull);
      expect(c.buyWithStrengthRating(longbow, '-6', 1), isNotNull, reason: 'below MIN=-5 (it would cost 100)');
      expect(c.toJson()['gear'], isEmpty);

      expect(c.buyWithStrengthRating(longbow, '+4', 1), isNull);
      expect(c.getFunds(), 500, reason: '100 + 100 x 4');
      final g = (c.toJson()['gear'] as List).single as Map;
      expect(g['name'], 'Longbow (Composite/+4)');
      expect(g['cost'], 500);
      expect(g['eqmods'], ['WOOD', 'BOWSTR']);
      expect([g['baseItem'], g['dsKey']], ['Longbow (Composite)', 'Longbow (Composite)']);
      expect(g['eqmodArgs'], {'BOWSTR': '+4'});
      expect(g['customization'], r'BASEITEM:Longbow (Composite)|DATA:NAME=Longbow (Composite/+4)$EQMOD=WOOD.BOWSTR&pipe;+4');

      expect(c.buyWithStrengthRating(shortbow, '+2', 1), isNull);
      expect(c.getFunds(), 275, reason: '75 + 75 x 2');
      expect(c.buyWithStrengthRating(longbow, '0', 1), isNull);
      expect(c.getFunds(), 175, reason: 'a rating of 0 adds nothing (PREVARGT:%CHOICE,0)');
      expect([for (final e in c.toJson()['gear'] as List) (e as Map)['name']],
          ['Longbow (Composite/+4)', 'Shortbow (Composite/+2)', 'Longbow (Composite/0)']);
      expect(c.buyWithStrengthRating(longbow, '+4', 1), 'Insufficient funds for purchase of 1 Longbow (Composite/+4)');
      c.adjustFunds(325);
      expect(c.buyWithStrengthRating(longbow, '+4', 1), isNull);
      expect(((c.toJson()['gear'] as List).first as Map)['qty'], 2, reason: 'the same name adds to the quantity');

      // Saved as Java's customised item, and read back the same.
      final text = PCGCharacterIO.write(c);
      expect(
          text,
          contains('EQUIPNAME:Longbow (Composite/+4)|OUTPUTORDER:1|COST:500.0|WT:3.0|QUANTITY:2.0|NOTE:'
              r'|CUSTOMIZATION:[BASEITEM:Longbow (Composite)|DATA:NAME=Longbow (Composite/+4)$EQMOD=WOOD.BOWSTR&pipe;+4]'));
      final back = PCGCharacterIO.read(text, dataset: ds)..restoreFromDataset(ds);
      final g2 = (back.toJson()['gear'] as List).first as Map;
      expect([g2['name'], g2['cost'], g2['eqmods'], g2['eqmodArgs'], g2['dsKey']],
          ['Longbow (Composite/+4)', 500, ['WOOD', 'BOWSTR'], {'BOWSTR': '+4'}, 'Longbow (Composite)']);
    });

    // FP-191, David's Q28 follow-up: the top of the capped list (+20)
    // still buys, priced and named as before (100 + 100 x 20).
    test('Q28: +20 is the top rating; it prices and names as before, +21 is refused', () {
      final c = character('2100.00');
      final longbow = item('Longbow (Composite)');
      expect(c.strengthRatingChoices(longbow).last, '+20');
      expect(c.strengthRatingChoices(longbow), isNot(contains('+21')));
      expect(c.buyWithStrengthRating(longbow, '+21', 1), isNotNull);
      expect(c.getFunds(), 2100, reason: 'nothing bought');
      expect(c.buyWithStrengthRating(longbow, '+20', 1), isNull);
      expect(c.getFunds(), 0);
      final g = (c.toJson()['gear'] as List).single as Map;
      expect([g['name'], g['cost'], g['eqmodArgs']], ['Longbow (Composite/+20)', 2100, {'BOWSTR': '+20'}]);
    });

    // FP-191 R1 (review F1, leader decision a): the cap covers every path
    // to a composite bow strength rating: Pathfinder's modifier
    // (ITYPE:StrengthRating, MIN=1 MAX=100 in the data) through the
    // customiser, and 3.5e BOWSTR through buyCustomised too.
    test('Q28 on the customiser: a Pathfinder composite longbow lists +1..+20; +21 is refused on every path', () {
      final c = character('9000.00');
      EqModEquipment mod(String key) =>
          ds.equipment.firstWhere((e) => e is EqModEquipment && e.getKeyName() == key) as EqModEquipment;
      final pf = item('Composite Longbow (Base)');
      final pfMod = mod('Special Quality ~ Composite Bow Strength Rating');
      expect(CharacterFacadeImpl.isStrengthRatingMod(pfMod), isTrue, reason: 'ITYPE:StrengthRating');
      // Pathfinder's data also has BOWSTR (cr_equipmods.lst 486, a COPY of
      // this modifier), so the rating list is offered too; it stops at +20.
      expect(c.strengthRatingChoices(pf).last, '+20');
      expect(c.customChoiceMods(pf), contains(pfMod));
      expect(c.customChoiceFor(pfMod)!.options, [for (var j = 1; j <= 20; j++) '+$j']);
      expect(c.buyCustomised(pf, pfMod, '+21', 1), isNotNull);
      expect(c.buyCustomised(pf, pfMod, '+100', 1), isNotNull, reason: "the data's MAX, above the cap");
      expect(c.toJson()['gear'], isEmpty);
      expect(c.getFunds(), 9000);
      expect(c.buyCustomised(pf, pfMod, '+20', 1), isNull);
      expect(c.getFunds(), 9000 - 2100, reason: '100 + 100 x 20');

      final bowstr = mod('BOWSTR');
      final longbow = item('Longbow (Composite)');
      expect(CharacterFacadeImpl.isStrengthRatingMod(bowstr), isTrue, reason: 'the 3.5e key');
      expect(CharacterFacadeImpl.isStrengthRatingMod(mod('WOOD')), isFalse);
      final opts = c.customChoiceFor(bowstr)!.options;
      expect([opts.first, opts.last, opts.length], ['-5', '+20', 26]);
      expect(c.buyCustomised(longbow, bowstr, '+21', 1), isNotNull);
      expect(c.getFunds(), 9000 - 2100, reason: 'nothing bought');
      expect(c.buyCustomised(longbow, bowstr, '+20', 1), isNull);
      expect(c.getFunds(), 9000 - 4200);
    });

    // FP-191 R2, David's Q28 follow-up: the cap is on every strength
    // rating, the spear-sling's too ("Special Quality ~ Spear Sling
    // Strength Rating", rtt_equipmods 12, MIN=1 MAX=100; the item is
    // rtt_equip_arms_armor 24, MODS:REQUIRED).
    test('Q28 follow-up: the spear-sling strength rating lists +1..+20; +21 is refused', () {
      final c = character('2000.00');
      final sling = item('Spear-Sling STR');
      final mod = ds.equipment.firstWhere((e) =>
          e is EqModEquipment && e.getKeyName() == 'Special Quality ~ Spear Sling Strength Rating') as EqModEquipment;
      expect(CharacterFacadeImpl.isStrengthRatingMod(mod), isTrue, reason: 'ITYPE:StrengthRating');
      expect(c.customChoiceMods(sling), contains(mod));
      expect(c.customChoiceFor(mod)!.options, [for (var j = 1; j <= 20; j++) '+$j']);
      expect(c.buyCustomised(sling, mod, '+21', 1), isNotNull);
      expect(c.buyCustomised(sling, mod, '+100', 1), isNotNull, reason: "the data's MAX, above the cap");
      expect(c.getFunds(), 2000, reason: 'nothing bought');
      expect(c.buyCustomised(sling, mod, '+20', 1), isNull);
      expect(c.getFunds(), 2000 - 1050, reason: '50 + 50 x 20');
    });
  });

  // FP-96 app check P1: Java's lists show Equipment.toString: the item's
  // name, or with the preference "use output names for equipment" its
  // OUTPUTNAME with [NAME] and [BASE] filled in (OutputNameFormatting). The
  // port listed OUTPUTNAME as written: "[NAME] Longbow STR".
  test("the list name is Java's: the name, or the output name with [NAME] and [BASE] filled in", () {
    final was = SettingsHandler.guiUsesOutputNameEquipment();
    addTearDown(() => SettingsHandler.setGUIUsesOutputNameEquipment(was));
    SettingsHandler.setGUIUsesOutputNameEquipment(false);
    expect(item('Longbow (Composite)').getListName(), 'Longbow (Composite)');
    expect(item('Torch (Pine)').getListName(), 'Torch (Pine)');
    SettingsHandler.setGUIUsesOutputNameEquipment(true);
    expect(item('Longbow (Composite)').getListName(), 'Composite Longbow STR');
    expect(item('Sword (Bastard/Masterwork)').getListName(), 'Masterwork Bastard Sword');
    expect(item('Cap (Felt)').getListName(), 'Cap');
    expect(item('Longsword').getListName(), 'Longsword', reason: 'no OUTPUTNAME');
  });

  testWidgets("the Purchase list shows Java's names", (tester) async {
    final was = SettingsHandler.guiUsesOutputNameEquipment();
    SettingsHandler.setGUIUsesOutputNameEquipment(false);
    addTearDown(() {
      SettingsHandler.setGUIUsesOutputNameEquipment(was);
      loadedDataSet.value = null;
    });
    loadedDataSet.value = ds;
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: InventoryInfoTab())));
    await tester.enterText(find.byType(TextField), 'Longbow');
    await tester.pumpAndSettle();
    expect(find.text('Longbow (Composite)'), findsOneWidget);
    expect(find.textContaining('[NAME]'), findsNothing);
  });

  test('a bought item keeps its own name, not its OUTPUTNAME', () {
    final c = PCGCharacterIO.read(['PCGVERSION:2.0', 'CHARACTERNAME:P1', 'GAMEMODE:$_mode', 'MONEY:10.00'].join('\n'),
        dataset: ds)
      ..restoreFromDataset(ds);
    expect(c.buyEquipment(item('Torch (Pine)'), 1), isNull);
    final g = (c.toJson()['gear'] as List).single as Map;
    expect([g['name'], g['dsKey']], ['Torch (Pine)', 'Torch (Pine)']);
  });

  // FP-147's ac-check: Java's EqmodToken skips NONE, puts _WEIGHTADD|w (a
  // decimal comma read as a point) in WEIGHT_MOD and _DAMAGE|d in
  // DAMAGE_OVERRIDE; QualityToken refuses a value with two bars or an empty
  // side.
  test('FP-147 loader: NONE skipped, _WEIGHTADD and _DAMAGE kept apart, QUALITY needs exactly name|value', () {
    final o = item('Odd Sword');
    expect([for (final s in o.getSafeListFor<String>(ListKey.getConstant<String>('EQMOD_INFO'))) s], ['STEEL']);
    expect([for (final s in o.getSafeListFor<String>(ListKey.getConstant<String>('EQMOD_KEYS'))) s], ['STEEL']);
    expect(o.getSafeObject(CDOMObjectKey.getConstant<double>('WEIGHT_MOD')), 2.5);
    expect(o.getSafeObject(CDOMObjectKey.getConstant<String>('DAMAGE_OVERRIDE')), '2d6');
    expect(o.getMapFor(MapKey.named<String, String>('QUALITY')), isEmpty);
    expect(cost('Odd Sword'), 10);
  });
}
