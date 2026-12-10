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

// FP-47: each open character keeps and uses its own game mode and data set.
// Opening, selecting or closing another character, or loading other
// sources, never changes what another character shows or saves.
//
// Two tiny data sets of two made-up game modes are built from LST text in a
// temp folder; the real characters folder is never touched.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/character_facade.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/facade/util/default_reference_facade.dart';
import 'package:flutter_pcgen/src/gui2/character_tabs.dart';
import 'package:flutter_pcgen/src/gui2/csheet/html_sheet_panel.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/gui2/pc_gen_frame.dart';
import 'package:flutter_pcgen/src/gui2/ui_context.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/system/character_manager.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

/// The parts of PCGenFrame that CharacterTabs uses, done as the frame does
/// them: setCharacter selects and calls showCharacter; closeCharacter
/// removes the character from CharacterManager.
class _Frame {
  final _ref = DefaultReferenceFacade<CharacterFacade>();
  DefaultReferenceFacade<CharacterFacade> getSelectedCharacterRef() => _ref;
  void setCharacter(CharacterFacade? c) {
    _ref.set(c);
    showCharacter(c);
  }
  bool closeCharacter(CharacterFacade? c) {
    if (c == null) return false;
    CharacterManager.removeCharacter(c);
    return true;
  }
}

