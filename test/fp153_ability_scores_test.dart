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

// FP-153 point 2: ability scores from the game mode, as Java (pcgen-java
// 798dca368e): GameMode's stat method, roll methods and point-buy table,
// CharacterFacadeImpl.rollStats / getStatGenerationAction / setScoreBase's
// validateNewStatBaseScore / getUsedStatPool / getPurchaseCostForStat /
// updateScorePurchasePool, PlayerCharacter.rollStats, the stat's STATRANGE
// and ROLLED, PointBuyLoader's STAT lines and RollingMethods' roll().
// Before, the Summary tab had its own costs, a 25-point pool, 4d6 and a
// standard array, and the game mode's tables were not loaded.
// Tiny data in a temp folder and game modes made here; nothing is saved.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/pc_stat.dart';
import 'package:flutter_pcgen/src/core/rolling_methods.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/tabs/summary_info_tab.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/point_buy_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP153S';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _files = <String, String>{
  'FILE_STAT': '''
Strength\tSORTKEY:1\tABB:STR\tKEY:STR\tSTATMOD:floor(SCORE/2)-5\tSTATRANGE:3|25
Intelligence\tSORTKEY:2\tABB:INT\tKEY:INT\tSTATMOD:floor(SCORE/2)-5\tSTATRANGE:3|25
Luck\tSORTKEY:3\tABB:LCK\tKEY:LCK\tSTATMOD:floor(SCORE/2)-5\tROLLED:NO
''',
  'FILE_RACE': 'Human\tSIZE:M\tMOVE:Walk,30\n',
  'FILE_SIZE': 'Medium\tABB:M\tDISPLAYNAME:Medium\tISDEFAULTSIZE:Y\n',
  'FILE_CLASS': 'CLASS:Fighter\tHD:10\tTYPE:Base.PC\n',
};

