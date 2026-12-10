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

// FP-153 (from FP-157): the character sheet panel and widget show the
// facade's movement (getMovementSummary: Java MovementResultFacet, with
// MOVEMULT, MOVECLONE, armour and load), not speeds of their own (the race's
// MOVE plus MOVEADD; the widget showed "30 ft." when there was none, where
// Java shows no movement).
// Tiny data in a temp folder; nothing is saved.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/csheet/character_sheet_panel.dart';
import 'package:flutter_pcgen/src/gui2/csheet/character_sheet_widget.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _mode = 'FP153SP';

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp153sp_');
    final c = Campaign()
      ..setName('FP153SP')
      ..setKeyName('FP153SP');
    c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), _mode);
    void file(String key, String text) {
      final f = File(p.join(tmp.path, '$key.lst'))..writeAsStringSync(text);
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(key), CampaignSourceEntry(c, f.uri.toString()));
    }

    file('FILE_STAT', 'Strength\tSORTKEY:1\tABB:STR\tKEY:STR\tSTATMOD:floor(SCORE/2)-5');
    file('FILE_RACE', 'Quickfolk\tSIZE:M\tMOVE:Walk,30\tBONUS:MOVEMULT|TYPE.Walk|2\n'
        'Stoneling\tSIZE:M');
    file('FILE_CLASS', 'CLASS:Fighter\tHD:10\tTYPE:Base.PC');
    final l = SourceFileLoader(_QuietDelegate(), [c], _mode);
    await l.run();
    ds = l.getDataSetFacade() as DataSet;
    registerLoadedSources(_mode, ds, const ['FP153SP']);
  });
  tearDownAll(() {
    currentCharacter.value = null;
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  CharacterFacadeImpl make(String race) => CharacterFacadeImpl({
        'name': 'T',
        'gameMode': _mode,
        'raceKey': race,
        'statScores': {'STR': 12},
        'classLevels': [
          {'classKey': 'Fighter', 'className': 'Fighter', 'hp': 10},
        ],
      })
        ..restoreFromDataset(ds)
        ..rebuildBonuses(ds);

  Future<void> show(WidgetTester tester, Widget w) async {
    tester.view.physicalSize = const Size(1600, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: w)));
    await tester.pump();
  }

  testWidgets("MOVEMULT counts: the panel and the widget show the facade's Walk 60 ft.", (tester) async {
    final c = make('Quickfolk');
    expect(c.getMovementSummary(), 'Walk 60 ft.', reason: 'the facade: 30 x MOVEMULT 2');
    currentCharacter.value = c;
    await show(tester, CharacterSheetPanel(character: c));
    expect(find.textContaining('Walk 60 ft.'), findsWidgets, reason: 'the panel had race 30 + MOVEADD: 30');
    await show(tester, CharacterSheetWidget(pc: c, dataset: ds));
    expect(find.textContaining('Walk 60 ft.'), findsWidgets);
    expect(find.textContaining('Walk 30 ft.'), findsNothing);
  });

  testWidgets('a race with no MOVE has no movement, as Java: no "30 ft." made up', (tester) async {
    final c = make('Stoneling');
    expect(c.getMovementSummary(), '');
    currentCharacter.value = c;
    await show(tester, CharacterSheetWidget(pc: c, dataset: ds));
    expect(find.textContaining('30 ft.'), findsNothing);
  });
}
