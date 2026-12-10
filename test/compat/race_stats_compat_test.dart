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

// FP-21: racial ability score changes from the port's own data/, as Java
// applies them: 3.5e Dwarf (via Dwarf ~ Hill), Elf and Wood Elf, Pathfinder
// Elf and Dwarf (via their "~ Ability Scores" traits), 3.5e and 3e Halfling
// (on the race itself). Also FP-4's race checks this change reaches: the
// languages and the granted racial traits.
//
// Run:  flutter test --tags compat --run-skipped test/compat/race_stats_compat_test.dart
// with USERPROFILE set to a test home folder. Runs inside guardedZone.
@Tags(['compat'])
library;

import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/system/character_manager.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';

void main() {
  test('racial ability score changes, 3.5e, Pathfinder and 3e', () async {
    final printed = <String>[], refused = <String>[];
    final seen = <String, Map<String, int>>{};
    final chains = <String, List<String>>{};
    final langs = <String, List<String>>{};
    final fromDefault = <String, List<String>>{};
    await guardedZone(printed: printed, refused: refused, () async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();
      Future<DataSet> load(String key, String mode) async {
        final camp = Globals.getCampaignList().firstWhere((c) => c.getKeyName() == key);
        final l = SourceFileLoader(NullDelegate(), [camp], mode);
        await l.run();
        return l.getDataSetFacade() as DataSet;
      }

      void make(String label, DataSet ds, String race, [List<(String, String)> chosen = const []]) {
        final c = CharacterManager.createNewCharacter(null, ds) as CharacterFacadeImpl
          ..restoreFromDataset(ds);
        try {
          for (final (cat, key) in chosen) {
            c.addSelectedAbility(cat, key);
          }
          c.setRace(ds.findRace(race)!);
          c.rebuildBonuses(ds);
          seen[label] = {
            for (final s in ds.stats)
              if (c.getRacialBonus(s) != 0) s.getAbb(): c.getRacialBonus(s)
          };
          chains[label] = c.getRaceGrantedAbilities().map((a) => a.getKeyName()).toList();
          langs[label] = ((c.toJson()['languageKeys'] as List?) ?? const []).cast<String>();
          final def = ds.findAbility('Internal', 'Default');
          fromDefault[label] = def == null
              ? const []
              : c.getGrantedAbilitiesFrom(def).map((a) => a.getKeyName()).toList();
        } finally {
          CharacterManager.closeCharacter(c);
        }
      }

      final rsrd = await load('3.5 RSRD', '35e');
      make('35e Dwarf', rsrd, 'Dwarf');
      make('35e Elf', rsrd, 'Elf');
      make('35e Wood Elf', rsrd, 'Elf', [('Internal', 'Elf ~ Wood')]);
      make('35e Halfling', rsrd, 'Halfling');
      final pf = await load('Pathfinder RPG Core Supplements', 'Pathfinder');
      make('PF Elf', pf, 'Elf');
      make('PF Dwarf', pf, 'Dwarf');
      make('PF Halfling', pf, 'Halfling');
      final srd3 = await load('3.0 SRD Basics', '3e');
      make('3e Halfling', srd3, 'Halfling');
    });
    expect(refused, isEmpty);
    for (final e in seen.entries) {
      // ignore: avoid_print
      print('FP-21 ${e.key}: ${e.value}  langs=${langs[e.key]}  traits=${chains[e.key]!.length}');
    }

    expect(seen['35e Dwarf'], {'CON': 2, 'CHA': -2});
    expect(chains['35e Dwarf'], contains('Dwarf ~ Hill'));
    expect(seen['35e Elf'], {'DEX': 2, 'CON': -2});
    expect(chains['35e Elf'], contains('Elf ~ High'));
    // A Wood Elf: its own change, and not the High Elf's.
    expect(chains['35e Wood Elf'], isNot(contains('Elf ~ High')));
    expect(seen['35e Wood Elf'], {'STR': 2, 'DEX': 2, 'CON': -2, 'INT': -2});
    expect(seen['35e Halfling'], {'STR': -2, 'DEX': 2});
    expect(seen['PF Elf'], {'DEX': 2, 'INT': 2, 'CON': -2});
    expect(chains['PF Elf'], contains('Elf ~ Ability Scores'));
    expect(seen['PF Dwarf'], {'CON': 2, 'WIS': 2, 'CHA': -2});
    expect(seen['PF Halfling'], {'DEX': 2, 'CHA': 2, 'STR': -2});
    expect(seen['3e Halfling'], {'STR': -2, 'DEX': 2});

    // FP-4: languages, and the racial traits granted.
    expect(langs['35e Dwarf'], containsAll(['Common', 'Dwarven']));
    expect(langs['35e Elf'], containsAll(['Common', 'Elven']));
    expect(langs['PF Elf'], containsAll(['Common', 'Elven']));
    expect(chains['35e Dwarf'], contains('Dwarf Racial Traits'));
    // The vision grants on the Internal "Default" ability (granted by
    // rsrd__stats.lst): ABILITY:...|Darkvision|PREVARGTEQ:DarkvisionRange,1
    // and Low-Light Vision behind LowLightRange / HasLowlightVision. FP-65
    // D2: judged on the variables, as Java: a Dwarf (darkvision 60) has
    // Darkvision and not Low-Light Vision, an Elf the other way round.
    // Before, review F1's interim kept both for everyone.
    expect(fromDefault['35e Dwarf'], contains('Darkvision'));
    expect(fromDefault['35e Dwarf'], isNot(contains('Low-Light Vision')));
    expect(fromDefault['35e Elf'], contains('Low-Light Vision'));
    expect(fromDefault['35e Elf'], isNot(contains('Darkvision')));
    expect(chains['PF Elf'], containsAll(['Elf ~ Keen Senses', 'Elf ~ Elven Immunities', 'Elf ~ Languages']));
  }, timeout: const Timeout(Duration(minutes: 5)));
}
