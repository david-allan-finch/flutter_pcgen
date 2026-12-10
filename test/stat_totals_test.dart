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

// FP-75: stat totals as Java's StatCalcFacet.getTotalStatFor: the stored
// score (STAT:x|SCORE:n) plus the BONUS:STAT bonuses. A PCG's
// CLASSABILITIESLEVEL ...|PRESTAT:CHA=1 entries are Java's PCLevelInfo
// history of level-up changes, already in the score; the port added them
// again (35e_Bard: DEX 12 → 14, CHA 15 → 20). Each entry is written back as
// read. Tiny data in a temp folder, no game mode, nothing saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/tabs/summary_info_tab.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP75U';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _files = <String, String>{
  'FILE_STAT': '''
Strength\tSORTKEY:1\tABB:STR\tKEY:STR\tSTATMOD:floor(SCORE/2)-5\tBONUS:COMBAT|TOHIT.Melee|STR|TYPE=Ability\tBONUS:COMBAT|DAMAGE.Melee,DAMAGE.Thrown|STR\tBONUS:COMBAT|TOHIT.Grapple|STR|TYPE=Ability
Dexterity\tSORTKEY:2\tABB:DEX\tKEY:DEX\tSTATMOD:floor(SCORE/2)-5\tDEFINE:MXDXEN|0\tBONUS:VAR|MXDXEN|1000|PREVAREQ:ENCUMBERANCE,0\tBONUS:COMBAT|TOHIT.Ranged|DEX\tBONUS:COMBAT|AC|10|TYPE=Base\tBONUS:COMBAT|AC|min(DEX,min(MXDXEN,MODEQUIPMAXDEX))|TYPE=Ability
Constitution\tSORTKEY:3\tABB:CON\tKEY:CON\tSTATMOD:floor(SCORE/2)-5
Intelligence\tSORTKEY:4\tABB:INT\tKEY:INT\tSTATMOD:floor(SCORE/2)-5
Wisdom\tSORTKEY:5\tABB:WIS\tKEY:WIS\tSTATMOD:floor(SCORE/2)-5
Charisma\tSORTKEY:6\tABB:CHA\tKEY:CHA\tSTATMOD:floor(SCORE/2)-5
''',
  'FILE_RACE': '''
Stoutling\tSIZE:M\tMOVE:Walk,20\tBONUS:STAT|CHA|-2
''',
  'FILE_CLASS': '''
CLASS:Bard\tHD:6\tTYPE:Base.PC
''',
  'FILE_TEMPLATE': '''
Spirit\tBONUS:STAT|CHA|4
Spirit (One)\tVISIBLE:NO
Spectre\tDEFINESTAT:NONSTAT|CON
Living\tDEFINESTAT:STAT|CON
Sturdy\tDEFINESTAT:MINVALUE|STR|3
Wee\tDEFINESTAT:MINVALUE|INT|6\tBONUS:STAT|INT|2
Capped\tDEFINESTAT:MAXVALUE|STR|max(12,TL)
Golem\tDEFINESTAT:LOCK|DEX|18
Free\tDEFINESTAT:UNLOCK|DEX
Armed\tAUTO:WEAPONPROF|Flail|Sling
''',
  'FILE_WEAPON_PROF': '''
Flail\tTYPE:Martial
Sling\tTYPE:Simple
''',
  'FILE_EQUIP': '''
Circlet\tTYPE:Headgear\tCOST:10\tWT:1
Pink Stone\tTYPE:Magic.Wondrous\tCOST:10\tWT:0\tBONUS:STAT|CON|2|TYPE=Enhancement
Flail\tTYPE:Weapon.Melee.Martial\tPROFICIENCY:WEAPON|Flail\tCOST:8\tWT:5\tDAMAGE:1d8\tCRITRANGE:1\tCRITMULT:x2
Sling\tTYPE:Weapon.Ranged.Simple\tPROFICIENCY:WEAPON|Sling\tCOST:1\tWT:0\tDAMAGE:1d4\tRANGE:50\tCRITRANGE:1\tCRITMULT:x2
''',
  'FILE_EQUIP_MOD': '''
Ability Bonus (Enhancement)\tKEY:BNS_ENHC_AB\tTYPE:Headgear\tBONUS:STAT|%CHOICE|TYPE=Enhancement\tCHOOSE:STATBONUS|MIN=-6|MAX=6
Enhancement (+1)\tKEY:PLUS1W\tTYPE:Weapon\tBONUS:WEAPON|TOHIT,DAMAGE|1|TYPE=Enhancement
''',
};

