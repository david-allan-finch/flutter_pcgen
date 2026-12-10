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

// FP-153 point 6: the subclass / specialty setter, as Java (pcgen-java
// 798dca368e): SubClassApplication.checkForSubClass, run by PCClass.setLevel
// when level 1 is taken: the class itself (ALLOWBASECLASS, yes by default)
// and the subclasses whose PREs pass, only the one taken once one is; then a
// subclass with a COST asks for that many prohibited schools among the other
// subclasses with a prohibit cost; PCGVer2Creator writes them as
// PROHIBITED:, sorted and comma joined. Before, no tab set a subclass.
// Tiny data in a temp folder and a game mode made here; nothing is saved.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/sub_class.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/tabs/class_info_tab.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP153C';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _files = <String, String>{
  'FILE_STAT': 'Intelligence\tSORTKEY:1\tABB:INT\tKEY:INT\tSTATMOD:floor(SCORE/2)-5\n',
  'FILE_RACE': 'Human\tSIZE:M\tMOVE:Walk,30\n',
  'FILE_SIZE': 'Medium\tABB:M\tDISPLAYNAME:Medium\tISDEFAULTSIZE:Y\n',
  'FILE_CLASS': 'CLASS:Wizard\tHD:4\tTYPE:Base.PC\n'
      'SUBCLASS:Evoker\tCOST:2\tCHOICE:SCHOOL|Evocation\n'
      'SUBCLASS:Illusionist\tCOST:1\tCHOICE:SCHOOL|Illusion\n'
      'SUBCLASS:Abjurer\tCOST:1\tCHOICE:SCHOOL|Abjuration\n'
      'SUBCLASS:Diviner\tCOST:1\tPROHIBITCOST:0\tCHOICE:SCHOOL|Divination\n'
      'SUBCLASS:Genius\tCOST:0\tCHOICE:SCHOOL|Universal\tPREVARGT:NeverSet,0\n'
      'CLASS:Shaman\tHD:6\tTYPE:Base.PC\tALLOWBASECLASS:NO\n'
      'SUBCLASS:Spirit\tCOST:0\n'
      'SUBCLASS:Nature\tCOST:0\n'
      'CLASS:Fighter\tHD:10\tTYPE:Base.PC\n',
};

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    SystemCollections.addToGameModeList(GameMode(_mode));
    tmp = Directory.systemTemp.createTempSync('fp153c_');
    final c = Campaign()
      ..setName('FP153C Test')
      ..setKeyName('FP153C Test');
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
          ['PCGVERSION:2.0', 'GAMEMODE:$_mode', 'CHARACTERNAME:FP153C', 'STAT:INT|SCORE:14', 'RACE:Human'].join('\n'),
          dataset: ds)
    ..restoreFromDataset(ds);

  PCClass wiz() => ds.findClass('Wizard')!;
  SubClass sub(String cls, String k) => ds.findClass(cls)!.getSubClassKeyed(k)!;
  List<String> keys(List<PCClass> l) => [for (final c in l) c.getKeyName()];

  test('the choices: the class itself first, then the subclasses whose PREs pass; none for a class without', () {
    final c = load();
    expect(keys(c.subClassChoices(wiz())), ['Wizard', 'Evoker', 'Illusionist', 'Abjurer', 'Diviner'],
        reason: 'Genius: its PRE fails');
    expect(keys(c.subClassChoices(ds.findClass('Shaman')!)), ['Spirit', 'Nature'], reason: 'ALLOWBASECLASS:NO');
    expect(c.subClassChoices(ds.findClass('Fighter')!), isEmpty);
  });

  test('taking a subclass: it alone is offered after; its specialty is its CHOICE; the class changes nothing', () {
    final c = load();
    c.addCharacterLevels([wiz()]);
    expect(c.chooseSubClass(wiz(), wiz()), isNull);
    expect(c.getSubClassOf(wiz()), isNull);
    expect(c.chooseSubClass(wiz(), sub('Wizard', 'Genius')), 'Genius is not a choice for Wizard');
    expect(c.chooseSubClass(wiz(), sub('Wizard', 'Illusionist')), isNull);
    expect(c.getSubClassOf(wiz())?.getKeyName(), 'Illusionist');
    expect(c.getSpecialtyOf(wiz()), 'Illusion');
    expect(keys(c.subClassChoices(wiz())), ['Illusionist']);
  });

  test("prohibited schools: COST of them, from the other subclasses with a prohibit cost; saved as Java's PROHIBITED:", () {
    final c = load();
    c.addCharacterLevels([wiz()]);
    c.chooseSubClass(wiz(), sub('Wizard', 'Evoker'));
    expect(c.prohibitCount(wiz()), 2);
    expect([for (final s in c.prohibitChoices(wiz())) s.getKeyName()], ['Illusionist', 'Abjurer'],
        reason: 'Diviner: PROHIBITCOST:0; Genius: its PRE');
    expect(c.setProhibitedSchools(wiz(), [sub('Wizard', 'Illusionist')]), 'Choose 2');
    expect(c.setProhibitedSchools(wiz(), [sub('Wizard', 'Illusionist'), sub('Wizard', 'Diviner')]),
        'Not a prohibited school choice');
    expect(c.setProhibitedSchools(wiz(), [sub('Wizard', 'Illusionist'), sub('Wizard', 'Abjurer')]), isNull);
    expect(PCGCharacterIO.write(c), contains('|PROHIBITED:Abjuration,Illusion'));
    c.chooseSubClass(wiz(), sub('Wizard', 'Evoker'));
    expect(PCGCharacterIO.write(c), isNot(contains('PROHIBITED:')), reason: 'a new choice clears them, as Java');
  });

  testWidgets('the Class tab asks for the subclass at level 1, then the prohibited schools', (tester) async {
    final c = load();
    tester.view.physicalSize = const Size(1600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    loadedDataSet.value = ds;
    currentCharacter.value = c;
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: ClassInfoTab())));
    await tester.pump();
    final state = tester.state(find.byType(ClassInfoTab));
    (state as dynamic).addLevelForTest(c, wiz());
    await tester.pumpAndSettle();
    expect(find.text('School of Specialization'), findsOneWidget);
    expect(find.widgetWithText(SimpleDialogOption, 'Genius'), findsNothing);
    await tester.tap(find.widgetWithText(SimpleDialogOption, 'Evoker'));
    await tester.pumpAndSettle();
    expect(find.text('Prohibited School(s): choose 2'), findsOneWidget);
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Illusionist'));
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Abjurer'));
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, 'OK'));
    await tester.pumpAndSettle();
    expect(c.getSubClassOf(wiz())?.getKeyName(), 'Evoker');
    expect(PCGCharacterIO.write(c), contains('|PROHIBITED:Abjuration,Illusion'));
    currentCharacter.value = null;
    loadedDataSet.value = null;
  });
}
