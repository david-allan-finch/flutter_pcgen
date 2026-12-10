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

// FP-22: equipping and unequipping rebuild the bonuses at once, through one
// facade call; AC is split into Java's ACTYPE components; armour check
// penalty reaches ACHECK skills; an EQMOD never replaces an item of the same
// name. A tiny data set is built from LST text in a temp folder.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/core/settings_handler.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/tabs/summary_info_tab.dart';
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
  // FP-105: skills take armour check penalties only with the game mode's
  // SYS_WTPSK rule (Java); every d20 rules.lst turns it on. FP-200: the
  // mode must have the rule (Java's checkRule is false for a rule the mode
  // lacks, whatever the user chose), so the test's mode is registered with it.
  setUpAll(() {
    SystemCollections.addToGameModeList(GameMode('FP22Mode')..ruleDefaults['SYS_WTPSK'] = true);
    SettingsHandler.setRuleCheck('SYS_WTPSK', true);
  });
  setUp(() => tmp = Directory.systemTemp.createTempSync('fp22_'));
  tearDown(() {
    currentCharacter.value = null;
    tmp.deleteSync(recursive: true);
  });

  Future<DataSet> dataSet() async {
    final equip = File(p.join(tmp.path, 'equip.lst'))
      ..writeAsStringSync([
        'Test Mail\tTYPE:Armor.Heavy.Suit\tACCHECK:-5\tBONUS:COMBAT|AC|5|TYPE=Armor',
        'Test Shield\tTYPE:Shield\tACCHECK:-2\tBONUS:COMBAT|AC|2|TYPE=Shield',
        'Test Ring\tTYPE:Ring.Magic\tBONUS:COMBAT|AC|1|TYPE=Deflection',
        // As the RSRD: the key differs from the name the PCG file uses.
        'Shield, Test\tKEY:Shield (Test)\tTYPE:Shield\tACCHECK:-1\tBONUS:COMBAT|AC|1|TYPE=Shield',
        // As rsrd_equip_arms_and_armor.lst: armour named like an EQMOD.
        'Leather\tTYPE:Armor.Light.Suit\tACCHECK:0\tBONUS:COMBAT|AC|2|TYPE=Armor',
      ].join('\n'));
    // As rsrd_equipmods.lst: an EQMOD "Leather" (base material), no bonus.
    final mods = File(p.join(tmp.path, 'eqmods.lst'))
      ..writeAsStringSync('Leather\tKEY:LEATHER\tTYPE:BaseMaterial.Armor');
    final skills = File(p.join(tmp.path, 'skills.lst'))
      ..writeAsStringSync('Climb\tKEYSTAT:STR\tACHECK:YES\nListen\tKEYSTAT:WIS\tACHECK:NO');
    // FP-65 D1: the Dexterity line as rsrd__stats.lst: AC 10 and DEX are
    // its bonuses, as Java (the port used to add them itself).
    final stats = File(p.join(tmp.path, 'stats.lst'))
      ..writeAsStringSync('Dexterity	SORTKEY:2	ABB:DEX	KEY:DEX	STATMOD:floor(SCORE/2)-5'
          '	DEFINE:MXDXEN|0	BONUS:VAR|MXDXEN|1000|PREVAREQ:ENCUMBERANCE,0'
          '	BONUS:COMBAT|AC|10|TYPE=Base'
          '	BONUS:COMBAT|AC|min(DEX,min(MXDXEN,MODEQUIPMAXDEX))|TYPE=Ability');
    final c = Campaign()..setName('FP22 Test');
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_STAT'),
        CampaignSourceEntry(c, stats.uri.toString()));
    // EQMODs before items: the item must survive either order.
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_EQUIP_MOD'),
        CampaignSourceEntry(c, mods.uri.toString()));
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_EQUIP'),
        CampaignSourceEntry(c, equip.uri.toString()));
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_SKILL'),
        CampaignSourceEntry(c, skills.uri.toString()));
    final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP22Mode');
    await loader.run();
    return loader.getDataSetFacade()!;
  }

  CharacterFacadeImpl character(DataSet ds) => CharacterFacadeImpl({
        'name': 'T',
        'gameMode': 'FP22Mode',
        'gear': [
          for (final n in ['Test Mail', 'Test Shield', 'Test Ring', 'Leather', 'Shield, Test'])
            {'name': n, 'key': n, 'qty': 1, 'weight': 1.0, 'cost': 1.0},
        ],
      })..restoreFromDataset(ds);

  dynamic skill(DataSet ds, String name) => ds.skills.firstWhere((s) => s.getDisplayName() == name);

  test('an EQMOD of the same name does not replace an item: Leather armour '
      'keeps its AC', () async {
    final ds = await dataSet();
    final leather = ds.equipment.where((e) => e.getDisplayName() == 'Leather').toList();
    expect(leather.map((e) => e.getKeyName()), containsAll(['Leather', 'LEATHER']));
    expect(ds.equipment.firstWhere((e) => e.getKeyName() == 'Leather').getType(), contains('Armor'));
    final c = character(ds)..equipItem('Armor', 'Leather');
    expect(c.getArmorBonus(), 2);
  });

  test('equipping and unequipping rebuild the bonuses at once', () async {
    final ds = await dataSet();
    final c = character(ds);
    final base = c.getAC();
    c.equipItem('Armor', 'Test Mail');
    expect(c.getAC(), base + 5);
    c.equipItem('Off Hand', 'Test Shield');
    expect(c.getAC(), base + 7);
    c.unequipSlot('Off Hand');
    expect(c.getAC(), base + 5, reason: 'unequip goes back at once');
    c.unequipItem('Test Mail', carry: true);
    expect(c.getAC(), base);
    expect(c.toJson()['carriedItems'], contains('Test Mail'));
    c.equipItem('Armor', 'Test Mail');
    expect(c.toJson()['carriedItems'], isNot(contains('Test Mail')));
    expect(c.getAC(), base + 5);
    // Removing an item from the gear takes it off too.
    final i = (c.toJson()['gear'] as List).indexWhere((g) => (g as Map)['key'] == 'Test Mail');
    c.removeGearAt(i);
    expect(c.getAC(), base);
    expect((c.toJson()['equippedSlots'] as Map).containsValue('Test Mail'), isFalse);
  });

  test('an item whose data key differs from its name (Shield, Heavy Metal = '
      'Shield (Heavy/Metal)) gives its AC and penalty when equipped', () async {
    final ds = await dataSet();
    expect(ds.equipment.any((e) => e.getKeyName() == 'Shield (Test)'), isTrue);
    final c = character(ds)..equipItem('Off Hand', 'Shield, Test');
    expect(c.getShieldBonus(), 1);
    expect(c.getArmorCheckPenalty(), -1);
  });

  test('AC.ARMOR, AC.SHIELD and the rest are Java\'s ACTYPE components, not '
      'every AC bonus', () async {
    final ds = await dataSet();
    final c = character(ds)
      ..equipItem('Armor', 'Test Mail')
      ..equipItem('Off Hand', 'Test Shield')
      ..equipItem('Ring (Left)', 'Test Ring');
    expect(c.getArmorBonus(), 5);
    expect(c.getShieldBonus(), 2);
    expect(c.getDeflectionBonus(), 1);
    expect(c.acOfType('Armor'), 5);
    expect(c.getAC(), 10 + c.getStatModByAbb('DEX') + 8);
  });

  test('the armour check penalty reaches ACHECK skills only', () async {
    final ds = await dataSet();
    final c = character(ds)
      ..equipItem('Armor', 'Test Mail')
      ..equipItem('Off Hand', 'Test Shield');
    expect(c.getArmorCheckPenalty(), -7);
    expect(c.getSkillArmorCheck(skill(ds, 'Climb')), -7);
    expect(c.getSkillArmorCheck(skill(ds, 'Listen')), 0);
    c.unequipSlot('Off Hand');
    expect(c.getSkillArmorCheck(skill(ds, 'Climb')), -5);
  });

  testWidgets('Summary shows the same AC as the character (armour counted)',
      (tester) async {
    late DataSet ds;
    late CharacterFacadeImpl c;
    await tester.runAsync(() async {
      ds = await dataSet();
      c = character(ds)
        ..equipItem('Armor', 'Test Mail')
        ..equipItem('Off Hand', 'Test Shield');
    });
    tester.view.physicalSize = const Size(1600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    loadedDataSet.value = ds;
    currentCharacter.value = c;
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SummaryInfoTabWidget())));
    await tester.pump();
    final ac = c.getAC();
    expect(ac, 10 + c.getStatModByAbb('DEX') + 7);
    expect(find.text('$ac'), findsWidgets);
    loadedDataSet.value = null;
  });
}
