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

// FP-140: the two PRE tests of per-auditor's FP-138 check, on pcgen-java's
// own characters with the real 3.5e data, through the facade's
// abilityPrereqFailures (the Abilities tab's judge since FP-138, with the hooks):
// - D1, the giant (35e_CloudGiantHalfDragon): Improved Natural Armor's
//   PREVARGTEQ:BONUS.COMBAT.AC.NaturalArmor,1 passes, as Java (the export
//   token BONUS.COMBAT.AC.NaturalArmor is its natural armour bonus; the
//   port read an unknown variable, 0).
// - D2, the psion (35e_Quasvin): Improved Natural Attack's
//   PREWEAPONPROF:1,TYPE.Natural fails, as Java (no natural weapon; the
//   port counted every TYPE part as met).
//
// Opened from temp copies, nothing saved.
// Run:  flutter test --tags compat --run-skipped test/compat/fp140_pre_compat_test.dart
@Tags(['compat'])
library;

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/io/migration/migration_utils.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_pcgen/src/system/campaign_match.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';

Future<CharacterFacadeImpl> _open(String file, Directory tmp) async {
  final text = File('${pcgenJavaDir()}/code/testsuite/PCGfiles/$file').readAsStringSync();
  var gameMode = '', version = '';
  final names = <String>[];
  for (final l in text.split(RegExp(r'\r\n?|\n'))) {
    if (l.startsWith('GAMEMODE:')) gameMode = l.substring(9).trim();
    if (l.startsWith('VERSION:')) version = l.substring(8).trim();
    if (l.startsWith('CAMPAIGN:')) names.addAll(l.trim().substring(9).split('|CAMPAIGN:').map((s) => s.trim()));
  }
  final match = matchFileCampaigns(names, gameMode, Globals.getCampaignList(),
      pcgVersion: MigrationUtils.convertVersionToNumber(version));
  final loader = SourceFileLoader(NullDelegate(), match.found, gameMode);
  await loader.run();
  registerLoadedSources(gameMode, loader.getDataSetFacade()!, match.found.map((c) => c.getDisplayName()));
  final f = File('${tmp.path}/$file')..writeAsStringSync(text);
  return (await CharacterFileIO.load(f.path, dataset: datasetRegistry[gameMode.toLowerCase()]))!;
}

void main() {
  late CharacterFacadeImpl giant, psion;
  late Directory tmp;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp140_compat_');
    expect(isForbiddenPath(tmp.path), isFalse);
    final printed = <String>[], refused = <String>[];
    await guardedZone(() async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();
      giant = await _open('35e_CloudGiantHalfDragon.pcg', tmp);
      psion = await _open('35e_Quasvin.pcg', tmp);
    }, printed: printed, refused: refused);
    expect(refused, isEmpty, reason: 'the check touched a real user folder');
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  /// The feat's [type] prerequisites, judged as the Abilities tab judges them
  /// (FP-138: the facade's abilityPrereqFailures).
  List<bool> judge(CharacterFacadeImpl c, String feat, String type) {
    final a = (c.dataSet as DataSet).findAbility('FEAT', feat)!;
    final failures = c.abilityPrereqFailures(a);
    return [
      for (final p in a.getSafeListFor(ListKey.getConstant<ParsedPrereq>('PARSED_PREREQ')))
        if (p.type == type) !failures.contains('${p.type}:${p.raw}'),
    ];
  }

  test('D1: the giant meets PREVARGTEQ:BONUS.COMBAT.AC.NaturalArmor,1 (the export token)', () {
    expect(giant.prereqExportVariable('BONUS.COMBAT.AC.NaturalArmor'), greaterThanOrEqualTo(1));
    expect(judge(giant, 'Improved Natural Armor', 'PREVARGTEQ'), [true]);
    expect(psion.prereqExportVariable('BONUS.COMBAT.AC.NaturalArmor'), 0);
    expect(judge(psion, 'Improved Natural Armor', 'PREVARGTEQ'), [false]);
  });

  test('D2: Improved Natural Attack: the psion fails PRETOTALAB:4 (BAB +2), as Java', () {
    // Java's reason: PRETOTALAB:4 (PreTotalABTester; the psion's BAB is +2).
    // PREWEAPONPROF:1,TYPE.Natural it meets in Java too: its Unarmed Strike
    // and Grapple proficiencies are of type Simple, but the items of those
    // names are Weapon.Natural (PreWeaponProfTester's second test).
    expect(judge(psion, 'Improved Natural Attack', 'PRETOTALAB'), [false]);
    expect(judge(psion, 'Improved Natural Attack', 'PREWEAPONPROF'), [true]);
    expect([for (final p in psion.weaponProfsForPrereq()) if (psion.weaponProfIsType(p, 'Natural')) p],
        unorderedEquals(['Unarmed Strike', 'Grapple']));
    // The giant: BAB +12.
    expect(judge(giant, 'Improved Natural Attack', 'PRETOTALAB'), [true]);
    expect(judge(giant, 'Improved Natural Attack', 'PREWEAPONPROF'), [true]);
  });
}
