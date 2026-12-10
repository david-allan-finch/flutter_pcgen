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

// FP-105: a character's carried load as Java's LoadFacet, and the sheet's
// load tokens as Java's TotalToken / WeightToken. Tiny data in a temp folder
// and a game mode made here with the 3.5e load.lst's lines; nothing saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/settings_handler.dart';
import 'package:flutter_pcgen/src/core/skill.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/load_info_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP105U'; // 3.5e-like: no CLOTHINGENCUMBRANCE rule
const _modePf = 'FP105P'; // Pathfinder-like: CLOTHINGENCUMBRANCE on
const _modeNoLoad = 'FP105N'; // no "Apply Load Penalty" rule (the weight rule on)
const _modeNoWeight = 'FP105W'; // the load rule, no "Apply Weight Penalty to Skills\"

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _load = [
  'SIZEMULT:S|0.75',
  'LOAD:0|0',
  'LOAD:6|60',
  'LOAD:10|100',
  'LOAD:14|175',
  'LOAD:29|1400',
  'LOADMULT:4',
  'ENCUMBRANCE:Light|1/3||0',
  'ENCUMBRANCE:Medium|2/3||-3',
  'ENCUMBRANCE:Heavy|1||-6',
  'ENCUMBRANCE:PushDrag|5||-6',
];

const _files = <String, String>{
  'FILE_STAT': '''
Strength\tSORTKEY:1\tABB:STR\tKEY:STR\tSTATMOD:floor(SCORE/2)-5\tDEFINE:LOADSCORE|0\tBONUS:VAR|LOADSCORE|STRSCORE
Dexterity\tSORTKEY:2\tABB:DEX\tKEY:DEX\tSTATMOD:floor(SCORE/2)-5\tDEFINE:MXDXEN|0\tBONUS:COMBAT|AC|10|TYPE=Base\tBONUS:COMBAT|AC|min(DEX, min(MXDXEN,MODEQUIPMAXDEX))|TYPE=Ability\tBONUS:VAR|MXDXEN|1000|PREVAREQ:ENCUMBERANCE,0\tBONUS:VAR|MXDXEN|3|PREVAREQ:ENCUMBERANCE,1\tBONUS:VAR|MXDXEN|1|PREVAREQ:ENCUMBERANCE,2
''',
  'FILE_RACE': '''
Human\tSIZE:M\tMOVE:Walk,30
Halfling\tSIZE:S\tMOVE:Walk,20
Dwarf\tSIZE:M\tMOVE:Walk,20\tUNENCUMBEREDMOVE:MediumLoad|HeavyArmor
''',
  'FILE_CLASS': '''
CLASS:Fighter\tHD:10\tTYPE:Base.PC\tSTARTSKILLPTS:2
''',
  'FILE_SIZE': '''
Medium\tABB:M\tDISPLAYNAME:Medium\tISDEFAULTSIZE:Y
Small\tABB:S\tDISPLAYNAME:Small
''',
  'FILE_EQUIP': '''
Outfit (Explorer's)\tTYPE:Goods.Clothing\tCOST:10\tWT:2
Bag of Holding (Type 1)\tOUTPUTNAME:Bag of Holding Type I\tTYPE:Magic.Wondrous.Container\tCONTAINS:*250\tCOST:2500\tWT:15
Rope (Hempen/50 Ft.)\tTYPE:Goods.General\tCOST:1\tWT:10
Anvil\tTYPE:Goods.General\tCOST:5\tWT:30
Chainmail\tTYPE:Armor.Medium.Suit\tCOST:150\tWT:0
Scale Mail\tTYPE:Armor.Light.Suit\tCOST:50\tWT:0\tACCHECK:-4
''',
  'FILE_EQUIP_MOD': '''
Mithral\tKEY:MITHRAL_ARMR_MED\tTYPE:BaseMaterial.Armor\tITYPE:Metal.Mithral.Masterwork\tPRETYPE:1,Medium\tARMORTYPE:Medium|Light
Mithral\tKEY:MITHRAL_ARMR_HVY\tTYPE:BaseMaterial.Armor\tITYPE:Metal.Mithral.Masterwork\tPRETYPE:1,Heavy\tARMORTYPE:Heavy|Medium
''',
  'FILE_SKILL': '''
Climb\tKEYSTAT:STR\tUSEUNTRAINED:YES\tACHECK:YES
Swim\tKEYSTAT:STR\tUSEUNTRAINED:YES\tACHECK:DOUBLE
Listen\tKEYSTAT:DEX\tUSEUNTRAINED:YES\tACHECK:NO
''',
};

