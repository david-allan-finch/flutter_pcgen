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

// FP-151 G11: PREEQUIP in a bonus is judged as Java's PreEquipTester (any
// equipped item, weapon or not: TYPE.a.b needs all the types, BASEITEM=, a
// name, % ends a wildcard). Before, it always passed, so 5e's
// `BONUS:VAR|DisableDexForAC|1|PREEQUIP:1,TYPE.HeavyArmor` (srd5_abilities,
// AC Tracker ~ Default) was on for everyone, and the DEX part of AC
// (AC_Ability_Score_Bonus .. AC_Output_Ability_Score, ur_abilities) was 0.
// A tiny data set from LST text in a temp folder; nothing is saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/settings_handler.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    SettingsHandler.setRuleCheck('SYS_WTPSK', true);
    tmp = Directory.systemTemp.createTempSync('fp151p_');
    final c = Campaign()..setName('FP151P Test');
    void file(String key, List<String> lines) {
      final f = File(p.join(tmp.path, '$key.lst'))..writeAsStringSync(lines.join('\n'));
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(key), CampaignSourceEntry(c, f.uri.toString()));
    }

    file('FILE_STAT', [
      'Dexterity\tSORTKEY:2\tABB:DEX\tKEY:DEX\tSTATMOD:floor(SCORE/2)-5\tDEFINE:MXDXEN|0'
          '\tBONUS:VAR|MXDXEN|1000|PREVAREQ:ENCUMBERANCE,0\tBONUS:COMBAT|AC|10|TYPE=Base',
    ]);
    file('FILE_RACE', [
      // 5e's chain, on the race here (in 5e it is on Internal abilities).
      ['Fiver', 'SIZE:M', 'MOVE:Walk,30',
        'DEFINE:DisableDexForAC|0', 'DEFINE:AC_Ability_Score_Bonus|0', 'DEFINE:AbilityScoreLimit|0',
        'DEFINE:AC_Ability_Score|0', 'DEFINE:AC_Output_Ability_Score|0',
        'BONUS:VAR|DisableDexForAC|1|PREEQUIP:1,TYPE.HeavyArmor',
        'BONUS:VAR|AC_Ability_Score_Bonus|DEX|PREVAREQ:DisableDexForAC,0',
        'BONUS:VAR|AbilityScoreLimit|min(MODEQUIPMAXDEX,MXDXEN)',
        'BONUS:VAR|AC_Ability_Score|min(AC_Ability_Score_Bonus,AbilityScoreLimit)|TYPE=Ability',
        'BONUS:VAR|AC_Output_Ability_Score|AC_Ability_Score|TYPE=Ability',
        'BONUS:COMBAT|AC|AC_Output_Ability_Score|TYPE=Ability',
        'BONUS:COMBAT|AC|1|TYPE=Deflection|PREEQUIP:1,Ring of%',
        'BONUS:COMBAT|AC|1|TYPE=Insight|PREEQUIP:1,TYPE.Armor.Light',
      ].join('\t'),
    ]);
    file('FILE_EQUIP', [
      'Plate\tTYPE:Armor.Heavy.HeavyArmor.Suit\tACCHECK:0\tMAXDEX:0\tBONUS:COMBAT|AC|8|TYPE=Armor',
      'Hide Coat\tTYPE:Armor.Medium.Suit\tACCHECK:0\tMAXDEX:1\tBONUS:COMBAT|AC|2|TYPE=Armor',
      'Leather Jerkin\tTYPE:Armor.Light.Suit\tACCHECK:0\tBONUS:COMBAT|AC|1|TYPE=Armor',
      'Ring of Warding\tTYPE:Ring.Magic',
      'Heavy Mace\tTYPE:Weapon.Melee.Bludgeoning.Simple',
    ]);
    final l = SourceFileLoader(_QuietDelegate(), [c], 'FP151PMode');
    await l.run();
    ds = l.getDataSetFacade()!;
  });
  tearDownAll(() {
    currentCharacter.value = null;
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  CharacterFacadeImpl character() => CharacterFacadeImpl({
        'name': 'T',
        'gameMode': 'FP151PMode',
        'raceKey': 'Fiver',
        'statScores': {'DEX': 14},
        'gear': [
          for (final n in ['Plate', 'Hide Coat', 'Leather Jerkin', 'Ring of Warding', 'Heavy Mace'])
            {'name': n, 'key': n, 'qty': 1, 'weight': 1.0, 'cost': 1.0},
        ],
      })
        ..restoreFromDataset(ds)
        ..rebuildBonuses(ds);

  test('no heavy armour: DisableDexForAC stays 0 and DEX reaches AC through the chain', () {
    final c = character();
    expect(c.getVariable('DisableDexForAC'), 0);
    expect(c.getVariable('AC_Output_Ability_Score'), 2);
    expect(c.getAC(), 12);
    c.equipItem('Primary Hand', 'Heavy Mace');
    expect(c.getVariable('DisableDexForAC'), 0, reason: 'a weapon of no HeavyArmor type');
  });

  test('heavy armour turns DEX off (PREEQUIP:1,TYPE.HeavyArmor)', () {
    final c = character()..equipItem('Armor', 'Plate');
    expect(c.getVariable('DisableDexForAC'), 1);
    expect(c.getVariable('AC_Output_Ability_Score'), 0);
    expect(c.getAC(), 18);
  });

  test("medium armour: DEX on, capped by the item's MAXDEX", () {
    final c = character()..equipItem('Armor', 'Hide Coat');
    expect(c.getVariable('DisableDexForAC'), 0);
    expect(c.getAC(), 10 + 2 + 1);
  });

  test('TYPE.a.b needs every type on one item; a name with % is a prefix', () {
    final c = character()..equipItem('Armor', 'Leather Jerkin');
    expect(c.getAC(), 10 + 1 + 2 + 1, reason: 'armour 1, DEX 2, Insight 1 (Armor.Light)');
    final h = character()..equipItem('Armor', 'Hide Coat');
    expect(h.getAC(), 13, reason: 'Armor.Medium: no Insight');
    final r = character()..equipItem('Ring', 'Ring of Warding');
    expect(r.getAC(), 13, reason: 'Ring of% matches Ring of Warding');
    // Java PreEquipTester: any equipped item may match the TYPE, not only
    // the first one.
    r.equipItem('Armor', 'Leather Jerkin');
    expect(r.getAC(), 10 + 1 + 2 + 1 + 1, reason: 'ring first, then the light armour: Insight still counts');
  });
}
