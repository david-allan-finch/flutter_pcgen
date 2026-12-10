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

// FP-19 (the FP-8 Paladin case): Ultimate Combat's Empyreal Knight renames
// the Paladin's Special Mount to "Empyreal Companion". The ability's
// FOLLOWERS and COMPANIONLIST name that list, and uc_companionmods.lst has
// the companion mods of TYPE:Empyreal Companion. Reads the port's own data/
// (tagged compat: run with `flutter test --tags compat --run-skipped`).
@Tags(['compat'])
library;

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/integer_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/helper/follower_limit.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/character/companion_mod.dart';
import 'package:flutter_pcgen/src/persistence/lst/ability_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/companion_mod_loader.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_test/flutter_test.dart';

// FP-195: in the data folder in use (FP_PCGEN_ROOT's, else the port's).
final uc = '${ConfigurationSettings.getPccFilesDir()}/pathfinder/paizo/roleplaying_game/ultimate_combat';

CampaignSourceEntry entry(String file) =>
    CampaignSourceEntry(Campaign(), Uri.file(File('$uc/$file').absolute.path).toString());

void main() {
  test('Empyreal Companion: the ability names the list, and its companion mods load', () async {
    final ctx = RuntimeLoadContext();
    // The categories the file uses, as Pathfinder's category files define
    // them (FP-50: an unknown category is refused, as Java).
    for (final c in ['Archetype', 'Internal', 'Special Ability']) {
      AbilityCategory(c);
    }
    await CompanionModLoader().loadLstFiles(ctx, [entry('uc_companionmods.lst')]);
    await AbilityLoader().loadLstFiles(ctx, [entry('uc_abilities_class.lst')]);

    final mods = ctx.getReferenceContext().getAllConstructed<CompanionMod>(CompanionMod)
        .where((m) => m.getCompanionList() == 'Empyreal Companion')
        .toList();
    expect(mods, hasLength(22));
    // FOLLOWER:EmpyrealCompanion=N: a variable (DEFINE on the ability).
    expect(mods.map((m) => m.getVariableApplied('EmpyrealCompanion')).toSet(), containsAll([1, 2, 3, 4]));
    expect(mods.any((m) => m.getInt(IntegerKey.hitDie) == 1), isTrue);

    final mount = ctx.getReferenceContext().getAllConstructed<Ability>(Ability)
        .firstWhere((a) => a.getKeyName() == 'Empyreal Knight ~ Special Mount');
    // FP-63 N5: FOLLOWERS is one Java FollowerLimit (before, two loose
    // strings in FOLLOWERS_LIST).
    final fl = mount.getSafeListFor<FollowerLimit>(ListKey.getConstant<FollowerLimit>('FOLLOWERS')).single;
    expect(fl.getCompanionList().get().getKeyName(), 'Empyreal Companion');
    expect(fl.getValue().toString(), '1');
    expect(mount.getSafeListFor<String>(ListKey.getConstant<String>('COMPANION_LIST')).single,
        startsWith('Empyreal Companion|Companion (Boar)'));
  }, timeout: const Timeout(Duration(minutes: 2)));
}