void main() {
  late Directory tmp;
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('fp47_');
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

  /// A data set of game mode [mode] with one class [cls] whose class line
  /// gives BAB [bab], from a campaign keyed [campaign].
  Future<DataSet> dataSet(String mode, String campaign, String cls, int bab) async {
    final f = File(p.join(tmp.path, '$mode.lst'))
      ..writeAsStringSync('CLASS:$cls\tHD:8\tTYPE:Base.PC\tBONUS:COMBAT|BASEAB|$bab|TYPE=Base');
    final c = Campaign()
      ..setName(campaign)
      ..setKeyName(campaign);
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_CLASS'),
        CampaignSourceEntry(c, f.uri.toString()));
    final loader = SourceFileLoader(_QuietDelegate(), [c], mode);
    await loader.run();
    return loader.getDataSetFacade()!;
  }

  CharacterFacadeImpl character(String name, String mode, String cls, DataSet ds) =>
      CharacterFacadeImpl({
        'name': name,
        'gameMode': mode,
        'classLevels': [{'classKey': cls}],
      })..restoreFromDataset(ds);

  test('selecting a character shows its own data set; loading other sources '
      'or selecting another character never changes it', () async {
    final dsA = await dataSet('FP47A', 'Campaign A', 'Warrior A', 3);
    registerLoadedSources('FP47A', dsA, ['Campaign A']);
    expect(loadedDataSet.value, same(dsA), reason: 'no character yet: the sources just loaded');
    final a = character('Alice', 'FP47A', 'Warrior A', dsA);
    showCharacter(a);
    expect(loadedDataSet.value, same(dsA));
    expect(a.getBABInt(), 3);

    // Sources of another game mode are loaded for the next character: Alice
    // is still shown, with her own data.
    final dsB = await dataSet('FP47B', 'Campaign B', 'Warrior B', 5);
    registerLoadedSources('FP47B', dsB, ['Campaign B']);
    expect(loadedDataSet.value, same(dsA));
    expect(lastLoadedDataSet, same(dsB));

    final b = character('Bob', 'FP47B', 'Warrior B', dsB);
    showCharacter(b);
    expect(loadedDataSet.value, same(dsB));
    expect(dataSetFor(a), same(dsA), reason: 'Alice keeps her own while Bob is shown');
    expect(a.getBABInt(), 3);

    showCharacter(a);
    expect(loadedDataSet.value, same(dsA));
    expect(a.getBABInt(), 3);
    expect(b.getBABInt(), 5);

    // Closing Bob, then Alice.
    showCharacter(a);
    expect(loadedDataSet.value, same(dsA));
    showCharacter(null);
    expect(loadedDataSet.value, same(dsB), reason: 'none open: the sources loaded last');
  });

  test('a character whose game mode is not loaded shows no data set, never '
      'another character\'s', () async {
    final dsA = await dataSet('FP47A', 'Campaign A', 'Warrior A', 3);
    registerLoadedSources('FP47A', dsA, ['Campaign A']);
    final orphan = CharacterFacadeImpl({'name': 'O', 'gameMode': 'FP47Z'});
    showCharacter(orphan);
    expect(dataSetFor(orphan), isNull);
    expect(loadedDataSet.value, isNull);
  });

  test('saving a character while another game mode is shown writes its own '
      'game mode and campaigns, in a .pcgft file that reads back the same',
      () async {
    final dsA = await dataSet('FP47A', 'Campaign A', 'Warrior A', 3);
    registerLoadedSources('FP47A', dsA, ['Campaign A']);
    final a = character('Alice', 'FP47A', 'Warrior A', dsA);
    final dsB = await dataSet('FP47B', 'Campaign B', 'Warrior B', 5);
    registerLoadedSources('FP47B', dsB, ['Campaign B']);
    final b = character('Bob', 'FP47B', 'Warrior B', dsB);
    showCharacter(b);

    final textA = CharacterFileIO.saveText(a);
    expect(textA, contains('\nGAMEMODE:FP47A'));
    expect(textA, contains('CAMPAIGN:Campaign A'));
    expect(textA, isNot(contains('Campaign B')));
    expect(a.getGameMode(), 'FP47A', reason: 'saving does not move Alice to Bob\'s game mode');

    showCharacter(a);
    final textB = CharacterFileIO.saveText(b);
    expect(textB, contains('\nGAMEMODE:FP47B'));
    expect(textB, contains('CAMPAIGN:Campaign B'));
    expect(textB, isNot(contains('Campaign A')));

    // Saved as .pcgft and opened again with each one's own data set while
    // the other is shown.
    final fa = File(p.join(tmp.path, 'Alice.pcgft'))..writeAsStringSync(textA);
    showCharacter(b);
    final again = (await CharacterFileIO.load(fa.path, dataset: datasetRegistry['fp47a']))!;
    expect(dataSetFor(again), same(dsA));
    expect(again.getBABInt(), 3);
    expect(CharacterFileIO.saveText(again), contains('\nGAMEMODE:FP47A'));
  });

  test('a file whose sources are not loaded opens with no data set, not with '
      'the shown character\'s', () async {
    final dsA = await dataSet('FP47A', 'Campaign A', 'Warrior A', 3);
    registerLoadedSources('FP47A', dsA, ['Campaign A']);
    final a = character('Alice', 'FP47A', 'Warrior A', dsA);
    showCharacter(a);
    final text = CharacterFileIO.saveText(a).replaceAll('GAMEMODE:FP47A', 'GAMEMODE:FP47Z');
    final f = File(p.join(tmp.path, 'Zed.pcgft'))..writeAsStringSync(text);
    // As PCGenFrame._loadCharacterWithSources when no source was found.
    final z = (await CharacterFileIO.load(f.path,
        dataset: cachedDataSetForFile('FP47Z', ['Campaign A'], ['Campaign A'])))!;
    expect(dataSetFor(z), isNull);
    expect(z.getGameMode(), 'FP47Z');
    expect(CharacterFileIO.saveText(z), contains('\nGAMEMODE:FP47Z'));
  });

  test('the cached set opens a file only when it was built from exactly the '
      'file\'s campaigns (review F1)', () async {
    final dsA = await dataSet('FP47A', 'Campaign A', 'Warrior A', 3);
    registerLoadedSources('FP47A', dsA, ['Campaign A']);
    expect(cachedDataSetForFile('FP47A', ['Campaign A'], ['Campaign A']), same(dsA));
    expect(cachedDataSetForFile('fp47a', ['CAMPAIGN A'], ['campaign a']), same(dsA));
    expect(cachedDataSetForFile('FP47A', ['Missing Book'], []), isNull,
        reason: 'none of the file\'s campaigns is here');
    expect(cachedDataSetForFile('FP47A', ['Campaign A', 'Missing Book'], ['Campaign A']), isNull,
        reason: 'one is missing');
    expect(cachedDataSetForFile('FP47A', ['Campaign C'], ['Campaign C']), isNull,
        reason: 'the cached set has other campaigns');
    expect(cachedDataSetForFile('FP47A', [], []), same(dsA), reason: 'no CAMPAIGN line: as before');
    expect(cachedDataSetForFile('FP47B', ['Campaign A'], ['Campaign A']), isNull);
  });

  test('a file of the same game mode whose campaigns are missing opens with '
      'no data set and keeps its own campaigns, not the open character\'s '
      '(review F1)', () async {
    final dsA = await dataSet('FP47A', 'Campaign A', 'Warrior A', 3);
    registerLoadedSources('FP47A', dsA, ['Campaign A']);
    final a = character('Alice', 'FP47A', 'Warrior A', dsA);
    showCharacter(a);
    final text = CharacterFileIO.saveText(a)
        .replaceAll('CAMPAIGN:Campaign A', 'CAMPAIGN:Missing Book')
        .replaceAll('CHARACTERNAME:Alice', 'CHARACTERNAME:Mona');
    expect(text, contains('CAMPAIGN:Missing Book'));
    final f = File(p.join(tmp.path, 'Mona.pcgft'))..writeAsStringSync(text);
    // As PCGenFrame._loadCharacterWithSources: no cache hit, nothing found.
    final ds = cachedDataSetForFile('FP47A', ['Missing Book'], []);
    final mona = (await CharacterFileIO.load(f.path, dataset: ds))!;
    expect(dataSetFor(mona), isNull, reason: 'not Alice\'s set of the same game mode');
    final saved = CharacterFileIO.saveText(mona);
    expect(saved, contains('CAMPAIGN:Missing Book'));
    expect(saved, isNot(contains('CAMPAIGN:Campaign A')));
    expect(saved, contains('\nGAMEMODE:FP47A'));
  });

  test('a character with no data set of its own gets none from the registry, '
      'even of its own game mode (review F1)', () async {
    final dsA = await dataSet('FP47A', 'Campaign A', 'Warrior A', 3);
    registerLoadedSources('FP47A', dsA, ['Campaign A']);
    final bare = CharacterFacadeImpl({'name': 'Bare', 'gameMode': 'FP47A'});
    expect(dataSetFor(bare), isNull);
  });

  test('load does not take the shown data set unless asked (review N3)', () async {
    final dsA = await dataSet('FP47A', 'Campaign A', 'Warrior A', 3);
    registerLoadedSources('FP47A', dsA, ['Campaign A']);
    final a = character('Alice', 'FP47A', 'Warrior A', dsA);
    showCharacter(a);
    final f = File(p.join(tmp.path, 'Alice.pcgft'))..writeAsStringSync(CharacterFileIO.saveText(a));
    expect(dataSetFor((await CharacterFileIO.load(f.path))!), isNull);
    expect(dataSetFor((await CharacterFileIO.load(f.path, fallbackToShown: true))!), same(dsA));
  });

  testWidgets('closing the shown character shows the other one with its own '
      "data set, not the closed one's", (tester) async {
    late DataSet dsA, dsB;
    late CharacterFacadeImpl a, b;
    await tester.runAsync(() async {
      dsA = await dataSet('FP47A', 'Campaign A', 'Warrior A', 3);
      registerLoadedSources('FP47A', dsA, ['Campaign A']);
      dsB = await dataSet('FP47B', 'Campaign B', 'Warrior B', 5);
      registerLoadedSources('FP47B', dsB, ['Campaign B']);
      a = character('Alice', 'FP47A', 'Warrior A', dsA);
      b = character('Bob', 'FP47B', 'Warrior B', dsB);
    });
    CharacterManager.getCharacters().clearContents();
    addTearDown(() => CharacterManager.getCharacters().clearContents());
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final frame = _Frame();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: CharacterTabs(frame: frame))));
    // Open Alice, then Bob (shown), as the open flow does.
    CharacterManager.getCharacters().addElement(a);
    frame.setCharacter(a);
    CharacterManager.getCharacters().addElement(b);
    frame.setCharacter(b);
    await tester.pump();
    expect(loadedDataSet.value, same(dsB));

    // Close Bob with his tab's close button: Alice is shown, with her own set.
    final bobTab = find.ancestor(of: find.text('Bob'), matching: find.byType(Row)).first;
    await tester.tap(find.descendant(of: bobTab, matching: find.byIcon(Icons.close)));
    await tester.pump();
    expect(CharacterManager.getCharacters().getSize(), 1);
    expect(frame.getSelectedCharacterRef().get(), same(a));
    expect(currentCharacter.value, same(a));
    expect(loadedDataSet.value, same(dsA), reason: "Alice's own set, not closed Bob's");
    expect(a.getBABInt(), 3);

    // Close Alice too: nobody is shown, and the sources loaded last are.
    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();
    expect(currentCharacter.value, isNull);
    expect(loadedDataSet.value, same(dsB));
  });
  testWidgets("the app's open flow builds a file with the set of its own "
      "campaigns, and with none when they are missing, never with the open "
      "character's set of the same game mode (review F1)", (tester) async {
    late DataSet dsA;
    late CharacterFacadeImpl a;
    late File samFile, monaFile;
    await tester.runAsync(() async {
      dsA = await dataSet('FP47A', 'Campaign A', 'Warrior A', 3);
      registerLoadedSources('FP47A', dsA, ['Campaign A']);
      a = character('Alice', 'FP47A', 'Warrior A', dsA);
      final text = CharacterFileIO.saveText(a);
      samFile = File(p.join(tmp.path, 'Sam.pcgft'))
        ..writeAsStringSync(text.replaceAll('CHARACTERNAME:Alice', 'CHARACTERNAME:Sam'));
      monaFile = File(p.join(tmp.path, 'Mona.pcgft'))
        ..writeAsStringSync(text
            .replaceAll('CAMPAIGN:Campaign A', 'CAMPAIGN:Missing Book')
            .replaceAll('CHARACTERNAME:Alice', 'CHARACTERNAME:Mona'));
    });
    // Campaign A is installed (as the preloader finds it); Missing Book is not.
    Globals.addCampaign(Campaign()..setName('Campaign A')..setKeyName('Campaign A'));
    CharacterManager.getCharacters().clearContents();
    addTearDown(() => CharacterManager.getCharacters().clearContents());
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey<PCGenFrameState>();
    await tester.pumpWidget(MaterialApp(home: PCGenFrame(UIContext(), key: key)));
    final frame = key.currentState!;
    CharacterManager.getCharacters().addElement(a);
    frame.setCharacter(a);

    // Same campaigns: the cached set, which was built from them.
    await tester.runAsync(() => frame.openCharacterForTest(samFile.path,
        {'gameMode': 'FP47A', 'campaigns': 'Campaign A'}));
    final sam = currentCharacter.value as CharacterFacadeImpl;
    expect(sam.getNameRef().get(), 'Sam');
    expect(dataSetFor(sam), same(dsA));
    expect(sam.getBABInt(), 3);

    // Campaigns missing here: no set, not Alice's of the same game mode, and
    // the save keeps the file's own campaign. Since FP-58 the open flow asks
    // first; "Open anyway" is this case. The start list (opened 300 ms after
    // start) is closed first, so it does not cover the question.
    await tester.pump(const Duration(milliseconds: 400));
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pump(const Duration(milliseconds: 500));
    late Future<void> open;
    await tester.runAsync(() async {
      open = frame.openCharacterForTest(monaFile.path,
          {'gameMode': 'FP47A', 'campaigns': 'Missing Book'});
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final question = find.byKey(const Key('missing_sources_dialog'));
    expect(question, findsOneWidget);
    await tester.tap(find.descendant(of: question, matching: find.text('Open anyway')));
    await tester.pump();
    await tester.runAsync(() => open.timeout(const Duration(seconds: 30)));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    final mona = currentCharacter.value as CharacterFacadeImpl;
    expect(mona.getNameRef().get(), 'Mona');
    expect(dataSetFor(mona), isNull);
    expect(loadedDataSet.value, isNull);
    expect(CharacterFileIO.saveText(mona), contains('CAMPAIGN:Missing Book'));
    expect(dataSetFor(a), same(dsA), reason: 'Alice keeps her own');

    // Let the frame's start-up dialog timer run out, then leave.
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets("the HTML sheet renders with the shown character's own set, "
      'not the global one', (tester) async {
    late DataSet dsA, dsX;
    late CharacterFacadeImpl a;
    final preview = Directory(p.join(tmp.path, 'preview'))..createSync();
    File(p.join(preview.path, 'probe.htm.ftl'))
        .writeAsStringSync(r"<p>SKILLS=${pcstring('COUNT[SKILLS]')}</p>");
    await tester.runAsync(() async {
      dsA = await dataSet('FP47A', 'Campaign A', 'Warrior A', 3); // no skills
      // Another set, with two skills.
      final f = File(p.join(tmp.path, 'x_skills.lst'))
        ..writeAsStringSync('Climb\tKEYSTAT:STR\nListen\tKEYSTAT:WIS');
      final c = Campaign()..setName('Campaign X')..setKeyName('Campaign X');
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_SKILL'),
          CampaignSourceEntry(c, f.uri.toString()));
      final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP47X');
      await loader.run();
      dsX = loader.getDataSetFacade()!;
      a = character('Alice', 'FP47A', 'Warrior A', dsA);
    });
    expect(dsX.skills.length, 2);
    final settings = ConfigurationSettings.getInstance();
    settings.setProperty(ConfigurationSettings.previewDir, preview.path);
    addTearDown(() => settings.setProperty(ConfigurationSettings.previewDir, '@preview'));
    showCharacter(a);
    loadedDataSet.value = dsX; // the global holds another set
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: HtmlSheetPanel())));
    await tester.pump(const Duration(milliseconds: 10)); // the render's timer
    await tester.pump();
    expect(find.textContaining('SKILLS=0', findRichText: true), findsWidgets,
        reason: "Alice's own set has no skills");
    expect(find.textContaining('SKILLS=2', findRichText: true), findsNothing);
  });
}
