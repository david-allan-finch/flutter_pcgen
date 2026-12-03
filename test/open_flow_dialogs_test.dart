// FP-57: the open flow's "Loading ... sources" box closes, also when the load
// reports problems and shows its error dialog on top of it; that dialog stays
// for the user and closes itself only.
//
// A tiny campaign is built from LST text in a temp folder: its race file has
// a .MOD of a race that does not exist, which the loader reports
// ("PObject Nobody not found; .MOD skipped."), as the 3.5 RSRD load does
// since FP-14.
import 'dart:io';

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

  File characterFile(String name, String campaignKey) {
    final c = CharacterFacadeImpl({
      'name': name,
      'gameMode': _mode,
      'classLevels': [{'classKey': 'Warrior'}],
      'campaignNames': [campaignKey],
    });
    return File(p.join(tmp.path, '$name.pcgft'))..writeAsStringSync(CharacterFileIO.saveText(c));
  }

  Future<PCGenFrameState> pumpFrame(WidgetTester tester) async {
    CharacterManager.getCharacters().clearContents();
    addTearDown(() => CharacterManager.getCharacters().clearContents());
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey<PCGenFrameState>();
    await tester.pumpWidget(MaterialApp(home: PCGenFrame(UIContext(), key: key)));
    // The start list opens 300 ms after start; as when a character is picked
    // there, it closes itself, then the open flow runs.
    await tester.pump(const Duration(milliseconds: 400));
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pump(const Duration(milliseconds: 500));
    return key.currentState!;
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
  }

  final box = find.byKey(const Key('loading_sources_box'));

  testWidgets('a load that reports a problem: its error dialog shows, the '
      'loading box closes, and OK closes only the error dialog', (tester) async {
    Globals.addCampaign(campaign('With Problem', withProblem: true));
    final file = characterFile('Pat', 'With Problem');
    final frame = await pumpFrame(tester);

    await tester.runAsync(() => frame.openCharacterForTest(file.path,
        {'gameMode': _mode, 'campaigns': 'With Problem'}));
    await settle(tester);

    expect(box, findsNothing, reason: 'the loading box closes');
    final error = find.widgetWithText(AlertDialog, 'PCGen');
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
}
