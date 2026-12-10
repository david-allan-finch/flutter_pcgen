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

// FP-153 point 7: pending choices from the facade, as Java's to-do list
// (pcgen-java 798dca368e): CharacterFacadeImpl initTodoList (name, race),
// updateLevelTodo (XP for the next level), updateScorePurchasePool (stats),
// refreshLanguageList (bonus and skill languages), updateDomainTodo,
// CharacterLevelsFacadeImpl.updateSkillsTodo and
// CharacterAbilities.updateAbilityCategoryTodo (a category with a POOL, such
// as 35e's Favored Enemy: PlayerCharacter.getTotalAbilityPool's base pool
// plus BONUS:ABILITYPOOL, less getAbilityPoolSpent), in TodoFacadeImpl's
// order with LanguageBundle's texts; SummaryInfoTab's "Things to be Done".
// Tiny data in a temp folder and a game mode made here; nothing is saved.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/tabs/summary_info_tab.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/ability_category_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP153P';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _files = <String, String>{
  'FILE_STAT': 'Intelligence\tSORTKEY:1\tABB:INT\tKEY:INT\tSTATMOD:floor(SCORE/2)-5\tBONUS:LANG|BONUS|INT\n',
  'FILE_LANGUAGE': 'Common\tTYPE:Spoken\nOrc\tTYPE:Spoken\n',
  'FILE_RACE': 'Human\tSIZE:M\tMOVE:Walk,30\tLANGAUTO:Common\tLANGBONUS:Orc\tSTARTFEATS:1\n',
  'FILE_SIZE': 'Medium\tABB:M\tDISPLAYNAME:Medium\tISDEFAULTSIZE:Y\n',
  'FILE_CLASS': 'CLASS:Ranger\tHD:8\tTYPE:Base.PC\tDEFINE:PFEnemyCount|0\tBONUS:VAR|PFEnemyCount|1\n',
  'FILE_ABILITY': 'Alertness\tCATEGORY:FEAT\tTYPE:General\n'
      'Enemy Goblin\tCATEGORY:Special Ability\tTYPE:PFEnemy\n'
      'Enemy Orc\tCATEGORY:Special Ability\tTYPE:PFEnemy\n',
};

