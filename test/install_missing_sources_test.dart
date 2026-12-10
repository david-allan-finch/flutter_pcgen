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

// FP-58 (David, Q19: "Open if there else give the option to install"): a
// character whose sources are not all installed asks before anything is
// loaded: Install sources... (Install Data, then check again), Open anyway
// (FP-53: with what is installed, its CAMPAIGN list kept), or Cancel
// (nothing opened). All installed: it opens with no question.
//
// Tiny campaigns are built from LST text in a temp folder. Install Data is
// replaced by PCGenFrameState.installSourcesForTest, which "installs" a
// campaign by adding it to the campaign list, as the rescan after Install
// Data would.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/pc_gen_frame.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_manager.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_packs_screen.dart';
import 'package:flutter_pcgen/src/gui2/ui_context.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/system/character_manager.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'installed_packs_found_test.dart' show buildPack;

const _mode = 'FP58';

void main() {
  late Directory tmp;
  final settings = ConfigurationSettings.getInstance();
  late String? pccBefore;
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('fp58_');
    // The rescan after Install sources... is the real one (FP-69): it reads
    // an empty temp @data and a temp packs folder, never the real ones.
    pccBefore = settings.getProperty(ConfigurationSettings.pccFilesDir);
    settings.setProperty(ConfigurationSettings.pccFilesDir,
        (Directory(p.join(tmp.path, 'app_data'))..createSync()).path);
    DataManager.baseDirForTest = p.join(tmp.path, 'documents', 'pcgen');
    ConfigurationSettings.setPackRoot(null);
    CharacterFileIO.charDirForTest = (Directory(p.join(tmp.path, 'characters'))
      ..createSync()).path;
    datasetRegistry.clear();
    datasetRegistryCampaigns.clear();
    lastLoadedDataSet = null;
    currentCharacter.value = null;
    loadedDataSet.value = null;
  });
  tearDown(() {
    PCGenFrameState.installSourcesForTest = null;
    DataPacksScreen.pickFileForTest = null;
    DataManager.baseDirForTest = null;
    ConfigurationSettings.setPackRoot(null);
    settings.setProperty(ConfigurationSettings.pccFilesDir, pccBefore ?? '@data');
    CharacterFileIO.charDirForTest = null;
    currentCharacter.value = null;
    loadedDataSet.value = null;
    lastLoadedDataSet = null;
    datasetRegistry.clear();
    datasetRegistryCampaigns.clear();
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // A header read begun under the fake clock can still hold a file.
      for (final e in tmp.listSync(recursive: true).reversed) {
        try {
          e.deleteSync();
        } on FileSystemException {/* still held */}
      }
    }
  });

  /// A campaign keyed [key] whose one class file gives class [cls].
  Campaign campaign(String key, {String cls = 'Warrior'}) {
    final f = File(p.join(tmp.path, '${key.replaceAll(RegExp(r'\W'), '_')}.lst'))
      ..writeAsStringSync('CLASS:$cls\tHD:8\tTYPE:Base.PC\tBONUS:COMBAT|BASEAB|3|TYPE=Base');
    final c = Campaign()
      ..setName(key)
      ..setKeyName(key);
    c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), _mode);
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_CLASS'),
        CampaignSourceEntry(c, f.uri.toString()));
    return c;
  }

  File characterFile(String name, List<String> campaigns, {String? dir}) {
    final c = CharacterFacadeImpl({
      'name': name,
      'gameMode': _mode,
      'classLevels': [{'classKey': 'Warrior'}],
      'campaignNames': campaigns,
    });
    return File(p.join(dir ?? tmp.path, '$name.pcgft'))
      ..writeAsStringSync(CharacterFileIO.saveText(c));
  }

  List<String> campaignLines(String pcg) => RegExp(r'^CAMPAIGN:(.*)$', multiLine: true)
      .allMatches(pcg)
      .expand((m) => m.group(1)!.split('|CAMPAIGN:'))
      .toList();

  Future<PCGenFrameState> pumpFrame(WidgetTester tester, {bool closeStartList = true}) async {
    CharacterManager.getCharacters().clearContents();
    addTearDown(() => CharacterManager.getCharacters().clearContents());
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey<PCGenFrameState>();
    await tester.pumpWidget(MaterialApp(home: PCGenFrame(UIContext(), key: key)));
    // The start list opens 300 ms after start.
    await tester.pump(const Duration(milliseconds: 400));
    if (closeStartList) {
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pump(const Duration(milliseconds: 500));
    }
    return key.currentState!;
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
  }

  /// Lets real file and load work run until [done], pumping frames.
  Future<void> pumpUntil(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 40 && !done(); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await settle(tester);
  }

  /// Starts the frame's open flow for [file]; it waits on the question.
  Future<({Future<void> done})> startOpen(WidgetTester tester, PCGenFrameState frame, File file) async {
    late Future<void> open;
    await tester.runAsync(() async {
      open = frame.openCharacterForTest(file.path, PCGCharacterIO.peekHeader(file.readAsStringSync()));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await settle(tester);
    return (done: open);
  }

  final question = find.byKey(const Key('missing_sources_dialog'));
  final box = find.byKey(const Key('loading_sources_box'));

  Future<void> answer(WidgetTester tester, ({Future<void> done}) open, String button) async {
    await tester.tap(find.descendant(of: question, matching: find.text(button)));
    await tester.pump();
    // A time limit, so an unanswered question fails instead of hanging.
    await tester.runAsync(() => open.done.timeout(const Duration(seconds: 30)));
    await settle(tester);
  }

  testWidgets('all sources installed: it opens, with no question', (tester) async {
    Globals.addCampaign(campaign('All Here A'));
    final file = characterFile('Ada', ['All Here A']);
    final frame = await pumpFrame(tester);

    await tester.runAsync(() => frame.openCharacterForTest(
        file.path, PCGCharacterIO.peekHeader(file.readAsStringSync())));
    await settle(tester);
    expect(question, findsNothing);
    final c = currentCharacter.value as CharacterFacadeImpl;
    expect(c.getNameRef().get(), 'Ada');
    expect(c.dataSet?.campaigns.map((x) => x.getKeyName()), ['All Here A']);
    expect(find.byType(AlertDialog), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a source missing: asked before loading; Open anyway opens it '
      'with what is installed and keeps its CAMPAIGN list (FP-53)', (tester) async {
    Globals.addCampaign(campaign('Anyway A'));
    final file = characterFile('Bea', ['Anyway A', 'Anyway Missing']);
    final frame = await pumpFrame(tester);

    final open = await startOpen(tester, frame, file);
    expect(question, findsOneWidget);
    expect(currentCharacter.value, isNull, reason: 'nothing is opened before the answer');
    expect(box, findsNothing, reason: 'nothing is loaded before the answer');
    expect(find.descendant(of: question, matching: find.textContaining('Bea uses sources')), findsOneWidget);
    expect(find.descendant(of: question, matching: find.textContaining('Anyway Missing')), findsOneWidget);
    expect(find.descendant(of: question, matching: find.textContaining('installed: Anyway A')), findsOneWidget);
    for (final b in ['Install sources...', 'Open anyway', 'Cancel']) {
      expect(find.descendant(of: question, matching: find.text(b)), findsOneWidget);
    }

    await answer(tester, open, 'Open anyway');
    final c = currentCharacter.value as CharacterFacadeImpl;
    expect(c.getNameRef().get(), 'Bea');
    expect(c.dataSet?.campaigns.map((x) => x.getKeyName()), ['Anyway A']);
    expect(campaignLines(CharacterFileIO.saveText(c)), ['Anyway A', 'Anyway Missing']);
    expect(find.byType(AlertDialog), findsNothing, reason: "FP-53's message after opening is gone");
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a source missing: Cancel opens nothing and loads nothing', (tester) async {
    Globals.addCampaign(campaign('Cancel A'));
    final file = characterFile('Cid', ['Cancel A', 'Cancel Missing']);
    final frame = await pumpFrame(tester);

    final open = await startOpen(tester, frame, file);
    expect(question, findsOneWidget);
    await answer(tester, open, 'Cancel');
    expect(question, findsNothing);
    expect(currentCharacter.value, isNull);
    expect(CharacterManager.getCharacters().getSize(), 0);
    expect(datasetRegistry, isEmpty, reason: 'no sources were loaded');
    expect(find.byType(AlertDialog), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a source missing: Install sources... goes to Install Data; when '
      'it is installed, the character opens with all its own sources', (tester) async {
    Globals.addCampaign(campaign('Install A'));
    final later = campaign('Install Later');
    var installs = 0;
    PCGenFrameState.installSourcesForTest = (_) async {
      installs++;
      Globals.addCampaign(later);
    };
    final file = characterFile('Dee', ['Install A', 'Install Later']);
    final frame = await pumpFrame(tester);

    final open = await startOpen(tester, frame, file);
    expect(find.descendant(of: question, matching: find.textContaining('Install Later')), findsOneWidget);
    await answer(tester, open, 'Install sources...');
    expect(installs, 1);
    expect(question, findsNothing, reason: 'checked again: nothing missing now');
    final c = currentCharacter.value as CharacterFacadeImpl;
    expect(c.getNameRef().get(), 'Dee');
    expect(c.dataSet?.campaigns.map((x) => x.getKeyName()), ['Install A', 'Install Later']);
    expect(campaignLines(CharacterFileIO.saveText(c)), ['Install A', 'Install Later']);
    expect(find.byType(AlertDialog), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Install sources... with a real pack file (FP-69): Install Data '
      'extracts it into the packs folder, the rescan finds it, and the '
      'character opens with it, with no restart', (tester) async {
    Globals.addCampaign(campaign('Pack A'));
    final pack = buildPack(tmp, 'fp69w', 'FP69 Pack Book', mode: _mode);
    PCGenFrameState.installSourcesForTest =
        (_) => DataManager().installFromFile(pack.path, onProgress: (_, _) {});
    final file = characterFile('Hal', ['Pack A', 'FP69 Pack Book']);
    final frame = await pumpFrame(tester);

    final open = await startOpen(tester, frame, file);
    expect(find.descendant(of: question, matching: find.textContaining('FP69 Pack Book')), findsOneWidget);
    await answer(tester, open, 'Install sources...');
    expect(question, findsNothing, reason: 'found by the rescan: not asked again');
    expect(File(p.join(tmp.path, 'documents', 'pcgen', 'data', 'fp69', 'fp69w.pcc')).existsSync(), isTrue);
    final c = currentCharacter.value as CharacterFacadeImpl;
    expect(c.getNameRef().get(), 'Hal');
    expect(c.dataSet?.campaigns.map((x) => x.getKeyName()), ['Pack A', 'FP69 Pack Book']);
    expect(campaignLines(CharacterFileIO.saveText(c)), ['Pack A', 'FP69 Pack Book']);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Install sources... end to end (FP-69 point 5): the real Install '
      'Data page installs a pack file, and when it is closed the real rescan '
      'finds it and the character opens', (tester) async {
    Globals.addCampaign(campaign('Real A'));
    final pack = buildPack(tmp, 'fp69r', 'FP69 Real Book', mode: _mode);
    DataPacksScreen.pickFileForTest = () async => pack.path;
    final file = characterFile('Max', ['Real A', 'FP69 Real Book']);
    final frame = await pumpFrame(tester);

    final open = await startOpen(tester, frame, file);
    expect(find.descendant(of: question, matching: find.textContaining('No pack on offer is known to hold')),
        findsOneWidget);
    await tester.tap(find.descendant(of: question, matching: find.text('Install sources...')));
    await pumpUntil(tester, () => find.byType(DataPacksScreen).evaluate().isNotEmpty &&
        find.byKey(const Key('install_from_file')).evaluate().isNotEmpty);
    await tester.tap(find.byKey(const Key('install_from_file')));
    await pumpUntil(tester, () => find.textContaining('Installed FP69 Real Book').evaluate().isNotEmpty);
    await tester.pageBack();
    await tester.pump();
    await tester.runAsync(() => open.done.timeout(const Duration(seconds: 30)));
    await settle(tester);

    expect(question, findsNothing, reason: 'the rescan found it');
    final c = currentCharacter.value as CharacterFacadeImpl;
    expect(c.getNameRef().get(), 'Max');
    expect(c.dataSet?.campaigns.map((x) => x.getKeyName()), ['Real A', 'FP69 Real Book']);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a file that cannot be read opens nothing, and says so to the '
      'start list (FP-69, delta review N5)', (tester) async {
    final bad = File(p.join(tmp.path, 'Bad.pcgft'))..writeAsStringSync('not a character');
    final frame = await pumpFrame(tester);
    late bool opened;
    await tester.runAsync(() async => opened = await frame.openCharacterForTest(bad.path, {'gameMode': _mode}));
    await settle(tester);
    expect(opened, isFalse);
    expect(currentCharacter.value, isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Install sources... that does not install it: asked again, with '
      'what is still missing', (tester) async {
    Globals.addCampaign(campaign('Again A'));
    var installs = 0;
    PCGenFrameState.installSourcesForTest = (_) async => installs++;
    final file = characterFile('Eve', ['Again A', 'Again Missing']);
    final frame = await pumpFrame(tester);

    final open = await startOpen(tester, frame, file);
    await tester.tap(find.descendant(of: question, matching: find.text('Install sources...')));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await settle(tester);
    expect(installs, 1);
    expect(question, findsOneWidget, reason: 'still missing: asked again');
    expect(find.descendant(of: question, matching: find.textContaining('Again Missing')), findsOneWidget);
    expect(currentCharacter.value, isNull);
    await answer(tester, open, 'Cancel');
    expect(currentCharacter.value, isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the start list (and its Recent Characters): a row with a '
      'missing source asks; Cancel opens nothing', (tester) async {
    Globals.addCampaign(campaign('Start A'));
    characterFile('Fay', ['Start A', 'Start Missing'], dir: CharacterFileIO.charDirForTest);
    await pumpFrame(tester, closeStartList: false);

    final fay = find.textContaining('Fay');
    await pumpUntil(tester, () => fay.evaluate().isNotEmpty);
    await tester.tap(fay.first);
    await pumpUntil(tester, () => question.evaluate().isNotEmpty);
    expect(question, findsOneWidget);
    expect(currentCharacter.value, isNull);
    await tester.tap(find.descendant(of: question, matching: find.text('Cancel')));
    await pumpUntil(tester, () => question.evaluate().isEmpty && fay.evaluate().isNotEmpty);
    expect(question, findsNothing);
    expect(currentCharacter.value, isNull);
    expect(fay, findsWidgets, reason: 'the start list is shown again, not an empty frame');
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the start list: a question closed with no answer counts as '
      'Cancel, and the start list is shown again', (tester) async {
    Globals.addCampaign(campaign('NoAnswer A'));
    characterFile('Ida', ['NoAnswer A', 'NoAnswer Missing'], dir: CharacterFileIO.charDirForTest);
    await pumpFrame(tester, closeStartList: false);

    final ida = find.textContaining('Ida');
    await pumpUntil(tester, () => ida.evaluate().isNotEmpty);
    await tester.tap(ida.first);
    await pumpUntil(tester, () => question.evaluate().isNotEmpty);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await pumpUntil(tester, () => question.evaluate().isEmpty && ida.evaluate().isNotEmpty);
    expect(currentCharacter.value, isNull);
    expect(ida, findsWidgets, reason: 'the start list is back');
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('File > Open, then Cancel: the character already open stays '
      'shown, and the start list does not come back', (tester) async {
    Globals.addCampaign(campaign('Stay A'));
    final kept = characterFile('Jo', ['Stay A']);
    characterFile('Kit', ['Stay A', 'Stay Missing'], dir: CharacterFileIO.charDirForTest);
    final frame = await pumpFrame(tester);
    await tester.runAsync(() => frame.openCharacterForTest(
        kept.path, PCGCharacterIO.peekHeader(kept.readAsStringSync())));
    await settle(tester);
    final jo = currentCharacter.value;
    expect((jo as CharacterFacadeImpl).getNameRef().get(), 'Jo');

    frame.showOpenCharacterChooser();
    final kit = find.textContaining('Kit');
    await pumpUntil(tester, () => kit.evaluate().isNotEmpty);
    await tester.tap(kit.first);
    await pumpUntil(tester, () => question.evaluate().isNotEmpty);
    await tester.tap(find.descendant(of: question, matching: find.text('Cancel')));
    await pumpUntil(tester, () => question.evaluate().isEmpty);
    expect(currentCharacter.value, same(jo));
    expect(find.text('Recent Characters'), findsNothing);
    expect(find.byType(Dialog), findsNothing, reason: 'no list is shown again');
    expect(find.byType(AlertDialog), findsNothing);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Install sources... that fails (review N1): the problem is '
      'shown, then the question is asked again', (tester) async {
    Globals.addCampaign(campaign('Fail A'));
    PCGenFrameState.installSourcesForTest = (_) async => throw StateError('disk full');
    final file = characterFile('Lou', ['Fail A', 'Fail Missing']);
    final frame = await pumpFrame(tester);

    final open = await startOpen(tester, frame, file);
    await tester.tap(find.descendant(of: question, matching: find.text('Install sources...')));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await settle(tester);
    final problem = find.byKey(const Key('install_problem_dialog'));
    expect(problem, findsOneWidget);
    expect(find.descendant(of: problem, matching: find.textContaining('disk full')), findsOneWidget);
    await tester.tap(find.descendant(of: problem, matching: find.text('OK')));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await settle(tester);
    expect(problem, findsNothing);
    expect(question, findsOneWidget, reason: 'asked again');
    await answer(tester, open, 'Cancel');
    expect(currentCharacter.value, isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('File > Open: a file with a missing source asks; Open anyway '
      'opens it', (tester) async {
    Globals.addCampaign(campaign('Menu A'));
    characterFile('Gus', ['Menu A', 'Menu Missing'], dir: CharacterFileIO.charDirForTest);
    final frame = await pumpFrame(tester);

    frame.showOpenCharacterChooser();
    final gus = find.textContaining('Gus');
    await pumpUntil(tester, () => gus.evaluate().isNotEmpty);
    await tester.tap(gus.first);
    await pumpUntil(tester, () => question.evaluate().isNotEmpty);
    expect(find.text('Open Character'), findsNothing, reason: 'the Open dialog closed first');
    expect(question, findsOneWidget);
    await tester.tap(find.descendant(of: question, matching: find.text('Open anyway')));
    await pumpUntil(tester, () => currentCharacter.value != null);
    expect((currentCharacter.value as CharacterFacadeImpl).getNameRef().get(), 'Gus');
    expect(find.byType(AlertDialog), findsNothing);
    expect(box, findsNothing);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpWidget(const SizedBox());
  });
}
