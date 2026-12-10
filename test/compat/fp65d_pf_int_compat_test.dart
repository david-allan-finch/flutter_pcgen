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

// FP-65 D1, M1 (after FP-84): INT gives skill points once, through the
// Intelligence line's own BONUS:MODSKILLPOINTS. Pathfinder's line
// (cr__stats.lst) is BONUS:MODSKILLPOINTS|NUMBER|var("STAT.3.MOD.NOEQUIP.NOTEMP")
// +BonusRetroSkillPoints, so it also needs D1 review F2's STAT.n terms.
// The 3.5e rule (BONUS:MODSKILLPOINTS|NUMBER|INT) is in skill_totals_test.
//
// Characters made in memory from PCG text, nothing saved.
// Run:  flutter test --tags compat --run-skipped test/compat/fp65d_pf_int_compat_test.dart
@Tags(['compat'])
library;

import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';

void main() {
  late DataSet pf;

  setUpAll(() async {
    final printed = <String>[], refused = <String>[];
    await guardedZone(() async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();
      final camp = Globals.getCampaignList().firstWhere((c) => c.getKeyName() == 'Pathfinder RPG Core Supplements');
      final l = SourceFileLoader(NullDelegate(), [camp], 'Pathfinder');
      await l.run();
      pf = l.getDataSetFacade() as DataSet;
    }, printed: printed, refused: refused);
    expect(refused, isEmpty, reason: 'the check touched a real user folder');
  });

  CharacterFacadeImpl fighter(int intScore) => PCGCharacterIO.read([
        'PCGVERSION:2.0', 'GAMEMODE:Pathfinder', 'CHARACTERNAME:PF Fighter',
        for (final s in ['STR', 'DEX', 'CON', 'WIS', 'CHA']) 'STAT:$s|SCORE:10',
        'STAT:INT|SCORE:$intScore', 'RACE:Human', 'CLASS:Fighter|LEVEL:1',
      ].join('\n'), dataset: pf)
        ..restoreFromDataset(pf)
        ..rebuildBonuses(pf);

  test("Pathfinder: the Intelligence line's MODSKILLPOINTS is the INT modifier", () {
    expect(fighter(14).getSkillPointBonus(), 2);
    expect(fighter(10).getSkillPointBonus(), 0);
    expect(fighter(8).getSkillPointBonus(), -1);
  });

  test('Pathfinder: INT counts once in a new level\'s points', () {
    final at14 = fighter(14).skillPointsForNewLevel('Fighter', 2, 2);
    final at10 = fighter(10).skillPointsForNewLevel('Fighter', 2, 2);
    expect(at14 - at10, 2, reason: 'INT 14 is +2 a level, not +4');
  });
}