const _pcg = [
  'PCGVERSION:2.0',
  'GAMEMODE:$_mode',
  'CHARACTERNAME:Load Test',
  'STAT:STR|SCORE:10',
  'STAT:DEX|SCORE:12',
  'RACE:Human',
  'CLASS:Fighter|LEVEL:1',
  'CLASSABILITIESLEVEL:Fighter=1|HITPOINTS:10|SKILLSGAINED:2|SKILLSREMAINING:2',
  "EQUIPNAME:Outfit (Explorer's)|OUTPUTORDER:1|COST:10.0|WT:2.0|QUANTITY:1.0",
  'EQUIPNAME:Bag of Holding Type I|OUTPUTORDER:2|COST:2500.0|WT:15.0|QUANTITY:1.0',
  'EQUIPNAME:Rope (Hempen/50 Ft.)|OUTPUTORDER:3|COST:1.0|WT:10.0|QUANTITY:4.0',
  'EQUIPNAME:Anvil|OUTPUTORDER:4|COST:5.0|WT:30.0|QUANTITY:1.0',
  'EQUIPSET:Main|ID:0.1|USETEMPMODS:Y',
  "EQUIPSET:Equipped|ID:0.1.1|VALUE:Outfit (Explorer's)|QUANTITY:1.0|USETEMPMODS:Y",
  'EQUIPSET:Equipped|ID:0.1.2|VALUE:Bag of Holding Type I|QUANTITY:1.0|USETEMPMODS:Y',
  'EQUIPSET:Bag of Holding Type I|ID:0.1.2.1|VALUE:Rope (Hempen/50 Ft.)|QUANTITY:4.0|USETEMPMODS:Y',
  'EQUIPSET:Carried|ID:0.1.3|VALUE:Anvil|QUANTITY:1.0|USETEMPMODS:Y',
  'CALCEQUIPSET:0.1',
];

