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

// FP-153 point 5: alignment and deity from the facade, as Java (pcgen-java
// 798dca368e): CharacterFacadeImpl.setAlignment / validateAlignmentChange
// (classes with an EXCLASS that the new alignment unqualifies are named, and
// on Yes become their ex-class: PlayerCharacter.makeIntoExClass), setDeity
// (PlayerCharacter.canSelectDeity: LegalDeityFacet.allows: a class's DEITY
// list, and the deity's PREs) and isQualifiedFor(Deity). Before, the Summary
// tab set any alignment and the Domains tab any deity.
// Tiny data in a temp folder and a game mode made here; nothing is saved.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/tabs/domain_info_tab.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP153A';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _files = <String, String>{
  'FILE_STAT': 'Strength\tSORTKEY:1\tABB:STR\tKEY:STR\tSTATMOD:floor(SCORE/2)-5\n',
  'FILE_RACE': 'Human\tSIZE:M\tMOVE:Walk,30\n',
  'FILE_SIZE': 'Medium\tABB:M\tDISPLAYNAME:Medium\tISDEFAULTSIZE:Y\n',
  'FILE_CLASS': 'CLASS:Paladin\tHD:10\tTYPE:Base.PC\tPREALIGN:LG\tEXCLASS:Ex Paladin\tDEITY:Sunlord|Judge\n'
      'CLASS:Ex Paladin\tHD:10\tTYPE:Base.PC\tVISIBLE:NO\n'
      'CLASS:Monk\tHD:8\tTYPE:Base.PC\tPREALIGN:LG,LN,LE\n'
      'CLASS:Fighter\tHD:10\tTYPE:Base.PC\n',
  'FILE_DEITY': 'Sunlord\tDEITYWEAP:Longsword\tPREALIGN:LG,NG\n'
      'Judge\tDEITYWEAP:Longsword\n'
      'Trickster\tDEITYWEAP:Dagger\n',
};

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    SystemCollections.addToGameModeList(GameMode(_mode));
    tmp = Directory.systemTemp.createTempSync('fp153a_');
    final c = Campaign()
      ..setName('FP153A Test')
      ..setKeyName('FP153A Test');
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

  CharacterFacadeImpl load(String align, List<String> classes) {
    final c = PCGCharacterIO.read(
        ['PCGVERSION:2.0', 'GAMEMODE:$_mode', 'CHARACTERNAME:FP153A', 'STAT:STR|SCORE:10', 'RACE:Human', 'ALIGN:$align']
            .join('\n'),
        dataset: ds)
      ..restoreFromDataset(ds);
    for (final k in classes) {
      c.addCharacterLevels([ds.findClass(k)!]);
    }
    return c;
  }

  List<String> classKeys(CharacterFacadeImpl c) =>
      [for (final l in (c.toJson()['classLevels'] as List?) ?? const []) (l as Map)['classKey'] as String];

  test('with no class any deity whose PREs pass; a class with DEITY limits it to that list', () {
    final none = load('NG', []);
    expect([for (final d in ds.deities) if (none.canSelectDeity(d)) d.getKeyName()], ['Sunlord', 'Judge', 'Trickster']);
    final ce = load('CE', []);
    expect(ce.isQualifiedForDeity(ds.findDeity('Sunlord')!), isFalse);
    expect(ce.canSelectDeity(ds.findDeity('Sunlord')!), isFalse, reason: 'the deity\'s PREALIGN');
    final pal = load('LG', ['Paladin']);
    expect([for (final d in ds.deities) if (pal.canSelectDeity(d)) d.getKeyName()], ['Sunlord', 'Judge']);
    final multi = load('LG', ['Paladin', 'Fighter']);
    expect(multi.canSelectDeity(ds.findDeity('Trickster')!), isTrue, reason: 'Fighter has no DEITY list');
  });

  test('selectDeity sets only an allowed deity', () {
    final pal = load('LG', ['Paladin']);
    expect(pal.selectDeity(ds.findDeity('Trickster')!), isFalse);
    expect(pal.getDeityKey(), '');
    expect(pal.selectDeity(ds.findDeity('Judge')!), isTrue);
    expect(pal.getDeityKey(), 'Judge');
  });

  test('an alignment change names the classes with an EXCLASS it unqualifies; No changes nothing', () {
    final c = load('LG', ['Paladin', 'Paladin', 'Monk']);
    expect(c.alignmentExClasses('LN'), ['Paladin'], reason: 'Monk still qualifies; and has no EXCLASS anyway');
    expect(c.alignmentExClasses('LG'), isEmpty);
    expect(c.alignmentExClasses('CG'), ['Paladin'], reason: 'Monk is unqualified too, but has no EXCLASS');
    expect(c.getAlignmentKey(), 'LG', reason: 'the check leaves the alignment as it was');
    List<String>? asked;
    expect(c.chooseAlignment('LN', confirm: (ex) {
      asked = ex;
      return false;
    }), isFalse);
    expect(asked, ['Paladin']);
    expect(c.getAlignmentKey(), 'LG');
    expect(classKeys(c), ['Paladin', 'Paladin', 'Monk']);
  });

  test('Yes: the alignment is set and each such class becomes its ex-class, its levels and hit points kept', () {
    final c = load('LG', ['Paladin', 'Paladin', 'Fighter']);
    final hp = [for (final l in c.toJson()['classLevels'] as List) (l as Map)['hp']];
    expect(c.chooseAlignment('CG', confirm: (_) => true), isTrue);
    expect(c.getAlignmentKey(), 'CG');
    expect(classKeys(c), ['Ex Paladin', 'Ex Paladin', 'Fighter']);
    expect([for (final l in c.toJson()['classLevels'] as List) (l as Map)['hp']], hp);
    final first = load('', ['Paladin']);
    expect(first.alignmentExClasses('CE'), isEmpty, reason: 'no alignment yet: no check, as Java');
  });

  testWidgets('the Domains tab shows a deity the classes do not allow in red and refuses it', (tester) async {
    final c = load('LG', ['Paladin']);
    tester.view.physicalSize = const Size(1600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    loadedDataSet.value = ds;
    currentCharacter.value = c;
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: DomainInfoTab())));
    await tester.pump();
    await tester.tap(find.byType(DropdownButton<String>).first);
    await tester.pumpAndSettle();
    final trick = tester.widget<Text>(find.text('Trickster').last);
    expect(trick.style?.color, Colors.red);
    expect(tester.widget<Text>(find.text('Judge').last).style?.color, isNull);
    await tester.tap(find.text('Trickster').last);
    await tester.pumpAndSettle();
    expect(find.text('Trickster cannot be selected'), findsOneWidget);
    expect(c.getDeityKey(), '');
    currentCharacter.value = null;
    loadedDataSet.value = null;
  });
}
