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

// FP-156 (FP-146 app check D2, D3; FP-146 ac-check case 38): the Domain
// tab as Java 798.
// - D2: Java CharacterFacadeImpl.removeDomain takes a domain from the
//   selected list only; the available list keeps it, unticked, until
//   buildAvailableDomainsList runs again (setDeity, addCharacterLevels,
//   refreshRaceRelatedFields, addAbility, initForCharacter).
// - D3: a deity not in the sources (PCGVer2Parser.parseDeityLine leaves the
//   DEITYINPUT channel unset), or none: the channel's default,
//   DEFAULTVARIABLEVALUE:DEITY|None, whose DOMAINS:ANY lists every domain.
// - Case 38: the tab widget lists what the facade lists, not every domain.
// Loaded from LST text through the real loader; nothing is saved.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/tabs/domain_info_tab.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp156_');
    File lst(String name, List<String> lines) =>
        File(p.join(tmp.path, name))..writeAsStringSync(lines.join('\n'));
    final files = <String, File>{
      'FILE_DOMAIN': lst('domains.lst', ['Good', 'Evil', 'Luck', 'War', 'Sun', 'Strength']),
      // As rsrd_deities.lst and rsrd__datacontrols.lst.
      'FILE_DEITY': lst('deities.lst', ['Pelor\tDOMAINS:Good,Sun', 'None\tDOMAINS:ANY']),
      'FILE_DATACTRL': lst('datacontrols.lst', ['FACTDEF:DEITY|Symbol\tDATAFORMAT:String', 'DEFAULTVARIABLEVALUE:DEITY|None']),
      'FILE_CLASS': lst('classes.lst', ['CLASS:Cleric\tHD:8\tTYPE:Base.PC\tMAXLEVEL:20', '1\tBONUS:DOMAIN|NUMBER|2',
          // review F1: a class granting a domain at level 3.
          'CLASS:Templar\tHD:8\tTYPE:Base.PC\tMAXLEVEL:20', '1\tBONUS:DOMAIN|NUMBER|1', '3\tDOMAIN:War']),
      'FILE_RACE': lst('races.lst', ['Human\tSIZE:M', 'Dwarf\tSIZE:M']),
    };
    final c = Campaign()..setName('FP156 Test');
    for (final e in files.entries) {
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, e.value.uri.toString()));
    }
    final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP156Mode');
    await loader.run();
    ds = loader.getDataSetFacade() as DataSet;
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  CharacterFacadeImpl pc({String deity = '', List<String> domains = const []}) => CharacterFacadeImpl({
        'name': 'P',
        'gameMode': 'FP156Mode',
        'raceKey': 'Human',
        'deityKey': deity,
        'classLevels': <dynamic>[],
        'selectedDomains': [...domains],
      })
        ..restoreFromDataset(ds)
        ..rebuildBonuses(ds);

  List<String> avail(CharacterFacadeImpl c) => [for (final e in c.availableDomains()) e.domain.getKeyName()];
  const all = ['Good', 'Evil', 'Luck', 'War', 'Sun', 'Strength'];

  test("D3: the data's DEITY default is read", () {
    expect(ds.defaultDeityKey, 'None');
  });

  test("D3: a deity not in the sources, or none, is the default None, which lists every domain", () {
    final unknown = pc(deity: 'Nobody', domains: ['Strength']);
    expect(unknown.effectiveDeity()?.getKeyName(), 'None');
    expect(avail(unknown), all, reason: 'Java: every domain (8 against all, before)');
    expect(pc().effectiveDeity()?.getKeyName(), 'None');
    expect(avail(pc()), all);
    expect(pc(deity: 'Pelor').effectiveDeity()?.getKeyName(), 'Pelor');
    expect(avail(pc(deity: 'Pelor')), ['Good', 'Sun']);
  });

  test("D2: a removed own domain stays listed, unticked, until the list is built again", () {
    final c = pc(deity: 'Pelor', domains: ['Sun', 'Strength']);
    expect(avail(c), ['Good', 'Sun', 'Strength']);
    c.removeChosenDomain('Strength');
    expect(c.getSelectedDomainKeys(), ['Sun']);
    expect(avail(c), ['Good', 'Sun', 'Strength'], reason: 'Java removeDomain: availDomains unchanged');
    c.setRace(ds.findRace('Dwarf')!); // Java refreshRaceRelatedFields: rebuilt
    expect(avail(c), ['Good', 'Sun']);

    // Kept in its place, not moved to the end.
    final m = pc(deity: 'Pelor', domains: ['Strength', 'War']);
    m.removeChosenDomain('Strength');
    expect(avail(m), ['Good', 'Sun', 'Strength', 'War']);

    final d = pc(deity: 'Pelor', domains: ['Strength']);
    d.removeChosenDomain('Strength');
    expect(avail(d), contains('Strength'));
    d.addCharacterLevels([ds.findClass('Cleric')!]); // Java addCharacterLevels: rebuilt
    expect(avail(d), isNot(contains('Strength')));

    final e = pc(deity: 'Pelor', domains: ['Strength']);
    e.removeDomainKey('Strength'); // not the tab's removeDomain (a lost level)
    expect(avail(e), ['Good', 'Sun']);
  });

  test('review F1: removing a level builds the list again (Java postLevellingUpdates)', () {
    final c = pc(deity: 'Pelor', domains: ['Strength']);
    final templar = ds.findClass('Templar')!;
    c.addCharacterLevels([templar, templar, templar]);
    expect(c.getSelectedDomainKeys(), containsAll(['Strength', 'War']), reason: 'War from Templar 3');
    c.removeChosenDomain('Strength');
    expect(avail(c), containsAll(['Strength', 'War']), reason: 'Strength kept, unticked');
    c.removeCharacterLevels(1);
    expect(c.getSelectedDomainKeys(), isNot(contains('War')));
    expect(avail(c), ['Good', 'Sun'], reason: 'both rows gone');
  });

  Future<void> pump(WidgetTester tester, CharacterFacadeImpl c) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    loadedDataSet.value = ds;
    currentCharacter.value = c;
    addTearDown(() {
      currentCharacter.value = null;
      loadedDataSet.value = null;
    });
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: DomainInfoTab())));
    await tester.pump();
  }

  Finder listed(String name) => find.widgetWithText(ListTile, name);

  testWidgets("case 38: the tab lists the facade's domains, not every domain", (tester) async {
    await pump(tester, pc(deity: 'Pelor'));
    expect(find.textContaining('Available Domains (2)'), findsOneWidget);
    expect(listed('Good'), findsOneWidget);
    expect(listed('Sun'), findsOneWidget);
    for (final d in ['Evil', 'Luck', 'War', 'Strength']) {
      expect(listed(d), findsNothing, reason: '$d is not the deity\'s');
    }
  });

  testWidgets('D2 in the tab: tapping a chosen own domain unticks it and keeps it listed', (tester) async {
    final c = pc(deity: 'Pelor', domains: ['Strength']);
    await pump(tester, c);
    expect(find.textContaining('Available Domains (3)'), findsOneWidget);
    await tester.tap(listed('Strength').first); // the available list (also on the chosen list)
    await tester.pump();
    expect(c.getSelectedDomainKeys(), isEmpty);
    expect(find.textContaining('Available Domains (3)'), findsOneWidget, reason: 'still listed');
    expect(find.descendant(of: listed('Strength'), matching: find.byIcon(Icons.check_circle)), findsNothing);
  });

  testWidgets('D3 in the tab: a deity not in the sources shows None and every domain', (tester) async {
    await pump(tester, pc(deity: 'Nobody'));
    expect(find.textContaining('Available Domains (6)'), findsOneWidget);
    final dd = tester.widget<DropdownButton<String>>(find.byType(DropdownButton<String>));
    expect(dd.value, 'None');
    expect(find.text('Nobody'), findsNothing, reason: "the file's name is not shown");
    // review N1: one None entry, the data's (the port's "(None)" only without a data default).
    expect(dd.items!.where((i) => i.value == ''), isEmpty);
    expect(dd.items!.where((i) => i.value == 'None'), hasLength(1));
  });
}
