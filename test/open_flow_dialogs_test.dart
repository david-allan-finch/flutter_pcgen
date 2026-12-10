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

// FP-57: the open flow's "Loading ... sources" box closes, also when the load
// reports problems and shows its error dialog on top of it; that dialog stays
// for the user and closes itself only.
//
// A tiny campaign is built from LST text in a temp folder: its race file has
// a .MOD of a race that does not exist, which the loader reports
// ("PObject Nobody not found; .MOD skipped."), as the 3.5 RSRD load does
// since FP-14.
import 'dart:io';

import 'package:flutter_pcgen/src/app_identity.dart';
import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/pc_gen_frame.dart';
import 'package:flutter_pcgen/src/gui2/ui_context.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/system/character_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP57';

void main() {
  late Directory tmp;
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('fp57_');
    // The start list and File > Open list this folder, never the real one.
    CharacterFileIO.charDirForTest = (Directory(p.join(tmp.path, 'characters'))
      ..createSync()).path;
    datasetRegistry.clear();
    datasetRegistryCampaigns.clear();
    lastLoadedDataSet = null;
    currentCharacter.value = null;
    loadedDataSet.value = null;
  });
  tearDown(() {
    CharacterFileIO.charDirForTest = null;
    currentCharacter.value = null;
    loadedDataSet.value = null;
    lastLoadedDataSet = null;
    datasetRegistry.clear();
    datasetRegistryCampaigns.clear();
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // A header read the start list or Open dialog began in the test's fake
      // clock can still hold a character file in the system temp folder; it
      // is released when the test process ends. Remove what can be removed.
      for (final e in tmp.listSync(recursive: true).reversed) {
        try {
          e.deleteSync();
        } on FileSystemException {/* still held */}
      }
    }
  });

  Campaign campaign(String key, {required bool withProblem}) {
    final classes = File(p.join(tmp.path, '$key-classes.lst'))
      ..writeAsStringSync('CLASS:Warrior\tHD:8\tTYPE:Base.PC\tBONUS:COMBAT|BASEAB|3|TYPE=Base');
    final races = File(p.join(tmp.path, '$key-races.lst'))
      ..writeAsStringSync(['Human\tSIZE:M', if (withProblem) 'Nobody.MOD\tSIZE:S'].join('\n'));
    final c = Campaign()
      ..setName(key)
      ..setKeyName(key);
    c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), _mode);
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_CLASS'),
        CampaignSourceEntry(c, classes.uri.toString()));
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_RACE'),
        CampaignSourceEntry(c, races.uri.toString()));
    return c;
  }

  File characterFile(String name, String campaignKey, {String? dir}) {
    final c = CharacterFacadeImpl({
      'name': name,
      'gameMode': _mode,
      'classLevels': [{'classKey': 'Warrior'}],
      'campaignNames': [campaignKey],
    });
    return File(p.join(dir ?? tmp.path, '$name.pcgft'))..writeAsStringSync(CharacterFileIO.saveText(c));
  }

  Future<PCGenFrameState> pumpFrame(WidgetTester tester,
      {bool closeStartList = true, List<NavigatorObserver> observers = const []}) async {
    CharacterManager.getCharacters().clearContents();
    addTearDown(() => CharacterManager.getCharacters().clearContents());
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey<PCGenFrameState>();
    await tester.pumpWidget(MaterialApp(
        navigatorObservers: observers, home: PCGenFrame(UIContext(), key: key)));
    // The start list opens 300 ms after start; as when a character is picked
    // there, it closes itself, then the open flow runs.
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

  final box = find.byKey(const Key('loading_sources_box'));

  /// Lets real file and load work run until [done], pumping frames.
  Future<void> pumpUntil(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 40 && !done(); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await settle(tester);
  }

  testWidgets('a load that reports a problem: its error dialog shows, the '
      'loading box closes, and OK closes only the error dialog', (tester) async {
    Globals.addCampaign(campaign('With Problem', withProblem: true));
    final file = characterFile('Pat', 'With Problem');
    final frame = await pumpFrame(tester);

    await tester.runAsync(() => frame.openCharacterForTest(file.path,
        {'gameMode': _mode, 'campaigns': 'With Problem'}));
    await settle(tester);

    expect(box, findsNothing, reason: 'the loading box closes');
    final error = find.widgetWithText(AlertDialog, appDisplayName);
    expect(error, findsOneWidget, reason: 'the load problem is shown');
    expect(find.textContaining('Nobody not found'), findsOneWidget);
    expect((currentCharacter.value as CharacterFacadeImpl).getNameRef().get(), 'Pat');
    expect((currentCharacter.value as CharacterFacadeImpl).getBABInt(), 3);

    await tester.tap(find.descendant(of: error, matching: find.text('OK')));
    await settle(tester);
    expect(error, findsNothing);
    expect(find.byType(PCGenFrame), findsOneWidget, reason: 'only the dialog closed');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a clean load: the loading box closes and nothing else is shown',
      (tester) async {
    Globals.addCampaign(campaign('Clean', withProblem: false));
    final file = characterFile('Quinn', 'Clean');
    final frame = await pumpFrame(tester);

    await tester.runAsync(() => frame.openCharacterForTest(file.path,
        {'gameMode': _mode, 'campaigns': 'Clean'}));
    await settle(tester);

    expect(box, findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
    expect((currentCharacter.value as CharacterFacadeImpl).getNameRef().get(), 'Quinn');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('File > Open: a load that reports a problem leaves no dialog '
      'open but its error, and OK closes that (FP-57 F1)', (tester) async {
    Globals.addCampaign(campaign('Open Problem', withProblem: true));
    characterFile('Olga', 'Open Problem', dir: CharacterFileIO.charDirForTest);
    final frame = await pumpFrame(tester);

    frame.showOpenCharacterChooser();
    final olga = find.textContaining('Olga');
    await pumpUntil(tester, () => olga.evaluate().isNotEmpty);
    expect(find.text('Open Character'), findsOneWidget);
    await tester.tap(olga.first);
    final error = find.widgetWithText(AlertDialog, appDisplayName);
    await pumpUntil(tester, () => error.evaluate().isNotEmpty && currentCharacter.value != null);

    expect(find.text('Open Character'), findsNothing, reason: 'the Open dialog closed');
    expect(box, findsNothing, reason: 'the loading box closed');
    expect(error, findsOneWidget, reason: 'the load problem is shown');
    expect((currentCharacter.value as CharacterFacadeImpl).getNameRef().get(), 'Olga');
    await tester.tap(find.descendant(of: error, matching: find.text('OK')));
    await settle(tester);
    expect(find.byType(AlertDialog), findsNothing, reason: 'nothing is left open');
    expect(find.byType(Dialog), findsNothing);
    // Let the file work started by the taps finish before the folder is removed.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Load Sources: a load that reports a problem closes the '
      'dialog, then shows the error, and OK closes it (FP-57 F2)', (tester) async {
    Globals.addCampaign(campaign('Core Sources Problem', withProblem: true));
    final events = _RouteEvents();
    final frame = await pumpFrame(tester, observers: [events]);

    frame.showSourceSelectionDialog();
    await settle(tester);
    await tester.tap(find.text('Core Sources Problem'));
    await tester.pump();
    final dialogRoute = ModalRoute.of(tester.element(find.text('Load')))!;
    events.log.clear();
    await tester.tap(find.text('Load'));
    final error = find.widgetWithText(AlertDialog, appDisplayName);
    await pumpUntil(tester, () => error.evaluate().isNotEmpty);
    // The order of route events: the dialog closes, then the error opens.
    final closed = events.log.indexWhere((e) => e.$1 != 'push' && identical(e.$2, dialogRoute));
    final opened = events.log.indexWhere((e) => e.$1 == 'push');
    expect(closed, isNot(-1), reason: 'the dialog closed');
    expect(opened, greaterThan(closed), reason: 'the error waits until the dialog has closed');

    expect(dialogRoute.isActive, isFalse, reason: 'the Load Sources dialog closed');
    expect(error, findsOneWidget, reason: 'the load problem is shown');
    expect(find.descendant(of: error, matching: find.textContaining('Nobody')), findsOneWidget);
    await tester.tap(find.descendant(of: error, matching: find.text('OK')));
    await settle(tester);
    expect(find.byType(AlertDialog), findsNothing, reason: 'nothing is left open');
    expect(find.byType(Dialog), findsNothing);
    // Let the file work started by the taps finish before the folder is removed.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the start list: tapping a row whose load reports a problem '
      'leaves only the error dialog, and OK closes it (FP-57)', (tester) async {
    Globals.addCampaign(campaign('Start Problem', withProblem: true));
    characterFile('Stan', 'Start Problem', dir: CharacterFileIO.charDirForTest);
    await pumpFrame(tester, closeStartList: false);

    final stan = find.textContaining('Stan');
    await pumpUntil(tester, () => stan.evaluate().isNotEmpty);
    await tester.tap(stan.first);
    final error = find.widgetWithText(AlertDialog, appDisplayName);
    await pumpUntil(tester, () => error.evaluate().isNotEmpty && currentCharacter.value != null);

    expect(box, findsNothing, reason: 'the loading box closed');
    expect(error, findsOneWidget, reason: 'the load problem is shown');
    expect((currentCharacter.value as CharacterFacadeImpl).getNameRef().get(), 'Stan');
    await tester.tap(find.descendant(of: error, matching: find.text('OK')));
    await settle(tester);
    expect(find.byType(AlertDialog), findsNothing, reason: 'nothing is left open');
    expect(find.byType(Dialog), findsNothing);
    // Let the file work started by the taps finish before the folder is removed.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets("the error dialog's OK closes that dialog, not a route opened "
      'over it (FP-57)', (tester) async {
    Globals.addCampaign(campaign('Over Problem', withProblem: true));
    final file = characterFile('Ola', 'Over Problem');
    final frame = await pumpFrame(tester);
    await tester.runAsync(() => frame.openCharacterForTest(file.path,
        {'gameMode': _mode, 'campaigns': 'Over Problem'}));
    await settle(tester);
    final error = find.widgetWithText(AlertDialog, appDisplayName);
    expect(error, findsOneWidget);

    // Another route above the error dialog.
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
    navigator.push(PageRouteBuilder<void>(
      opaque: false,
      pageBuilder: (_, _, _) => const Align(
          alignment: Alignment.topLeft, child: Text('above', key: Key('above'))),
    ));
    await settle(tester);
    expect(find.byKey(const Key('above')), findsOneWidget);

    // The dialog's OK, pressed as the user would if they could reach it.
    tester.widget<TextButton>(find.descendant(of: error, matching: find.byType(TextButton))).onPressed!();
    await settle(tester);
    expect(error, findsNothing, reason: 'OK closed its own dialog');
    expect(find.byKey(const Key('above')), findsOneWidget, reason: 'and not the route above it');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Load Sources closes its own route, not one opened over it '
      '(FP-57 F2)', (tester) async {
    Globals.addCampaign(campaign('Core Sources Under', withProblem: false));
    final frame = await pumpFrame(tester);
    frame.showSourceSelectionDialog();
    await settle(tester);
    await tester.tap(find.text('Core Sources Under'));
    await tester.pump();
    final dialogRoute = ModalRoute.of(tester.element(find.text('Load')))!;
    final load = tester.widget<ElevatedButton>(find.ancestor(
        of: find.text('Load'), matching: find.byWidgetPredicate((w) => w is ElevatedButton)));

    final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
    navigator.push(PageRouteBuilder<void>(
      opaque: false,
      pageBuilder: (_, _, _) => const Align(
          alignment: Alignment.topLeft, child: Text('above', key: Key('above'))),
    ));
    await settle(tester);
    load.onPressed!();
    // (The button shows a spinner while loading, so wait on the route.)
    await pumpUntil(tester, () => !dialogRoute.isActive);

    expect(dialogRoute.isActive, isFalse, reason: 'the dialog closed');
    expect(find.byKey(const Key('above')), findsOneWidget, reason: 'and not the route above it');
    await tester.pumpWidget(const SizedBox());
  });
}

/// Records route pushes, pops and removals, in order.
class _RouteEvents extends NavigatorObserver {
  final log = <(String, Route<dynamic>)>[];
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => log.add(('push', route));
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => log.add(('pop', route));
  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => log.add(('remove', route));
}
