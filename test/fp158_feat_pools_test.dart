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

// FP-158: the Feats tab's categories and pools, as Java (pcgen-java
// 798dca368e): the game mode's categories and the data's
// (GameMode.getAllAbilityCategories), those visible to display in
// DataSet's AbilityCategoryComparator order, and per character
// CharacterAbilities.rebuildAbilityLists: a VISIBLE:QUALIFY category only
// with a pool or an ability in its pool (AbilityCategory.isVisibleTo). A
// child category (3.5e's Fighter Feat: CATEGORY:FEAT, TYPE:Fighter) lists
// its parent's abilities of its TYPE, without hidden ones, sorted by name;
// an ability chosen in it stays a FEAT, taken in the Fighter Feat pool.
// Before, the tab listed only the categories with abilities made in them:
// no Fighter Feat. Tiny data in a temp folder; nothing is saved.
import 'dart:io';

import 'package:flutter/material.dart';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/tabs/abilities_info_tab.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/game_mode_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP158F';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _files = <String, String>{
  // As rsrd_abilitycategories.lst.
  'FILE_ABILITY_CATEGORY': 'ABILITYCATEGORY:Special Ability\tVISIBLE:NO\tCATEGORY:Special Ability\n'
      'ABILITYCATEGORY:Fighter Feat\tVISIBLE:QUALIFY\tEDITABLE:YES\tEDITPOOL:YES'
      '\tCATEGORY:FEAT\tTYPE:Fighter\tPLURAL:Fighter Feats\tDISPLAYLOCATION:Feats\n'
      'ABILITYCATEGORY:Monk Feat\tVISIBLE:QUALIFY\tEDITABLE:YES\tCATEGORY:FEAT\tTYPE:Monk\tDISPLAYLOCATION:Feats\n'
      'ABILITYCATEGORY:Fighter Class Feature\tVISIBLE:QUALIFY\tEDITABLE:YES\tCATEGORY:Special Ability'
      '\tTYPE:FighterClassFeatures\tDISPLAYLOCATION:Class Features\n'
      'ABILITYCATEGORY:Racial Ability\tVISIBLE:QUALIFY\tCATEGORY:Special Ability\tTYPE:RaceAbility'
      '\tDISPLAYLOCATION:Racial Abilities\n'
      'ABILITYCATEGORY:GM Awards\tVISIBLE:YES\tCATEGORY:Special Ability\tTYPE:GM_Award\tDISPLAYLOCATION:Misc\n'
      'ABILITYCATEGORY:Class Ability\tVISIBLE:NO\tCATEGORY:Special Ability\tTYPE:ClassAbility'
      '\tDISPLAYLOCATION:Class Features\n'
      // As rsrd_divine_abilitycategories.lst: no DISPLAYLOCATION.
      'ABILITYCATEGORY:Salient Divine Ability\tVISIBLE:YES\tEDITABLE:YES\tCATEGORY:Salient Divine Ability'
      '\tPLURAL:Salient Divine Abilities\n',
  'FILE_STAT': 'Strength\tSORTKEY:1\tABB:STR\tKEY:STR\tSTATMOD:floor(SCORE/2)-5\n',
  'FILE_RACE': 'Human\tSIZE:M\tMOVE:Walk,30\tSTARTFEATS:1\n',
  'FILE_SIZE': 'Medium\tABB:M\tDISPLAYNAME:Medium\tISDEFAULTSIZE:Y\n',
  'FILE_CLASS': 'CLASS:Fighter\tHD:10\tTYPE:Base.PC\n'
      '1\tBONUS:ABILITYPOOL|Fighter Feat|1\tBONUS:COMBAT|BASEAB|1|TYPE=Base'
      '\tABILITY:Fighter Class Feature|AUTOMATIC|Armor Training'
      '\tAUTO:ARMORPROF|ARMORTYPE=Light|ARMORTYPE=Medium\n'
      'CLASS:Brute\tHD:12\tTYPE:Base.PC\n'
      '1\tAUTO:ARMORPROF|ARMORTYPE=Heavy\n',
  'FILE_ABILITY': 'Power Attack\tCATEGORY:FEAT\tTYPE:General.Fighter\n'
      'Alertness\tCATEGORY:FEAT\tTYPE:General\n'
      'Aardvark Style\tCATEGORY:FEAT\tTYPE:General\n'
      'Secret Strike\tCATEGORY:FEAT\tTYPE:Fighter\tVISIBLE:NO\n'
      'Flurry\tCATEGORY:FEAT\tTYPE:Monk\n'
      'Armor Training\tCATEGORY:Special Ability\tTYPE:FighterClassFeatures\n'
      'Plate Gauntlet\tCATEGORY:Special Ability\tTYPE:Odd\tPREARMORTYPE:1,TYPE.Heavy\n'
      'Swing\tCATEGORY:Special Ability\tTYPE:Odd\tPRETOTALAB:1\n'
      // As rsrd_abilities_feats.lst (app check F1).
      'Improved Critical\tCATEGORY:FEAT\tTYPE:General\tPRETOTALAB:8\n'
      'Rope Trick\tCATEGORY:Special Ability\tTYPE:Odd\tPREITEM:1,Rope\n'
      // As rsrd_abilities_feats.lst.
      'Armor Proficiency (Light)\tCATEGORY:FEAT\tTYPE:General\n'
      'Armor Proficiency (Medium)\tCATEGORY:FEAT\tTYPE:General'
      '\tPREMULT:1,[PREPROFWITHARMOR:1,TYPE.Light],[PREABILITY:1,CATEGORY=FEAT,Armor Proficiency (Light)]\n'
      'Armor Proficiency (Heavy)\tCATEGORY:FEAT\tTYPE:General'
      '\tPREMULT:1,[PREPROFWITHARMOR:1,TYPE.Medium],[PREABILITY:1,CATEGORY=FEAT,Armor Proficiency (Medium)]\n',
};

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    final gm = GameMode(_mode);
    final misc = Uri.parse('file:///miscinfo.lst');
    GameModeLoader.parseMiscGameInfoLine(gm,
        'ABILITYCATEGORY:FEAT\tVISIBLE:YES\tEDITABLE:YES\tEDITPOOL:YES\tCATEGORY:FEAT\tPLURAL:Feats\tDISPLAYLOCATION:Feats',
        misc, 1);
    GameModeLoader.parseMiscGameInfoLine(gm, 'ABILITYCATEGORY:Internal\tVISIBLE:NO\tCATEGORY:Internal', misc, 2);
    SystemCollections.addToGameModeList(gm);
    tmp = Directory.systemTemp.createTempSync('fp158f_');
    final c = Campaign()
      ..setName('FP158F Test')
      ..setKeyName('FP158F Test');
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

  CharacterFacadeImpl load() => PCGCharacterIO.read(
          ['PCGVERSION:2.0', 'GAMEMODE:$_mode', 'CHARACTERNAME:T', 'STAT:STR|SCORE:10'].join('\n'),
          dataset: ds)
    ..restoreFromDataset(ds);

  CharacterFacadeImpl fighter() => load()
    ..setRace(ds.findRace('Human')!)
    ..addCharacterLevels([ds.findClass('Fighter')!]);

  List<String> keys(Iterable<AbilityCategory> l) => [for (final c in l) c.getKeyName()];
  List<String> names(Iterable<dynamic> l) => [for (final a in l) a.getKeyName() as String];
  AbilityCategory cat(String k) => AbilityCategory.get(k)!;

  test("the data set's categories: the game mode's and the data's, shown ones, in Java's order", () {
    expect(keys(ds.abilityCategories).take(2), ['FEAT', 'Internal'], reason: "the game mode's first");
    expect(keys(ds.displayAbilityCategories()), [
      'FEAT', 'Fighter Feat', 'Monk Feat', // FEATS first, then by key
      'Racial Ability', // RACIAL ABILITIES
      'Fighter Class Feature', // then the other locations by name: CLASS FEATURES
      'GM Awards', // MISC
      'Salient Divine Ability', // no DISPLAYLOCATION: its plural, SALIENT DIVINE ABILITIES (was first: "")
    ], reason: 'VISIBLE:NO (Internal, Class Ability) left out');
  });

  test('a character sees a QUALIFY category only with a pool or an ability in its pool', () {
    expect(keys(load().activeAbilityCategories()), ['FEAT', 'GM Awards', 'Salient Divine Ability'],
        reason: 'no class: YES ones only');
    final f = fighter();
    expect(f.totalAbilitySelections(cat('Fighter Feat')), 1);
    expect(keys(f.activeAbilityCategories()), ['FEAT', 'Fighter Feat', 'Fighter Class Feature', 'GM Awards', 'Salient Divine Ability'],
        reason: 'the Fighter Feat pool; Armor Training granted into Fighter Class Feature; no Monk Feat');
    f.addAbilityInPool(cat('Monk Feat'), 'Flurry');
    expect(keys(f.activeAbilityCategories()), contains('Monk Feat'), reason: 'an ability in its pool, no pool');
  });

  test("a child category lists its parent's abilities of its TYPE, shown ones, by name", () {
    final f = fighter();
    expect(names(f.abilitiesForCategory(cat('Fighter Feat'))), ['Power Attack'],
        reason: 'TYPE:Fighter; Secret Strike is VISIBLE:NO');
    expect(names(f.abilitiesForCategory(cat('FEAT'))), ['Aardvark Style', 'Alertness', 'Armor Proficiency (Heavy)',
        'Armor Proficiency (Light)', 'Armor Proficiency (Medium)', 'Flurry', 'Improved Critical', 'Power Attack'],
        reason: 'sorted by name, not in load order');
  });

  test('chosen in the Fighter Feat pool: a FEAT taken in that pool, not from the feat pool', () {
    final f = fighter();
    final feats = f.remainingFeatSelections();
    f.addAbilityInPool(cat('Fighter Feat'), 'Power Attack');
    expect(f.selectedInPool(cat('Fighter Feat')), [('FEAT', 'Power Attack')]);
    expect(f.selectedInPool(cat('FEAT')), isEmpty);
    expect(f.remainingAbilitySelections(cat('Fighter Feat')), 0);
    expect(f.remainingFeatSelections(), feats, reason: 'the feat pool is not spent');
    expect(f.hasAbilityInPool(cat('Fighter Feat')), isTrue);
    f.addAbilityInPool(cat('FEAT'), 'Alertness');
    expect(f.selectedInPool(cat('FEAT')), [('FEAT', 'Alertness')]);
    expect(f.remainingFeatSelections(), feats - 1);
  });

  test('qualification as Java (isQualified: every PRE): no armour proficiency, no Medium or Heavy', () {
    Ability ab(String k) => ds.findAbility('FEAT', k)!;
    final c = load()..setRace(ds.findRace('Human')!);
    expect(c.isQualifiedForAbility(ab('Armor Proficiency (Light)')), isTrue);
    expect(c.isQualifiedForAbility(ab('Armor Proficiency (Medium)')), isFalse, reason: 'was offered before');
    expect(c.isQualifiedForAbility(ab('Armor Proficiency (Heavy)')), isFalse);
    c.addAbilityInPool(cat('FEAT'), 'Armor Proficiency (Light)');
    expect(c.isQualifiedForAbility(ab('Armor Proficiency (Medium)')), isTrue, reason: 'PREABILITY: Light taken');
    expect(c.isQualifiedForAbility(ab('Armor Proficiency (Heavy)')), isFalse);
    expect(fighter().isQualifiedForAbility(ab('Armor Proficiency (Heavy)')), isTrue,
        reason: 'AUTO:ARMORPROF|ARMORTYPE=Medium provides TYPE.Medium');
    final brute = load()
      ..setRace(ds.findRace('Human')!)
      ..addCharacterLevels([ds.findClass('Brute')!]);
    expect(brute.isQualifiedForAbility(ab('Armor Proficiency (Medium)')), isFalse,
        reason: 'ARMORTYPE=Heavy does not provide TYPE.Light');
    expect(brute.isQualifiedForAbility(ab('Armor Proficiency (Heavy)')), isFalse);
    // PREARMORTYPE (armour worn) and PREITEM are not proficiency PREs: they
    // still pass, as before FP-158 (Java's worn-armour test is not ported).
    // Judged as PREPROFWITHARMOR, Pathfinder's Heavy Armor Grants Gauntlet
    // changed on three compat sheets.
    Ability sa(String k) => ds.findAbility('Special Ability', k)!;
    expect(c.isQualifiedForAbility(sa('Plate Gauntlet')), isTrue);
    expect(c.isQualifiedForAbility(sa('Rope Trick')), isTrue);
  });

  test('PRETOTALAB as Java (app check F1): base attack bonus at least the value', () {
    Ability ab(String k) => ds.findAbility('FEAT', k)!;
    Ability sa(String k) => ds.findAbility('Special Ability', k)!;
    final f = fighter(); // BAB +1
    expect(f.isQualifiedForAbility(ab('Improved Critical')), isFalse, reason: 'PRETOTALAB:8; was offered at Fighter 1');
    expect(f.isQualifiedForAbility(sa('Swing')), isTrue, reason: 'PRETOTALAB:1');
    final c = load()..setRace(ds.findRace('Human')!); // BAB 0
    expect(c.isQualifiedForAbility(sa('Swing')), isFalse);
    expect(const ParsedPrereq(type: 'PRETOTALAB', raw: '8').displayText(), 'Base Attack at least 8');
    expect(const ParsedPrereq(type: 'PREVARGTEQ', raw: 'X,2').displayText(), 'PREVARGTEQ:X,2');
  });

  testWidgets('the Feats tab greys a feat the character does not qualify for (every PRE, as Java)', (tester) async {
    final c = load()..setRace(ds.findRace('Human')!);
    tester.view.physicalSize = const Size(1600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    loadedDataSet.value = ds;
    currentCharacter.value = c;
    addTearDown(() {
      currentCharacter.value = null;
      loadedDataSet.value = null;
    });
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: AbilitiesInfoTab())));
    await tester.pump();
    Color? colour(String t) => tester.widget<Text>(find.text(t)).style?.color;
    expect(colour('Armor Proficiency (Light)'), isNull);
    expect(colour('Armor Proficiency (Heavy)'), Colors.grey.shade500,
        reason: 'PREPROFWITHARMOR: no armour proficiency yet; was offered before');
    expect(colour('Improved Critical'), Colors.grey.shade500, reason: 'PRETOTALAB:8 (app check F1)');
    // The details pane: Java's requirement text, and no data file path.
    await tester.tap(find.text('Improved Critical'));
    await tester.pump();
    expect(find.text('Base Attack at least 8'), findsOneWidget);
    expect(find.textContaining('file:'), findsNothing, reason: 'the pane printed the .lst path');
  });

  testWidgets("the Feats tab: a tab per display location, the pool table, a category's own list", (tester) async {
    final f = fighter();
    tester.view.physicalSize = const Size(1600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    loadedDataSet.value = ds;
    currentCharacter.value = f;
    addTearDown(() {
      currentCharacter.value = null;
      loadedDataSet.value = null;
    });
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: AbilitiesInfoTab())));
    await tester.pump();
    expect([for (final t in tester.widgetList<Tab>(find.byType(Tab))) t.text], ['Feats', 'Class Features', 'Misc', 'Salient Divine Abilities'],
        reason: "Java's AbilityTabsModel: the active categories' locations, in order");
    Finder inTable(String t) => find.descendant(of: find.byType(Table), matching: find.text(t));
    expect(inTable('Feat'), findsOneWidget);
    expect(inTable('Fighter Feat'), findsOneWidget);
    expect(inTable('Monk Feat'), findsNothing);
    expect(find.text('Power Attack'), findsOneWidget);
    expect(find.text('Alertness'), findsOneWidget, reason: 'the FEAT list first');
    await tester.tap(inTable('Fighter Feat'));
    await tester.pump();
    expect(find.text('Alertness'), findsNothing, reason: 'Fighter Feat: TYPE Fighter only');
    expect(find.text('Power Attack'), findsOneWidget);
    await tester.tap(find.descendant(
        of: find.widgetWithText(ListTile, 'Power Attack'), matching: find.byIcon(Icons.add)));
    await tester.pump();
    expect(f.selectedInPool(cat('Fighter Feat')), [('FEAT', 'Power Attack')]);
  });
}
