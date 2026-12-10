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

// FP-53: a character keeps its own campaign list when its sources are
// missing or only partly loaded, and the user is told. Campaigns are matched
// as Java matches them: by KEY.
//
// Tiny campaigns are built from LST text in a temp folder; the real
// characters folder is never touched.
import 'dart:io';

import 'package:flutter_pcgen/src/app_identity.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/core/system/migration_rule.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/pc_gen_frame.dart';
import 'package:flutter_pcgen/src/gui2/ui_context.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/io/migration/source_migration.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/migration_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/system/campaign_match.dart';
import 'package:flutter_pcgen/src/system/character_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _mode = 'FP53';

void main() {
  late Directory tmp;
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('fp53_');
    datasetRegistry.clear();
    datasetRegistryCampaigns.clear();
    lastLoadedDataSet = null;
    currentCharacter.value = null;
    loadedDataSet.value = null;
  });
  tearDown(() {
    currentCharacter.value = null;
    loadedDataSet.value = null;
    lastLoadedDataSet = null;
    datasetRegistry.clear();
    datasetRegistryCampaigns.clear();
    tmp.deleteSync(recursive: true);
  });

  /// A campaign keyed [key] (display name [name]) of [modes], whose one class
  /// file gives class [cls].
  Campaign campaign(String key, {String? name, List<String> modes = const [_mode], String cls = 'Warrior',
      bool loadProblem = false}) {
    final f = File(p.join(tmp.path, '${key.replaceAll(RegExp(r'\W'), '_')}.lst'))
      ..writeAsStringSync('CLASS:$cls\tHD:8\tTYPE:Base.PC\tBONUS:COMBAT|BASEAB|3|TYPE=Base');
    final c = Campaign()
      ..setName(name ?? key)
      ..setKeyName(key);
    for (final m in modes) {
      c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), m);
    }
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_CLASS'),
        CampaignSourceEntry(c, f.uri.toString()));
    if (loadProblem) {
      // A .MOD of a race that does not exist: the load reports it (FP-57).
      final r = File(p.join(tmp.path, '${key.replaceAll(RegExp(r'\W'), '_')}-races.lst'))
        ..writeAsStringSync('Human\tSIZE:M\nNobody.MOD\tSIZE:S');
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_RACE'),
          CampaignSourceEntry(c, r.uri.toString()));
    }
    return c;
  }

  Future<DataSet> load(List<Campaign> cs) async {
    final loader = SourceFileLoader(_QuietDelegate(), cs, _mode);
    await loader.run();
    return loader.getDataSetFacade()!;
  }

  CharacterFacadeImpl character(List<String> campaigns, DataSet? ds) {
    final c = CharacterFacadeImpl({
      'name': 'Mona',
      'gameMode': _mode,
      'classLevels': [{'classKey': 'Warrior'}],
      'campaignNames': campaigns,
    });
    if (ds != null) c.restoreFromDataset(ds);
    return c;
  }

  List<String> campaignLines(String pcg) => RegExp(r'^CAMPAIGN:(.*)$', multiLine: true)
      .allMatches(pcg)
      .expand((m) => m.group(1)!.split('|CAMPAIGN:'))
      .toList();

  // FP-58: a file with missing sources asks before it is loaded, so the open
  // flow waits on that question. These start it, answer, and let it finish.
  Future<({Future<void> done})> startOpen(WidgetTester tester, PCGenFrameState frame,
      String path, Map<String, String> header) async {
    late Future<void> open;
    await tester.runAsync(() async {
      open = frame.openCharacterForTest(path, header);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    return (done: open);
  }

  Future<void> answer(WidgetTester tester, ({Future<void> done}) open, String button) async {
    await tester.tap(find.descendant(
        of: find.byKey(const Key('missing_sources_dialog')), matching: find.text(button)));
    await tester.pump();
    // A time limit, so a question that was never answered fails the test
    // instead of hanging it.
    await tester.runAsync(() => open.done.timeout(const Duration(seconds: 30)));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500)); // close animations
  }

  group('matching a file\'s CAMPAIGN lines, as Java (by KEY)', () {
    test('two campaigns with the display name "Core Rulebook": the key decides', () {
      final pf1 = campaign('Core Rulebook', modes: ['Pathfinder']);
      final pf2 = campaign('PF2 - Core Rulebook', name: 'Core Rulebook', modes: ['Pathfinder_2']);
      // PF2 first in the list: the old match (display name or key, first)
      // took it.
      final m = matchFileCampaigns(['Core Rulebook'], 'Pathfinder', [pf2, pf1]);
      expect(m.found, [pf1]);
      expect(m.missing, isEmpty);
      expect(matchFileCampaigns(['PF2 - Core Rulebook'], 'Pathfinder_2', [pf2, pf1]).found, [pf2]);
      expect(matchFileCampaigns(['core rulebook'], 'Pathfinder', [pf2, pf1]).found, [pf1],
          reason: 'keys are matched ignoring case, as Java');
    });

    test("the port's older saves (display names): only one in the file's game mode", () {
      final rsrd = campaign('3.5 RSRD', name: 'Dungeons & Dragons Revised (v.3.5) System Reference Document', modes: ['35e']);
      expect(matchFileCampaigns([rsrd.getDisplayName()], '35e', [rsrd]).found, [rsrd]);
      expect(matchFileCampaigns([rsrd.getDisplayName()], 'Pathfinder', [rsrd]).missing,
          [rsrd.getDisplayName()], reason: 'another game mode: not by display name');
      final twin = campaign('Other', name: rsrd.getDisplayName(), modes: ['35e']);
      expect(matchFileCampaigns([rsrd.getDisplayName()], '35e', [rsrd, twin]).missing,
          [rsrd.getDisplayName()], reason: 'two with that name: neither');
    });

    test('Pathfinder: a file\'s GAMEMODE (the key, Pathfinder_RPG) matches '
        'campaigns of GAMEMODE:Pathfinder (the name), as pcgGameMode (ac-check 1)', () {
      SystemCollections.addToGameModeList(GameMode('Pathfinder')..setGameModeKey('Pathfinder_RPG'));
      addTearDown(SystemCollections.clearGameModeList);
      final crb = campaign('Paizo - Core Rulebook', name: 'Pathfinder RPG Core Rulebook', modes: ['Pathfinder']);
      final other = campaign('Other CRB', name: 'Pathfinder RPG Core Rulebook', modes: ['35e']);
      // An older port save named it by display name; its game mode is the key.
      final m = matchFileCampaigns(['Pathfinder RPG Core Rulebook'], 'Pathfinder_RPG', [other, crb]);
      expect(m.found, [crb]);
      expect(m.missing, isEmpty);
      // And by the game mode's name too.
      expect(matchFileCampaigns(['Pathfinder RPG Core Rulebook'], 'Pathfinder', [other, crb]).found, [crb]);
      // A key always matches, whatever the game mode.
      expect(matchFileCampaigns(['paizo - core rulebook'], 'Pathfinder_RPG', [other, crb]).found, [crb]);
    });

    test('an old Java key is migrated by the game mode\'s SOURCE rules for the '
        'file\'s version, as PCGVer2Parser (ac-check 3)', () {
      SystemCollections.addToGameModeList(GameMode('Pathfinder')..setGameModeKey('Pathfinder_RPG'));
      addTearDown(SystemCollections.clearGameModeList);
      addTearDown(SystemCollections.clearMigrationRuleMap);
      // A real line of Pathfinder's migration.lst, read by the loader.
      final loader = MigrationLoader()..setGameMode('Pathfinder');
      loader.parseLine(null, "SOURCE:PF - Demon Hunter's Handbook\t\t\t\t\t\tMAXVER:6.07.05\tNEWKEY:Demon Hunter's Handbook",
          Uri.parse('file:///migration.lst'));
      final rules = SystemCollections.getUnmodifiableMigrationRuleList('Pathfinder');
      expect(rules.single.objectType, ObjectType.source);

      final dhh = campaign("Demon Hunter's Handbook", modes: ['Pathfinder']);
      final old = "PF - Demon Hunter's Handbook";
      // Written by 6.06.00 (before MAXVER): found under its new key.
      var m = matchFileCampaigns([old], 'Pathfinder_RPG', [dhh], pcgVersion: [6, 6, 0]);
      expect(m.found, [dhh]);
      // No VERSION line: 0.0.0 in Java, so the rule applies.
      expect(matchFileCampaigns([old], 'Pathfinder_RPG', [dhh]).found, [dhh]);
      // Written after MAXVER: the old key is not migrated, and is missing.
      m = matchFileCampaigns([old], 'Pathfinder_RPG', [dhh], pcgVersion: [6, 8, 0]);
      expect(m.found, isEmpty);
      expect(m.missing, [old]);
      // The rule is the game mode's: another game mode's file is not migrated.
      expect(SourceMigration.getNewSourceKey(old, [6, 6, 0], '35e'), old);
      expect(SourceMigration.getNewSourceKey(old.toUpperCase(), [6, 6, 0], 'Pathfinder_RPG'),
          "Demon Hunter's Handbook");
      // The frame takes the file's version from its header.
      expect(PCGCharacterIO.peekHeader('PCGVERSION:2.0\nVERSION:6.06.00\nGAMEMODE:Pathfinder_RPG\n')['pcgenVersion'],
          '6.06.00');
    });

    test('names not installed are reported as missing, as the file has them', () {
      final a = campaign('Campaign A');
      final m = matchFileCampaigns(['Campaign A', 'Auditor Imaginary Sourcebook'], _mode, [a]);
      expect(m.found, [a]);
      expect(m.missing, ['Auditor Imaginary Sourcebook']);
    });
  });

  group('saving keeps the character\'s own campaigns', () {
    test('a file naming a missing source saves the same CAMPAIGN lines (partial load)', () async {
      final a = campaign('Campaign A');
      final ds = await load([a]);
      final mona = character(['Campaign A', 'Missing Book'], ds);
      expect(campaignLines(CharacterFileIO.saveText(mona)), ['Campaign A', 'Missing Book']);
    });

    test('a fallback loaded in place of the file\'s source is not saved as its own', () async {
      final fallback = campaign('Fallback RSRD');
      final ds = await load([fallback]);
      final mona = character(['Auditor Imaginary Sourcebook'], ds);
      final saved = CharacterFileIO.saveText(mona);
      expect(campaignLines(saved), ['Auditor Imaginary Sourcebook']);
      expect(saved, isNot(contains('Fallback RSRD')));
    });

    test('a loaded campaign named by its display name is written by its key', () async {
      final rsrd = campaign('3.5 RSRD', name: 'D&D Revised SRD');
      final ds = await load([rsrd]);
      final t = character(['D&D Revised SRD'], ds);
      expect(campaignLines(CharacterFileIO.saveText(t)), ['3.5 RSRD']);
    });

    test('a new character (no campaigns) takes its data set\'s', () async {
      final ds = await load([campaign('Campaign A'), campaign('Campaign B', cls: 'Mage')]);
      expect(campaignLines(CharacterFileIO.saveText(character([], ds))), ['Campaign A', 'Campaign B']);
    });

    test('only an explicit change of sources changes them: adding a source', () async {
      final a = campaign('Campaign A');
      final b = campaign('Campaign B', cls: 'Mage');
      final mona = character(['Campaign A'], await load([a]));
      expect(campaignLines(CharacterFileIO.saveText(mona)), ['Campaign A']);
      mona.useSources(await load([a, b]));
      expect(campaignLines(CharacterFileIO.saveText(mona)), ['Campaign A', 'Campaign B']);
      expect(mona.getBABInt(), 3, reason: 'rebuilt with the new data set');
    });
  });

  testWidgets('opening a file whose source is missing: the user is asked first '
      '(FP-58), and after Open anyway it saves its own CAMPAIGN line, not the '
      'fallback (auditor FP-47)', (tester) async {
    final fallback = campaign('Fallback RSRD');
    final a = campaign('Campaign A');
    Globals.addCampaign(fallback);
    Globals.addCampaign(a);
    late File imaginary, partial;
    await tester.runAsync(() async {
      final base = CharacterFileIO.saveText(character(['X'], await load([a])));
      imaginary = File(p.join(tmp.path, 'Imaginary.pcgft'))
        ..writeAsStringSync(base.replaceFirst(RegExp(r'^CAMPAIGN:.*$', multiLine: true),
            'CAMPAIGN:Auditor Imaginary Sourcebook'));
      partial = File(p.join(tmp.path, 'Partial.pcgft'))
        ..writeAsStringSync(base.replaceFirst(RegExp(r'^CAMPAIGN:.*$', multiLine: true),
            'CAMPAIGN:Campaign A|CAMPAIGN:Missing Book'));
    });
    CharacterManager.getCharacters().clearContents();
    addTearDown(() => CharacterManager.getCharacters().clearContents());
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey<PCGenFrameState>();
    await tester.pumpWidget(MaterialApp(home: PCGenFrame(UIContext(), key: key)));
    final frame = key.currentState!;
    // The start list opens 300 ms after start; close it, as picking a
    // character there does, so it does not cover the question.
    await tester.pump(const Duration(milliseconds: 400));
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pump(const Duration(milliseconds: 500));

    // None of its sources installed: asked before loading; Open anyway
    // loads a fallback.
    var open = await startOpen(tester, frame, imaginary.path,
        {'gameMode': _mode, 'campaigns': 'Auditor Imaginary Sourcebook'});
    expect(currentCharacter.value, isNull, reason: 'asked before anything is opened');
    expect(find.byKey(const Key('loading_sources_box')), findsNothing);
    expect(find.byKey(const Key('missing_sources_dialog')), findsOneWidget);
    expect(find.textContaining('Auditor Imaginary Sourcebook'), findsOneWidget);
    expect(find.textContaining('"Fallback RSRD" instead'), findsOneWidget);
    await answer(tester, open, 'Open anyway');
    final c1 = currentCharacter.value as CharacterFacadeImpl;
    expect(campaignLines(CharacterFileIO.saveText(c1)), ['Auditor Imaginary Sourcebook']);
    expect(find.byKey(const Key('missing_sources_dialog')), findsNothing);
    expect(find.byType(AlertDialog), findsNothing, reason: 'nothing is left open (FP-57)');

    // One of two installed: asked, and after Open anyway both are kept.
    open = await startOpen(tester, frame, partial.path,
        {'gameMode': _mode, 'campaigns': 'Campaign A|Missing Book'});
    expect(find.byKey(const Key('missing_sources_dialog')), findsOneWidget);
    expect(find.textContaining('Missing Book'), findsOneWidget);
    expect(find.textContaining('installed: Campaign A'), findsOneWidget);
    await answer(tester, open, 'Open anyway');
    final c2 = currentCharacter.value as CharacterFacadeImpl;
    expect(c2, isNot(same(c1)));
    expect(campaignLines(CharacterFileIO.saveText(c2)), ['Campaign A', 'Missing Book']);
    expect(find.byType(AlertDialog), findsNothing);
    await tester.pump(const Duration(seconds: 1)); // the frame's start-up timer
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('FP-57: a missing source and a fallback whose load reports a '
      'problem: asked first (FP-58); after Open anyway the loading box closes, '
      'the error shows, and OK closes it',
      (tester) async {
    // Its own game mode, so the fallback is this campaign and not one an
    // earlier test added to Globals.
    final fallback = campaign('Problem RSRD', modes: [_mode, 'FP57'], loadProblem: true);
    Globals.addCampaign(fallback);
    late File imaginary;
    await tester.runAsync(() async {
      final base = CharacterFileIO.saveText(character(['X'], await load([fallback])));
      imaginary = File(p.join(tmp.path, 'Imaginary.pcgft'))
        ..writeAsStringSync(base.replaceFirst(RegExp(r'^CAMPAIGN:.*$', multiLine: true),
            'CAMPAIGN:Auditor Imaginary Sourcebook'));
    });
    CharacterManager.getCharacters().clearContents();
    addTearDown(() => CharacterManager.getCharacters().clearContents());
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey<PCGenFrameState>();
    await tester.pumpWidget(MaterialApp(home: PCGenFrame(UIContext(), key: key)));
    final frame = key.currentState!;
    // The start list opens 300 ms after start; picking a character there
    // closes it, then runs the open flow.
    await tester.pump(const Duration(milliseconds: 400));
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pump(const Duration(milliseconds: 500));

    final open = await startOpen(tester, frame, imaginary.path,
        {'gameMode': 'FP57', 'campaigns': 'Auditor Imaginary Sourcebook'});
    final box = find.byKey(const Key('loading_sources_box'));
    final missing = find.byKey(const Key('missing_sources_dialog'));
    final error = find.widgetWithText(AlertDialog, appDisplayName);
    expect(missing, findsOneWidget);
    await answer(tester, open, 'Open anyway');

    expect(box, findsNothing, reason: 'the loading box closes');
    expect(missing, findsNothing);
    expect(error, findsOneWidget);
    expect(find.descendant(of: error, matching: find.textContaining('Nobody')), findsOneWidget);
    expect(find.descendant(of: error, matching: find.textContaining('.MOD skipped')), findsOneWidget);
    expect((currentCharacter.value as CharacterFacadeImpl).getBABInt(), 3);
    await tester.tap(find.descendant(of: error, matching: find.text('OK')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500)); // the close animation
    expect(find.byType(AlertDialog), findsNothing, reason: 'nothing is left open');
    expect(find.byType(PCGenFrame), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the frame caches loaded sources by KEY: a second file of the '
      'same campaign reuses the data set (ac-check 2)', (tester) async {
    // Key and display name differ, so a cache by display name would miss.
    final k = campaign('Key K', name: 'Display K');
    Globals.addCampaign(k);
    late File first, second;
    await tester.runAsync(() async {
      final base = CharacterFileIO.saveText(character(['Key K'], await load([k])));
      first = File(p.join(tmp.path, 'First.pcgft'))..writeAsStringSync(base);
      second = File(p.join(tmp.path, 'Second.pcgft'))..writeAsStringSync(base);
    });
    CharacterManager.getCharacters().clearContents();
    addTearDown(() => CharacterManager.getCharacters().clearContents());
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey<PCGenFrameState>();
    await tester.pumpWidget(MaterialApp(home: PCGenFrame(UIContext(), key: key)));
    final frame = key.currentState!;
    await tester.pump(const Duration(milliseconds: 400));
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pump(const Duration(milliseconds: 500));

    await tester.runAsync(() => frame.openCharacterForTest(first.path, {'gameMode': _mode, 'campaigns': 'Key K'}));
    await tester.pump(const Duration(milliseconds: 500));
    final a = (currentCharacter.value as CharacterFacadeImpl).dataSet;
    expect(a, isNotNull);
    expect(datasetRegistryCampaigns[_mode.toLowerCase()], {'key k'}, reason: 'registered by key');

    await tester.runAsync(() => frame.openCharacterForTest(second.path, {'gameMode': _mode, 'campaigns': 'Key K'}));
    await tester.pump(const Duration(milliseconds: 500));
    final b = (currentCharacter.value as CharacterFacadeImpl).dataSet;
    expect(identical(a, b), isTrue, reason: 'the cached set is reused, not loaded again');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('FP-211 R1: after a load the window title names the loaded sources, '
      'as Java updateTitle (PCGenFrame 1312-1352, 1868)', (tester) async {
    SystemCollections.addToGameModeList(GameMode(_mode));
    addTearDown(SystemCollections.clearGameModeList);
    final k = campaign('Key T', name: 'Display T');
    Globals.addCampaign(k);
    late File file;
    await tester.runAsync(() async {
      final base = CharacterFileIO.saveText(character(['Key T'], await load([k])));
      file = File(p.join(tmp.path, 'Titled — a character file with a long name, as users give them, to fill the title bar.pcgft'))..writeAsStringSync(base);
    });
    CharacterManager.getCharacters().clearContents();
    addTearDown(() => CharacterManager.getCharacters().clearContents());
    // FP-211 R3: Java's default frame; the long title must not overflow.
    tester.view.physicalSize = const Size(1060, 725);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey<PCGenFrameState>();
    final ui = UIContext();
    await tester.pumpWidget(MaterialApp(home: PCGenFrame(ui, key: key)));
    final frame = key.currentState!;
    await tester.pump(const Duration(milliseconds: 400));
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pump(const Duration(milliseconds: 500));
    expect(ui.getCurrentSourceSelectionRef().get(), isNull);

    await tester.runAsync(() => frame.openCharacterForTest(file.path, {'gameMode': _mode, 'campaigns': 'Key T'}));
    await tester.pump(const Duration(milliseconds: 500));
    final sel = ui.getCurrentSourceSelectionRef().get();
    expect(sel, isNotNull, reason: 'the loaded sources are the current selection');
    expect(sel!.getCampaigns().map((c) => c.getKeyName()), ['Key T']);
    expect(sel.toString(), '$_mode Mode', reason: 'in_source_gamemode, as Java FacadeFactory 410-413');
    expect(find.textContaining('to fill the title bar.pcgft - $_mode Mode - '), findsOneWidget);
    expect(tester.renderObject<RenderParagraph>(find.byKey(const Key('frame_title'))).didExceedMaxLines, isTrue,
        reason: 'the long title is cut with an ellipsis');

    frame.unloadSources();
    await tester.pump();
    expect(find.textContaining('$_mode Mode'), findsNothing, reason: 'no sources, none in the title');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('FP-211 R2: a tab switch to a character of another game mode shows '
      "that character's own sources in the title and the guide (review F1)", (tester) async {
    const modeB = '${_mode}B';
    SystemCollections.addToGameModeList(GameMode(_mode));
    SystemCollections.addToGameModeList(GameMode(modeB));
    addTearDown(SystemCollections.clearGameModeList);
    final ka = campaign('Key A');
    final kb = campaign('Key B', modes: [modeB]);
    Globals.addCampaign(ka);
    Globals.addCampaign(kb);
    late File fa, fb;
    await tester.runAsync(() async {
      final base = CharacterFileIO.saveText(character(['Key A'], await load([ka])));
      fa = File(p.join(tmp.path, 'A.pcgft'))..writeAsStringSync(base);
      final b = base.replaceAll('GAMEMODE:$_mode', 'GAMEMODE:$modeB').replaceAll('CAMPAIGN:Key A', 'CAMPAIGN:Key B');
      expect(b, contains('GAMEMODE:$modeB'));
      fb = File(p.join(tmp.path, 'B.pcgft'))..writeAsStringSync(b);
    });
    datasetRegistry.clear();
    datasetRegistryCampaigns.clear();
    lastLoadedDataSet = null;
    CharacterManager.getCharacters().clearContents();
    addTearDown(() => CharacterManager.getCharacters().clearContents());
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey<PCGenFrameState>();
    final ui = UIContext();
    await tester.pumpWidget(MaterialApp(home: PCGenFrame(ui, key: key)));
    final frame = key.currentState!;
    await tester.pump(const Duration(milliseconds: 400));
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pump(const Duration(milliseconds: 500));

    List<String> shown() => [
          ui.getCurrentSourceSelectionRef().get().toString(),
          ...ui.getCurrentSourceSelectionRef().get()!.getCampaigns().map((c) => c.getKeyName() as String),
        ];
    await tester.runAsync(() => frame.openCharacterForTest(fa.path, {'gameMode': _mode, 'campaigns': 'Key A'}));
    await tester.pump(const Duration(milliseconds: 500));
    final a = currentCharacter.value!;
    expect(shown(), ['$_mode Mode', 'Key A']);
    expect(find.textContaining('A.pcgft - $_mode Mode - '), findsOneWidget);

    await tester.runAsync(() => frame.openCharacterForTest(fb.path, {'gameMode': modeB, 'campaigns': 'Key B'}));
    await tester.pump(const Duration(milliseconds: 500));
    expect(shown(), ['$modeB Mode', 'Key B']);
    expect(find.textContaining('B.pcgft - $modeB Mode - '), findsOneWidget);

    // A's tab, tapped (FP-211 R3): the character switches when the tab
    // animation ends (TabController notifies again, indexIsChanging false).
    final labels = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_CharacterTabLabel');
    expect(labels, findsNWidgets(2));
    await tester.tap(find.descendant(of: labels.first, matching: find.byType(Text)).first);
    await tester.pump();
    expect(identical(currentCharacter.value, a), isFalse, reason: 'not yet: the tab is still animating');
    await tester.pump(const Duration(milliseconds: 500));
    expect(identical(currentCharacter.value, a), isTrue, reason: "the tap selects A's tab");
    expect(shown(), ['$_mode Mode', 'Key A'], reason: "A's own sources, not the last load's");
    expect(find.textContaining('A.pcgft - $_mode Mode - '), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets("the frame matches with the file's own VERSION: an old key is "
      'migrated for a file before MAXVER, and not for one after it (ac-check 3)',
      (tester) async {
    // A test rule: "Old Book" became "New Book" after PCGen 6.06.00.
    addTearDown(SystemCollections.clearMigrationRuleMap);
    MigrationLoader()
      ..setGameMode(_mode)
      ..parseLine(null, 'SOURCE:Old Book\tMAXVER:6.06.00\tNEWKEY:New Book',
          Uri.parse('file:///migration.lst'));
    final newBook = campaign('New Book');
    Globals.addCampaign(newBook);
    late File before, after;
    await tester.runAsync(() async {
      final base = CharacterFileIO.saveText(character(['X'], await load([newBook])))
          .replaceFirst(RegExp(r'^CAMPAIGN:.*$', multiLine: true), 'CAMPAIGN:Old Book');
      String withVersion(String v) =>
          base.replaceFirst(RegExp(r'^VERSION:.*$', multiLine: true), 'VERSION:$v');
      expect(RegExp(r'^VERSION:', multiLine: true).hasMatch(base), isTrue);
      before = File(p.join(tmp.path, 'Before.pcgft'))..writeAsStringSync(withVersion('6.04.00'));
      after = File(p.join(tmp.path, 'After.pcgft'))..writeAsStringSync(withVersion('6.08.00'));
    });
    CharacterManager.getCharacters().clearContents();
    addTearDown(() => CharacterManager.getCharacters().clearContents());
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey<PCGenFrameState>();
    await tester.pumpWidget(MaterialApp(home: PCGenFrame(UIContext(), key: key)));
    final frame = key.currentState!;
    await tester.pump(const Duration(milliseconds: 400));
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pump(const Duration(milliseconds: 500));
    final missing = find.byKey(const Key('missing_sources_dialog'));

    // Written by 6.04.00: the rule applies, New Book is loaded, nothing missing.
    final h1 = PCGCharacterIO.peekHeader(before.readAsStringSync());
    expect(h1['pcgenVersion'], '6.04.00');
    await tester.runAsync(() => frame.openCharacterForTest(before.path, h1));
    await tester.pump(const Duration(milliseconds: 500));
    expect(missing, findsNothing, reason: 'Old Book was found as New Book');
    final c1 = currentCharacter.value as CharacterFacadeImpl;
    expect(c1.dataSet?.campaigns.map((c) => c.getKeyName()), ['New Book']);

    // Written by 6.08.00: the rule does not apply, so Old Book is missing.
    // (Without the file's VERSION the frame would use 0.0.0 and migrate it.)
    final h2 = PCGCharacterIO.peekHeader(after.readAsStringSync());
    final open = await startOpen(tester, frame, after.path, h2);
    expect(missing, findsOneWidget, reason: "a 6.08.00 file's Old Book is not migrated");
    expect(find.descendant(of: missing, matching: find.textContaining('Old Book')), findsOneWidget);
    await answer(tester, open, 'Cancel');
    expect(missing, findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