const _pcg = [
  'PCGVERSION:2.0',
  'CHARACTERNAME:Stat Test',
  'STAT:STR|SCORE:10',
  'STAT:DEX|SCORE:12',
  'STAT:CHA|SCORE:15',
  'RACE:Stoutling',
  'CLASS:Bard|LEVEL:4',
  'CLASSABILITIESLEVEL:Bard=1|HITPOINTS:6|SKILLSGAINED:0|SKILLSREMAINING:0',
  'CLASSABILITIESLEVEL:Bard=2|HITPOINTS:1|SKILLSGAINED:0|SKILLSREMAINING:0',
  'CLASSABILITIESLEVEL:Bard=3|HITPOINTS:4|SKILLSGAINED:0|SKILLSREMAINING:0',
  'CLASSABILITIESLEVEL:Bard=4|HITPOINTS:2|PRESTAT:CHA=1|PRESTAT:CHA=4|PRESTAT:DEX=2|SKILLSGAINED:0|SKILLSREMAINING:0',
];

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp75_unit_');
    final c = Campaign()
      ..setName('FP75 Unit')
      ..setKeyName('FP75 Unit');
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

  CharacterFacadeImpl load([List<String> extra = const []]) =>
      PCGCharacterIO.read([..._pcg, ...extra].join('\n'), dataset: ds)..restoreFromDataset(ds);
  PcgenTokenContext sheet([List<String> extra = const []]) => PcgenTokenContext(load(extra), ds);

  test('level-up history (PRESTAT) is not added again: score + BONUS:STAT, as Java', () {
    final t = sheet();
    // DEX: 12 stored, PRESTAT:DEX=2 is history → 12 (was 14).
    expect(t.pcstring('STAT.1'), '12');
    expect(t.pcstring('STAT.1.MOD'), '+1');
    // CHA: 15 stored, race -2 → 13 (was 15 + 1 + 4 - 2 = 18).
    expect(t.pcstring('STAT.5'), '13');
    for (final col in ['NOTEMP', 'NOEQUIP', 'NOTEMP.NOEQUIP']) {
      expect(t.pcstring('STAT.5.$col'), '13', reason: col);
    }
    expect(t.pcstring('STAT.5.MOD.NOTEMP.NOEQUIP'), '+1');
    expect(t.pcstring('STAT.0'), '10');
  });

  test('each PRESTAT entry is written back as read (not summed)', () {
    final out = PCGCharacterIO.write(load()).split(RegExp(r'\r?\n'));
    expect(out.where((l) => l.startsWith('CLASSABILITIESLEVEL:Bard=4')).single,
        contains('|PRESTAT:CHA=1|PRESTAT:CHA=4|PRESTAT:DEX=2|'));
  });

  // Lómeril's helm: a customised item's own EQMOD with a chosen value
  // ("BNS_ENHC_AB|CHA=+2") gives BONUS:STAT|CHA|+2|TYPE=Enhancement, as
  // Java's Equipment.addEqModifiers and EquipmentModifier.getBonusList. The
  // port dropped the item's saved EQMODs and the %CHOICE bonus.
  const helm = [
    r'EQUIPNAME:Circlet (CHA +2)|OUTPUTORDER:1|COST:0.0|WT:1.0|QUANTITY:1.0|NOTE:|CUSTOMIZATION:[BASEITEM:Circlet|DATA:NAME=Circlet (CHA +2)$EQMOD=BNS_ENHC_AB&pipe;CHA=+2]',
    'EQUIPSET:Main|ID:0.1|USETEMPMODS:Y',
    'EQUIPSET:Head|ID:0.1.15|VALUE:Circlet (CHA +2)|QUANTITY:1.0|USETEMPMODS:Y',
  ];

  test("a customised item's chosen stat bonus (BNS_ENHC_AB|CHA=+2) counts", () {
    final t = sheet(helm);
    expect(t.pcstring('STAT.5'), '15'); // 15 stored, race -2, helm +2
    expect(t.pcstring('STAT.5.NOTEMP'), '15');
    // Java getPartialStatFor: NOEQUIP leaves the equipment's bonuses out.
    expect(t.pcstring('STAT.5.NOEQUIP'), '13');
    expect(t.pcstring('STAT.5.NOTEMP.NOEQUIP'), '13');
    expect(t.pcstring('STAT.5.MOD'), '+2');
    expect(t.pcstring('STAT.5.MOD.NOTEMP.NOEQUIP'), '+1');
    expect(t.pcstring('STAT.1'), '12'); // only the chosen stat
  });

  // pf_Paladin's Flail +1 (FP-75 ac-check): a customised item's own EQMOD
  // BONUS:WEAPON|TOHIT,DAMAGE|1 belongs to that weapon only (Java
  // Equipment.bonusTo "WEAPON"); Java's attack totals (AttackInfo) never
  // read WEAPON. The port added it to every attack (+11/+6 for +10/+5).
  const flail = [
    r'EQUIPNAME:Flail +1|OUTPUTORDER:1|COST:2308.0|WT:5.0|QUANTITY:1.0|NOTE:|CUSTOMIZATION:[BASEITEM:Flail|DATA:NAME=Flail +1$EQMOD=PLUS1W]',
    'EQUIPNAME:Sling|OUTPUTORDER:2|COST:0.0|WT:0.0|QUANTITY:1.0|NOTE:',
    'EQUIPSET:Main|ID:0.1|USETEMPMODS:Y',
    'EQUIPSET:Primary Hand|ID:0.1.1|VALUE:Flail +1|QUANTITY:1.0|USETEMPMODS:Y',
    // FP-116: carried, so the flail is not wielded with a second weapon
    // (Java's two-weapon -6).
    'EQUIPSET:Carried|ID:0.1.2|VALUE:Sling|QUANTITY:1.0|USETEMPMODS:Y',
    // FP-116: proficient, so no -4 (Java's non-proficiency penalty).
    // FP-167b: granted, as Java adds nothing from a WEAPONPROF line
    // without a SOURCE.
    'TEMPLATESAPPLIED:[NAME:Armed]',
  ];

  test("a magic weapon's own +1 counts on its own line, not on the attack totals", () {
    final c = load(flail);
    final t = PcgenTokenContext(c, ds);
    final bab = c.getBABAsInt(); // Bard 4
    final dex = c.getStatModByAbb('DEX');
    final str = c.getStatModByAbb('STR');
    // FP-65 D1: the stat is in these now (the stat lines' TOHIT.Melee|STR,
    // TOHIT.Ranged|DEX and DAMAGE.Melee|STR, as Java); the weapon's +1 is not.
    expect(c.getTohitBonusMelee(), str);
    expect(c.getTohitBonusRanged(), dex);
    expect(c.getDamageBonusMelee(), str);
    expect(t.pcstring('ATTACK.MELEE.TOTAL'), '+$bab');
    expect(t.pcstring('ATTACK.RANGED.TOTAL'), '+${bab + dex}');
    expect(c.getItemWeaponBonus('Flail +1', 'TOHIT'), 1);
    expect(c.getItemWeaponBonus('Sling', 'TOHIT'), 0);
    final lines = {
      for (var i = 0; i < 2; i++) t.pcstring('WEAPON.$i.NAME').replaceFirst('*', ''): i,
    };
    final f = lines['Flail +1']!, s = lines['Sling']!;
    expect(t.pcstring('WEAPON.$f.TOTALHIT'), startsWith('+${bab + 1}'));
    expect(t.pcstring('WEAPON.$f.DAMAGE'), '1d8+1');
    expect(t.pcstring('WEAPON.$s.TOTALHIT'), startsWith('+${bab + dex}'));
  });

  // Java getBaseModToken: STAT.x.BASEMOD is the stored base score's
  // modifier, not the total's (the sheet's first <basemod>).
  test('STAT.x.BASEMOD is the base score modifier', () {
    final t = sheet(const [
      'STAT:STR|SCORE:15',
      'TEMPBONUS:SPELL=Weak|TBTARGET:PC|TBBONUS:STAT&pipe;STR&pipe;-8',
    ]);
    expect(t.pcstring('STAT.0'), '7');
    expect(t.pcstring('STAT.0.BASEMOD'), '+2');
    expect(t.pcstring('STAT.5.BASEMOD'), '+2'); // CHA 15 stored, race -2
  });

  test('not equipped, the chosen stat bonus does not count', () {
    expect(sheet([helm.first]).pcstring('STAT.5'), '13');
  });

  // The Locathahs' Ioun Stone: Java's location "Equipped" is worn without a
  // body slot (EquipSet.equipItem, EQUIPPED_NEITHER), so its bonus counts;
  // "Carried" does not. The port took "Equipped" as carried.
  List<String> stone(String location) => [
        'EQUIPNAME:Pink Stone|OUTPUTORDER:1|COST:10.0|WT:0.0|QUANTITY:1.0|NOTE:',
        'EQUIPSET:Main|ID:0.1|USETEMPMODS:Y',
        'EQUIPSET:$location|ID:0.1.20|VALUE:Pink Stone|QUANTITY:1.0|USETEMPMODS:Y',
      ];

  test('an item at the location "Equipped" gives its bonus; "Carried" does not', () {
    expect(sheet(stone('Equipped')).pcstring('STAT.2'), '12');
    expect(sheet(stone('Equipped')).pcstring('STAT.2.NOEQUIP'), '10');
    expect(sheet(stone('Carried')).pcstring('STAT.2'), '10');
  });

  // FP-94: pf_Rogue's Headband of Vast Intelligence (INT 13, Java 15) and
  // rings. Java's EquipSet.equipItem wears an item at any location but
  // "Carried" and "Not Carried"; the port knew only its own slot names, so
  // Pathfinder's "Headband" and "Ring" (and Starfinder's) were dropped.
  test('an item at a game mode slot the port has no name for is worn', () {
    expect(sheet(stone('Headband')).pcstring('STAT.2'), '12');
    expect(sheet(stone('Ring')).pcstring('STAT.2'), '12');
    expect(sheet(stone('Not Carried')).pcstring('STAT.2'), '10');
    final c = load(stone('Ring'));
    expect((c.toJson()['equippedSlots'] as Map)['Ring (Left)'], 'Pink Stone');
  });

  // FP-94: Java's EquipSet.equipItem never wears a contained item: under
  // a set at "Equipped" it gets the location EQUIPPED_NEITHER but with
  // equip = false, so its bonuses do not count (dd-compare: a spare saves
  // item in a bag at "Equipped" gave saves Java lacks).
  List<String> pouch(String location) => [
        'EQUIPNAME:Pouch|OUTPUTORDER:2|COST:1.0|WT:0.5|QUANTITY:1.0|NOTE:',
        'EQUIPNAME:Pink Stone|OUTPUTORDER:1|COST:10.0|WT:0.0|QUANTITY:1.0|NOTE:',
        'EQUIPSET:Main|ID:0.1|USETEMPMODS:Y',
        'EQUIPSET:$location|ID:0.1.20|VALUE:Pouch|QUANTITY:1.0|USETEMPMODS:Y',
        'EQUIPSET:Pouch|ID:0.1.20.01|VALUE:Pink Stone|QUANTITY:1.0|USETEMPMODS:Y',
      ];

  test('an item in a container is not worn, even under a set at "Equipped"', () {
    expect(sheet(pouch('Equipped')).pcstring('STAT.2'), '10');
    expect(sheet(pouch('Carried')).pcstring('STAT.2'), '10');
  });

  // Fria's Summary showed her items' bonuses in the Race column. Java's
  // getScoreRaceBonus: the race's own stat bonuses plus those of type
  // RACIAL; getScoreOtherBonus: the rest.
  test("Summary columns: Race is the race's bonus, Other the rest", () {
    final c = load(helm);
    final cha = ds.stats.firstWhere((s) => s.getKeyName() == 'CHA');
    final str = ds.stats.firstWhere((s) => s.getKeyName() == 'STR');
    expect(c.getScoreRaceBonus(cha), -2);
    expect(c.getScoreOtherBonus(cha), 2);
    expect(c.getScoreBase(cha) + c.getScoreRaceBonus(cha) + c.getScoreOtherBonus(cha),
        c.getEffectiveScore(cha));
    expect(c.getScoreRaceBonus(str), 0);
    expect(c.getScoreOtherBonus(str), 0);
  });

  // Fria's saved spells: TBACTIVE:N is a bonus switched off (Java
  // PCGVer2Parser); the port took every saved bonus as on, and dropped the
  // switched-off ones on save.
  const spells = [
    'TEMPBONUS:SPELL=Bull\'s Strength|TBTARGET:PC|TBACTIVE:N|TBBONUS:STAT&pipe;STR&pipe;4&pipe;TYPE=ENHANCEMENT',
    'TEMPBONUS:SPELL=Eagle\'s Splendor|TBTARGET:PC|TBBONUS:STAT&pipe;CHA&pipe;4&pipe;TYPE=ENHANCEMENT',
  ];

  test('a temporary bonus saved with TBACTIVE:N does not count; one without does', () {
    final t = sheet(spells);
    expect(t.pcstring('STAT.0'), '10'); // Bull's Strength off
    expect(t.pcstring('STAT.5'), '17'); // 15 - 2 + 4
    expect(t.pcstring('STAT.5.NOTEMP'), '13');
  });

  // A Fria file: ability damage, an untyped STR -7, was counted twice (in
  // the bonus list, then added again after it). Java counts it once.
  test('an untyped temporary bonus counts once', () {
    final t = sheet(const [
      'TEMPBONUS:TEMPLATE=Ability Damaged (Strength)|TBTARGET:PC|TBBONUS:STAT&pipe;STR&pipe;-1*(7)',
    ]);
    expect(t.pcstring('STAT.0'), '3'); // 10 - 7
    expect(t.pcstring('STAT.0.NOTEMP'), '10');
  });

  test('a switched-off temporary bonus is written back with TBACTIVE:N', () {
    final out = PCGCharacterIO.write(load(spells)).split(RegExp(r'\r?\n'));
    expect(out.where((l) => l.startsWith("TEMPBONUS:SPELL=Bull's Strength")).single,
        contains('|TBACTIVE:N|'));
    expect(out.where((l) => l.startsWith("TEMPBONUS:SPELL=Eagle's Splendor")).single,
        isNot(contains('TBACTIVE')));
  });

  // The companions' Ghost and the Half Dragon: a template saved with its
  // chosen template, [NAME:Ghost|CHOSENTEMPLATE:[NAME:...]], is the template
  // "Ghost" (Java parseTemplateLine: the NAME child); the port took the
  // whole text as the key and never found the template's bonuses.
  const spirit = [
    'TEMPLATESAPPLIED:[NAME:Spirit|CHOSENTEMPLATE:[NAME:Spirit (One)]]',
    'TEMPLATESAPPLIED:[NAME:Spirit (One)]',
  ];

  test('a template saved with CHOSENTEMPLATE gives its bonuses', () {
    expect(sheet(spirit).pcstring('STAT.5'), '17'); // 15 - 2 + 4
  });

  test('a template line with CHOSENTEMPLATE is written back as read', () {
    final out = PCGCharacterIO.write(load(spirit)).split(RegExp(r'\r?\n'));
    expect(out.where((l) => l.startsWith('TEMPLATESAPPLIED:')).toList(), spirit);
  });

  // The Ghost companions: DEFINESTAT:NONSTAT|CON makes CON a non-ability
  // (Java StatCalcFacet: 10, so +0; the export prints "*" and "+0").
  // DEFINESTAT:STAT undoes it; MINVALUE bounds the total.
  test('DEFINESTAT:NONSTAT makes a non-ability: 10, printed * and +0', () {
    final c = load(const ['STAT:CON|SCORE:16', 'TEMPLATESAPPLIED:[NAME:Spectre]']);
    final con = ds.stats.firstWhere((s) => s.getKeyName() == 'CON');
    expect(c.getEffectiveScore(con), 10);
    expect(c.getModTotal(con), 0);
    final t = PcgenTokenContext(c, ds);
    expect(t.pcstring('STAT.2'), '*');
    expect(t.pcstring('STAT.2.MOD'), '+0');
    expect(t.pcstring('STAT.2.ISNONABILITY'), 'Y');
  });

  test('DEFINESTAT:STAT undoes a NONSTAT', () {
    final t = sheet(const [
      'STAT:CON|SCORE:16',
      'TEMPLATESAPPLIED:[NAME:Spectre]',
      'TEMPLATESAPPLIED:[NAME:Living]',
    ]);
    expect(t.pcstring('STAT.2'), '16');
    expect(t.pcstring('STAT.2.ISNONABILITY'), 'N');
  });

  test('DEFINESTAT:MINVALUE bounds the total', () {
    final t = sheet(const [
      'TEMPLATESAPPLIED:[NAME:Sturdy]',
      'TEMPBONUS:TEMPLATE=Ability Damaged (Strength)|TBTARGET:PC|TBBONUS:STAT&pipe;STR&pipe;-9',
    ]);
    expect(t.pcstring('STAT.0'), '3'); // 10 - 9 = 1, at least 3
  });

  // FP-94 F1: MINVALUE / MAXVALUE bound the base first (Java
  // getBaseStatFor), then the total. A familiar with INT 2, MINVALUE 6 and
  // +2 is 8 in Java; bounding only the total gave 6.
  test('MINVALUE bounds the base first, then the bonus is added', () {
    final c = load(const ['STAT:INT|SCORE:2', 'TEMPLATESAPPLIED:[NAME:Wee]']);
    final intStat = ds.stats.firstWhere((s) => s.getKeyName() == 'INT');
    expect(c.getBaseStatFor(intStat), 6);
    expect(c.getEffectiveScore(intStat), 8);
    final t = PcgenTokenContext(c, ds);
    expect(t.pcstring('STAT.3'), '8');
    expect(t.pcstring('STAT.3.BASE'), '6');
    expect(t.pcstring('STAT.3.BASEMOD'), '-2');
    expect(t.pcstring('STAT.3.NOTEMP.NOEQUIP'), '8');
    expect(c.getScoreOtherBonus(intStat), 2);
  });

  // FP-94 D2: a DEFINESTAT value is a formula (here max(12,TL), TL 4).
  test('a DEFINESTAT formula is worked out', () {
    final c = load(const ['STAT:STR|SCORE:15', 'TEMPLATESAPPLIED:[NAME:Capped]']);
    final str = ds.stats.firstWhere((s) => s.getKeyName() == 'STR');
    expect(c.getBaseStatFor(str), 12);
    expect(c.getEffectiveScore(str), 12);
  });

  // FP-75 ac-check remark 1: MAXVALUE had no test of its own. Java's
  // StatCalcFacet bounds the total too: min(MAXVALUE, base + bonuses).
  // STR 10, a +5 bonus, MAXVALUE max(12,TL) = 12: 12, not 15.
  test('DEFINESTAT:MAXVALUE bounds the total', () {
    final t = sheet(const [
      'STAT:STR|SCORE:10',
      'TEMPLATESAPPLIED:[NAME:Capped]',
      'TEMPBONUS:SPELL=Bull|TBTARGET:PC|TBBONUS:STAT&pipe;STR&pipe;5',
    ]);
    expect(t.pcstring('STAT.0'), '12');
    expect(t.pcstring('STAT.0.BASE'), '10');
  });

  // FP-75 ac-check remark 2 (35e_Dave: base_attack_bonus -1, Java +0):
  // Java's bare ATTACK.MELEE is getAttackString(MELEE, 0), the base attack
  // bonus alone; the stat modifier is only in TOTAL and STAT.
  test('ATTACK.MELEE is the base attack bonus alone; TOTAL has the stat', () {
    final t = sheet(const ['STAT:STR|SCORE:8']);
    expect(t.pcstring('ATTACK.MELEE.STAT'), '-1');
    expect(t.pcstring('ATTACK.MELEE.TOTAL'), '-1');
    expect(t.pcstring('ATTACK.MELEE'), '+0');
    expect(t.pcstring('ATTACK.MELEE.BASE'), '+0');
  });

  // FP-94: DEFINESTAT:LOCK sets the base (Java getBaseStatFor); UNLOCK
  // undoes it.
  test('DEFINESTAT:LOCK sets the base; UNLOCK undoes it', () {
    final dex = ds.stats.firstWhere((s) => s.getKeyName() == 'DEX');
    final locked = load(const ['TEMPLATESAPPLIED:[NAME:Golem]']);
    expect(locked.getBaseStatFor(dex), 18);
    expect(locked.getEffectiveScore(dex), 18);
    final free = load(const ['TEMPLATESAPPLIED:[NAME:Golem]', 'TEMPLATESAPPLIED:[NAME:Free]']);
    expect(free.getEffectiveScore(dex), 12);
  });

  // FP-94 D1: for a non-ability, Race and Other are 0 (Java).
  test('a non-ability has Race and Other 0', () {
    final c = load(const ['STAT:CON|SCORE:16', 'TEMPLATESAPPLIED:[NAME:Spectre]']);
    final con = ds.stats.firstWhere((s) => s.getKeyName() == 'CON');
    expect(c.getScoreRaceBonus(con), 0);
    expect(c.getScoreOtherBonus(con), 0);
    expect(c.getBaseStatFor(con), 10);
  });

  // FP-94: the modifier by abbreviation (saves, HP, AC, spell DC, the
  // dd-compare facts) is the total's modifier, as Java: a non-ability CON
  // gives +0 (the Ghost companions), a lock and MINVALUE count.
  test('the stat modifier by abbreviation follows the total', () {
    final ghost = load(const ['STAT:CON|SCORE:0', 'TEMPLATESAPPLIED:[NAME:Spectre]']);
    expect(ghost.getStatModByAbb('CON'), 0);
    final golem = load(const ['TEMPLATESAPPLIED:[NAME:Golem]']);
    expect(golem.getStatModByAbb('DEX'), 4);
    final wee = load(const ['STAT:INT|SCORE:2', 'TEMPLATESAPPLIED:[NAME:Wee]']);
    expect(wee.getStatModByAbb('INT'), -1);
  });

  // FP-94 D1: the Summary takes base, total and modifier from the facade
  // (Java StatTableModel); a non-ability shows "*" (it added base + race +
  // other itself and showed 10). INT with MINVALUE 6 and +2: base 6, 8.
  testWidgets("the Summary shows the facade's base and total (non-ability *)", (tester) async {
    final c = load(const [
      'STAT:CON|SCORE:16',
      'STAT:INT|SCORE:2',
      'TEMPLATESAPPLIED:[NAME:Spectre]',
      'TEMPLATESAPPLIED:[NAME:Wee]',
    ]);
    loadedDataSet.value = ds;
    currentCharacter.value = c;
    addTearDown(() {
      currentCharacter.value = null;
      loadedDataSet.value = null;
    });
    tester.view.physicalSize = const Size(1600, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SummaryInfoTabWidget())));
    await tester.pump();
    final texts = [
      for (final t in tester.widgetList<Text>(find.byType(Text))) t.data ?? '',
    ];
    expect(texts, contains('*'));
    expect(texts, contains('8'));
    final boxes = [
      for (final t in tester.widgetList<TextField>(find.byType(TextField))) t.controller?.text ?? '',
    ];
    expect(boxes, contains('6')); // INT's base: bounded by MINVALUE
  });

  test('unequipped from "Equipped", the bonus goes', () {
    final c = load(stone('Equipped'));
    c.unequipItem('Pink Stone', carry: true);
    expect(PcgenTokenContext(c, ds).pcstring('STAT.2'), '10');
  });
}