GameMode _gameMode(String name, Map<String, bool> rules) {
  final l = LoadInfoLoader();
  for (final line in _load) {
    l.parseLine(null, line, Uri.parse('file:///load.lst'));
  }
  return GameMode(name)
    ..loadInfo = l.info
    ..ruleDefaults.addAll(rules);
}

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    // As in the app, where every game mode's rules.lst set its defaults in
    // one global map: Pathfinder's CLOTHINGENCUMBRANCE is on there.
    SettingsHandler.setRuleCheck('CLOTHINGENCUMBRANCE', true);
    SettingsHandler.setRuleCheck('SYS_LDPACSK', true);
    SettingsHandler.setRuleCheck('SYS_WTPSK', true);
    SystemCollections.addToGameModeList(_gameMode(_mode, {'SYS_LDPACSK': true, 'SYS_WTPSK': true}));
    SystemCollections.addToGameModeList(_gameMode(
        _modePf, {'SYS_LDPACSK': true, 'SYS_WTPSK': true, 'CLOTHINGENCUMBRANCE': true}));
    SystemCollections.addToGameModeList(_gameMode(_modeNoLoad, {'SYS_WTPSK': true}));
    SystemCollections.addToGameModeList(_gameMode(_modeNoWeight, {'SYS_LDPACSK': true}));
    tmp = Directory.systemTemp.createTempSync('fp105_unit_');
    final c = Campaign()
      ..setName('FP105 Unit')
      ..setKeyName('FP105 Unit');
    c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), _mode);
    var n = 0;
    for (final e in _files.entries) {
      final f = File(p.join(tmp.path, 'f${n++}.lst'))..writeAsStringSync(e.value);
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key),
          CampaignSourceEntry(c, f.uri.toString()));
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

  CharacterFacadeImpl load(
      {String mode = _mode, List<String> extra = const [], String str = '10', String race = 'Human', String dex = '12'}) {
    final lines = [
      for (final l in _pcg)
        l == 'GAMEMODE:$_mode'
            ? 'GAMEMODE:$mode'
            : l == 'STAT:STR|SCORE:10'
                ? 'STAT:STR|SCORE:$str'
                : l == 'STAT:DEX|SCORE:12'
                    ? 'STAT:DEX|SCORE:$dex'
                    : l == 'RACE:Human'
                        ? 'RACE:$race'
                        : l,
      ...extra,
    ];
    return PCGCharacterIO.read(lines.join('\n'), dataset: ds)..restoreFromDataset(ds);
  }

  String token(CharacterFacadeImpl c, String t) => PcgenTokenContext(c, ds).pcstring(t);

  test('the max load: the load.lst value for LOADSCORE (STR), by size', () {
    expect(load().getVariable('LOADSCORE'), 10);
    expect(load().getMaxLoad(), 100);
    expect(load(str: '14').getMaxLoad(), 175);
    // Above the table: 4 x the value 10 lower (STR 29: 1400).
    expect(load(str: '39').getMaxLoad(), 5600);
    // Small: x 0.75.
    expect(load(race: 'Halfling').getMaxLoad(), 75);
  });

  test("the weight carried: the Bag of Holding's rope weighs nothing, the worn outfit is free (3.5e)", () {
    // Bag 15 + anvil 30; the 40 lbs. of rope in the bag and the 2 lbs. outfit do not count.
    expect(load().getCarriedWeight(), 45);
    // Where the game mode's CLOTHINGENCUMBRANCE rule is on, the outfit counts.
    expect(load(mode: _modePf).getCarriedWeight(), 47);
  });

  test('the load type by the share of the max load, as Java LoadFacet', () {
    expect(load(str: '14').getLoadType(), 'LIGHT'); // 45 of 175
    expect(load().getLoadType(), 'MEDIUM'); // 45 of 100
    expect(load(race: 'Halfling').getLoadType(), 'MEDIUM'); // 45 of 75: over 2/3 is 50
    expect(load(str: '0').getLoadType(), 'OVERLOAD'); // nothing can be carried
    // The "Apply Load Penalty to AC and Skills" rule not in the game mode: light.
    expect(load(mode: _modeNoLoad).getLoadType(), 'LIGHT');
  });

  // Step 2: what the load does, as Java processOldMaxDex, the ENCUMBERANCE
  // term and movementOfType. 45 lbs. carried: light with STR 14, medium with
  // STR 10, heavy with STR 6 (60), overloaded with STR 0.
  test('the load caps DEX to AC: medium 3, heavy 1, overloaded 0 (MODEQUIPMAXDEX, ENCUMBERANCE)', () {
    final light = load(str: '14', dex: '18'), medium = load(dex: '18'), heavy = load(str: '6', dex: '18');
    final over = load(str: '0', dex: '18');
    expect([for (final c in [light, medium, heavy, over]) c.getVariable('ENCUMBERANCE')], [0, 1, 2, 3]);
    expect(light.getVariable('MODEQUIPMAXDEX'), 100);
    expect(medium.getVariable('MODEQUIPMAXDEX'), 3);
    expect(heavy.getVariable('MODEQUIPMAXDEX'), 1);
    expect(over.getVariable('MODEQUIPMAXDEX'), 0);
    // DEX 18 (+4): AC 10 + 4 light, + 3 medium, + 1 heavy, + 0 overloaded.
    expect([for (final c in [light, medium, heavy, over]) c.getAC()], [14, 13, 11, 10]);
  });

  test('the load slows movement as Java: medium and heavy 30 to 20, overloaded 0', () {
    expect(load(str: '14').getMovementValues()['Walk'], 30);
    expect(load().getMovementValues()['Walk'], 20);
    expect(load(str: '6').getMovementValues()['Walk'], 20);
    expect(load(str: '0').getMovementValues()['Walk'], 0);
    // Without the "Apply Load Penalty" rule: light, never slowed.
    expect(load(str: '0', mode: _modeNoLoad).getMovementValues()['Walk'], 30);
  });

  test('one rebuild after STR falls: the pass runs again with the new load (MODEQUIPMAXDEX)', () {
    // A Dwarf: a medium load leaves its speed (UNENCUMBEREDMOVE:MediumLoad),
    // so only the load tells the pass to run again.
    final c = load(str: '14', dex: '18', race: 'Dwarf');
    expect(c.getVariable('MODEQUIPMAXDEX'), 100);
    (c.toJson()['statScores'] as Map)['STR'] = 10;
    c.rebuildBonuses(ds);
    expect(c.getLoadType(), 'MEDIUM');
    expect(c.getMovementValues()['Walk'], 20);
    expect(c.getVariable('MODEQUIPMAXDEX'), 3);
    expect(c.getVariable('ENCUMBERANCE'), 1);
  });

  test('medium armour slows only with the "Apply Load Penalty" rule, as Java movementOfType', () {
    const armour = [
      'EQUIPNAME:Chainmail|OUTPUTORDER:5|COST:150.0|WT:0.0|QUANTITY:1.0',
      'EQUIPSET:Body|ID:0.1.4|VALUE:Chainmail|QUANTITY:1.0|USETEMPMODS:Y',
    ];
    expect(load(str: '14', extra: armour).getMovementValues()['Walk'], 20);
    expect(load(str: '14', extra: armour, mode: _modeNoLoad).getMovementValues()['Walk'], 30);
  });

  test("FP-136: an EQMOD's ARMORTYPE changes the armour's type for the move, as Java's Equipment.typeList", () {
    // Java: mithral chainmail (ARMORTYPE:Medium|Light) is light armour, so a
    // light load keeps the full speed (DD Vulf: Walk 40, Jump +4).
    const mithral = [
      'EQUIPNAME:Chainmail (Mithral)|OUTPUTORDER:5|COST:4150.0|WT:0.0|QUANTITY:1.0|'
          'CUSTOMIZATION:[BASEITEM:Chainmail|DATA:NAME=Chainmail (Mithral)\$EQMOD=MITHRAL_ARMR_MED]',
      'EQUIPSET:Body|ID:0.1.4|VALUE:Chainmail (Mithral)|QUANTITY:1.0|USETEMPMODS:Y',
    ];
    expect(load(str: '14', extra: mithral).getMovementValues()['Walk'], 30);
    // The heavy-armour mod does not apply to Medium (no change), and plain
    // chainmail still slows.
    const wrongMod = [
      'EQUIPNAME:Chainmail (H)|OUTPUTORDER:5|COST:150.0|WT:0.0|QUANTITY:1.0|'
          'CUSTOMIZATION:[BASEITEM:Chainmail|DATA:NAME=Chainmail (H)\$EQMOD=MITHRAL_ARMR_HVY]',
      'EQUIPSET:Body|ID:0.1.4|VALUE:Chainmail (H)|QUANTITY:1.0|USETEMPMODS:Y',
    ];
    expect(load(str: '14', extra: wrongMod).getMovementValues()['Walk'], 20);
  });

  test('UNENCUMBEREDMOVE:MediumLoad: a medium load does not slow a Dwarf, a heavy one does', () {
    expect(load(race: 'Dwarf').getLoadType(), 'MEDIUM');
    expect(load(race: 'Dwarf').getMovementValues()['Walk'], 20);
    expect(load(race: 'Dwarf', str: '6').getMovementValues()['Walk'], 15);
  });

  // Step 3: the load's armour check penalty, as Java
  // SkillArmorCheck.calculateBonus and processOldAcCheck.
  group('the load armour check penalty', () {
    const scale = [
      'EQUIPNAME:Scale Mail|OUTPUTORDER:5|COST:50.0|WT:0.0|QUANTITY:1.0',
      'EQUIPSET:Body|ID:0.1.4|VALUE:Scale Mail|QUANTITY:1.0|USETEMPMODS:Y',
    ];
    Skill skill(String name) => ds.skills.firstWhere((s) => s.getKeyName() == name);
    List<int> checks(CharacterFacadeImpl c) =>
        [for (final s in ['Climb', 'Swim', 'Listen']) c.getSkillArmorCheck(skill(s))];

    test("skills take the game mode's ENCUMBRANCE penalty: light 0, medium -3, heavy and overloaded -6; "
        'DOUBLE twice, NO none', () {
      expect(checks(load(str: '14')), [0, 0, 0]);
      expect(checks(load()), [-3, -6, 0]);
      expect(checks(load(str: '6')), [-6, -12, 0]);
      expect(checks(load(str: '0')), [-6, -12, 0]);
    });

    test("the lower of the load's and the armour's (-4)", () {
      expect(checks(load(str: '14', extra: scale)), [-4, -8, 0]);
      expect(checks(load(extra: scale)), [-4, -8, 0]);
      expect(checks(load(str: '6', extra: scale)), [-6, -12, 0]);
    });

    test('without "Apply Weight Penalty to Skills" neither counts; without the load rule only the armour', () {
      expect(checks(load(str: '6', extra: scale, mode: _modeNoWeight)), [0, 0, 0]);
      expect(checks(load(str: '6', extra: scale, mode: _modeNoLoad)), [-4, -8, 0]);
    });

    test("the ACCHECK token, Java processOldAcCheck: the items' penalty, no more than medium -3, "
        'heavy -6 (overloaded 0)', () {
      expect(load(str: '14').processOldAcCheck(), 0);
      expect(load().processOldAcCheck(), -3);
      expect(load(str: '6').processOldAcCheck(), -6);
      expect(load(str: '0').processOldAcCheck(), 0);
      expect(load(str: '14', extra: scale).processOldAcCheck(), -4);
      expect(load(extra: scale).processOldAcCheck(), -4);
      expect(load(str: '6', extra: scale).processOldAcCheck(), -6);
      expect(load(str: '6', extra: scale, mode: _modeNoLoad).processOldAcCheck(), -4);
      expect(token(load(str: '6'), 'ACCHECK'), '-6');
    });
  });

  test("the sheet's load tokens, as Java's TotalToken and WeightToken", () {
    final c = load();
    expect(token(c, 'TOTAL.WEIGHT'), '45 lbs.');
    expect(token(c, 'TOTAL.LOAD'), 'Medium');
    expect(token(c, 'TOTAL.CAPACITY'), '100');
    expect(token(c, 'WEIGHT.LIGHT'), '33');
    expect(token(c, 'WEIGHT.MEDIUM'), '66');
    expect(token(c, 'WEIGHT.HEAVY'), '100');
    expect(token(c, 'WEIGHT.PUSHDRAG'), '500');
    // A load the game mode does not name.
    expect(token(c, 'WEIGHT.OFFGROUND'), '0');
    expect(token(load(str: '14'), 'TOTAL.LOAD'), 'Light');
  });
}
