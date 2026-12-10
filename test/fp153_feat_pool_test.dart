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

// FP-153 point 3: the feat pool from the facade, as Java (pcgen-java
// 798dca368e): PlayerCharacter.getTotalAbilityPool / getBonusFeatPool /
// getNumFeatsFromLevels / getAbilityPoolSpent, PCClass.addFeatPoolBonus, the
// race's STARTFEATS (StartfeatsToken: BONUS:FEAT|POOL), LEVELSPERFEAT and the
// .pcg FEATPOOL line (the user's pool bonus); CharacterAbilities
// getTotalSelections / getRemainingSelections. Before, the abilities tab had
// its own rule: 1 + level/3, +1 for a race named Human, Fighter and Wizard
// bonus feats by class name.
// Tiny data in a temp folder and a game mode made here; nothing is saved.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/tabs/abilities_info_tab.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP153F';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _files = <String, String>{
  'FILE_STAT': 'Strength\tSORTKEY:1\tABB:STR\tKEY:STR\tSTATMOD:floor(SCORE/2)-5\n',
  'FILE_RACE': 'Dwarf\tSIZE:M\tMOVE:Walk,20\tSTARTFEATS:1\n'
      'Human\tSIZE:M\tMOVE:Walk,30\tSTARTFEATS:1\tBONUS:ABILITYPOOL|FEAT|1\n'
      'Blob\tSIZE:M\tMOVE:Walk,10\n',
  'FILE_SIZE': 'Medium\tABB:M\tDISPLAYNAME:Medium\tISDEFAULTSIZE:Y\n',
  'FILE_CLASS': 'CLASS:Fighter\tHD:10\tTYPE:Base.PC\n'
      'CLASS:Wizard\tHD:4\tTYPE:Base.PC\n'
      'CLASS:Brute\tHD:8\tTYPE:Base.PC\tLEVELSPERFEAT:4\n'
      'CLASS:Slime\tHD:8\tTYPE:Base.PC\tLEVELSPERFEAT:2|LEVELTYPE=Goo\n'
      'CLASS:Husk\tHD:8\tTYPE:Base.PC\tLEVELSPERFEAT:0\n',
  'FILE_ABILITY': 'Alertness\tCATEGORY:FEAT\tTYPE:General\n'
      'Dear Feat\tCATEGORY:FEAT\tTYPE:General\tCOST:2\n',
};

