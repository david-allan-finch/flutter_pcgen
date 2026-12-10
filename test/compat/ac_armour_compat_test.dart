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

// FP-22: real characters' AC with their armour and shields, as Java's sheet.
//
// The auditor's FP-4 characters (auditor-work\FP-4\pcg, read only):
//   Tordek, 3.5e Fighter 2 / Cleric 2, DEX 13, Chainmail and a Heavy Steel
//   Shield: AC 10 + 1 + 5 + 2 = 18; armour check penalty -5 - 2 = -7.
//   Merisiel, Core Rulebook, Elf, base DEX 16 (the file's STAT SCORE) + 2
//   racial = 18 (FP-21; before it the port left out the Elf's +2 and this
//   test said 15 and 13), Leather Armor: AC 10 + 4 + 2 = 16.
// Each is opened as the app opens it (its campaigns, under its file's game
// mode), then unequipped through the facade, then saved and read back.
//
// Run:  flutter test --tags compat --run-skipped test/compat/ac_armour_compat_test.dart
@Tags(['compat'])
library;

import 'dart:io';

import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';

String _auditPcg(String name) {
  // test/compat -> wt/fp7-rework -> teamPersonal
  final dir = Platform.environment['FP_AUDIT_PCG'] ??
      '${Directory.current.parent.parent.path}/auditor-work/FP-4/pcg';
  return '$dir/$name';
}

/// Loads the file's campaigns under its GAMEMODE, as the open flow does.
Future<DataSet> _sourcesFor(String text) async {
  final mode = RegExp(r'^GAMEMODE:(.*)$', multiLine: true).firstMatch(text)!.group(1)!.trim();
  final names = RegExp(r'^CAMPAIGN:(.*)$', multiLine: true)
      .allMatches(text).map((m) => m.group(1)!.trim()).toList();
  final camps = <Campaign>[
    for (final n in names)
      Globals.getCampaignList().firstWhere(
          (c) => c.getDisplayName().toLowerCase() == n.toLowerCase() ||
              c.getKeyName().toLowerCase() == n.toLowerCase()),
  ];
  final loader = SourceFileLoader(NullDelegate(), camps, mode);
  await loader.run();
  return loader.getDataSetFacade()!;
}

Map<String, int> _ac(CharacterFacadeImpl c) => {
      'AC': c.getAC(),
      'armor': c.getArmorBonus(),
      'shield': c.getShieldBonus(),
      'acp': c.getArmorCheckPenalty(),
    };

void main() {
  final results = <String, Map<String, int>>{};
  final printed = <String>[], refused = <String>[];

  setUpAll(() async {
    await guardedZone(() async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();

      // Tordek.
      final tText = File(_auditPcg('Audit Tordek - 35e - saved after reload.pcg')).readAsStringSync();
      final tDs = await _sourcesFor(tText);
      loadedDataSet.value = tDs;
      final t = PCGCharacterIO.read(tText, dataset: tDs);
      final climb = tDs.skills.firstWhere((s) => s.getDisplayName() == 'Climb');
      results['tordek'] = {..._ac(t), 'climbAcp': t.getSkillArmorCheck(climb)};
      final shieldSlot = (t.toJson()['equippedSlots'] as Map).entries
          .firstWhere((e) => e.value.toString().toLowerCase().contains('shield'));
      final shieldKey = shieldSlot.value as String;
      t.unequipItem(shieldKey, carry: true);
      results['tordek no shield'] = {..._ac(t), 'climbAcp': t.getSkillArmorCheck(climb)};
      final tSaved = CharacterFileIO.saveText(t);
      final t2 = PCGCharacterIO.read(tSaved, dataset: tDs);
      results['tordek no shield reloaded'] = {..._ac(t2), 'climbAcp': t2.getSkillArmorCheck(climb)};
      t2.equipItem(shieldSlot.key as String, shieldKey);
      final t3 = PCGCharacterIO.read(CharacterFileIO.saveText(t2), dataset: tDs);
      results['tordek shield back reloaded'] = {..._ac(t3), 'climbAcp': t3.getSkillArmorCheck(climb)};

      // Merisiel.
      final mText = File(_auditPcg('Audit Merisiel - Pathfinder - saved after reload.pcg')).readAsStringSync();
      final mDs = await _sourcesFor(mText);
      loadedDataSet.value = mDs;
      final m = PCGCharacterIO.read(mText, dataset: mDs);
      results['merisiel'] = _ac(m);
      final armourKey = (m.toJson()['equippedSlots'] as Map)
          .values.firstWhere((v) => v.toString().toLowerCase().contains('leather')) as String;
      m.unequipItem(armourKey, carry: true);
      results['merisiel no armour'] = _ac(m);
      final m2 = PCGCharacterIO.read(CharacterFileIO.saveText(m), dataset: mDs);
      results['merisiel no armour reloaded'] = _ac(m2);
      loadedDataSet.value = null;
    }, printed: printed, refused: refused);
    // ignore: avoid_print
    print('FP-22 AC: $results');
  });

  test('the check touched no real user folder', () => expect(refused, isEmpty));

  test('Tordek: chainmail and heavy steel shield give AC 18, and the armour '
      'check penalty reaches Climb', () {
    expect(results['tordek'], {'AC': 18, 'armor': 5, 'shield': 2, 'acp': -7, 'climbAcp': -7});
  });

  test('Tordek: taking the shield off takes its AC and penalty off at once, '
      'and the same after a save and reload', () {
    const want = {'AC': 16, 'armor': 5, 'shield': 0, 'acp': -5, 'climbAcp': -5};
    expect(results['tordek no shield'], want);
    expect(results['tordek no shield reloaded'], want);
    expect(results['tordek shield back reloaded'], results['tordek']);
  });

  test('Merisiel: leather armour gives AC 16', () {
    expect(results['merisiel'], {'AC': 16, 'armor': 2, 'shield': 0, 'acp': 0});
  });

  test('Merisiel: taking the armour off gives AC 14, and the same after a '
      'save and reload', () {
    const want = {'AC': 14, 'armor': 0, 'shield': 0, 'acp': 0};
    expect(results['merisiel no armour'], want);
    expect(results['merisiel no armour reloaded'], want);
  });
}
