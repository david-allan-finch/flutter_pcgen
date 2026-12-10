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

// FP-151 part 1: numbers in the other game modes, as Java (pcgen-java
// 798dca368e), from the java-built set (per-auditor's trace FP-151-auditor.md):
// - G1 HP is the CURRENTMAX bonus also when no level has rolled HP
//   (PlayerCharacter.hitPoints; Fantasy Craft);
// - G3 PRERULE is judged in the character's own game mode (Globals.checkRule;
//   Deadlands has no DAMAGE_HP rule, 3.5e has);
// - G4 PREPCLEVEL:MIN=n / MAX=n (PrePCLevelParser; Sagaborn);
// - G5 ACHECK:WEIGHT: minus the weight carried / 5 (SkillArmorCheck.WEIGHT; 3e Swim);
// - G12 a stat's STATMOD and its own DEFINESTAT:LOCK (StatCalcFacet,
//   StatFacet feeds the character's objects; Killshot).
// Tiny data in a temp folder and game modes made here; nothing is saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/settings_handler.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/load_info_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP151A'; // like Deadlands: no DAMAGE_HP rule
const _modeHp = 'FP151B'; // like 3.5e: DAMAGE_HP on

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Lvl implements PrereqContext {
  _Lvl(this.totalLevel, [this.monsterLevels = 0]);
  @override
  final int totalLevel;
  @override
  final int monsterLevels;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Rules implements PrereqContext {
  _Rules(this.on);
  final Set<String> on;
  @override
  bool ruleCheck(String key) => on.contains(key);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

const _load = [
  'LOAD:0|0',
  'LOAD:10|100',
  'LOADMULT:4',
  'ENCUMBRANCE:Light|1/3||0',
  'ENCUMBRANCE:Medium|2/3||-3',
  'ENCUMBRANCE:Heavy|1||-6',
];

const _files = <String, String>{
  'FILE_STAT': '''
Strength\tSORTKEY:1\tABB:STR\tKEY:STR\tSTATMOD:floor(SCORE/2)-5\tDEFINE:LOADSCORE|0\tBONUS:VAR|LOADSCORE|STRSCORE
Constitution\tSORTKEY:2\tABB:CON\tKEY:CON\tSTATMOD:floor(SCORE/2)-5\tBONUS:HP|BONUS|CON|PRERULE:1,DAMAGE_HP
Body\tSORTKEY:3\tABB:BOD\tKEY:BOD\tSTATMOD:SCORE\tDEFINESTAT:LOCK|BOD|0\tSTATRANGE:0|1000
Sense\tSORTKEY:4\tABB:SEN\tKEY:SEN\tSTATMOD:SCORE
Fame\tSORTKEY:5\tABB:FAM\tKEY:FAM\tSTATMOD:((floor((SCORE+9)/10))-(max(floor((SCORE-91)/10)),0)+((max(floor((SCORE-96)/5)),0)*2))
''',
  'FILE_RACE': 'Human\tSIZE:M\tMOVE:Walk,30\nConstruct\tSIZE:M\tMOVE:Walk,30\tBONUS:HP|CURRENTMAX|20\n',
  'FILE_SIZE': 'Medium\tABB:M\tDISPLAYNAME:Medium\tISDEFAULTSIZE:Y\n',
  'FILE_CLASS': '''
CLASS:Fighter\tHD:10\tTYPE:Base.PC
CLASS:Mage\tHD:6\tTYPE:Base.PC\tBONUS:HP|CURRENTMAX|9
''',
  'FILE_EQUIP': 'Anvil\tTYPE:Goods.General\tCOST:5\tWT:32\n',
  'FILE_SKILL': '''
Swim\tKEYSTAT:STR\tUSEUNTRAINED:YES\tACHECK:WEIGHT
Climb\tKEYSTAT:STR\tUSEUNTRAINED:YES\tACHECK:YES
Ride\tKEYSTAT:STR\tUSEUNTRAINED:YES\tACHECK:NONPROF
''',
};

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
    // As in the app, where every game mode's rules.lst fills one shared
    // table: 3.5e's DAMAGE_HP is on there.
    SettingsHandler.setRuleCheck('DAMAGE_HP', true);
    SettingsHandler.setRuleCheck('SYS_WTPSK', true);
    SettingsHandler.setRuleCheck('SYS_LDPACSK', true);
    SystemCollections.addToGameModeList(_gameMode(_mode, {'SYS_WTPSK': true, 'SYS_LDPACSK': true}));
    SystemCollections.addToGameModeList(
        _gameMode(_modeHp, {'SYS_WTPSK': true, 'SYS_LDPACSK': true, 'DAMAGE_HP': true}));
    tmp = Directory.systemTemp.createTempSync('fp151_');
    final c = Campaign()
      ..setName('FP151 Test')
      ..setKeyName('FP151 Test');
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

  CharacterFacadeImpl load(
      {String mode = _mode, required List<String> cls, List<String> extra = const [], String race = 'Human'}) {
    final lines = [
      'PCGVERSION:2.0',
      'GAMEMODE:$mode',
      'CHARACTERNAME:FP151',
      'STAT:STR|SCORE:10',
      'STAT:CON|SCORE:14',
      'STAT:BOD|SCORE:14',
      'STAT:SEN|SCORE:7',
      'RACE:$race',
      ...cls,
      ...extra,
    ];
    return PCGCharacterIO.read(lines.join('\n'), dataset: ds)..restoreFromDataset(ds);
  }

  const mage = [
    'CLASS:Mage|LEVEL:2',
    'CLASSABILITIESLEVEL:Mage=1|HITPOINTS:0',
    'CLASSABILITIESLEVEL:Mage=2|HITPOINTS:0',
  ];
  const fighter = [
    'CLASS:Fighter|LEVEL:1',
    'CLASSABILITIESLEVEL:Fighter=1|HITPOINTS:10',
  ];

  test('G1: no level has rolled HP, so the HP is the CURRENTMAX bonus (was 0)', () {
    expect(load(cls: mage).getMaxHP(), 9);
    // per-auditor's ac-check: rolled HP and CURRENTMAX both count (Java's
    // hitPoints adds CURRENTMAX after the levels), and with no level
    // CURRENTMAX alone (review N4).
    expect(load(cls: fighter, race: 'Construct').getMaxHP(), 10 + 20);
    expect(load(cls: const [], race: 'Construct').getMaxHP(), 20);
  });

  test("G3: PRERULE is judged in the character's own game mode, not in the shared table", () {
    // CON 14 gives +2 a level only where the game mode has DAMAGE_HP.
    expect(load(cls: fighter).getMaxHP(), 10);
    expect(load(mode: _modeHp, cls: fighter).getMaxHP(), 12);
    final pre = ParsedPrereq.parse('PRERULE:1,DAMAGE_HP')!;
    expect(pre.evaluate(_Rules({})), isFalse, reason: 'the shared table has it on; the context says no');
    expect(pre.evaluate(_Rules({'DAMAGE_HP'})), isTrue);
  });

  test('G4: PREPCLEVEL:MIN=n, MAX=n and both, as PrePCLevelParser (MIN= always passed)', () {
    bool pass(String v, int lvl) => ParsedPrereq.parse('PREPCLEVEL:$v')!.evaluate(_Lvl(lvl));
    expect(pass('MIN=6', 5), isFalse);
    expect(pass('MIN=6', 6), isTrue);
    expect(pass('MAX=3', 4), isFalse);
    expect(pass('MAX=3', 3), isTrue);
    expect(pass('MIN=2,MAX=4', 1), isFalse);
    expect(pass('MIN=2,MAX=4', 3), isTrue);
    expect(pass('MIN=2,MAX=4', 5), isFalse);
    expect(pass('3', 2), isFalse);
    expect(pass('3', 3), isTrue);
    // Review N1: Java's totalNonMonsterLevels: 6 levels, 2 of them monster levels.
    expect(ParsedPrereq.parse('PREPCLEVEL:MIN=5')!.evaluate(_Lvl(6, 2)), isFalse);
    expect(ParsedPrereq.parse('PREPCLEVEL:MIN=4')!.evaluate(_Lvl(6, 2)), isTrue);
  });

  test('review N4: with no class levels the HP is the CURRENTMAX bonus, as Java', () {
    expect(load(cls: const [], race: 'Construct').getMaxHP(), 20);
  });

  test('G5: ACHECK:WEIGHT is minus the weight carried / 5 (was no penalty)', () {
    final c = load(cls: fighter, extra: [
      'EQUIPNAME:Anvil|OUTPUTORDER:1|COST:5.0|WT:32.0|QUANTITY:1.0',
      'EQUIPSET:Main|ID:0.1|USETEMPMODS:Y',
      'EQUIPSET:Carried|ID:0.1.1|VALUE:Anvil|QUANTITY:1.0|USETEMPMODS:Y',
      'CALCEQUIPSET:0.1',
    ]);
    expect(c.getCarriedWeight(), 32);
    expect(c.getLoadType(), 'LIGHT'); // 32 of 100: no load penalty
    final swim = ds.skills.firstWhere((s) => s.getKeyName() == 'Swim');
    final climb = ds.skills.firstWhere((s) => s.getKeyName() == 'Climb');
    expect(c.getSkillArmorCheck(swim), -6); // -(32 / 5), truncated as Java's (int)
    expect(c.getSkillArmorCheck(climb), 0); // YES: no armour worn
  });

  test('ACHECK:NONPROF has no load part (Java calculateMin 0); YES has', () {
    final c = load(cls: fighter, extra: [
      'EQUIPNAME:Anvil|OUTPUTORDER:1|COST:5.0|WT:32.0|QUANTITY:2.0',
      'EQUIPSET:Main|ID:0.1|USETEMPMODS:Y',
      'EQUIPSET:Carried|ID:0.1.1|VALUE:Anvil|QUANTITY:2.0|USETEMPMODS:Y',
      'CALCEQUIPSET:0.1',
    ]);
    expect(c.getLoadType(), 'MEDIUM'); // 64 of 100
    dynamic s(String k) => ds.skills.firstWhere((x) => x.getKeyName() == k);
    expect(c.getSkillArmorCheck(s('Climb')), -3, reason: "the load's penalty");
    expect(c.getSkillArmorCheck(s('Ride')), 0);
  });

  test("G12: a stat's STATMOD and its own DEFINESTAT:LOCK, as Killshot", () {
    final c = load(cls: fighter);
    int mod(String abb) => c.getModTotal(ds.stats.firstWhere((s) => s.getKeyName() == abb));
    expect(mod('BOD'), 0, reason: 'locked at 0 by its own line, and the modifier is the score');
    expect(mod('SEN'), 7, reason: 'STATMOD:SCORE: the score, not (7 - 10) / 2');
    expect(mod('CON'), 2, reason: 'the d20 STATMOD is unchanged');
    expect(c.getStatModByAbb('SEN'), 7);
  });

  test("N2: XCrawl's Fame STATMOD (a comma outside a call) is 0, as Java's legacy parser", () {
    final c = load(cls: fighter);
    final fam = ds.stats.firstWhere((s) => s.getKeyName() == 'FAM');
    for (final score in [0, 10, 50, 100]) {
      expect(c.modForScore(fam, score), 0, reason: 'score $score (was 10)');
    }
  });

  test("review F1/N3: every reader of a stat modifier takes the stat's STATMOD", () {
    final c = load(cls: fighter);
    final i = ds.stats.indexWhere((s) => s.getKeyName() == 'SEN');
    final terms = c.statIndexTerms(ds);
    expect(terms['STAT.$i.MOD.NOTEMP'], 7);
    expect(terms['STAT.$i.MOD'], 7);
    final tok = PcgenTokenContext(c, ds);
    expect(tok.pcstring('STAT.$i.MOD.NOTEMP'), '+7');
    expect(tok.pcstring('STAT.$i.BASEMOD'), '+7');
    expect(tok.pcstring('STAT.$i.MOD'), '+7');
    expect(statModFor(c, 'SEN', 7), 7, reason: 'what the widgets show');
    expect(statModFor(c, 'CON', 14), 2);
    expect(statModFor(null, 'SEN', 7), -2, reason: 'no facade: the d20 one');
  });
}
