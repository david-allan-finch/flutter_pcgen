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

// FP-26: after Pathfinder Core loads, its casters have spells and each spell
// is on each class list its CLASSES token names (Java's ClassesToken), with
// no joined "Bard,Cleric,..." class; a level-2 Cleric and a level-2 Wizard
// are offered spell levels 0 and 1. Loads the port's own data/ (tagged
// compat: run with `flutter test --tags compat --run-skipped`) inside
// guardedZone, which refuses any file under the user profile.
@Tags(['compat'])
library;

import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/core/spell/spell_lists.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';

void main() {
  test('PF Core: spell class lists split as Java; casters offered their levels', () async {
    final printed = <String>[], refused = <String>[];
    late DataSet ds;
    await guardedZone(printed: printed, refused: refused, () async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();
      final core = Globals.getCampaignList()
          .firstWhere((c) => c.getKeyName() == 'Pathfinder RPG Core Supplements');
      final loader = SourceFileLoader(NullDelegate(), [core], 'Pathfinder');
      await loader.run();
      ds = loader.getDataSetFacade() as DataSet;
    });
    expect(refused, isEmpty);

    final wizard = ds.classes.firstWhere((c) => c.getKeyName() == 'Wizard');
    final cleric = ds.classes.firstWhere((c) => c.getKeyName() == 'Cleric');
    expect(wizard.hasSpells, isTrue);
    expect(cleric.hasSpells, isTrue);

    final clw = ds.spells.firstWhere((s) => s.getKeyName() == 'Cure Light Wounds');
    expect({
      for (final c in ['Cleric', 'Bard', 'Druid', 'Paladin', 'Ranger', 'Wizard'])
        c: spellLevelForClass(clw, c)
    }, {'Cleric': 1, 'Bard': 1, 'Druid': 1, 'Paladin': 1, 'Ranger': 2, 'Wizard': null});
    final fireball = ds.spells.firstWhere((s) => s.getKeyName() == 'Fireball');
    expect(spellLevelForClass(fireball, 'Wizard'), 3);
    expect(spellLevelForClass(fireball, 'Sorcerer'), 3);

    // No spell carries a joined class name any more (the auditor's
    // "Bard,Cleric,Druid,Sorcerer,Wizard (5 spells)" heading).
    final joined = <String>{
      for (final s in ds.spells)
        for (final e in s.getClassLevels())
          if (e.classKey.contains(',')) e.classKey
    };
    expect(joined, isEmpty);

    final c2 = classSpellList(ds.spells, 'Cleric', maxLevel: cleric.maxSpellLevelAt(2));
    final w2 = classSpellList(ds.spells, 'Wizard', maxLevel: wizard.maxSpellLevelAt(2));
    // ignore: avoid_print
    print('FP-26 Cleric 2: ${{for (final e in c2.entries) e.key: e.value.length}}  '
        'Wizard 2: ${{for (final e in w2.entries) e.key: e.value.length}}  '
        'spells: ${ds.spells.length}');
    expect(c2.keys.toSet(), {0, 1});
    expect(w2.keys.toSet(), {0, 1});
    expect(c2[1]!.map((s) => s.getKeyName()), containsAll(['Cure Light Wounds', 'Bless']));
    expect(w2[1]!.map((s) => s.getKeyName()), contains('Magic Missile'));
    expect(w2[0]!.length, greaterThan(10));
  }, timeout: const Timeout(Duration(minutes: 5)));
}
