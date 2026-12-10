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

// FP-154 (FP-136 block app check N1): the Companions tab, as Java's
// CompanionInfoTab.LoadButtonAndSheetHandler and ButtonCellEditor:
// - a companion row can be selected; the button is enabled with a selection,
//   "Switch To" when the companion is open, else "Load Companion";
// - the pane shows the open companion's details, else Java's
//   "Load the companion to view their details here.";
// - the button switches to the open companion, or opens its file;
// - Remove asks "Confirm Removal" first; No keeps the companion.
//
// Characters are made in memory; the companion file is a temp file that is
// never read (the open is a test hook).

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/tabs/companion_info_tab.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/system/character_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tmp;
  late String fidoPath;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('fp154c_');
    fidoPath = p.join(tmp.path, 'Fido.pcg');
    File(fidoPath).writeAsStringSync('PCGVERSION:2.0\nCHARACTERNAME:Fido\n');
    CharacterManager.getCharacters().clearContents();
  });
  tearDown(() {
    CompanionInfoTabState.openFileForTest = null;
    CharacterManager.getCharacters().clearContents();
    currentCharacter.value = null;
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* still held */}
  });

  CharacterFacadeImpl master() => CharacterFacadeImpl({
        'name': 'Merla',
        'companions': [
          {'name': 'Fido', 'type': 'Familiar', 'file': 'Fido.pcg', 'path': fidoPath, 'found': true},
        ],
      });

  Future<void> pump(WidgetTester tester, CharacterFacadeImpl c) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    currentCharacter.value = c;
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: CompanionInfoTab())));
    await tester.pump();
  }

  ElevatedButton button(WidgetTester tester) =>
      tester.widget<ElevatedButton>(find.byKey(const ValueKey('companion-load')));

  test("the reader keeps a follower's file, found beside the master, as an absolute path", () {
    final masterPath = p.join(tmp.path, 'Merla.pcg');
    final c = PCGCharacterIO.read(
        'PCGVERSION:2.0\nCHARACTERNAME:Merla\nFOLLOWER:Fido|TYPE:Familiar|RACE:Cat|HITDICE:1|FILE:Fido.pcg\n'
        'FOLLOWER:Lost|TYPE:Familiar|RACE:Cat|HITDICE:1|FILE:Lost.pcg\n',
        path: masterPath);
    final comps = c.toJson()['companions'] as List;
    expect(comps[0]['path'], File(fidoPath).absolute.path);
    expect(comps[1]['path'], isNull, reason: 'not found');
    expect(CompanionInfoTabState.openCompanion(comps[1] as Map<String, dynamic>), isNull);
  });

  testWidgets('not open: Load Companion, the message, and the button opens its file', (tester) async {
    final opened = <String>[];
    CompanionInfoTabState.openFileForTest = (path) async => opened.add(path);
    await pump(tester, master());
    expect(button(tester).onPressed, isNull, reason: 'nothing selected');
    expect(find.text(companionLoadMessage), findsNothing);

    await tester.tap(find.byKey(const ValueKey('companion-row-0')));
    await tester.pump();
    expect(button(tester).onPressed, isNotNull);
    expect(find.text('Load Companion'), findsOneWidget);
    expect(find.text(companionLoadMessage), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('companion-load')));
    await tester.pump();
    expect(opened, [fidoPath]);
  });

  testWidgets('open: Switch To, its details, and the button shows it', (tester) async {
    final fido = CharacterFacadeImpl({'name': 'Fido', 'fileName': fidoPath});
    final m = master();
    CharacterManager.getCharacters().addElement(m);
    CharacterManager.getCharacters().addElement(fido);
    await pump(tester, m);
    await tester.tap(find.byKey(const ValueKey('companion-row-0')));
    await tester.pump();
    expect(find.text('Switch To'), findsOneWidget);
    expect(find.text(companionLoadMessage), findsNothing);
    expect(find.byKey(const ValueKey('companion-details')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('companion-load')));
    await tester.pump();
    expect(currentCharacter.value, same(fido));
  });

  testWidgets('Remove asks first: No keeps the companion, Yes removes it', (tester) async {
    final m = master();
    await pump(tester, m);
    await tester.tap(find.byKey(const ValueKey('companion-remove-0')));
    await tester.pumpAndSettle();
    expect(find.text('Confirm Removal'), findsOneWidget);
    expect(find.text('Are you sure you want to remove Fido as a companion?'), findsOneWidget);
    await tester.tap(find.text('No'));
    await tester.pumpAndSettle();
    expect((m.toJson()['companions'] as List), hasLength(1));

    await tester.tap(find.byKey(const ValueKey('companion-remove-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yes'));
    await tester.pumpAndSettle();
    expect((m.toJson()['companions'] as List), isEmpty);
  });

  testWidgets('review N1: removing a row above keeps the selection on the same companion', (tester) async {
    final m = CharacterFacadeImpl({
      'name': 'Merla',
      'companions': [
        {'name': 'Rex', 'type': 'Follower'},
        {'name': 'Fido', 'type': 'Familiar', 'file': 'Fido.pcg', 'path': fidoPath, 'found': true},
      ],
    });
    await pump(tester, m);
    await tester.tap(find.byKey(const ValueKey('companion-row-1')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('companion-remove-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yes'));
    await tester.pumpAndSettle();
    final selected = tester.widgetList<ListTile>(find.byType(ListTile)).where((t) => t.selected).toList();
    expect(selected, hasLength(1));
    expect((selected.single.title as Text).data, 'Fido');
  });

  testWidgets('review N2: a file gone since the read shows "not found"', (tester) async {
    CompanionInfoTabState.openFileForTest = (path) async => throw FileSystemException('gone', path);
    await pump(tester, master());
    await tester.tap(find.byKey(const ValueKey('companion-row-0')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('companion-load')));
    await tester.pump();
    expect(find.text('The file of Fido was not found.'), findsOneWidget);
  });
}
