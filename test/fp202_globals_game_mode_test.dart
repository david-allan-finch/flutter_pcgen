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

// FP-202: Globals.gameMode is the current game mode, as Java's
// SettingsHandler.getGameAsProperty(), which SourceFileLoader sets when
// sources load (SettingsHandler.setGame). Before, Globals kept a field of
// its own that nothing set, so SkillCost.getCost, the skill multiplier and
// the stat limits always used fixed 3.5e numbers. The Summary tab's "all
// the same" list takes the mode's STATMIN to STATMAX, as Java's
// Preferences > Character > Stats (CharacterStatsController 798: 119);
// before, 3 to 18 in every mode. Tiny data in a temp folder; nothing saved.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/skill_cost.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/core/settings_handler.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/tabs/summary_info_tab.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP202Mode';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _files = <String, String>{
  'FILE_STAT': '''
Strength\tSORTKEY:1\tABB:STR\tKEY:STR\tSTATMOD:floor(SCORE/2)-5
Intelligence\tSORTKEY:2\tABB:INT\tKEY:INT\tSTATMOD:floor(SCORE/2)-5
''',
  'FILE_RACE': 'Human\tSIZE:M\tMOVE:Walk,30\n',
  'FILE_SIZE': 'Medium\tABB:M\tDISPLAYNAME:Medium\tISDEFAULTSIZE:Y\n',
  'FILE_CLASS': 'CLASS:Fighter\tHD:10\tTYPE:Base.PC\n',
};

/// A mode unlike 3.5e in each number Globals.gameMode's readers use.
GameMode _odd(String name) {
  final gm = GameMode(name)
    ..setSkillCostClass(2)
    ..setSkillCostCrossClass(5)
    ..setSkillCostExclusive(7)
    ..setStatMin(1)
    ..setStatMax(20)
    ..addSkillMultiplierLevel('3')
    ..addSkillMultiplierLevel('2');
  SystemCollections.addToGameModeList(gm);
  return gm;
}

void main() {
  late GameMode before;
  setUpAll(() => before = SettingsHandler.getGameAsProperty());
  tearDownAll(() {
    if (SystemCollections.getGameModeNamed(before.getName()) == null) SystemCollections.addToGameModeList(before);
    SettingsHandler.setGame(before.getName());
  });

  test("Globals.gameMode is SettingsHandler's current mode, and its readers use it", () {
    final gm = _odd('FP202Odd');
    SettingsHandler.setGame('FP202Odd');
    expect(Globals.gameMode, same(gm));
    expect([SkillCost.classSkill.getCost(), SkillCost.crossClass.getCost(), SkillCost.exclusive.getCost()], [2, 5, 7]);
    expect([for (final l in [1, 2, 3]) Globals.getSkillMultiplierForLevel(l)], [3, 2, 1]);
    expect([Globals.minPCStatValue(), Globals.maxPCStatValue()], [1, 20]);

    final plain = GameMode('FP202Plain');
    SystemCollections.addToGameModeList(plain);
    SettingsHandler.setGame('FP202Plain');
    expect(Globals.gameMode, same(plain), reason: 'it follows the mode set, no copy of its own');
    expect(SkillCost.crossClass.getCost(), 2);
    expect([Globals.minPCStatValue(), Globals.maxPCStatValue()], [3, 18]);
  });

  group('after a load', () {
    late Directory tmp;
    late DataSet ds;
    late GameMode gm;

    setUpAll(() async {
      gm = _odd(_mode);
      SettingsHandler.setGame(before.getName());
      tmp = Directory.systemTemp.createTempSync('fp202_');
      final c = Campaign()
        ..setName('FP202 Test')
        ..setKeyName('FP202 Test');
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
        ['PCGVERSION:2.0', 'GAMEMODE:$_mode', 'CHARACTERNAME:FP202', 'STAT:STR|SCORE:10', 'STAT:INT|SCORE:10', 'RACE:Human']
            .join('\n'),
        dataset: ds)
      ..restoreFromDataset(ds);

    test('loading sources sets the mode Globals.gameMode reads', () {
      expect(Globals.gameMode, same(gm));
      expect(SkillCost.crossClass.getCost(), 5);
      expect(Globals.getSkillMultiplierForLevel(1), 3);
    });

    test("the stat range is the character's mode's STATMIN to STATMAX", () {
      expect(load().statRange(), (min: 1, max: 20));
    });

    test("the stat range is SettingsHandler's mode, as Java's (CharacterStatsController 105)", () {
      final c = load();
      final plain = GameMode('FP202Plain2');
      SystemCollections.addToGameModeList(plain);
      SettingsHandler.setGame('FP202Plain2');
      addTearDown(() => SettingsHandler.setGame(_mode));
      expect(c.statRange(), (min: 3, max: 18), reason: "the character's mode is still 1 to 20; Java reads SettingsHandler's");
    });

    testWidgets('the Summary tab offers 1 to 20 for "all the same"', (tester) async {
      final c = load();
      c.chooseStatMethod(GameMode.statMethodAllTheSame, value: 20);
      tester.view.physicalSize = const Size(1600, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      addTearDown(() {
        loadedDataSet.value = null;
        currentCharacter.value = null;
      });
      loadedDataSet.value = ds;
      currentCharacter.value = c;
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SummaryInfoTabWidget())));
      await tester.pump();
      final dd = tester.widget<DropdownButton<int>>(find.byType(DropdownButton<int>));
      expect([for (final i in dd.items!) i.value], [for (var v = 1; v <= 20; v++) v]);
      expect(dd.value, 20);
    });

    // FP-202 check B7: a value outside the range shows clamped into it, as
    // Java's (CharacterStatsController 242-245).
    for (final (value, shown) in [(25, 20), (0, 1)]) {
      testWidgets('"all the same" $value shows as $shown, inside 1 to 20', (tester) async {
        final c = load();
        c.chooseStatMethod(GameMode.statMethodAllTheSame, value: value);
        addTearDown(() => c.chooseStatMethod(GameMode.statMethodAllTheSame, value: 10));
        tester.view.physicalSize = const Size(1600, 2400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        addTearDown(() {
          loadedDataSet.value = null;
          currentCharacter.value = null;
        });
        loadedDataSet.value = ds;
        currentCharacter.value = c;
        await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SummaryInfoTabWidget())));
        await tester.pump();
        expect(c.allStatsValue(), value);
        expect(tester.widget<DropdownButton<int>>(find.byType(DropdownButton<int>)).value, shown);
      });
    }
  });
}
