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

// FP-151 G2: an item's EQMOD is read as Java's EqmodToken: '.' between
// modifiers, '|' before a modifier's choices (since FP-147, EQMOD_INFO). Fantasy Craft's armour has
// EQMOD:DP|-1 (fc_free_demo_equip_armor.lst); the DP modifier
// (fc_free_demo_equipmods_base.lst) puts the choice in ArmorDPValue
// (BONUS:VAR|ArmorDPValue|%CHOICE), and that lowers AC and Reflex. Before,
// the loader split at the pipe, so DP had no choice, and MWORKW.PLUS1W was
// one key that matched no modifier.
// A tiny data set from LST text in a temp folder; nothing is saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/settings_handler.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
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
    tmp = Directory.systemTemp.createTempSync('fp151e_');
    final c = Campaign()..setName('FP151E Test');
    void file(String key, List<String> lines) {
      final f = File(p.join(tmp.path, '$key.lst'))..writeAsStringSync(lines.join('\n'));
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(key), CampaignSourceEntry(c, f.uri.toString()));
    }

    file('FILE_STAT', [
      'Dexterity\tSORTKEY:2\tABB:DEX\tKEY:DEX\tSTATMOD:floor(SCORE/2)-5\tBONUS:COMBAT|AC|10|TYPE=Base',
    ]);
    file('FILE_EQUIP_MOD', [
      // As fc_free_demo_equipmods_base.lst (DP), and a plain one.
      'Def\tKEY:DP\tVISIBLE:NO\tBONUS:COMBAT|AC|ArmorDPValue|TYPE=Armor\tBONUS:SAVE|Reflex|ArmorDPValue|TYPE=Armor'
          '\tBONUS:VAR|ArmorDPValue|%CHOICE\tCHOOSE:STRING|-1|-2|-3|-4|-5|TITLE=DP\tDEFINE:ArmorDPValue|0',
      'Fire Resistance\tKEY:RES_FIRE\tVISIBLE:NO\tCHOOSE:NUMBER|MIN=1|MAX=20|TITLE=Fire',
      'Masterwork\tKEY:MWORK\tBONUS:COMBAT|AC|1|TYPE=Enhancement',
      'Plus One\tKEY:PLUS1\tBONUS:COMBAT|AC|2|TYPE=Deflection',
    ]);
    file('FILE_EQUIP', [
      'Partial Leather Armor\tTYPE:Armor.Light.Suit\tACCHECK:0\tEQMOD:DP|-1.RES_FIRE|3\tBONUS:COMBAT|AC|0|TYPE=Armor',
      'Heavy Plate\tTYPE:Armor.Heavy.Suit\tACCHECK:0\tEQMOD:DP|-3\tBONUS:COMBAT|AC|0|TYPE=Armor',
      'Fine Shield\tTYPE:Shield\tACCHECK:0\tEQMOD:MWORK.PLUS1\tBONUS:COMBAT|AC|1|TYPE=Shield',
    ]);
    final l = SourceFileLoader(_QuietDelegate(), [c], 'FP151EMode');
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
        'gameMode': 'FP151EMode',
        'statScores': {'DEX': 10},
        'gear': [
          for (final n in ['Partial Leather Armor', 'Heavy Plate', 'Fine Shield'])
            {'name': n, 'key': n, 'qty': 1, 'weight': 1.0, 'cost': 1.0},
        ],
      })..restoreFromDataset(ds);

  List<String> mods(String item, [String list = 'EQMOD_INFO']) => [
        for (final m in ds.equipment.firstWhere((e) => e.getKeyName() == item)
            .getSafeListFor(ListKey.getConstant<String>(list)))
          m.toString()
      ];

  test("the loader splits at the dot, keeping each modifier's choices (Java EqmodToken)", () {
    expect(mods('Partial Leather Armor'), ['DP|-1', 'RES_FIRE|3']);
    expect(mods('Fine Shield'), ['MWORK', 'PLUS1']);
    expect(mods('Partial Leather Armor', 'EQMOD_KEYS'), ['DP', 'RES_FIRE'], reason: 'FP-147: the keys alone');
  });

  test("EQMOD:DP|-1: the choice goes to ArmorDPValue, and AC and Reflex lose 1", () {
    final c = character();
    final ac = c.getAC(), ref = c.getRefSave();
    c.equipItem('Armor', 'Partial Leather Armor');
    expect(c.getAC(), ac - 1);
    expect(c.getRefSave(), ref - 1);
    c.unequipItem('Partial Leather Armor', carry: true);
    c.equipItem('Armor', 'Heavy Plate');
    expect(c.getAC(), ac - 3, reason: 'DP|-3');
    expect(c.getRefSave(), ref - 3);
  });

  test('two modifiers joined by a dot both count (MWORK.PLUS1: was one key, no match)', () {
    final c = character();
    final ac = c.getAC();
    c.equipItem('Off Hand', 'Fine Shield');
    expect(c.getAC(), ac + 1 + 1 + 2, reason: 'shield 1, MWORK 1, PLUS1 2');
  });

  test("a customised item's saved EQMOD as DATA's first entry (DATA:EQMOD=DP&pipe;-1), as Java writes it", () {
    CharacterFacadeImpl read(String data) => PCGCharacterIO.read([
          'PCGVERSION:2.0',
          'GAMEMODE:FP151EMode',
          'CHARACTERNAME:T',
          'STAT:DEX|SCORE:10',
          'EQUIPNAME:Heavy Plate|OUTPUTORDER:1|COST:1|WT:1.0|QUANTITY:1.0|NOTE:|CUSTOMIZATION:[BASEITEM:Heavy Plate|$data]',
          'EQUIPSET:Default Set|ID:0.1|USETEMPMODS:Y',
          'EQUIPSET:Body|ID:0.1.02|VALUE:Heavy Plate|QUANTITY:1.0|USETEMPMODS:Y',
          'CALCEQUIPSET:0.1',
        ].join('\n'), dataset: ds)
          ..restoreFromDataset(ds)
          ..rebuildBonuses(ds);
    final first = read(r'DATA:EQMOD=DP&pipe;-1.RES_FIRE&pipe;5');
    final gear = (first.toJson()['gear'] as List).cast<Map>().firstWhere((g) => g['key'] == 'Heavy Plate');
    expect(gear['eqmods'], ['DP', 'RES_FIRE']);
    expect(gear['eqmodArgs'], {'DP': '-1', 'RES_FIRE': '5'});
    expect(first.getVariable('ArmorDPValue'), -1, reason: "the saved -1, not the data item's -3");
    final sized = read(r'DATA:SIZE=L$EQMOD=DP&pipe;-1');
    expect((sized.toJson()['gear'] as List).cast<Map>().first['customSize'], 'L', reason: 'DATA:SIZE= first');
    final later = read(r'DATA:NAME=Heavy Plate$EQMOD=DP&pipe;-2');
    expect(later.getVariable('ArmorDPValue'), -2, reason: r'after NAME, with $, as before');
  });
}
