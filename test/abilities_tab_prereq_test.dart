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

// FP-138: the Abilities tab judges an ability's PREs with the facade's
// prerequisite context (abilityPrereqFailures: the grant walk's full
// context), not a context the widget built (age set 0, no deity, domains,
// templates, proficiencies or variables, size M).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/tabs/abilities_info_tab.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/system/character_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP138';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _files = <(String, String)>[
  ('FILE_STAT', '''
Strength\tSORTKEY:1\tABB:STR\tKEY:STR\tSTATMOD:floor(SCORE/2)-5
'''),
  ('FILE_ABILITY_CATEGORY', '''
ABILITYCATEGORY:FEAT\tVISIBLE:YES\tEDITABLE:YES\tEDITPOOL:YES\tCATEGORY:FEAT
'''),
  ('FILE_FEAT', '''
Sun Blessing\tCATEGORY:FEAT\tPREDEITY:1,Sun God
Marked Gift\tCATEGORY:FEAT\tPRETEMPLATE:1,Marked Blood
Small Step\tCATEGORY:FEAT\tPRESIZEEQ:S
Big Step\tCATEGORY:FEAT\tPRESIZEEQ:M
Far Sight\tCATEGORY:FEAT\tPREVARGTEQ:SightRange,2
Gate Feat\tCATEGORY:FEAT\tQUALIFY:FEAT|Locked Feat
Locked Feat\tCATEGORY:FEAT\tPREDEITY:1,Nobody
Plain Feat\tCATEGORY:FEAT
Hidden Gift\tCATEGORY:FEAT\tKEY:HG_Key\tPREDEITY:1,Nobody
Name Gate\tCATEGORY:FEAT\tQUALIFY:FEAT|Hidden Gift
Key Gate\tCATEGORY:FEAT\tQUALIFY:FEAT|HG_Key
'''),
  ('FILE_TEMPLATE', '''
Marked Blood\tVISIBLE:YES\tDEFINE:SightRange|0\tBONUS:VAR|SightRange|2
'''),
  ('FILE_DEITY', '''
Sun God\tALIGN:LG
'''),
  ('FILE_RACE', '''
Smallfolk\tSIZE:S\tMOVE:Walk,20
Plainfolk\tSIZE:M\tMOVE:Walk,30
'''),
];

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp138_');
    final c = Campaign()
      ..setName('FP138 Test')
      ..setKeyName('FP138 Test');
    c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), _mode);
    var n = 0;
    for (final e in _files) {
      final f = File(p.join(tmp.path, 'f${n++}.lst'))..writeAsStringSync(e.$2);
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.$1), CampaignSourceEntry(c, f.uri.toString()));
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

  CharacterFacadeImpl make(
      {String race = 'Plainfolk', bool deity = false, bool template = false, List<String> feats = const []}) {
    final c = CharacterManager.createNewCharacter(null, ds) as CharacterFacadeImpl
      ..restoreFromDataset(ds);
    addTearDown(() => CharacterManager.closeCharacter(c));
    c.setRace(ds.findRace(race)!);
    if (template) c.applyTemplateKey('Marked Blood');
    if (deity) c.setDeity(ds.deities.first);
    for (final f in feats) {
      c.addSelectedAbility('FEAT', f);
    }
    c.rebuildBonuses(ds);
    return c;
  }

  List<String> fails(CharacterFacadeImpl c, String feat) =>
      c.abilityPrereqFailures(ds.findSelectedAbility('FEAT', feat)!);

  test('a deity, a template, the size and a variable are judged as the facade knows them', () {
    final none = make();
    expect(fails(none, 'Sun Blessing'), ['PREDEITY:1,Sun God']);
    expect(fails(make(deity: true), 'Sun Blessing'), isEmpty, reason: 'the tab had no deity');
    expect(fails(none, 'Marked Gift'), isNotEmpty);
    expect(fails(make(template: true), 'Marked Gift'), isEmpty, reason: 'the tab had no templates');
    expect(fails(make(template: true), 'Far Sight'), isEmpty, reason: 'the tab had no template variables');
    expect(fails(none, 'Far Sight'), isNotEmpty);
    expect(fails(make(race: 'Smallfolk'), 'Small Step'), isEmpty, reason: 'the tab had size M');
    expect(fails(make(race: 'Smallfolk'), 'Big Step'), isNotEmpty);
    expect(fails(none, 'Big Step'), isEmpty);
    expect(fails(none, 'Plain Feat'), isEmpty);
  });

  test('QUALIFY on a chosen ability lets its target pass (the tab rule, now in the facade)', () {
    expect(fails(make(), 'Locked Feat'), isNotEmpty);
    expect(fails(make(feats: ['Gate Feat']), 'Locked Feat'), isEmpty);
  });

  // FP-138 ac-check: QUALIFY names its target by name or by key, any case.
  test('QUALIFY matches the target by its name as well as its key', () {
    expect(fails(make(), 'HG_Key'), isNotEmpty);
    expect(fails(make(feats: ['Name Gate']), 'HG_Key'), isEmpty, reason: 'by name');
    expect(fails(make(feats: ['Key Gate']), 'HG_Key'), isEmpty, reason: 'by key');
  });

  testWidgets('the tab shows the facade judgement (lock and "Requires:" only where the facade fails it)',
      (tester) async {
    final c = make(race: 'Smallfolk', deity: true);
    loadedDataSet.value = ds;
    currentCharacter.value = c;
    addTearDown(() {
      currentCharacter.value = null;
      loadedDataSet.value = null;
    });
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: AbilitiesInfoTab())));
    await tester.pump();
    final tips = [
      for (final t in tester.widgetList<Tooltip>(find.byType(Tooltip)))
        if ((t.message ?? '').startsWith('Requires:')) t.message,
    ];
    printOnFailure('$tips');
    expect(tips, isNot(contains('Requires: PREDEITY:1,Sun God')), reason: 'the character has the deity');
    expect(tips, isNot(contains('Requires: PRESIZEEQ:S')), reason: 'the character is Small');
    expect(tips, contains('Requires: PRESIZEEQ:M'));
    expect(tips, contains('Requires: PRETEMPLATE:1,Marked Blood'));
  });
}
