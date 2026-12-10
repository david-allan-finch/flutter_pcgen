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

// FP-84: skill totals, points and rank caps as Java.
// - SkillModifier: each BONUS:SKILL once (name and key were both added);
//   the skills' own, the size's and the stats' BONUS:VAR collected;
//   MOVE[Walk] in formulas; formulas read the stat totals.
// - SkillArmorCheck: each armour's ACCHECK with its EQMARMOR|ACCHECK
//   (masterwork), ACHECK:DOUBLE twice.
// - PCGVer2Parser: every CLASSBOUGHT group (FP-91), written back as read.
// - Skill points: each level's SKILLSGAINED less the ranks at their COST;
//   SKILLMULTIPLIER per level. Rank caps from level.lst CSKILLMAX/CCSKILLMAX.
// Tiny data in a temp folder, nothing saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/level_info.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/tabs/skill_info_tab.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/level_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP84U';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _files = <String, String>{
  'FILE_STAT': '''
Strength\tSORTKEY:1\tABB:STR\tKEY:STR\tSTATMOD:floor(SCORE/2)-5
Dexterity\tSORTKEY:2\tABB:DEX\tKEY:DEX\tSTATMOD:floor(SCORE/2)-5\tDEFINE:INITCOMP|0\tBONUS:VAR|INITCOMP|DEX
Constitution\tSORTKEY:3\tABB:CON\tKEY:CON\tSTATMOD:floor(SCORE/2)-5
Intelligence\tSORTKEY:4\tABB:INT\tKEY:INT\tSTATMOD:floor(SCORE/2)-5\tBONUS:MODSKILLPOINTS|NUMBER|INT\tDEFINE:ClassSkillMax|0\tDEFINE:CrossClassSkillMax|0
Wisdom\tSORTKEY:5\tABB:WIS\tKEY:WIS\tSTATMOD:floor(SCORE/2)-5\tDEFINE:SynergyBonus|0\tBONUS:VAR|SynergyBonus|2
Charisma\tSORTKEY:6\tABB:CHA\tKEY:CHA\tSTATMOD:floor(SCORE/2)-5
''',
  'FILE_SKILL': '''
Listen\tKEYSTAT:WIS\tUSEUNTRAINED:YES
Spot\tKEYSTAT:WIS\tUSEUNTRAINED:YES\tBONUS:SKILL|Spot|3|TYPE=SkillFocus|PREABILITY:1,CATEGORY=FEAT,Skill Focus (Spot)
Climb\tKEYSTAT:STR\tUSEUNTRAINED:YES\tACHECK:YES
Swim\tKEYSTAT:STR\tUSEUNTRAINED:YES\tACHECK:DOUBLE
Jump\tKEYSTAT:STR\tUSEUNTRAINED:YES\tACHECK:YES\tBONUS:SKILL|Jump|max(floor((var("MOVE[Walk]")-30)/10)*4,0)|TYPE=Speed.STACK
Tumble\tKEYSTAT:DEX\tUSEUNTRAINED:NO\tBONUS:SKILL|Balance|SynergyBonus
Balance\tKEYSTAT:DEX\tUSEUNTRAINED:YES
Lore\tKEYSTAT:INT\tUSEUNTRAINED:YES\tEXCLUSIVE:YES\tBONUS:SKILL|Climb|1
Hide\tKEYSTAT:DEX\tUSEUNTRAINED:YES\tACHECK:YES
Craft (Pottery)\tKEYSTAT:INT\tUSEUNTRAINED:NO\tVISIBLE:DISPLAY
Craft (Pottery)\tKEY:Craft ~ Pottery\tKEYSTAT:INT\tUSEUNTRAINED:NO\tVISIBLE:EXPORT
Secret Lore\tKEYSTAT:INT\tUSEUNTRAINED:NO\tVISIBLE:NO
Recital\tKEYSTAT:CHA\tUSEUNTRAINED:YES\tBONUS:SKILLRANK|Recital|SKILLRANK=Tumble
Riddles\tKEYSTAT:INT\tUSEUNTRAINED:NO\tBONUS:SKILL|Riddles|3|TYPE=ClassSkill|PRECSKILL:1,Riddles
Arcana\tKEYSTAT:INT\tUSEUNTRAINED:NO\tCLASSES:ALL|!Rogue
Basketry\tKEYSTAT:INT\tUSEUNTRAINED:YES\tTYPE:Intelligence.Craft
Folklore\tKEYSTAT:INT\tUSEUNTRAINED:NO\tBONUS:SKILL|Folklore|3|TYPE=ClassSkill|PRESKILL:1,Folklore=1
Veiling\tKEYSTAT:INT\tUSEUNTRAINED:YES\tEXCLUSIVE:YES\tTYPE:Intelligence.Secret
Folk Lore\tKEYSTAT:INT\tUSEUNTRAINED:YES\tBONUS:SKILLRANK|Folk Lore|var("SKILLRANK=Craft {Pottery}")+var("SKILLRANK=Climb")+SKILLRANK.Spot
''',
  'FILE_RACE': '''
Swiftling\tSIZE:M\tMOVE:Walk,40\tBONUS:SKILL|Listen,Spot|2|TYPE=Racial\tBONUS:STAT|DEX|2
Human\tSIZE:M\tMOVE:Walk,30\tXTRASKILLPTSPERLVL:1
Hobgoblin\tSIZE:M\tMOVE:Walk,30\tDEFINE:ExtraSkillPoint|0\tXTRASKILLPTSPERLVL:ExtraSkillPoint
Halfling\tSIZE:S\tMOVE:Walk,20
''',
  'FILE_TEMPLATE': '''
Clever\tBONUSSKILLPOINTS:1
Studious\tBONUS:SKILLPOINTS|NUMBER|2
Nimble\tBONUS:MISC|ACCHECK|1
Skilled\tBONUS:VAR|ExtraSkillPoint|1
Riddler\tBONUS:SKILLRANK|Riddles|2
Prodigy\tBONUS:SKILLRANK|Riddles|20
Potter\tBONUS:SKILL|Craft ~ Pottery|3
Puzzler\tCSKILL:Riddles
Artisan\tCSKILL:TYPE=Craft
Folk Gift\tBONUS:SKILLRANK|Folklore|1
Keen\tBONUS:SKILL|Spot|2|PRESKILL:1,Listen=99,Spot=1
Polymath\tCSKILL:ALL
Hermit\tCCSKILL:TYPE.Secret
Riddler Born\tCSKILL:Ridd%
Schooled\tABILITY:Special Ability|AUTOMATIC|Schooling
Focused\tBONUS:SKILL|Listen|1|PREABILITY:1,CATEGORY=FEAT,Skill Focus (Sp%)
Folk Sage\tBONUS:SKILLRANK|Folklore|1\tABILITY:Special Ability|AUTOMATIC|Schooling|PRESKILL:1,Folklore=1
Crossbred\tBONUS:CCSKILL|Lore|2
''',
  'FILE_CLASS': '''
CLASS:Bard\tHD:6\tTYPE:Base.PC\tSTARTSKILLPTS:6\tCSKILL:Listen|Tumble
CLASS:Rogue\tHD:6\tTYPE:Base.PC\tSTARTSKILLPTS:8\tCSKILL:Listen|Spot|Tumble
2\tCCSKILL:Riddles
CLASS:Fighter\tHD:10\tTYPE:Base.PC\tSTARTSKILLPTS:2\tCSKILL:Climb|Jump|Swim|Lore|TYPE=Craft
CLASS:Animal\tHD:8\tTYPE:Monster\tSTARTSKILLPTS:2
''',
  // FP-91: the 3.5e sizes' lines (rsrd__size.lst): Small's skill bonus is
  // on an S.MOD line, found because a size's ABB is its key.
  'FILE_SIZE': '''
Medium\tABB:M\tDISPLAYNAME:Medium\tISDEFAULTSIZE:Y
Small\tABB:S\tDISPLAYNAME:Small
S.MOD\tBONUS:SKILL|Hide|4|TYPE=SIZE
''',
  'FILE_EQUIP': '''
Chain Shirt\tTYPE:Armor.Light.Suit\tACCHECK:-4\tCOST:100\tWT:25
''',
  'FILE_ABILITY_CATEGORY': '''
ABILITYCATEGORY:Special Ability\tVISIBLE:NO\tEDITABLE:NO\tEDITPOOL:NO\tFRACTIONALPOOL:NO\tCATEGORY:Special Ability
ABILITYCATEGORY:FEAT\tVISIBLE:YES\tEDITABLE:YES\tEDITPOOL:YES\tFRACTIONALPOOL:NO\tCATEGORY:FEAT
''',
  // FP-91: the GM award (rsrd_abilities.lst), taken several times on a skill.
  'FILE_ABILITY': '''
+1 Skill Bonus\tCATEGORY:Special Ability\tTYPE:GM_Award.SpecialQuality\tSTACK:YES\tMULT:YES\tCHOOSE:SKILL|TYPE=Base\tBONUS:SKILL|%LIST|1
Gifted\tCATEGORY:FEAT\tTYPE:General\tMULT:YES\tSTACK:YES\tCHOOSE:PCSTAT|ALL\tBONUS:STAT|%LIST|2\tBONUS:SKILL|Listen|1
Weapon Focus\tCATEGORY:FEAT\tTYPE:General\tMULT:YES\tCHOOSE:WEAPONPROFICIENCY|ALL\tBONUS:WEAPONPROF=%LIST|TOHIT|1
Steady\tCATEGORY:FEAT\tTYPE:General\tBONUS:SKILL|Spot|1
Knower\tCATEGORY:FEAT\tTYPE:General\tBONUS:SKILL|TYPE=Craft|2\tBONUS:SKILL|STAT=WIS|1
Pooled\tCATEGORY:FEAT\tTYPE:General\tBONUS:SKILLPOOL|CLASS=Animal;LEVEL=1|3\tBONUS:SKILLPOOL|CLASS=Bard|2\tBONUS:SKILLPOOL|LEVEL=2|1
Fleet\tCATEGORY:FEAT\tTYPE:General\tBONUS:MOVEADD|TYPE=Walk|10\tBONUS:MOVEADD|TYPE=Fly|5
FleetLower\tCATEGORY:FEAT\tTYPE:General\tBONUS:MOVEADD|type=Walk|10
PooledLower\tCATEGORY:FEAT\tTYPE:General\tBONUS:SKILLPOOL|class=Animal;level=1|3
Skill Focus\tCATEGORY:FEAT\tTYPE:General\tMULT:YES\tCHOOSE:SKILL|ALL
Lore Seeker\tCATEGORY:FEAT\tTYPE:General\tMULT:YES\tCHOOSE:SKILL|ALL\tCSKILL:LIST
Outsider\tCATEGORY:FEAT\tTYPE:General\tMULT:YES\tCHOOSE:SKILL|ALL\tCCSKILL:LIST
Schooling\tCATEGORY:Special Ability\tCSKILL:Riddles
Attuned\tCATEGORY:FEAT\tTYPE:General\tMULT:YES\tCHOOSE:NUMBER|MIN=1|MAX=5|TITLE=Attunement\tBONUS:SKILL|Listen|%LIST
''',
  'FILE_EQUIP_MOD': '''
Masterwork\tKEY:MWORKA\tTYPE:Armor\tBONUS:EQMARMOR|ACCHECK|1|TYPE=Enhancement
''',
};

