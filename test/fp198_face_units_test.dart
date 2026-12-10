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

// FP-198, as Java 798:
//   a. With no GLOBALMODIFIER file in the sources, Java loads the default
//      game mode's compatibilityGlobalModifier.lst (SourceFileLoader
//      536-545), whose `MODIFY:Face|SET|5,0|PRIORITY=5` is the face of a
//      race with no FACE (the race and template FACE token is a SET at
//      PRIORITY 10, race FaceToken 52, 98). Before, 0 ft. (35e_Fran,
//      35e_Lauren, 35e_Q-PsiCrystal).
//   b. The Summary tab's height and weight follow the unit set, as Java's
//      BiographyInfoPane (453-472): the unit ("inches" for ftin, else the
//      set's) and the value converted (UnitSetWrappedReference,
//      CharacterFacadeImpl.setWeight 1806-1811).
//   c. A NUMBER modifier that is no strength rating keeps Java's whole
//      MIN..MAX list (EquipmentChoice 656-670): rsrd_equipmods.lst's
//      SPELLFOCUS (66) and MAGIC_COST (558).
// Tiny data in a temp folder; nothing is saved.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/eq_mod_equipment.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/settings_handler.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/tabs/summary_info_tab.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _metric = UnitSet(
    name: 'Metric', heightUnit: 'cm', heightFactor: 2.54, heightPattern: '#',
    distanceUnit: 'm', distanceFactor: 0.3, distancePattern: '#.#', weightUnit: 'kg', weightFactor: 0.5, weightPattern: '#');

