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

// FP-64 (auditor point 9): "New Character..." on the start list makes a
// character with one press. With sources loaded it makes one at once;
// without, it opens the sources dialog and makes one on the sources that
// dialog loads. Before, the first press only loaded the sources.
//
// A tiny data set is built from LST text in a temp folder; the real
// characters and data folders are never touched.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/pc_gen_frame.dart';
import 'package:flutter_pcgen/src/gui2/sources/source_selection_dialog.dart';
import 'package:flutter_pcgen/src/gui2/ui_context.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/system/character_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP64';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  late Directory tmp;
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('fp64_');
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
    } on FileSystemException {/* a load may still hold a file */}
  });

  Campaign campaign() {
    final f = File(p.join(tmp.path, 'classes.lst'))
      ..writeAsStringSync('CLASS:Warrior\tHD:8\tTYPE:Base.PC\tBONUS:COMBAT|BASEAB|3|TYPE=Base');
    final c = Campaign()
      ..setName('FP64 Book')
      ..setKeyName('FP64 Book');
    c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), _mode);
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_CLASS'),
        CampaignSourceEntry(c, f.uri.toString()));
    return c;
  }

  Future<PCGenFrameState> pumpWithStartList(WidgetTester tester) async {
    CharacterManager.getCharacters().clearContents();
    addTearDown(() => CharacterManager.getCharacters().clearContents());
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey<PCGenFrameState>();
    await tester.pumpWidget(MaterialApp(home: PCGenFrame(UIContext(), key: key)));
    // The start list opens 300 ms after start.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('New Character…'), findsOneWidget, reason: 'the start list is open');
    return key.currentState!;
  }

  testWidgets('with sources loaded, one press makes a new character', (tester) async {
    final ds = (await tester.runAsync(() async {
      final l = SourceFileLoader(_QuietDelegate(), [campaign()], _mode);
      await l.run();
      return l.getDataSetFacade() as DataSet;
    }))!;
    registerLoadedSources(_mode, ds, ['FP64 Book']);
    await pumpWithStartList(tester);

    await tester.tap(find.text('New Character…'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(CharacterManager.getCharacters().getSize(), 1);
    expect(find.byType(SourceSelectionDialog), findsNothing);
  });

  testWidgets('without sources, one press opens the sources dialog and makes '
      'a character on the sources it loads', (tester) async {
    await pumpWithStartList(tester);

    await tester.tap(find.text('New Character…'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(SourceSelectionDialog), findsOneWidget);
    expect(CharacterManager.getCharacters().getSize(), 0);

    // The dialog's Load: its own callback with a real load, then it closes.
    final dialog = tester.widget<SourceSelectionDialog>(find.byType(SourceSelectionDialog));
    await tester.runAsync(() => dialog.onLoad([campaign()], _mode));
    await tester.pump(const Duration(milliseconds: 500));
    expect(lastLoadedDataSet, isNotNull);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pump(const Duration(milliseconds: 500));

    expect(CharacterManager.getCharacters().getSize(), 1,
        reason: 'the character is made with no second press');
  });

  testWidgets('the sources dialog closed without a load makes no character', (tester) async {
    await pumpWithStartList(tester);
    await tester.tap(find.text('New Character…'));
    await tester.pump(const Duration(milliseconds: 500));
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pump(const Duration(milliseconds: 500));
    expect(CharacterManager.getCharacters().getSize(), 0);
  });
}
