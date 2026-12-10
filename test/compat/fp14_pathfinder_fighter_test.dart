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

// FP-14: the Pathfinder Core `CATEGORY=Class|Fighter.MOD` lines
// (cr_abilities_class.lst) reach the Fighter ability in CATEGORY:Class, not
// the Fighter in CATEGORY:Special Ability, and a Fighter 1 gets the
// proficiencies they grant. Loads the port's own data/ and system/ (tagged
// compat: run with `flutter test --tags compat --run-skipped`). Runs inside
// guardedZone, which refuses any file under the user profile.
@Tags(['compat'])
library;

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/system/character_manager.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';

List<String> refs(Ability a) =>
    (a.getSafeListFor(ListKey.getConstant<String>('AUTO_ABILITY_REFS')) as List?)
        ?.cast<String>() ??
    const [];

void main() {
  test('PF Core: Fighter.MOD reaches the Class Fighter; a Fighter 1 has its proficiencies', () async {
    final printed = <String>[], refused = <String>[];
    await guardedZone(printed: printed, refused: refused, () async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();
      final core = Globals.getCampaignList()
          .firstWhere((c) => c.getKeyName() == 'Pathfinder RPG Core Supplements');
      final loader = SourceFileLoader(NullDelegate(), [core], 'Pathfinder');
      await loader.run();
      final ds = loader.getDataSetFacade() as DataSet;

      final classFighter = ds.findAbility('Class', 'Fighter')!;
      final saFighter = ds.findAbility('Special Ability', 'Fighter')!;
      expect(identical(classFighter, saFighter), isFalse);

      // From the .MOD lines (cr_abilities_class.lst 236-262), not the base line.
      expect(refs(classFighter), containsAll([
        'Internal|Weapon Prof ~ Martial',
        'Internal|Armor Prof ~ Heavy',
        'Internal|Armor Prof ~ Medium',
        'Internal|Armor Prof ~ Light',
        'Internal|Shield Prof',
        'Fighter Class Feature|Fighter ~ Bravery',
      ]));
      expect(refs(saFighter).where((r) => r.contains('Prof')), isEmpty);

      // A Fighter 1: class level 1 grants ABILITY:Class|AUTOMATIC|Fighter.
      final fighterClass = ds.findClass('Fighter')!;
      final c = CharacterManager.createNewCharacter(null, ds) as CharacterFacadeImpl
        ..restoreFromDataset(ds); // as the app does when a character is shown
      try {
        c.addCharacterLevels([fighterClass]);
        // FP-79 (review F1): the level grants it AUTOMATIC through the walk;
        // it is no longer copied into the chosen abilities.
        final selected = c.toJson()['selectedAbilities'] as Map;
        expect(selected['Class'] ?? const [], isNot(contains('Fighter')));
        // The proficiencies are gated on PREVARGTEQ:Fighter_CFP_Level,1, and
        // Fighter_CFP_Level = FighterLVL (a chain the bonus rounds settle).
        expect(c.getVariable('Fighter_CFP_Level'), 1);
        final granted = c.getShownGrantedAbilities()
            .map((a) => '${a.getCategory()}|${a.getKeyName()}')
            .toList();
        expect(granted, containsAll(
            ['Class|Fighter', 'Internal|Armor Prof ~ Heavy', 'Internal|Weapon Prof ~ Martial']));
        // The character's Class Fighter (as the facade finds it) grants the
        // two proficiency abilities. (Their AUTO:WEAPONPROF|TYPE=Martial is
        // not modelled by the port's AUTO token yet, so the weapon list itself
        // is not checked here.)
        final mine = ds.findSelectedAbility('Class', 'Fighter');
        expect(identical(mine, classFighter), isTrue);
        final chain = ds.autoGrantedAbilities(mine).map((a) => a.getKeyName()).toList();
        expect(chain, containsAll(['Armor Prof ~ Heavy', 'Weapon Prof ~ Martial']));
      } finally {
        CharacterManager.closeCharacter(c);
      }
    });
    expect(refused, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