void main() {
  late Directory tmp;
  late DataSet ds;
  late GameMode gm;

  setUpAll(() async {
    expect(AbilityCategory.feat.getKeyName(), 'FEAT');
    expect(AbilityCategory.specialAbility.getKeyName(), 'SPECIAL_ABILITY');
    // 35e's rsrd_abilitycategories: Favored Enemy has POOL:FavoredEnemyCount.
    final acl = AbilityCategoryLoader();
    acl.parseLine(null,
        'ABILITYCATEGORY:PF Enemy\tVISIBLE:QUALIFY\tEDITABLE:YES\tEDITPOOL:YES\tFRACTIONALPOOL:NO\tPOOL:PFEnemyCount'
        '\tCATEGORY:Special Ability\tTYPE:PFEnemy\tPLURAL:PF Enemies',
        Uri.parse('file:///abilitycategories.lst'));
    SystemCollections.addToGameModeList(gm = GameMode(_mode)..setBonusFeatLevels('3|3'));
    gm.ruleDefaults['INTBONUSLANG'] = false;
    tmp = Directory.systemTemp.createTempSync('fp153p_');
    final c = Campaign()
      ..setName('FP153P Test')
      ..setKeyName('FP153P Test');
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

  CharacterFacadeImpl load(List<String> lines) => PCGCharacterIO.read(
          ['PCGVERSION:2.0', 'GAMEMODE:$_mode', ...lines].join('\n'),
          dataset: ds)
    ..restoreFromDataset(ds);

  List<String> todo(CharacterFacadeImpl c) => [for (final t in c.pendingChoices()) t.message];

  test('a new character: a name, a race, ability scores and a level, in Java\'s order', () {
    final c = load(['CHARACTERNAME:Unnamed 1', 'STAT:INT|SCORE:0']);
    expect(todo(c), [
      'Enter a name.',
      'Select ability scores.',
      'Select a race.',
      'Select a class and add a level.',
    ]);
  });

  test("a level-1 Human Ranger: Java's open choices, each from the facade's counts", () {
    final c = load(['CHARACTERNAME:Ana', 'STAT:INT|SCORE:12', 'RACE:Human']);
    c.setRace(ds.findRace('Human')!);
    c.addCharacterLevels([ds.findClass('Ranger')!]);
    final pf = AbilityCategory.get('PF Enemy')!;
    expect(c.totalAbilitySelections(pf), 1, reason: 'the POOL formula: PFEnemyCount');
    final list = todo(c);
    expect(list, contains('Select bonus languages. These must be selected before you add your second level.'));
    expect(list, contains('PF Enemy remain to be selected.'));
    expect(list.indexOf('Select bonus languages. These must be selected before you add your second level.'),
        lessThan(list.indexOf('PF Enemy remain to be selected.')),
        reason: 'Java sorts by tab first (Summary before Feats), then priority (110 after 1)');
    expect(list.where((m) => m.endsWith('remain to be selected.') && m.startsWith('Feat')), hasLength(1),
        reason: 'STARTFEATS:1, none chosen');
    // Choosing them clears them.
    c.addBonusLanguage('Orc');
    c.addSelectedAbility('FEAT', 'Alertness');
    c.addSelectedAbility('PF Enemy', 'Enemy Orc');
    expect(c.abilityPoolSpent('PF Enemy'), 1);
    final after = todo(c);
    expect(after.where((m) => m.contains('languages') || m.contains('PF Enemy') || m.startsWith('Feat')), isEmpty);
    c.addSelectedAbility('PF Enemy', 'Enemy Goblin');
    expect(todo(c), contains('Too many PF Enemy have been selected - some need to be removed.'));
  });

  test('the remaining skill points and the purchase pool give their items', () {
    final c = load(['CHARACTERNAME:Ana', 'STAT:INT|SCORE:12', 'RACE:Human']);
    c.setRace(ds.findRace('Human')!);
    c.addCharacterLevels([ds.findClass('Ranger')!]);
    final sp = c.getSkillPointsRemaining();
    expect(todo(c).contains('Skill points remain to be spent.'), sp > 0);
    final f = load(['CHARACTERNAME:Ana', 'STAT:INT|SCORE:10', 'RACE:Human']);
    gm
      ..addPurchaseMethod('Standard', '2')
      ..addPointBuyStatCost(const PointBuyCost(10, 0))
      ..addPointBuyStatCost(const PointBuyCost(11, 1))
      ..addPointBuyStatCost(const PointBuyCost(12, 2))
      ..addPointBuyStatCost(const PointBuyCost(13, 3));
    try {
      f.chooseStatMethod(GameMode.statMethodPurchase, name: 'Standard');
      expect(todo(f), contains('Select ability scores.'), reason: '0 of 2 spent');
      f.trySetScoreBase(ds.stats.first, 13);
      expect(todo(f), contains('Lower the ability scores: they cost more points than the purchase method allows.'));
      f.trySetScoreBase(ds.stats.first, 12);
      expect(todo(f).where((m) => m.contains('ability scores')), isEmpty);
    } finally {
      f.chooseStatMethod(GameMode.statMethodUser);
    }
  });

  test("getLanguages is the character's languages, sorted (was always empty)", () {
    final c = load(['CHARACTERNAME:Ana', 'STAT:INT|SCORE:12', 'RACE:Human']);
    c.setRace(ds.findRace('Human')!);
    c.addBonusLanguage('Orc');
    expect([for (final l in c.getLanguages()) l.getKeyName()], ['Common', 'Orc']);
    expect(c.isAutomatic(c.getLanguages().first), isTrue);
    c.removeLanguage(c.getLanguages().last);
    expect([for (final l in c.getLanguages()) l.getKeyName()], ['Common']);
  });

  testWidgets('the Summary tab shows "Things to be Done" from the facade', (tester) async {
    final c = load(['CHARACTERNAME:Unnamed 1', 'STAT:INT|SCORE:0']);
    tester.view.physicalSize = const Size(1600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    loadedDataSet.value = ds;
    currentCharacter.value = c;
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SummaryInfoTabWidget())));
    await tester.pump();
    expect(find.text('Things to be Done'), findsOneWidget);
    expect(find.text('1. Enter a name.'), findsOneWidget);
    expect(find.text('3. Select a race.'), findsOneWidget);
    currentCharacter.value = null;
    loadedDataSet.value = null;
  });
}