void main() {
  late Directory tmp;
  late GameMode before;

  setUpAll(() {
    before = SettingsHandler.getGameAsProperty();
    tmp = Directory.systemTemp.createTempSync('fp198_');
  });
  tearDownAll(() {
    if (SystemCollections.getGameModeNamed(before.getName()) == null) SystemCollections.addToGameModeList(before);
    SettingsHandler.setGame(before.getName());
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  Future<DataSet> load(String mode, Map<String, List<String>> files) async {
    final c = Campaign()..setName('FP198 $mode');
    var n = 0;
    for (final e in files.entries) {
      final f = File(p.join(tmp.path, '${mode}_${n++}.lst'))..writeAsStringSync(e.value.join('\n'));
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, f.uri.toString()));
    }
    final l = SourceFileLoader(_QuietDelegate(), [c], mode);
    await l.run();
    return l.getDataSetFacade() as DataSet;
  }

  CharacterFacadeImpl pc(DataSet ds, String mode, String race, {List<String> templates = const [], int height = 0, int weight = 0}) =>
      CharacterFacadeImpl({
        'name': 'P',
        'gameMode': mode,
        'raceKey': race,
        'appliedTemplates': [...templates],
        if (height > 0) 'height': height,
        if (weight > 0) 'weight': weight,
      })
        ..restoreFromDataset(ds)
        ..rebuildBonuses(ds);

  const races = <String, List<String>>{
    'FILE_RACE': ['Plain\tSIZE:M', 'Wide\tSIZE:M\tFACE:10', 'Long\tSIZE:M\tFACE:10,20'],
    'FILE_SIZE': ['Medium\tABB:M\tDISPLAYNAME:Medium\tISDEFAULTSIZE:Y'],
  };

  group('a: the face', () {
    test("no GLOBALMODIFIER file: the default's 5 ft. for a race with no FACE; a race's FACE wins", () async {
      SystemCollections.addToGameModeList(GameMode('FP198A'));
      final ds = await load('FP198A', races);
      expect(ds.globalModifies.where((m) => m.startsWith('Face|')), ['Face|SET|5,0|PRIORITY=5'],
          reason: 'system/gameModes/default/compatibilityGlobalModifier.lst');
      expect(pc(ds, 'FP198A', 'Plain').characterFace(), (5.0, 0.0));
      expect(pc(ds, 'FP198A', 'Wide').characterFace(), (10.0, 0.0));
      expect(pc(ds, 'FP198A', 'Long').characterFace(), (10.0, 20.0));
      final api = PcgenTokenContext(pc(ds, 'FP198A', 'Plain'), ds);
      final u = GameMode.standardUnitSet.getDistanceUnit(); // this mode's (35e's is " ft.")
      expect([api.pcstring('FACE'), api.pcstring('FACE.SHORT'), api.pcstring('FACE.SQUARES')], ['5$u', '5$u', '1'],
          reason: "35e_Fran's sheet in Java: 5 ft., 5 ft., 1");
    });

    test('a GLOBALMODIFIER file of its own: no default, as Java (it must set Face itself)', () async {
      SystemCollections.addToGameModeList(GameMode('FP198B'));
      final ds = await load('FP198B', {
        ...races,
        'FILE_GLOBALMOD': ['MODIFY:Fp198Other|SET|1'],
      });
      expect(ds.globalModifies.where((m) => m.startsWith('Face|')), isEmpty);
      expect(pc(ds, 'FP198B', 'Plain').characterFace(), (0.0, 0.0));
      expect(pc(ds, 'FP198B', 'Wide').characterFace(), (10.0, 0.0));
    });
  });

  group('b: the Summary tab under the unit set', () {
    Future<CharacterFacadeImpl> pump(WidgetTester tester, String mode, {bool metric = false}) async {
      late CharacterFacadeImpl c;
      await tester.runAsync(() async {
        final gm = GameMode(mode)..addUnitSet(_metric);
        if (metric) gm.setDefaultUnitSet('Metric');
        SystemCollections.addToGameModeList(gm);
        final ds = await load(mode, races);
        c = pc(ds, mode, 'Plain', height: 70, weight: 150);
        loadedDataSet.value = ds;
      });
      currentCharacter.value = c;
      tester.view.physicalSize = const Size(1600, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      addTearDown(() {
        loadedDataSet.value = null;
        currentCharacter.value = null;
      });
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SummaryInfoTabWidget())));
      await tester.pump();
      return c;
    }

    String fieldText(WidgetTester tester, String label) {
      final row = find.ancestor(of: find.text(label), matching: find.byType(Row)).first;
      return tester.widget<TextField>(find.descendant(of: row, matching: find.byType(TextField)).first).controller!.text;
    }

    testWidgets('Metric: cm and kg, the values converted; an entry is kept in inches', (tester) async {
      final c = await pump(tester, 'FP198M', metric: true);
      expect(c.unitSet()!.name, 'Metric');
      expect(find.text('Height (cm):'), findsOneWidget);
      expect(find.text('Weight (kg):'), findsOneWidget);
      expect(find.text('Height (in):'), findsNothing);
      expect(fieldText(tester, 'Height (cm):'), '178', reason: '70 in x 2.54');
      expect(fieldText(tester, 'Weight (kg):'), '75', reason: '150 lbs x 0.5');
      final row = find.ancestor(of: find.text('Height (cm):'), matching: find.byType(Row)).first;
      await tester.enterText(find.descendant(of: row, matching: find.byType(TextField)).first, '180');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(c.getHeight(), 71, reason: '180 cm / 2.54 = 70.9 in');
      // FP-198 check F1: a weight entry is kept in lbs. (Java setWeight 1806-1811).
      final wrow = find.ancestor(of: find.text('Weight (kg):'), matching: find.byType(Row)).first;
      await tester.enterText(find.descendant(of: wrow, matching: find.byType(TextField)).first, '80');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(c.getWeight(), 160, reason: '80 kg / 0.5 = 160 lbs.');
    });

    testWidgets('Imperial: inches and lbs., as Java', (tester) async {
      await pump(tester, 'FP198I');
      expect(find.text('Height (inches):'), findsOneWidget);
      expect(find.text('Weight (lbs.):'), findsOneWidget);
      expect(fieldText(tester, 'Height (inches):'), '70');
      expect(fieldText(tester, 'Weight (lbs.):'), '150');
    });
  });

  test('c: a NUMBER modifier that is no strength rating keeps its whole MIN..MAX list', () async {
    SystemCollections.addToGameModeList(GameMode('FP198C'));
    final ds = await load('FP198C', {
      ...races,
      'FILE_EQUIP_MOD': [
        // rsrd_equipmods.lst 66 and 558, as written.
        'Spell Focus Value\tKEY:SPELLFOCUS\tNAMEOPT:NOTHING\tTYPE:SpellFocus\tCOST:0\tVISIBLE:QUALIFY\tSOURCEPAGE:MagicOverview\tPRETYPE:1,SpellFocus\tBONUS:ITEMCOST|TYPE.SpellFocus|%CHOICE\tCHOOSE:NUMBER|MIN=0|MAX=10000|TITLE=Spell Focus Value',
        'Magical Enhancment Cost\tKEY:MAGIC_COST\tCOST:%CHOICE\tCHOOSE:NUMBER|MIN=1|MAX=1000000|TITLE=Additional Cost\tCHOOSE:NUMBER|MIN=1|MAX=1000000|TITLE=Additional Cost',
      ],
    });
    final c = pc(ds, 'FP198C', 'Plain');
    EqModEquipment mod(String key) => ds.equipment.whereType<EqModEquipment>().firstWhere((m) => m.getKeyName() == key);
    for (final (key, first, last, count) in [('SPELLFOCUS', '0', '+10000', 10001), ('MAGIC_COST', '+1', '+1000000', 1000000)]) {
      expect(CharacterFacadeImpl.isStrengthRatingMod(mod(key)), isFalse, reason: key);
      // FP-198 check F2: the build is timed, so a slow (quadratic) one
      // fails here instead of hanging; the set-based build takes well
      // under a second for a million.
      final sw = Stopwatch()..start();
      final o = c.customChoiceFor(mod(key))!.options;
      sw.stop();
      expect([o.first, o.last, o.length], [first, last, count], reason: '$key: no Q28 cap');
      expect(sw.elapsed, lessThan(const Duration(seconds: 10)), reason: '$key: the list build took ${sw.elapsed}');
    }
  }, timeout: const Timeout(Duration(minutes: 2)));
}