const _pcg = [
  'PCGVERSION:2.0',
  'GAMEMODE:$_mode',
  'CHARACTERNAME:Skill Test',
  'STAT:STR|SCORE:10',
  'STAT:DEX|SCORE:12',
  'STAT:INT|SCORE:12',
  'STAT:WIS|SCORE:10',
  'RACE:Swiftling',
  'CLASS:Bard|LEVEL:2',
  'CLASS:Rogue|LEVEL:1',
  'CLASSABILITIESLEVEL:Bard=1|HITPOINTS:6|SKILLSGAINED:28|SKILLSREMAINING:20',
  'CLASSABILITIESLEVEL:Bard=2|HITPOINTS:4|SKILLSGAINED:7|SKILLSREMAINING:7',
  'CLASSABILITIESLEVEL:Rogue=1|HITPOINTS:4|SKILLSGAINED:11|SKILLSREMAINING:6',
  // Listen 4 ranks in Bard and 3 in Rogue (class skill, 1 each),
  // Spot 2 in Bard at 2 each: 4 + 3 + 4 = 11; plus Tumble 2 at 1 = 13 spent of 46.
  'SKILL:Listen|OUTPUTORDER:1|CLASSBOUGHT:[CLASS:Bard|RANKS:4.0|COST:1|CLASSSKILL:Y]|CLASSBOUGHT:[CLASS:Rogue|RANKS:3.0|COST:1|CLASSSKILL:Y]',
  'SKILL:Spot|OUTPUTORDER:2|CLASSBOUGHT:[CLASS:Bard|RANKS:2.0|COST:2|CLASSSKILL:N]',
  'SKILL:Tumble|OUTPUTORDER:3|CLASSBOUGHT:[CLASS:Bard|RANKS:2.0|COST:1|CLASSSKILL:Y]',
];

