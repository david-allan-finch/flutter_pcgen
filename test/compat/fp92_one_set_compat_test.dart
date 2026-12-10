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

// FP-92: the Summary shows the numbers the export prints, for multi-class
// characters (the auditor's app check A1 to A9: the Summary had rules of its
// own for saves, speed, attacks and XP, and the export's EXP.NEXT printed the
// current XP).
//
// pcgen-java's 35e_Bard (Bard 4 / Rogue 1) and 35e_Jango (three classes),
// opened from a temp copy, nothing saved. Each Summary value is read from the
// widget and compared with the export token of the same character and with
// Java's sheet (testsuite/csheets/<name>.xml).
//
// Run:  flutter test --tags compat --run-skipped test/compat/fp92_one_set_compat_test.dart
@Tags(['compat'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/tabs/summary_info_tab.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/system/character_manager.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';

Campaign? _campaign(String name) {
  final k = Globals.getCampaignKeyed(name);
  if (k != null) return k;
  final lower = name.toLowerCase();
  for (final c in Globals.getCampaignList()) {
    if (c.getDisplayName().toLowerCase() == lower || c.getKeyName().toLowerCase() == lower) return c;
  }
  return null;
}

Future<CharacterFacadeImpl> _open(String file, Directory tmp) async {
  final text = File('${pcgenJavaDir()}/code/testsuite/PCGfiles/$file').readAsStringSync();
  var gameMode = '';
  final camps = <Campaign>[];
  for (final l in text.split(RegExp(r'\r\n?|\n'))) {
    if (l.startsWith('GAMEMODE:')) gameMode = l.substring(9).trim();
    if (l.startsWith('CAMPAIGN:')) {
      for (final n in l.trim().substring(9).split('|CAMPAIGN:')) {
        camps.add(_campaign(n.trim())!);
      }
    }
  }
  final loader = SourceFileLoader(NullDelegate(), camps, gameMode);
  await loader.run();
  registerLoadedSources(gameMode, loader.getDataSetFacade()!, camps.map((c) => c.getDisplayName()));
  final f = File('${tmp.path}/${file}ft')..writeAsStringSync(text);
  return (await CharacterFileIO.load(f.path, dataset: datasetRegistry[gameMode.toLowerCase()]))!;
}

/// Java's sheet values for each character (testsuite/csheets).
const _java = {
  '35e_Bard.pcg': {
    'Fort': '+1', 'Ref': '+7', 'Will': '+4', 'BAB': '+3', 'Melee Atk': '+3', 'Ranged Atk': '+4',
    'Initiative': '+1', 'move': 'Walk 30 ft.', 'next': '15000', 'baseAttack': '+3',
  },
  '35e_Jango.pcg': {
    'Fort': '+2', 'Ref': '+0', 'Will': '+0', 'BAB': '+7/+2', 'Melee Atk': '+7/+2', 'Ranged Atk': '+7/+2',
    'Initiative': '+0', 'move': 'Walk 30 ft.', 'next': '28000', 'baseAttack': '+7/+2',
  },
};

void main() {
  final chars = <String, CharacterFacadeImpl>{};
  late Directory tmp;
  // 35e_Bard's data set (SRD 3.5 for Players); Jango's replaces it in the
  // registry.
  late DataSet srd;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp92_compat_');
    expect(isForbiddenPath(tmp.path), isFalse);
    final printed = <String>[], refused = <String>[];
    await guardedZone(() async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();
      for (final f in _java.keys) {
        chars[f] = await _open(f, tmp);
        if (f == '35e_Bard.pcg') srd = datasetRegistry['35e'] as DataSet;
      }
    }, printed: printed, refused: refused);
    expect(refused, isEmpty, reason: 'the check touched a real user folder');
  });
  tearDownAll(() {
    currentCharacter.value = null;
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  /// The value shown under the chip labelled [label] (combat and save chips:
  /// a Column of the label's Text and the value's Text).
  String chip(WidgetTester tester, String label) {
    final col = find.ancestor(of: find.text(label), matching: find.byType(Column)).first;
    final texts = tester.widgetList<Text>(find.descendant(of: col, matching: find.byType(Text)));
    return texts.map((t) => t.data ?? '').where((s) => s != label).first;
  }

  for (final file in _java.keys) {
    testWidgets('$file: the Summary shows the export\'s numbers, which are Java\'s', (tester) async {
      final c = chars[file]!;
      final java = _java[file]!;
      final tok = PcgenTokenContext(c, c.dataSet);
      tester.view.physicalSize = const Size(1600, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      currentCharacter.value = c;
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SummaryInfoTabWidget())));
      await tester.pump();

      // A1: saves, from the facade, as the export's CHECK.n.TOTAL.
      final saveTok = {'Fort': 'CHECK.0.TOTAL', 'Ref': 'CHECK.1.TOTAL', 'Will': 'CHECK.2.TOTAL'};
      for (final s in saveTok.entries) {
        expect(chip(tester, s.key), tok.pcstring(s.value), reason: '${s.key}: Summary = export');
        expect(chip(tester, s.key), java[s.key], reason: '${s.key}: Java');
      }
      // A3: the attack lines, the number of attacks from the BAB.
      expect(chip(tester, 'Melee Atk'), tok.pcstring('ATTACK.MELEE.TOTAL'));
      expect(chip(tester, 'Melee Atk'), java['Melee Atk']);
      expect(chip(tester, 'Ranged Atk'), tok.pcstring('ATTACK.RANGED.TOTAL'));
      expect(chip(tester, 'Ranged Atk'), java['Ranged Atk']);
      // The BAB chip is the base attack cycle, as Java's Summary shows it
      // (the sheet's <bab> is ATTACK.MELEE.BASE, one number).
      expect(chip(tester, 'BAB'), tok.pcstring('ATTACK.MELEE'));
      expect(chip(tester, 'BAB'), java['BAB']);
      expect(chip(tester, 'Initiative'), java['Initiative'], reason: 'the tab showed the DEX modifier alone');
      // A2: the movement line, as MOVEMENT.
      expect(find.textContaining(tok.pcstring('MOVEMENT')), findsOneWidget);
      expect(tok.pcstring('MOVEMENT'), java['move']);
      // A9: the next level's XP from the game mode's table.
      expect(find.text(' / ${java['next']}'), findsOneWidget, reason: 'Summary XP row');
      expect(tok.pcstring('EXP.NEXT'), java['next'], reason: 'the export printed the current XP');
      // A8: the Standard sheet's BASE ATTACK box is ATTACK.MELEE: the BAB's cycle.
      expect(tok.pcstring('ATTACK.MELEE'), java['baseAttack']);
      // A4: no stored current HP: the box shows the maximum, not 0.
      final hpBox = tester.widgetList<TextField>(find.byType(TextField))
          .where((t) => t.decoration?.hintText == 'cur').single;
      expect(hpBox.controller!.text, '${c.getMaxHP()}');
      expect(c.getMaxHP(), greaterThan(0));
    });
  }

  // ac-check of FP-92: Bard and Jango cannot tell these breakages apart. A
  // Human Fighter 4 (STR 16, DEX 12, Improved Initiative), made in memory on
  // the same 3.5e data: BAB +4, one attack; melee +4 +3 = +7 (attacks
  // counted from the total would give +7/+2; the base line reads +4);
  // initiative +1 DEX +4 feat = +5 (DEX alone: +1); ranged +4 +1 = +5.
  CharacterFacadeImpl fighter4() {
    final ds = srd;
    return PCGCharacterIO.read([
      'PCGVERSION:2.0', 'GAMEMODE:35e', 'CAMPAIGN:SRD 3.5 for Players', 'CHARACTERNAME:FP92 Fighter',
      'STAT:STR|SCORE:16', 'STAT:DEX|SCORE:12', 'STAT:CON|SCORE:10',
      'STAT:INT|SCORE:10', 'STAT:WIS|SCORE:10', 'STAT:CHA|SCORE:10',
      'RACE:Human', 'CLASS:Fighter|SUBCLASS:None|LEVEL:4',
      'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Improved Initiative',
    ].join('\n'), dataset: ds)
      ..restoreFromDataset(ds);
  }

  testWidgets('Fighter 4 with STR 16 and Improved Initiative: one attack at +7, initiative +5 (ac-check)',
      (tester) async {
    final c = fighter4();
    final tok = PcgenTokenContext(c, c.dataSet);
    tester.view.physicalSize = const Size(1600, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    currentCharacter.value = c;
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SummaryInfoTabWidget())));
    await tester.pump();
    expect(chip(tester, 'BAB'), '+4');
    expect(chip(tester, 'Melee Atk'), '+7', reason: 'one attack (BAB +4), STR +3');
    expect(chip(tester, 'Ranged Atk'), '+5');
    expect(chip(tester, 'Initiative'), '+5', reason: 'DEX +1 and Improved Initiative +4');
    expect(chip(tester, 'Melee Atk'), tok.pcstring('ATTACK.MELEE.TOTAL'));
    expect(chip(tester, 'Initiative'), tok.pcstring('INITIATIVEMOD'));
  });

  testWidgets('a new character shows its maximum HP as current HP, not 0 (A4)', (tester) async {
    final ds = srd;
    final c = CharacterManager.createNewCharacter(null, ds) as CharacterFacadeImpl
      ..restoreFromDataset(ds);
    addTearDown(() => CharacterManager.closeCharacter(c));
    c.addCharacterLevels([ds.classes.firstWhere((k) => k.getKeyName() == 'Fighter')]);
    expect(c.getMaxHP(), greaterThan(0));
    expect(c.getHP(), c.getMaxHP());
    tester.view.physicalSize = const Size(1600, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    currentCharacter.value = c;
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SummaryInfoTabWidget())));
    await tester.pump();
    final hpBox = tester.widgetList<TextField>(find.byType(TextField))
        .where((t) => t.decoration?.hintText == 'cur').single;
    expect(hpBox.controller!.text, '${c.getMaxHP()}');
  });
}