late GameMode gm;

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    // The game mode's FEAT category (35e's miscinfo ABILITYCATEGORY:FEAT line
    // registers it in the app) and its BONUSFEATLEVELSTARTINTERVAL:3|3.
    expect(AbilityCategory.feat.getKeyName(), 'FEAT');
    SystemCollections.addToGameModeList(gm = GameMode(_mode)..setBonusFeatLevels('3|3'));
    tmp = Directory.systemTemp.createTempSync('fp153f_');
    final c = Campaign()
      ..setName('FP153F Test')
      ..setKeyName('FP153F Test');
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

  CharacterFacadeImpl load(String race, {List<String> extra = const []}) => PCGCharacterIO.read(
          ['PCGVERSION:2.0', 'GAMEMODE:$_mode', 'CHARACTERNAME:FP153F', 'STAT:STR|SCORE:10', 'RACE:$race', ...extra]
              .join('\n'),
          dataset: ds)
    ..restoreFromDataset(ds);

  void levels(CharacterFacadeImpl c, String cls, int n) {
    for (var i = 0; i < n; i++) {
      c.addCharacterLevels([ds.findClass(cls)!]);
    }
  }

  test("STARTFEATS and the game mode's start|range: 0 at level 0 (PRELEVEL/PREHD), 1 at 1-2, +1 at 3, 6, 9", () {
    final c = load('Dwarf');
    final got = <int>[c.totalFeatSelections()];
    for (var l = 1; l <= 9; l++) {
      levels(c, 'Fighter', 1);
      got.add(c.totalFeatSelections());
    }
    expect(got, [0, 1, 1, 2, 2, 2, 3, 3, 3, 4],
        reason: "StartfeatsToken's BONUS has PREMULT:1,[PREHD:MIN=1],[PRELEVEL:MIN=1]");
  });

  test('the start adjustment is taken once, off the first level\'s class (Fighter 4 / Wizard 2: 3)', () {
    final c = load('Dwarf');
    levels(c, 'Fighter', 4);
    levels(c, 'Wizard', 2);
    expect(c.totalFeatSelections(), 3);
    final w = load('Dwarf');
    levels(w, 'Wizard', 2);
    expect(w.totalFeatSelections(), 1, reason: 'level 2: the first feat only; no Wizard bonus feat by name');
  });

  test('BONUS:ABILITYPOOL|FEAT and STARTFEATS: a Human gets 2 at level 1; a race without STARTFEATS 0', () {
    final h = load('Human');
    levels(h, 'Fighter', 1);
    expect(h.totalFeatSelections(), 2);
    final b = load('Blob');
    levels(b, 'Fighter', 1);
    expect(b.totalFeatSelections(), 0, reason: 'no race bonus feat by name, as Java');
  });

  test('LEVELSPERFEAT: its own count (and |LEVELTYPE=), no level-rule bonus; 0 gives none', () {
    final c = load('Blob');
    levels(c, 'Brute', 8);
    expect(c.totalFeatSelections(), 2, reason: '8/4, and 8 levels pass the start: 1 + 0 - 1 = 0');
    final s = load('Blob');
    levels(s, 'Slime', 5);
    expect(s.totalFeatSelections(), 2, reason: 'floor(5/2), then 1 + 0 - 1');
    final h = load('Blob');
    levels(h, 'Husk', 6);
    expect(h.totalFeatSelections(), 0);
  });

  test("the spent pool is each feat's COST; the .pcg FEATPOOL line adds to the total", () {
    final c = load('Human', extra: ['FEATPOOL:2.0']);
    levels(c, 'Fighter', 3);
    expect(c.totalFeatSelections(), 5, reason: '1 STARTFEATS + 1 ABILITYPOOL + 1 at level 3 + 2 FEATPOOL');
    c.addSelectedAbility('FEAT', 'Alertness');
    c.addSelectedAbility('FEAT', 'Dear Feat');
    expect(c.featPoolSpent(), 3);
    expect(c.remainingFeatSelections(), 2);
  });

  test("other start|range rules: Pathfinder's 3|2 (1, 1, 2, 2, 3) and 4|2 (the start adjustment is start/range)", () {
    try {
      gm.bonusFeatLevels[0] = '3|2';
      final c = load('Dwarf');
      final pf = <int>[];
      for (var l = 1; l <= 5; l++) {
        levels(c, 'Fighter', 1);
        pf.add(c.totalFeatSelections());
      }
      expect(pf, [1, 1, 2, 2, 3]);
      gm.bonusFeatLevels[0] = '4|2';
      final d = load('Dwarf');
      final other = <int>[];
      for (var l = 1; l <= 6; l++) {
        levels(d, 'Fighter', 1);
        other.add(d.totalFeatSelections());
      }
      // max(CL-2,0)/2, and from level 4 1 + that - 2: 1, 1, 1, 1, 1, 2.
      expect(other, [1, 1, 1, 1, 1, 2]);
    } finally {
      gm.bonusFeatLevels[0] = '3|3';
    }
  });

  testWidgets("the abilities tab shows the facade's pool: a Human Fighter 3 with one feat", (tester) async {
    final c = load('Human');
    levels(c, 'Fighter', 3);
    c.addSelectedAbility('FEAT', 'Alertness');
    tester.view.physicalSize = const Size(1600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    loadedDataSet.value = ds;
    currentCharacter.value = c;
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: AbilitiesInfoTab())));
    await tester.pump();
    // FP-158: Java's pool table (Category, Total, Remaining), not a bar.
    Finder inTable(String t) => find.descendant(of: find.byType(Table), matching: find.text(t));
    expect(inTable('Remaining'), findsOneWidget);
    expect(inTable('3'), findsOneWidget, reason: 'total; before: 1 + 3/3 + 1 Human + 1 Fighter = 4');
    expect(inTable('2'), findsOneWidget, reason: 'remaining');
    currentCharacter.value = null;
    loadedDataSet.value = null;
  });
}