late GameMode gm;

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    gm = GameMode(_mode)
      ..addRollMethod(const RollMethod('4d6 drop lowest', 'A3', 'roll(4,6,top(3))'))
      ..addPurchaseMethod('Standard', '25');
    // 35e's table: 8 costs 0 ... 10 costs 2, a gap at 12 (11's cost), 18 costs 16.
    for (final c in const [(7, -1), (8, 0), (9, 1), (10, 2), (11, 3), (13, 5), (14, 6), (18, 16)]) {
      gm.addPointBuyStatCost(PointBuyCost(c.$1, c.$2));
    }
    SystemCollections.addToGameModeList(gm);
    tmp = Directory.systemTemp.createTempSync('fp153s_');
    final c = Campaign()
      ..setName('FP153S Test')
      ..setKeyName('FP153S Test');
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

  CharacterFacadeImpl load({List<String> extra = const []}) => PCGCharacterIO.read(
          ['PCGVERSION:2.0', 'GAMEMODE:$_mode', 'CHARACTERNAME:FP153S', 'STAT:STR|SCORE:10', 'STAT:INT|SCORE:10',
            'STAT:LCK|SCORE:10', 'RACE:Human', ...extra]
              .join('\n'),
          dataset: ds)
    ..restoreFromDataset(ds);

  int score(CharacterFacadeImpl c, String k) => c.getScoreBase(ds.stats.firstWhere((s) => s.getKeyName() == k));
  PCStat str() => ds.stats.firstWhere((s) => s.getKeyName() == 'STR');

  test('the point-buy table as Java: a gap takes the cost below, the base score is the free one', () {
    expect([for (var i = 0; i <= 11; i++) gm.getAbilityScoreCost(i)], [-1, 0, 1, 2, 3, 3, 5, 6, 6, 6, 6, 16]);
    expect(gm.getPurchaseScoreMin(), 7);
    expect(gm.getPurchaseScoreMax(), 18);
    expect(gm.getPurchaseModeBaseStatScore(), 8);
  });

  test('user-entered: no generation action; rolling sets all the same value', () {
    final c = load();
    c.chooseStatMethod(GameMode.statMethodUser, value: 12);
    expect(c.statGenerationAction(), 'DISABLED');
    c.rollStats();
    expect([score(c, 'STR'), score(c, 'INT')], [12, 12]);
    expect(score(c, 'LCK'), 0, reason: 'ROLLED:NO: set to 0 and left out, as Java');
  });

  test('all the same: SET; rolled: ROLL with the roll method, each score from roll(4,6,top(3))', () {
    final c = load();
    c.chooseStatMethod(GameMode.statMethodAllTheSame, value: 14);
    expect(c.statGenerationAction(), 'SET');
    c.chooseStatMethod(GameMode.statMethodRolled, name: '4d6 drop lowest');
    expect(c.statGenerationAction(), 'ROLL');
    expect(c.rollMethodNames(), ['4d6 drop lowest']);
    for (var i = 0; i < 20; i++) {
      c.rollStats();
      expect(score(c, 'STR'), inInclusiveRange(3, 18));
    }
    // With a class level the scores are fixed: no action.
    c.addCharacterLevels([ds.findClass('Fighter')!]);
    expect(c.statGenerationAction(), 'DISABLED');
  });

  test("purchase: the base scores, the pool, the cost spent and Java's labels", () {
    final c = load();
    c.chooseStatMethod(GameMode.statMethodPurchase, name: 'Standard');
    expect(c.isPurchaseStatMode(), isTrue);
    c.rollStats();
    expect([score(c, 'STR'), score(c, 'INT')], [8, 8]);
    expect(c.pointBuyPoints(), 25);
    expect(c.usedStatPool(), 0);
    expect(c.trySetScoreBase(str(), 14), isNull);
    expect(c.purchaseCostFor(14), 6);
    expect(c.purchaseCostFor(20), 16, reason: 'above the table: the highest cost');
    expect(c.purchaseCostFor(5), 0, reason: 'below the table: free');
    expect(c.usedStatPool(), 6);
    final t = c.statTotals();
    expect([t.label, t.text], ["'Standard' Points Spent: ", '6 of 25']);
    expect(t.over, isFalse);
  });

  test("a new base score is refused outside the stat's STATRANGE, and outside the table in purchase mode", () {
    final c = load();
    c.chooseStatMethod(GameMode.statMethodUser);
    expect(c.trySetScoreBase(str(), 2), 'Cannot lower stat below 3');
    expect(c.trySetScoreBase(str(), 26), 'Cannot raise stat above 25');
    expect(c.trySetScoreBase(str(), 20), isNull);
    c.chooseStatMethod(GameMode.statMethodPurchase, name: 'Standard');
    expect(c.trySetScoreBase(str(), 19), 'Cannot raise stat above 18 in Purchase Mode');
    expect(c.trySetScoreBase(str(), 6), 'Cannot lower stat below  7 in Purchase Mode');
    expect(score(c, 'STR'), 20);
  });

  test('outside purchase mode the totals are the rolled stats\' base total and their modifiers', () {
    final c = load();
    c.chooseStatMethod(GameMode.statMethodUser);
    c.trySetScoreBase(str(), 16);
    final t = c.statTotals();
    expect([t.label, t.text, t.modLabel, t.modText], ['Ability Points Used: ', '26', ' Total Mods: ', '3']);
  });

  test("the point-buy loader keeps STAT lines that come before any METHOD line (35e's file)", () {
    final l = PointBuyLoader();
    for (final line in ['STAT:8\tCOST:0', 'STAT:9\tCOST:1', 'METHOD:Standard\tPOINTS:25']) {
      l.parseLine(null, line, Uri.parse('file:///pointbuymethods_system.lst'));
    }
    expect([for (final c in l.statCosts) '${c.stat}:${c.cost}'], ['8:0', '9:1']);
    expect([for (final m in l.methods) '${m.getDisplayName()}:${m.getPointFormula()}'], ['Standard:25']);
  });

  test("RollingMethods.roll knows the game modes' roll(times,sides,top(n),reroll(n))", () {
    for (var i = 0; i < 50; i++) {
      expect(RollingMethods.roll('roll(4,6,top(3))'), inInclusiveRange(3, 18));
      expect(RollingMethods.roll('roll(4,6,top(3),reroll(1))'), inInclusiveRange(6, 18));
      expect(RollingMethods.roll('roll(3,6)'), inInclusiveRange(3, 18));
    }
    expect(RollingMethods.roll('roll(2,1)'), 2);
    for (var i = 0; i < 20; i++) {
      expect(RollingMethods.roll('roll(3,2,reroll(1))'), 6, reason: 'reroll(1): each d2 is 2');
    }
    expect(RollingMethods.roll('roll(5,1,top(3))'), 3);
  });

  testWidgets("the Summary tab shows the game mode's method, Java's totals line, and the facade's refusal", (tester) async {
    final c = load();
    c.chooseStatMethod(GameMode.statMethodPurchase, name: 'Standard');
    c.rollStats();
    tester.view.physicalSize = const Size(1600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    loadedDataSet.value = ds;
    currentCharacter.value = c;
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SummaryInfoTabWidget())));
    await tester.pump();
    expect(find.text('Purchase: Standard (25)'), findsWidgets);
    expect(find.text("'Standard' Points Spent: 0 of 25"), findsOneWidget);
    final roll = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Roll'));
    expect(roll.onPressed, isNull, reason: 'purchase mode: no Roll, as Java');

    Finder strField() => find.descendant(
        of: find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key as ValueKey).value}'.contains('_STR_')),
        matching: find.byType(TextField));
    await tester.enterText(strField(), '19');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.text('Cannot raise stat above 18 in Purchase Mode'), findsOneWidget);
    expect(score(c, 'STR'), 8);

    await tester.enterText(strField(), '14');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(score(c, 'STR'), 14);
    expect(find.text("'Standard' Points Spent: 6 of 25"), findsOneWidget);
    currentCharacter.value = null;
    loadedDataSet.value = null;
  });
}