const _armour = [
  r'EQUIPNAME:Masterwork Chain Shirt|OUTPUTORDER:1|COST:250.0|WT:25.0|QUANTITY:1.0|NOTE:|CUSTOMIZATION:[BASEITEM:Chain Shirt|DATA:NAME=Masterwork Chain Shirt$EQMOD=MWORKA]',
  'EQUIPSET:Main|ID:0.1|USETEMPMODS:Y',
  'EQUIPSET:Body|ID:0.1.3|VALUE:Masterwork Chain Shirt|QUANTITY:1.0|USETEMPMODS:Y',
];

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    final gm = GameMode(_mode);
    // FP-105: skills take armour check penalties only with the game mode's
    // SYS_WTPSK rule, as Java; every d20 rules.lst has it on (5e lacks it).
    gm.ruleDefaults['SYS_WTPSK'] = true;
    gm.addSkillMultiplierLevel('4');
    LevelLoader.parseLine(gm,
        'LEVEL:LEVEL\tMINXP:(LEVEL*LEVEL-LEVEL)*500\tCSKILLMAX:LEVEL+ClassSkillMax+3\tCCSKILLMAX:(LEVEL+CrossClassSkillMax+3)/2',
        1, Uri.parse('file:///level.lst'));
    final slow = LevelLoader.parseLine(gm, 'XPTABLE:Slow', 2, Uri.parse('file:///level.lst'));
    LevelLoader.parseLine(gm, 'LEVEL:LEVEL\tMINXP:LEVEL*1000\tCSKILLMAX:LEVEL+10\tCCSKILLMAX:LEVEL',
        3, Uri.parse('file:///level.lst'), slow);
    SystemCollections.addToGameModeList(gm);
    tmp = Directory.systemTemp.createTempSync('fp84_unit_');
    final c = Campaign()
      ..setName('FP84 Unit')
      ..setKeyName('FP84 Unit');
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
  dynamic skill(String name) => ds.skills.firstWhere((s) => s.getKeyName() == name);

  test('a racial skill bonus counts once (was twice: name and key)', () {
    final c = load();
    expect(c.getSkillBonus('Listen', 'Listen'), 2);
    expect(c.getSkillBonus('Spot', 'Spot'), 2);
    expect(c.getSkillBonus('Climb', 'Climb'), 0);
  });

  test("a skill's own BONUS:SKILL counts, with MOVE[Walk] (Jump at speed 40: +4)", () {
    expect(load().getSkillBonus('Jump', 'Jump'), 4);
  });

  test("a ranked skill's bonus to another skill counts, its VAR from a stat line (synergy +2)", () {
    expect(load().getSkillBonus('Balance', 'Balance'), 2);
    // Without Tumble ranks Tumble (not usable untrained) gives nothing.
    final c = PCGCharacterIO.read(
        [..._pcg.where((l) => !l.startsWith('SKILL:Tumble'))].join('\n'),
        dataset: ds)
      ..restoreFromDataset(ds);
    expect(c.getSkillBonus('Balance', 'Balance'), 0);
  });

  test("formulas read the stat totals: INITCOMP is the racial DEX's modifier", () {
    final c = load();
    expect(c.getStatModByAbb('DEX'), 2); // 12 + race 2 = 14
    expect(c.getInitiative(), 2);
  });

  test('FP-91 (S2): a rank is refused without the points for it, as Java modRanks', () {
    // Points left: 20 + 7 as read for the Bards, 1 for the Rogue.
    final c = PCGCharacterIO.read([
      for (final l in _pcg)
        l.startsWith('CLASSABILITIESLEVEL:Bard') ? l.replaceFirst(RegExp(r'SKILLSREMAINING:\d+'), 'SKILLSREMAINING:0')
        : l.startsWith('CLASSABILITIESLEVEL:Rogue=1') ? 'CLASSABILITIESLEVEL:Rogue=1|HITPOINTS:4|SKILLSGAINED:11|SKILLSREMAINING:1'
        : l,
    ].join('\n'), dataset: ds)
      ..restoreFromDataset(ds);
    expect(c.getSkillPointsRemaining(), 1);
    // Climb is cross-class for Bard and Rogue: 2 a rank. Listen is a class skill: 1.
    expect(c.rankChangeRefusal('Climb', 1), 'You do not have enough skill points.');
    expect(c.rankChangeRefusal('Listen', 8), isNull);
    expect(c.rankChangeRefusal('Listen', 9), 'You do not have enough skill points.');
    // Lore is exclusive and no class skill of these classes: cost 0.
    expect(c.rankChangeRefusal('Lore', 1), 'You cannot purchase this exclusive skill.');
    // Lowering is always allowed.
    expect(c.rankChangeRefusal('Listen', 2), isNull);
    // No class level: nothing can be bought.
    final none = PCGCharacterIO.read(
        [for (final l in _pcg) if (!l.startsWith('CLASS')) l].join('\n'), dataset: ds)
      ..restoreFromDataset(ds);
    expect(none.rankChangeRefusal('Climb', 1),
        'You must be at least level one before you can purchase skills.');
  });

  test("FP-91: the term SKILLRANK=<skill> is the skill's ranks, as Java (35e_Bob Uber Scripting)", () {
    final c = load();
    // Bare: Tumble's 2 ranks. var() and bare SKILLRANK.: Craft (Pottery) and
    // Climb have none, Spot 2 (a cross-class skill here, its total rank is
    // capped at 3).
    expect(c.getSkillTotalRank(skill('Recital')), 2);
    expect(c.getSkillTotalRank(skill('Folk Lore')), 2);
    // {} stand for (): a rank in Craft (Pottery) counts.
    final potter = load(['SKILL:Craft (Pottery)|OUTPUTORDER:9|CLASSBOUGHT:[CLASS:Bard|RANKS:1.0|COST:1|CLASSSKILL:Y]']);
    expect(potter.getSkillTotalRank(skill('Folk Lore')), 3);
    final noTumble = PCGCharacterIO.read(
        [..._pcg.where((l) => !l.startsWith('SKILL:Tumble'))].join('\n'),
        dataset: ds)
      ..restoreFromDataset(ds);
    expect(noTumble.getSkillTotalRank(skill('Recital')), 0);
  });

  test("FP-91: a skill with ranks from BONUS:SKILLRANK only is on the sheet, as Java (35e_Jango Test96f)", () {
    List<String> names(CharacterFacadeImpl c) {
      final t = PcgenTokenContext(c, ds);
      return [for (var i = 0; i < 30; i++) t.pcstring('SKILL.$i')].where((n) => n.isNotEmpty).toList();
    }
    // Riddles cannot be used untrained and has no ranks bought.
    expect(names(load()), isNot(contains('Riddles')));
    final riddler = load(['TEMPLATESAPPLIED:[NAME:Riddler]']);
    expect(names(riddler), contains('Riddles'));
    final t = PcgenTokenContext(riddler, ds);
    final i = names(riddler).indexOf('Riddles');
    expect(t.pcstring('SKILL.$i.RANK'), '2.0');
  });

  // FP-112: a chosen ability's bonuses count, once per choice, in every
  // category (Java BonusManager.getStringListFromBonus).
  String feat(String key, [String? applied]) =>
      'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:$key${applied == null ? '' : '|APPLIEDTO:$applied'}|TYPE:General';

  test('FP-112: a feat taken with choices: its STAT and SKILL bonuses count once per choice', () {
    final none = load();
    final c = load([feat('Gifted', 'STR,DEX')]);
    // STR 10 + 2 = 12 (mod +1); DEX 12 + race 2 + 2 = 16 (mod +3); WIS as before.
    expect(none.getStatModByAbb('STR'), 0);
    expect(c.getStatModByAbb('STR'), 1);
    expect(c.getStatModByAbb('DEX'), 3);
    expect(c.getStatModByAbb('WIS'), none.getStatModByAbb('WIS'));
    // BONUS:SKILL|Listen|1 has no %LIST: Java still applies it per choice.
    expect(c.getSkillModifier(skill('Listen')), none.getSkillModifier(skill('Listen')) + 2);
    expect(load([feat('Gifted', 'STR')]).getSkillModifier(skill('Listen')), none.getSkillModifier(skill('Listen')) + 1);
  });

  test('FP-112: BONUS:WEAPONPROF=%LIST (Weapon Focus) counts for the weapon chosen', () {
    final c = load([feat('Weapon Focus', 'Longsword')]);
    expect(c.getWeaponTypeTohitBonus('Longsword'), 1);
    expect(c.getWeaponTypeTohitBonus('Dagger'), 0);
    expect(load().getWeaponTypeTohitBonus('Longsword'), 0);
  });

  test('FP-87 M1: a feat with two choices counts once for each, through one path only', () {
    // FP-87's own WEAPONPROF=%LIST count is gone (review M1); FP-112's
    // per-choice bonuses are the one path, so each weapon gets +1, not +2.
    final c = load([feat('Weapon Focus', 'Longsword,Dagger')]);
    expect(c.getWeaponTypeTohitBonus('Longsword'), 1);
    expect(c.getWeaponTypeTohitBonus('Dagger'), 1);
    expect(c.getWeaponTypeTohitBonus('Club'), 0);
  });

  test('FP-112: a feat with no choice counts once, with or without an empty APPLIEDTO', () {
    final spot = load().getSkillModifier(skill('Spot'));
    expect(load([feat('Steady')]).getSkillModifier(skill('Spot')), spot + 1);
    expect(load([feat('Steady', '')]).getSkillModifier(skill('Spot')), spot + 1);
  });

  // FP-107 ac-check: four breakages no test held.
  test('FP-107: a BONUS:SKILLRANK total rank is capped at the max rank, as Java getTotalRank', () {
    final c = load(['TEMPLATESAPPLIED:[NAME:Prodigy]']);
    // Riddles is no class's skill: the cross-class max, not 20.
    expect(c.getSkillTotalRank(skill('Riddles')), c.getMaxCrossClassSkillRank());
    expect(c.getMaxCrossClassSkillRank(), lessThan(20));
  });

  test("FP-107: skillinfo() answers 0 for a skill the character does not have, as SkillInfoCommand", () {
    final c = load();
    // Riddles: no ranks, not usable untrained. INT 12 would give TOTAL 1.
    expect(c.skillInfo('TOTAL', 'Riddles'), 0);
    expect(c.skillInfo('TOTAL', 'Riddles', mustHave: false), 1);
    expect(load(['TEMPLATESAPPLIED:[NAME:Riddler]']).skillInfo('TOTALRANK', 'Riddles'), 0);
    expect(c.skillInfo('RANK', 'Tumble'), 2);
  });

  test('FP-107: a skill with CLASSES:ALL|!Rogue is not a Rogue class skill', () {
    final rogue = PCGCharacterIO.read(
        [for (final l in _pcg) if (!l.startsWith('CLASS:Bard') && !l.startsWith('CLASSABILITIESLEVEL:Bard')) l].join('\n'),
        dataset: ds)
      ..restoreFromDataset(ds);
    expect(rogue.isClassSkill('Arcana'), isFalse);
    expect(load().isClassSkill('Arcana'), isTrue); // the Bard levels
  });

  test("FP-107: a skill is found by its key before its name (the display copy 'Craft ~ Pottery')", () {
    // Both skills are named Craft (Pottery); only the key tells them apart.
    final c = load(['TEMPLATESAPPLIED:[NAME:Potter]']);
    expect(c.getSkillBonus('Craft (Pottery)', 'Craft ~ Pottery'), 3);
    expect(c.getSkillBonus('Craft (Pottery)', 'Craft (Pottery)'), 0);
  });

  // FP-112: class skills from every object the character has, as Java's
  // GlobalSkillCostFacet; CSKILL:LIST / CCSKILL:LIST are an ability's choices.
  test('FP-112: PREABILITY "Name (choice)" needs that choice, as Java (the Pathfinder Skill Focus +3)', () {
    final none = load().getSkillModifier(skill('Spot'));
    expect(load([feat('Skill Focus', 'Spot')]).getSkillModifier(skill('Spot')), none + 3);
    expect(load([feat('Skill Focus', 'Listen,Spot')]).getSkillModifier(skill('Spot')), none + 3);
    // Skill Focus taken for another skill: no +3 on Spot.
    expect(load([feat('Skill Focus', 'Listen')]).getSkillModifier(skill('Spot')), none);
    // Taken with no choice recorded (as a grant is kept): the key counts.
    expect(load([feat('Skill Focus')]).getSkillModifier(skill('Spot')), none + 3);
  });

  // FP-115: PRESKILL as Java's PreSkillTester: the total rank
  // (SkillRankControl.getTotalRank), and N of the skills listed.
  test('FP-115: PRESKILL reads the total rank; a skill with bonus ranks only takes its own bonuses', () {
    // Folklore: USEUNTRAINED:NO, no ranks bought; its own +3 needs PRESKILL:1,Folklore=1.
    final c = load(['TEMPLATESAPPLIED:[NAME:Folk Gift]']);
    expect(c.getSkillTotalRank(skill('Folklore')), 1);
    expect(c.getSkillModifier(skill('Folklore')), load().getSkillModifier(skill('Folklore')) + 3);
    // Taken in the app: one rebuild; the pass runs again once the bonus rank is there.
    final later = load();
    ((later.toJson()['appliedTemplates'] ??= <String>[]) as List).add('Folk Gift');
    later.rebuildBonuses(ds);
    expect(later.getSkillModifier(skill('Folklore')), load().getSkillModifier(skill('Folklore')) + 3);
  });

  test('FP-115: PRESKILL:N needs N of the skills listed, not all', () {
    const spot = 'SKILL:Spot|OUTPUTORDER:9|CLASSBOUGHT:[CLASS:Rogue|RANKS:1.0|COST:1|CLASSSKILL:Y]';
    final none = load([spot]).getSkillModifier(skill('Spot'));
    expect(load([spot, 'TEMPLATESAPPLIED:[NAME:Keen]']).getSkillModifier(skill('Spot')), none + 2);
  });

  test("FP-112: a template's CSKILL and a granted ability's CSKILL make a class skill", () {
    expect(load().isClassSkill('Riddles'), isFalse);
    expect(load(['TEMPLATESAPPLIED:[NAME:Puzzler]']).isClassSkill('Riddles'), isTrue);
    // Pathfinder's shape: the class skills are on an ability something grants.
    final schooled = load(['TEMPLATESAPPLIED:[NAME:Schooled]']);
    expect(schooled.isClassSkill('Riddles'), isTrue);
    expect(schooled.skillCostFor('Riddles').cost, 1);
    // The Skills tab marks it C (its own list holds the classes' CSKILL only).
    expect(SkillInfoTab.facadeClassSkills(schooled, ds.skills), contains('Riddles'));
    expect(SkillInfoTab.facadeClassSkills(load(), ds.skills), isNot(contains('Riddles')));
    // A rank saved when it was cross-class keeps its COST and CLASSSKILL.
    const saved = 'SKILL:Riddles|OUTPUTORDER:9|CLASSBOUGHT:[CLASS:Bard|RANKS:1.0|COST:2|CLASSSKILL:N]';
    final out = PCGCharacterIO.write(load(['TEMPLATESAPPLIED:[NAME:Puzzler]', saved])).split(RegExp(r'\r?\n'));
    expect(out.firstWhere((l) => l.startsWith('SKILL:Riddles|')), contains('CLASSBOUGHT:[CLASS:Bard|RANKS:1.0|COST:2|CLASSSKILL:N]'));
  });

  test('FP-112: CSKILL:LIST on a chosen feat makes its choices class skills, and PRECSKILL follows', () {
    final c = load([feat('Lore Seeker', 'Riddles,Balance')]);
    expect(c.isClassSkill('Riddles'), isTrue);
    expect(c.isClassSkill('Balance'), isTrue);
    expect(c.isClassSkill('Climb'), isFalse);
    // Riddles' own BONUS ... TYPE=ClassSkill|PRECSKILL:1,Riddles now applies
    // (with a rank, so the skill's bonuses are active, as Java's SkillFacet).
    const rank = 'SKILL:Riddles|OUTPUTORDER:9|CLASSBOUGHT:[CLASS:Bard|RANKS:1.0|COST:2|CLASSSKILL:N]';
    final none = load([rank]).getSkillModifier(skill('Riddles'));
    expect(load([rank, feat('Lore Seeker', 'Riddles')]).getSkillModifier(skill('Riddles')), none + 3);
  });

  test('FP-112: CCSKILL:LIST makes an exclusive skill cross-class: bought at the cross-class cost', () {
    // Lore is exclusive and only a Fighter class skill: 0 (exclusive) for a Bard/Rogue.
    expect(load().skillCostFor('Lore').cost, 0);
    final c = load([feat('Outsider', 'Lore')]);
    expect(c.isCrossClassSkill('Lore'), isTrue);
    expect(c.isClassSkill('Lore'), isFalse);
    expect(c.skillCostFor('Lore').cost, 2);
  });

  // FP-112 ac-check: six breakages no test held.
  test('FP-112 ac-check: %LIST in a bonus value is the choice (BONUS:SKILL|Listen|%LIST)', () {
    final none = load().getSkillModifier(skill('Listen'));
    expect(load([feat('Attuned', '2')]).getSkillModifier(skill('Listen')), none + 2);
    expect(load([feat('Attuned', '2,3')]).getSkillModifier(skill('Listen')), none + 5);
  });

  test('FP-112 ac-check: a skill both class and cross-class is a class skill, at the class cost', () {
    // Puzzler: CSKILL:Riddles; Outsider (Riddles): CCSKILL:Riddles.
    final c = load(['TEMPLATESAPPLIED:[NAME:Puzzler]', feat('Outsider', 'Riddles')]);
    expect(c.isClassSkill('Riddles'), isTrue);
    expect(c.isCrossClassSkill('Riddles'), isFalse);
    expect(c.skillCostFor('Riddles').cost, 1);
    expect(load([feat('Outsider', 'Riddles')]).isCrossClassSkill('Riddles'), isTrue);
  });

  test('FP-112 ac-check: an exclusive skill made cross-class can be bought', () {
    // Lore: EXCLUSIVE:YES, a Fighter class skill only.
    final none = load();
    expect(none.changeSkillRanks('Lore', 1), isNotNull);
    expect(none.getSkillRanks('Lore'), 0);
    final c = load([feat('Outsider', 'Lore')]);
    expect(c.changeSkillRanks('Lore', 1), isNull);
    expect(c.getSkillRanks('Lore'), 1);
  });

  test("FP-115 ac-check: an exclusive skill made cross-class takes BONUS:CCSKILL (SkillModifier's cost rule)", () {
    // Lore: EXCLUSIVE:YES. Crossbred: BONUS:CCSKILL|Lore|2.
    const crossbred = 'TEMPLATESAPPLIED:[NAME:Crossbred]';
    expect(load([crossbred]).getSkillBonus('Lore', 'Lore'), 0);
    expect(load([crossbred, feat('Outsider', 'Lore')]).getSkillBonus('Lore', 'Lore'), 2);
  });

  test('FP-115 ac-check: PRESKILL in the grant walk reads the total rank (bonus ranks too)', () {
    // Folk Sage: one bonus rank in Folklore, and grants Schooling (CSKILL:Riddles)
    // with PRESKILL:1,Folklore=1. No rank is bought.
    final c = load(['TEMPLATESAPPLIED:[NAME:Folk Sage]']);
    expect(c.getSkillTotalRank(skill('Folklore')), 1);
    expect(c.isClassSkill('Riddles'), isTrue);
  });

  test('FP-112 ac-check: the export lists an exclusive skill made cross-class, with its ranks', () {
    const rank = 'SKILL:Lore|OUTPUTORDER:9|CLASSBOUGHT:[CLASS:Bard|RANKS:1.0|COST:2|CLASSSKILL:N]';
    List<String> exported(CharacterFacadeImpl c) {
      final t = PcgenTokenContext(c, ds);
      final n = int.parse(t.pcstring('COUNT[SKILLS]'));
      return [for (var i = 0; i < n; i++) t.pcstring('SKILL.$i')];
    }
    expect(exported(load([rank])), isNot(contains('Lore')));
    expect(exported(load([rank, feat('Outsider', 'Lore')])), contains('Lore'));
  });

  test('FP-112 ac-check: PREABILITY "Name (cho%)" matches a choice by its start, as Java', () {
    // Focused: BONUS:SKILL|Listen|1|PREABILITY:1,CATEGORY=FEAT,Skill Focus (Sp%).
    const focused = 'TEMPLATESAPPLIED:[NAME:Focused]';
    final none = load([focused]).getSkillModifier(skill('Listen'));
    expect(load([focused, feat('Skill Focus', 'Spot')]).getSkillModifier(skill('Listen')), none + 1);
    expect(load([focused, feat('Skill Focus', 'Tumble')]).getSkillModifier(skill('Listen')), none);
  });

  test("FP-112 ac-check: the Skills tab marks the facade's class skills C, not only the classes' CSKILL", () {
    final schooled = load(['TEMPLATESAPPLIED:[NAME:Schooled]']);
    final marked = SkillInfoTabState.classSkillNamesFor(schooled, ds.classes, ds.skills);
    expect(marked, contains('Riddles')); // from the granted Schooling ability
    expect(marked, contains('Listen')); // the classes' CSKILL
    expect(SkillInfoTabState.classSkillNamesFor(load(), ds.classes, ds.skills), isNot(contains('Riddles')));
  });

  test('FP-91: a stacked %LIST bonus counts once per choice (Fria Listen)', () {
    // Java: STACK:YES MULT:YES, APPLIEDTO the skill three times, BONUS:SKILL|%LIST|1: +3.
    String line(String applied) =>
        'ABILITY:GM Awards|TYPE:NORMAL|CATEGORY:Special Ability|KEY:+1 Skill Bonus|APPLIEDTO:$applied|TYPE:GM_Award.SpecialQuality';
    int listen(String applied) => load([line(applied)]).getSkillModifier(skill('Listen'));
    final none = load().getSkillModifier(skill('Listen'));
    expect(listen('Listen'), none + 1);
    expect(listen('Listen,Listen,Listen'), none + 3);
    expect(listen('Listen,Spot'), none + 1);
  });

  test('FP-91 (S3): the Skills tab lists the skills visible to the display, as Java', () {
    // The RSRD's export-only "Craft (Pottery)" (KEY:Craft ~ Pottery) is not
    // listed beside the real one; a VISIBLE:NO skill is not listed.
    final keys = SkillInfoTab.displaySkills(ds.skills).map((s) => s.getKeyName()).toList();
    expect(keys.where((k) => k.startsWith('Craft')), ['Craft (Pottery)']);
    expect(keys, isNot(contains('Secret Lore')));
    expect(keys, containsAll(['Listen', 'Hide', 'Lore']));
  });

  test('FP-91 (R1): ranks bought in the app go to the first level with points left, as Java', () {
    // Bard 1 and 2 have no points left, Rogue 1 has 6: Java's Skills tab
    // selects the Rogue level, so the new ranks' group names Rogue, and
    // Rogue's pool pays. Before, the class first bought (Bard).
    final c = load()
      ..setSkillRanks('Listen', 8)
      ..setSkillRanks('Spot', 3);
    expect(c.skillBuyClass(), 'Bard'); // Bard 1 has 20 left
    final noBard = PCGCharacterIO.read([
      for (final l in _pcg)
        l.startsWith('CLASSABILITIESLEVEL:Bard') ? l.replaceFirst(RegExp(r'SKILLSREMAINING:\d+'), 'SKILLSREMAINING:0') : l,
    ].join('\n'), dataset: ds)
      ..restoreFromDataset(ds);
    expect(noBard.skillBuyClass(), 'Rogue');
    noBard
      ..setSkillRanks('Listen', 8) // class skill: 1 point
      ..setSkillRanks('Spot', 3); // a Rogue class skill: 1 point
    final lines = PCGCharacterIO.write(noBard).split(RegExp(r'\r?\n'));
    expect(lines.firstWhere((l) => l.startsWith('SKILL:Listen|')),
        // (the `|` between groups is FP-111's: Java writes none)
        allOf(contains('CLASSBOUGHT:[CLASS:Bard|RANKS:4.0|'), contains('CLASSBOUGHT:[CLASS:Rogue|RANKS:3.0|'),
            endsWith('CLASSBOUGHT:[CLASS:Rogue|RANKS:1.0|COST:1|CLASSSKILL:Y]')));
    expect(lines.firstWhere((l) => l.startsWith('SKILL:Spot|')), contains('CLASSBOUGHT:[CLASS:Rogue|RANKS:1.0|'));
    final t = PcgenTokenContext(noBard, ds);
    expect(t.pcstring('SKILLPOINTS.UNUSED.1'), '${6 - 2}');
    expect(t.pcstring('SKILLPOINTS.UNUSED.0'), '0');
  });

  test('FP-91: points spent in the app come off from the first level with points, file and sheet alike', () {
    // Bard 1 has 2 left, Bard 2 none, Rogue 1 has 6. Java's Skills tab buys
    // at the first level with points and moves on: 4 points spent leave
    // 0, 0, 4. The save's SKILLSREMAINING and the sheet's per-class unused
    // agree (before, the save took them from the last level: 2, 0, 2).
    final c = PCGCharacterIO.read([
      for (final l in _pcg)
        l.startsWith('CLASSABILITIESLEVEL:Bard=1') ? l.replaceFirst(RegExp(r'SKILLSREMAINING:\d+'), 'SKILLSREMAINING:2')
        : l.startsWith('CLASSABILITIESLEVEL:Bard=2') ? l.replaceFirst(RegExp(r'SKILLSREMAINING:\d+'), 'SKILLSREMAINING:0')
        : l,
    ].join('\n'), dataset: ds)
      ..restoreFromDataset(ds);
    c.setSkillRanks('Listen', 11); // 4 more class ranks: 4 points
    expect(c.skillRemainingByLevel(), [0, 0, 4]);
    final remaining = [
      for (final l in PCGCharacterIO.write(c).split(RegExp(r'\r?\n')))
        if (l.startsWith('CLASSABILITIESLEVEL:')) RegExp(r'SKILLSREMAINING:(-?\d+)').firstMatch(l)!.group(1),
    ];
    expect(remaining, ['0', '0', '4']);
    final t = PcgenTokenContext(c, ds);
    expect(t.pcstring('SKILLPOINTS.UNUSED.0'), '0');
    expect(t.pcstring('SKILLPOINTS.UNUSED.1'), '4');
  });

  // FP-91 review F1: a Fighter 1 / Rogue 2 read from a file. Fighter's 8
  // points went on Climb and Swim; Rogue's on Listen and Spot.
  CharacterFacadeImpl multi(List<int> left, {int fighterGained = 8}) => PCGCharacterIO.read([
        for (final l in _pcg)
          if (!l.startsWith('CLASS') && !l.startsWith('SKILL:')) l,
        'CLASS:Fighter|LEVEL:1',
        'CLASS:Rogue|LEVEL:2',
        'CLASSABILITIESLEVEL:Fighter=1|HITPOINTS:10|SKILLSGAINED:$fighterGained|SKILLSREMAINING:${left[0]}',
        'CLASSABILITIESLEVEL:Rogue=1|HITPOINTS:4|SKILLSGAINED:9|SKILLSREMAINING:${left[1]}',
        'CLASSABILITIESLEVEL:Rogue=2|HITPOINTS:4|SKILLSGAINED:9|SKILLSREMAINING:${left[2]}',
        'SKILL:Climb|OUTPUTORDER:1|CLASSBOUGHT:[CLASS:Fighter|RANKS:4.0|COST:1|CLASSSKILL:Y]',
        'SKILL:Swim|OUTPUTORDER:2|CLASSBOUGHT:[CLASS:Fighter|RANKS:4.0|COST:1|CLASSSKILL:Y]',
        'SKILL:Listen|OUTPUTORDER:3|CLASSBOUGHT:[CLASS:Rogue|RANKS:8.0|COST:1|CLASSSKILL:Y]',
        'SKILL:Spot|OUTPUTORDER:4|CLASSBOUGHT:[CLASS:Rogue|RANKS:8.0|COST:1|CLASSSKILL:Y]',
      ].join('\n'), dataset: ds)
        ..restoreFromDataset(ds);
  List<String> savedLeft(CharacterFacadeImpl c) => [
        for (final l in PCGCharacterIO.write(c).split(RegExp(r'\r?\n')))
          if (l.startsWith('CLASSABILITIESLEVEL:')) RegExp(r'SKILLSREMAINING:(-?\d+)').firstMatch(l)!.group(1)!,
      ];

  test('FP-91 review F1: a rank given back goes to a level of the class that bought it, as Java', () {
    // Java's tab selects level 3 (the first with points), whose class
    // (Rogue) has no Climb ranks, so the point goes to Fighter 1, which
    // spent points on Climb. Before: to level 3 (0, 0, 3).
    final c = multi([0, 0, 2])..setSkillRanks('Climb', 3);
    expect(c.skillRemainingByLevel(), [1, 0, 2]);
    expect(savedLeft(c), ['1', '0', '2']);
    final t = PcgenTokenContext(c, ds);
    expect(t.pcstring('SKILLPOINTS.UNUSED.0'), '1'); // Fighter
    expect(t.pcstring('SKILLPOINTS.UNUSED.1'), '2'); // Rogue
    // The selected level first, when its class bought the skill and it
    // spent points: Listen goes back to level 3 (Rogue 2), not Rogue 1.
    expect((multi([0, 0, 2])..setSkillRanks('Listen', 7)).skillRemainingByLevel(), [0, 0, 3]);
    // Nothing left anywhere: still Fighter 1 (before: the last level).
    expect((multi([0, 0, 0])..setSkillRanks('Climb', 3)).skillRemainingByLevel(), [1, 0, 0]);
    // A refund never puts a level above its SKILLSGAINED: Fighter 1 has
    // room for 1, the second point goes to no Fighter level, so it is
    // refused (N5) and the file's point goes to the last level.
    final full = multi([0, 0, 2], fighterGained: 1)..setSkillRanks('Climb', 2);
    expect(full.skillRemainingByLevel(), [1, 0, 3]);
  });

  test("FP-112: a class level line's CCSKILL counts from that level (FP-40 listUpTo)", () {
    expect(load().isCrossClassSkill('Riddles'), isFalse); // Rogue 1
    expect(multi([0, 0, 0]).isCrossClassSkill('Riddles'), isTrue); // Rogue 2
  });

  test('FP-112: CSKILL TYPE=x, ALL and Name% name skills, for a template and a class, as Java', () {
    expect(load().isClassSkill('Basketry'), isFalse);
    final artisan = load(['TEMPLATESAPPLIED:[NAME:Artisan]']);
    expect(artisan.isClassSkill('Basketry'), isTrue);
    expect(artisan.isClassSkill('Listen'), isTrue); // a Bard/Rogue class skill still
    expect(artisan.isClassSkill('Riddles'), isFalse);
    final all = load(['TEMPLATESAPPLIED:[NAME:Polymath]']);
    for (final s in ['Riddles', 'Basketry', 'Lore', 'Arcana']) {
      expect(all.isClassSkill(s), isTrue, reason: s);
    }
    expect(load(['TEMPLATESAPPLIED:[NAME:Riddler Born]']).isClassSkill('Riddles'), isTrue);
    // A class's CSKILL:TYPE=Craft (the Fighter of the multiclass test).
    expect(multi([0, 0, 0]).isClassSkill('Basketry'), isTrue);
  });

  test('FP-112: CCSKILL TYPE.x makes the exclusive skills of that type cross-class', () {
    expect(load().skillCostFor('Veiling').cost, 0);
    final c = load(['TEMPLATESAPPLIED:[NAME:Hermit]']);
    expect(c.isCrossClassSkill('Veiling'), isTrue);
    expect(c.skillCostFor('Veiling').cost, 2);
  });

  test('FP-91 ac-check: SKILLPOINTS.UNUSED counts only the class pools above 0, as Java', () {
    // Fighter 3 left, Rogue's level 3 at -2 (as read): Java's
    // SkillpointsToken sums the pools above 0.
    final t = PcgenTokenContext(multi([3, 0, -2]), ds);
    expect(t.pcstring('SKILLPOINTS.UNUSED'), '3');
    expect(t.pcstring('SKILLPOINTS.UNUSED.0'), '3');
    expect(t.pcstring('SKILLPOINTS.UNUSED.1'), '0');
  });

  test("FP-91 ac-check: the Skills tab's change is refused, and nothing set, when Java would refuse", () {
    final c = load();
    // Lore: exclusive, not a Bard or Rogue class skill.
    expect(c.changeSkillRanks('Lore', 1), 'You cannot purchase this exclusive skill.');
    expect(c.getSkillRanks('Lore'), 0);
    expect(c.changeSkillRanks('Listen', 8), isNull);
    expect(c.getSkillRanks('Listen'), 8);
  });

  test('FP-91 review F1: a rank bought and one given back are not netted', () {
    // Listen +1 is bought at the selected level 3 (Rogue), Climb -1 goes
    // back to Fighter 1. Before, the two cancelled and nothing moved.
    final c = multi([0, 0, 2])
      ..setSkillRanks('Listen', 9)
      ..setSkillRanks('Climb', 3);
    expect(c.skillRemainingByLevel(), [1, 0, 1]);
    expect(savedLeft(c), ['1', '0', '1']);
  });

  test('FP-91 review N1: a new CLASSBOUGHT group names the class of the level that pays', () {
    // Fighter 1 has 1 left, level 3 (Rogue) 2. Climb +1 takes Fighter's
    // point; Listen +1 is then paid by the next level with points, Rogue's.
    // Before, both groups named Fighter (the first class with points read).
    final c = multi([1, 0, 2])
      ..setSkillRanks('Climb', 5)
      ..setSkillRanks('Listen', 9);
    expect(c.skillRemainingByLevel(), [0, 0, 1]);
    final out = PCGCharacterIO.write(c).split(RegExp(r'\r?\n'));
    expect(out.firstWhere((l) => l.startsWith('SKILL:Climb|')), contains('CLASSBOUGHT:[CLASS:Fighter|RANKS:1.0|'));
    expect(out.firstWhere((l) => l.startsWith('SKILL:Listen|')), contains('CLASSBOUGHT:[CLASS:Rogue|RANKS:1.0|'));
  });

  test("FP-91 review N5: lowering a rank no level can take back is refused, with Java's message", () {
    // Fighter 1 spent none of its 8 (the file's Climb ranks cost nothing
    // there), and no Rogue level has Climb ranks.
    final c = multi([8, 0, 2]);
    expect(c.rankChangeRefusal('Climb', 3), 'No ranks in Climb remain that were bought with skill points.');
    expect(c.rankChangeRefusal('Listen', 7), isNull);
    expect(multi([0, 0, 2]).rankChangeRefusal('Climb', 3), isNull);
  });

  test('FP-91 review R4: the points left are kept, and worked out again after a rank or level change', () {
    final c = multi([0, 0, 2]);
    expect(c.skillRemainingByLevel(), [0, 0, 2]);
    c.setSkillRanks('Climb', 3);
    expect(c.skillRemainingByLevel(), [1, 0, 2]);
    c.setSkillRanks('Climb', 4);
    expect(c.skillRemainingByLevel(), [0, 0, 2]);
    c.addCharacterLevels([ds.classes.firstWhere((k) => k.getKeyName() == 'Rogue')]);
    expect(c.skillRemainingByLevel().length, 4);
    // A copy: changing it does not change the next answer.
    c.skillRemainingByLevel()[0] = 99;
    expect(c.skillRemainingByLevel()[0], 0);
  });

  test("FP-91: the sheet's SKILLPOINTS block as Java's SkillpointsToken", () {
    final t = PcgenTokenContext(load(), ds);
    // Used: Listen 4 + 3 at 1, Spot 2 at 2, Tumble 2 at 1. Unused: the
    // classes' pools, their levels' counters: Bard 20 + 7, Rogue 6.
    expect(t.pcstring('SKILLPOINTS.USED'), '13');
    expect(t.pcstring('SKILLPOINTS.UNUSED'), '33');
    expect(t.pcstring('SKILLPOINTS.TOTAL'), '46');
    expect(t.pcstring('SKILLPOINTS'), '46');
    // By class number, in the order taken: 0 Bard, 1 Rogue; none past them.
    expect(t.pcstring('SKILLPOINTS.USED.0'), '10');
    expect(t.pcstring('SKILLPOINTS.UNUSED.0'), '27');
    expect(t.pcstring('SKILLPOINTS.TOTAL.1'), '${3 + 6}');
    expect(t.pcstring('SKILLPOINTS.UNUSED.2'), '0');
    // The CLASS lines' SKILLPOOL is not what Java's sheet shows: 35e_Bob
    // reads 5 and 4, its levels have 5 and 0, and Java prints 5 unused.
    final pooled = PCGCharacterIO.read([
      for (final l in _pcg) l.startsWith('CLASS:') ? '$l|SKILLPOOL:${l.contains('Bard') ? 30 : 9}' : l,
    ].join('\n'), dataset: ds)
      ..restoreFromDataset(ds);
    expect(PcgenTokenContext(pooled, ds).pcstring('SKILLPOINTS.UNUSED'), '33');
  });

  test('FP-91 (R3): a level read with SKILLSGAINED and no SKILLSREMAINING has 0 left, as Java', () {
    // PCGen 5.x files have no SKILLSREMAINING; Java's parser leaves the
    // level's counter 0. The port took such a level as added in the app,
    // with its points unspent (3e_BrdJoe: 20 unused where Java has 0).
    final c = PCGCharacterIO.read([
      for (final l in _pcg)
        l.startsWith('CLASSABILITIESLEVEL:Rogue=1') ? 'CLASSABILITIESLEVEL:Rogue=1|HITPOINTS:4|SKILLSGAINED:11' : l,
    ].join('\n'), dataset: ds)
      ..restoreFromDataset(ds);
    expect(c.getSkillPointsRemaining(), 27);
    expect(c.getSkillPointsGained(), 28 + 7 + 11);
    expect(PcgenTokenContext(c, ds).pcstring('SKILLPOINTS.UNUSED'), '27');
  });

  test("FP-91: the size's skill bonus (S.MOD BONUS:SKILL|Hide|4): a Small race's Hide +4", () {
    // ac-check (FP-84): no test failed with the size bonuses left out, or
    // with a size's ABB not its key (then S.MOD does not find Small).
    final small = PCGCharacterIO.read(
        [for (final l in _pcg) l.startsWith('RACE:') ? 'RACE:Halfling' : l].join('\n'),
        dataset: ds)
      ..restoreFromDataset(ds);
    expect(ds.sizeAdjustments.map((z) => z.getKeyName()), containsAll(['M', 'S']));
    expect(small.getSkillBonus('Hide', 'Hide'), 4);
    expect(small.getSkillModifier(skill('Hide')), 4 + 1); // DEX 12: +1
    expect(load().getSkillBonus('Hide', 'Hide'), 0); // Medium
  });

  test('FP-91: BONUS:MISC|ACCHECK lowers the armour check (Java SkillArmorCheck)', () {
    final c = load([..._armour, 'TEMPLATESAPPLIED:[NAME:Nimble]']);
    expect(c.getSkillArmorCheck(skill('Climb')), -3 + 1);
    expect(c.getSkillArmorCheck(skill('Swim')), 2 * (-3 + 1));
    // Never above 0: without armour the +1 gives nothing.
    expect(load(['TEMPLATESAPPLIED:[NAME:Nimble]']).getSkillArmorCheck(skill('Climb')), 0);
  });

  test('the armour check: ACCHECK with masterwork, DOUBLE twice, none for a NO skill', () {
    final c = load(_armour);
    expect(c.getArmorCheckPenalty(), -3); // -4, masterwork +1
    expect(c.getSkillArmorCheck(skill('Climb')), -3);
    expect(c.getSkillArmorCheck(skill('Swim')), -6);
    expect(c.getSkillArmorCheck(skill('Listen')), 0);
    expect(load().getSkillArmorCheck(skill('Swim')), 0);
  });

  test('ranks bought in two classes are added; the groups are written back as read (FP-91)', () {
    final c = load();
    expect(c.getSkillRanks('Listen'), 7);
    final out = PCGCharacterIO.write(c).split(RegExp(r'\r?\n'));
    expect(out.where((l) => l.startsWith('SKILL:Listen|')).single,
        contains('CLASSBOUGHT:[CLASS:Bard|RANKS:4.0|COST:1|CLASSSKILL:Y]|CLASSBOUGHT:[CLASS:Rogue|RANKS:3.0|COST:1|CLASSSKILL:Y]'));
  });

  test('skill points: the levels gained less the ranks at their COST', () {
    final c = load();
    // The Rogue level's 11 is read as is (Java's gain had a bonus); worked
    // out it would be 9.
    expect(c.getSkillPointsGained(), 46);
    expect(c.getSkillPointsSpent(), 13); // 4 + 3 + 2*2 + 2
    expect(c.getSkillPointsRemaining(), 33);
  });

  test("review N4: the points left are Java's stored counters, moved by rank changes in the app", () {
    // Java keeps SKILLSREMAINING per level and never works it out again, so
    // a file may save counters 2 below what its ranks cost (DD has 3).
    final c = PCGCharacterIO.read([
      for (final l in _pcg)
        l.startsWith('CLASSABILITIESLEVEL:Rogue=1')
            ? 'CLASSABILITIESLEVEL:Rogue=1|HITPOINTS:4|SKILLSGAINED:11|SKILLSREMAINING:4'
            : l,
    ].join('\n'), dataset: ds)
      ..restoreFromDataset(ds);
    expect(c.getSkillPointsSpentAsRead(), 13);
    expect(c.getSkillPointsRemaining(), 20 + 7 + 4); // as stored, not 46 - 13
    // Spot's 2 ranks were bought cross-class (2 each) as a Bard; it is a
    // Rogue class skill, so a rank added now costs 1, and the 2 bought keep
    // their 4. (Re-pricing all 3 at 1 would give back 1 point instead.)
    c.setSkillRanks('Spot', 3);
    expect(c.getSkillPointsRemaining(), 31 - 1);
    c.setSkillRanks('Tumble', 0); // 2 class ranks back
    expect(c.getSkillPointsRemaining(), 30 + 2);
    expect(c.getSkillPointsSpent(), 13 + 1 - 2);
    // Saved and read back: the same points; the groups bought kept, the
    // added rank a group of its own; the counters add up to 32.
    final text = PCGCharacterIO.write(c);
    final lines = text.split(RegExp(r'\r?\n'));
    expect(lines.firstWhere((l) => l.startsWith('SKILL:Spot|')),
        allOf(contains('RANKS:2.0|COST:2|CLASSSKILL:N]'), contains('RANKS:1.0|COST:1|CLASSSKILL:Y]')));
    expect([
      for (final l in lines)
        for (final m in RegExp(r'SKILLSREMAINING:(-?\d+)').allMatches(l)) int.parse(m.group(1)!)
    ].fold<int>(0, (a, b) => a + b), 32);
    final back = PCGCharacterIO.read(text, dataset: ds)..restoreFromDataset(ds);
    expect(back.getSkillPointsRemaining(), 32);
    expect(back.getSkillPointsSpent(), 12);
  });

  test('FP-109: SKILLPOOL is the pool read, moved with the ranks bought, as Java writes getSkillPool', () {
    // Java writes PlayerCharacter.getSkillPool: the SKILLPOOL read, lowered
    // when a rank is bought. (The sheet's SKILLPOINTS is another pool, the
    // levels' points left.) Before, the pool as read, unmoved (SKILLPOOL:0
    // beside SKILLSREMAINING:-1).
    List<String> pools(CharacterFacadeImpl c) => [
          for (final l in PCGCharacterIO.write(c).split(RegExp(r'\r?\n')))
            if (l.startsWith('CLASS:')) RegExp(r'SKILLPOOL:(-?\d+)').firstMatch(l)!.group(1)!,
        ];
    CharacterFacadeImpl read(List<String> lines) =>
        PCGCharacterIO.read(lines.join('\n'), dataset: ds)..restoreFromDataset(ds);
    final c = read([
      for (final l in _pcg)
        l.startsWith('CLASS:') ? '$l|SKILLPOOL:${l.contains('Bard') ? 3 : 0}' : l,
    ]);
    expect(pools(c), ['3', '0']); // as read, though the levels have 27 and 6
    // 1 class rank back: as Java's Skills tab, to the selected level (the
    // first with points left, Bard 1, whose class bought Tumble), so Bard's
    // pool moves; FP-91 (before: the last level, Rogue).
    c.setSkillRanks('Tumble', 1);
    expect(pools(c), ['4', '0']);
    // A class read with no SKILLPOOL: its levels' points left.
    expect(pools(read(_pcg)), ['27', '6']);
    // 35e_Bob's shape: SKILLPOOL 5 and 4, the levels have 5 and 0. Java's
    // save writes 5 and 4 back (its sheet prints 5 unused).
    final bob = read([
      for (final l in _pcg)
        if (l.startsWith('CLASS:Bard')) '$l|SKILLPOOL:5'
        else if (l.startsWith('CLASS:Rogue')) '$l|SKILLPOOL:4'
        else if (l.startsWith('CLASSABILITIESLEVEL:Bard=1')) l.replaceFirst(RegExp(r'SKILLSREMAINING:\d+'), 'SKILLSREMAINING:2')
        else if (l.startsWith('CLASSABILITIESLEVEL:Bard=2')) l.replaceFirst(RegExp(r'SKILLSREMAINING:\d+'), 'SKILLSREMAINING:3')
        else if (l.startsWith('CLASSABILITIESLEVEL:Rogue')) l.replaceFirst(RegExp(r'SKILLSREMAINING:\d+'), 'SKILLSREMAINING:0')
        else l,
    ]);
    expect(pools(bob), ['5', '4']);
    // FP-91: the sheet's pool is the other one, the levels' points left.
    expect(PcgenTokenContext(bob, ds).pcstring('SKILLPOINTS.UNUSED'), '5');
  });

  test('a level with no SKILLSGAINED: class points + INT mod, x SKILLMULTIPLIER at level 1', () {
    final c = PCGCharacterIO.read(
        [for (final l in _pcg) if (!l.startsWith('CLASSABILITIESLEVEL') && !l.startsWith('SKILL:')) l].join('\n'),
        dataset: ds)
      ..restoreFromDataset(ds);
    // Bard (6 + 1) x 4, Bard 7, Rogue (8 + 1) x 1. The PCG's CLASS lines give the
    // levels in the file order: Bard, Bard, Rogue.
    expect(c.getSkillPointsGained(), 28 + 7 + 9);
  });

  // Review F1: a level added in the app, as Java's recalcSkillPointMod.
  CharacterFacadeImpl fighter([List<String> extra = const [], int intScore = 10]) => PCGCharacterIO.read([
        'PCGVERSION:2.0', 'GAMEMODE:$_mode', 'CHARACTERNAME:New Fighter',
        'STAT:STR|SCORE:14', 'STAT:INT|SCORE:$intScore', 'RACE:Human', 'CLASS:Fighter|LEVEL:1',
        ...extra,
      ].join('\n'), dataset: ds)
        ..restoreFromDataset(ds);

  test("a new Human Fighter 1 with INT 10 gets 12: (2 + race's 1) x 4, as 3.5e", () {
    final c = fighter();
    expect(c.skillPointsForNewLevel('Fighter', 1, 1), 12);
    expect(c.getSkillPointsGained(), 12);
    expect(c.skillPointsForNewLevel('Fighter', 2, 2), 3); // x1 after level 1
  });

  // FP-65 D1, M1: INT comes in once, through the Intelligence line's own
  // BONUS:MODSKILLPOINTS|NUMBER|INT (as rsrd_abilities_stats.lst); FP-84's
  // INT term in skillPointsForNewLevel would count it twice (28).
  test('a new Human Fighter 1 with INT 14 gets 20: (2 + 2) x 4 + 4, INT once', () {
    final c = fighter(const [], 14);
    expect(c.skillPointsForNewLevel('Fighter', 1, 1), 20);
    expect(c.getSkillPointsGained(), 20);
    expect(c.skillPointsForNewLevel('Fighter', 2, 2), 5);
  });

  test('FP-91 (R2): XTRASKILLPTSPERLVL is a formula, as Java (kokpg Hobgoblin: ExtraSkillPoint)', () {
    CharacterFacadeImpl hob([List<String> extra = const []]) => PCGCharacterIO.read([
          'PCGVERSION:2.0', 'GAMEMODE:$_mode', 'CHARACTERNAME:Hob',
          'STAT:STR|SCORE:14', 'STAT:INT|SCORE:10', 'RACE:Hobgoblin', 'CLASS:Fighter|LEVEL:1',
          ...extra,
        ].join('\n'), dataset: ds)
          ..restoreFromDataset(ds);
    expect(hob().skillPointsForNewLevel('Fighter', 1, 1), 8); // (2 + 0) x 4
    // ExtraSkillPoint 1 (Skill Bonus's BONUS:VAR): (2 + 1) x 4. It loaded as 0.
    expect(hob(['TEMPLATESAPPLIED:[NAME:Skilled]']).skillPointsForNewLevel('Fighter', 1, 1), 12);
  });

  test("a template's BONUSSKILLPOINTS and BONUS:SKILLPOINTS count", () {
    expect(fighter(['TEMPLATESAPPLIED:[NAME:Clever]']).getSkillPointsGained(), 16); // (2+1+1) x 4
    expect(fighter(['TEMPLATESAPPLIED:[NAME:Studious]']).getSkillPointsGained(), 20); // (2+2+1) x 4
  });

  test("an exclusive skill usable untrained counts with no ranks when it is a class skill", () {
    // Java UsableSkillsFacet: untrained and (not exclusive, or a class skill).
    expect(fighter().getSkillTotal('Climb'), 2 + 1); // STR 14, Lore's +1
    final rogue = PCGCharacterIO.read([
      'PCGVERSION:2.0', 'GAMEMODE:$_mode', 'CHARACTERNAME:R',
      'STAT:STR|SCORE:14', 'RACE:Human', 'CLASS:Rogue|LEVEL:1',
    ].join('\n'), dataset: ds)..restoreFromDataset(ds);
    expect(rogue.getSkillTotal('Climb'), 2); // Lore exclusive, not a Rogue skill
  });

  test('review F2: a cross-class skill changed in the app is saved at its cost, and reloads so', () {
    final c = fighter();
    c.setSkillRanks('Spot', 2); // cross-class for a Fighter: 2 points a rank
    expect(c.getSkillPointsSpent(), 4);
    final text = PCGCharacterIO.write(c);
    expect(text.split(RegExp(r'\r?\n')).firstWhere((l) => l.startsWith('SKILL:Spot|')),
        contains('COST:2|CLASSSKILL:N]'));
    final back = PCGCharacterIO.read(text, dataset: ds)..restoreFromDataset(ds);
    expect(back.getSkillPointsSpent(), 4);
    expect(back.getSkillPointsRemaining(), c.getSkillPointsRemaining());
  });

  test('review N2: the facade skill total is the export TOTAL', () {
    final c = load(_armour);
    final t = PcgenTokenContext(c, ds);
    expect(c.getSkillTotal(skill('Listen')), 7 + 2); // 7 ranks, WIS 10, racial +2
    expect(c.getSkillTotal(skill('Swim')), -6);
    var n = 0;
    for (var i = 0; i < 12; i++) {
      final name = t.pcstring('SKILLSIT.$i');
      if (name.isEmpty) break;
      final sk = ds.skills.where((s) => s.getKeyName() == name || s.getDisplayName() == name).firstOrNull;
      if (sk == null) continue;
      n++;
      expect(t.pcstring('SKILLSIT.$i.TOTAL'), '${c.getSkillTotal(sk)}', reason: name);
    }
    expect(n, greaterThan(3));
  });

  test("the export's TOTAL has the ranks (SKILL.n and SKILLSIT.n), RANK as Java's float", () {
    // FP-84 ac-check: no test failed when TOTAL left the ranks out.
    final c = load(_armour);
    final t = PcgenTokenContext(c, ds);
    int at(String token) {
      for (var i = 0; i < 20; i++) {
        if (t.pcstring('$token.$i') == 'Listen') return i;
      }
      return -1;
    }
    final s = at('SKILL'), si = at('SKILLSIT');
    expect(s, isNot(-1));
    expect(si, isNot(-1));
    // Listen: 7 ranks + WIS 10 (0) + racial 2.
    expect(t.pcstring('SKILL.$s.TOTAL'), '9');
    expect(t.pcstring('SKILL.$s.RANK'), '7.0');
    expect(t.pcstring('SKILLSIT.$si.TOTAL'), '9');
    expect(t.pcstring('SKILLSIT.$si.RANK'), '7.0');
    expect(t.pcstring('SKILLSIT.$si.MOD'), '2');
  });

  test('the rank caps are the game mode CSKILLMAX / CCSKILLMAX at the character level', () {
    final c = load();
    expect(c.getMaxClassSkillRank(), 6);
    expect(c.getMaxCrossClassSkillRank(), 3);
    final t = PcgenTokenContext(c, ds);
    expect(t.pcstring('MAXSKILLLEVEL'), '6');
    expect(t.pcstring('MAXCCSKILLLEVEL'), '3.0');
  });

  test("the rank caps come from the character's own XP table (EXPERIENCETABLE)", () {
    final c = PCGCharacterIO.read([..._pcg, 'EXPERIENCETABLE:Slow'].join('\n'), dataset: ds)
      ..restoreFromDataset(ds);
    expect(c.getXPTableName(), 'Slow');
    expect(c.getMaxClassSkillRank(), 3 + 10);
    expect(c.getMaxCrossClassSkillRank(), 3);
  });

  test('GameMode: SKILLMULTIPLIER per level, 1 past the list; level.lst lines kept', () {
    final gm = GameMode('FP84 other')..addSkillMultiplierLevel('4');
    expect(gm.getSkillMultiplierForLevel(1), 4);
    expect(gm.getSkillMultiplierForLevel(2), 1);
    expect(gm.getSkillMultiplierForLevel(0), 1);
    LevelLoader.parseLine(gm, 'LEVEL:LEVEL\tCSKILLMAX:LEVEL+3\tCCSKILLMAX:(LEVEL+3)/2', 1, Uri.parse('file:///l.lst'));
    final LevelInfo info = gm.getLevelInfoFor('Default', 5)!;
    expect(info.maxClassSkillRankFor(5, (f) => f == '5+3' ? 8 : -1), 8);
    expect(info.maxCrossClassSkillRankFor(5, (f) => f == '(5+3)/2' ? 4 : -1), 4);
    expect(gm.getLevelInfoFor('Default', 0), isNull);
  });

  // FP-149: Java's BONUS:SKILL token stores TYPE=x and STAT=x with '.'
  // (TYPE.x), as every skill lookup asks. Pathfinder's Bardic Knowledge
  // (BONUS:SKILL|TYPE=Knowledge|...) reached no skill: a bard 1's Knowledge
  // (Untrained) was -1 for Java's 0 (java-built p3-pfkit).
  test('FP-149: BONUS:SKILL|TYPE=x and |STAT=x reach the skills of that type and key stat', () {
    expect(ParsedBonus.parse('SKILL|TYPE=Knowledge,STAT=WIS,Listen|1')!.targets,
        ['TYPE.Knowledge', 'STAT.WIS', 'Listen']);
    // FP-126: COMBAT is a MultiTagBonusObj, whose parseToken also makes
    // TYPE= into TYPE. (Java), so not SKILL only.
    expect(ParsedBonus.parse('COMBAT|TYPE=x|1')!.targets, ['TYPE.x']);
    expect(ParsedBonus.parse('VAR|TYPE=x|1')!.targets, ['TYPE=x'], reason: 'VAR keeps it');
    final none = load();
    final c = load([feat('Knower')]);
    expect(c.getSkillBonus('Basketry', 'Basketry'), none.getSkillBonus('Basketry', 'Basketry') + 2,
        reason: 'TYPE:Intelligence.Craft');
    expect(c.getSkillBonus('Listen', 'Listen'), none.getSkillBonus('Listen', 'Listen') + 1, reason: 'KEYSTAT:WIS');
    expect(c.getSkillBonus('Climb', 'Climb'), none.getSkillBonus('Climb', 'Climb'));
  });

  // FP-157: the other Java bonus tokens that store '=' as '.': SkillPool
  // (a target starting CLASS or LEVEL) and MoveAdd (TYPE=), among others.
  // A monster race's BONUS:SKILLPOOL|CLASS=Animal;LEVEL=1|n gave no points,
  // and MOVEADD|TYPE=Walk was missing from getMovementBonuses.
  test('FP-157: BONUS:SKILLPOOL|CLASS=x;LEVEL=n, CLASS=x and LEVEL=n reach the level they name', () {
    expect(ParsedBonus.parse('SKILLPOOL|CLASS=Animal;LEVEL=1|3')!.targets, ['CLASS.Animal;LEVEL.1']);
    expect(ParsedBonus.parse('SKILLPOOL|LEVEL=2|1')!.targets, ['LEVEL.2']);
    for (final cat in ['MOVEADD', 'MOVEMULT', 'POSTMOVEADD', 'PCLEVEL', 'CASTERLEVEL', 'SKILLRANK', 'CONCENTRATION',
        'ITEMCOST', 'ITEMWEIGHT', 'ITEMCAPACITY']) {
      expect(ParsedBonus.parse('$cat|TYPE=Walk|1')!.targets, ['TYPE.Walk'], reason: cat);
    }
    expect(ParsedBonus.parse('MOVEADD|Walk|1')!.targets, ['Walk']);
    // SKILL keeps the target's case and its startsWith is case-sensitive
    // (Skill.requiresRealCaseTarget): only the exact upper-case forms.
    expect(ParsedBonus.parse('SKILL|type=Knowledge,Stat=WIS,TYPE=Craft|1')!.targets,
        ['type=Knowledge', 'Stat=WIS', 'TYPE.Craft']);
    // FP-126: every other token gets the target upper-cased first
    // (Bonus.newBonus), so any case converts; the port keeps the written
    // case and its lookups ignore case.
    expect(ParsedBonus.parse('MOVEADD|type=Walk|1')!.targets, ['type.Walk']);
    expect(ParsedBonus.parse('SKILLPOOL|class=Animal;LEVEL=1|1')!.targets, ['class.Animal;LEVEL.1']);
    final none = load();
    final c = load([feat('Pooled')]);
    expect(c.skillPointsForNewLevel('Animal', 1, 1), none.skillPointsForNewLevel('Animal', 1, 1) + 3);
    expect(c.skillPointsForNewLevel('Animal', 3, 2), none.skillPointsForNewLevel('Animal', 3, 2),
        reason: 'Animal level 2: not LEVEL=1');
    expect(c.skillPointsForNewLevel('Bard', 1, 1), none.skillPointsForNewLevel('Bard', 1, 1) + 2,
        reason: 'CLASS=Bard: its first level');
    expect(c.skillPointsForNewLevel('Rogue', 2, 1), none.skillPointsForNewLevel('Rogue', 2, 1) + 1,
        reason: 'LEVEL=2: the second character level');
    expect(load([feat('PooledLower')]).skillPointsForNewLevel('Animal', 1, 1),
        none.skillPointsForNewLevel('Animal', 1, 1) + 3, reason: 'class=Animal;level=1: any case (FP-126)');
  });

  test('FP-157: BONUS:MOVEADD|TYPE=Walk shows in getMovementBonuses', () {
    expect(load().getMovementBonuses(), isEmpty);
    expect(load([feat('Fleet')]).getMovementBonuses(), {'Walk': 10, 'Fly': 5});
    expect(load([feat('FleetLower')]).getMovementBonuses(), {'Walk': 10}, reason: 'type=Walk: any case (FP-126)');
  });
}
