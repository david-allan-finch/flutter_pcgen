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

// FP-45: with its sources loaded, a real character's AC comes from its active
// equipment set, a switch recalculates it, and <@equipsetloop> gives each
// set's own values.
//
// 35e_Quasvin.pcg (pcgen-java code/testsuite/PCGfiles) wears Leather and a
// Buckler in its Default Set: AC 15 in Java's sheet (ARMOR +2, SHIELD +1). A
// second set, "Unarmored", is added with only the shortspear and clothes.
//
// Run:  flutter test --tags compat --run-skipped test/compat/equip_sets_compat_test.dart
@Tags(['compat'])
library;

import 'dart:io';

import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/equipment_set_facade_impl.dart';
import 'package:flutter_pcgen/src/io/freemarker/ftl_engine.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';

const _secondSet = [
  'EQUIPSET:Unarmored|ID:0.2|USETEMPMODS:Y',
  'EQUIPSET:Primary Hand|ID:0.2.1|VALUE:Shortspear|QUANTITY:1.0|USETEMPMODS:Y',
  "EQUIPSET:Torso|ID:0.2.2|VALUE:Outfit (Artisan's)|QUANTITY:1.0|USETEMPMODS:Y",
];

void main() {
  test('AC and the equipsetloop output follow the active set', () async {
    final pcg = File('${pcgenJavaDir()}/code/testsuite/PCGfiles/35e_Quasvin.pcg');
    expect(pcg.existsSync(), isTrue, reason: 'pcgen-java not found (set FP_PCGEN_JAVA)');
    final text = pcg.readAsStringSync().replaceFirst(
        RegExp(r'\r?\nCALCEQUIPSET:0\.1'), '\n${_secondSet.join('\n')}\nCALCEQUIPSET:0.1');
    expect(text, contains('ID:0.2.2'));
    final printed = <String>[], refused = <String>[];
    final ac = <String, int>{};
    late String loop;
    await guardedZone(() async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();
      final camp = Globals.getCampaignKeyed('3.5 RSRD') ??
          Globals.getCampaignList().firstWhere((c) => c.getDisplayName() == '3.5 RSRD');
      final loader = SourceFileLoader(NullDelegate(), <Campaign>[camp], '35e');
      await loader.run();
      loadedDataSet.value = loader.getDataSetFacade();
      final c = PCGCharacterIO.read(text, dataset: loadedDataSet.value);
      EquipmentSetFacadeImpl named(String n) =>
          c.getEquipmentSets().cast<EquipmentSetFacadeImpl>().firstWhere((s) => s.getName() == n);

      ac['Default Set'] = c.getAC();
      c.setActiveEquipmentSet(named('Unarmored'));
      ac['Unarmored'] = c.getAC();
      c.setActiveEquipmentSet(named('Default Set'));
      ac['Default Set again'] = c.getAC();

      loop = FtlEngine().render(
          '<@equipsetloop>[<@pcstring tag="EQSET.NAME"/> <@pcstring tag="AC.Total"/>]</@equipsetloop>',
          PcgenTokenContext(c, loadedDataSet.value));
      ac['after loop'] = c.getAC();
    }, printed: printed, refused: refused);
    expect(refused, isEmpty, reason: 'the check touched a real user folder');

    // Leather and Buckler are off in Unarmored. With them, AC 15 as Java's
    // sheet (FP-22).
    expect(ac['Default Set'], 15, reason: '$ac');
    expect(ac['Unarmored']!, lessThan(ac['Default Set']!), reason: '$ac');
    expect(ac['Default Set again'], ac['Default Set']);
    expect(ac['after loop'], ac['Default Set'], reason: 'the loop puts the active set back');
    expect(loop, '[Default Set ${ac['Default Set']}][Unarmored ${ac['Unarmored']}]');
  });

  // The auditor's repro (FP-45-auditor.md, problem 1). Since FP-22 the
  // numbers are Java's: Leather gives armour +2 (an EQMOD "Leather" no longer
  // replaces it) and AC.ARMOR is ACTYPE Armor only, not every AC bonus.
  test('taking the buckler off the Default Set of a three-set Quasvin and '
      'saving keeps what the edit gave, after reopening too (auditor repro, '
      'review F1/W2)', () async {
    final pcg = File('${pcgenJavaDir()}/code/testsuite/PCGfiles/35e_Quasvin.pcg');
    expect(pcg.existsSync(), isTrue, reason: 'pcgen-java not found (set FP_PCGEN_JAVA)');
    // The auditor's "Quasvin Sets.pcg" (FP-45-auditor.md).
    const sets = [
      'EQUIPSET:Unarmored|ID:0.2|USETEMPMODS:Y',
      "EQUIPSET:Torso|ID:0.2.1|VALUE:Outfit (Artisan's)|QUANTITY:1.0|USETEMPMODS:Y",
      'EQUIPSET:Spear Only|ID:0.3|USETEMPMODS:Y',
      'EQUIPSET:Primary Hand|ID:0.3.1|VALUE:Shortspear|QUANTITY:1.0|USETEMPMODS:Y',
    ];
    final text = pcg.readAsStringSync().replaceFirst(
        RegExp(r'\r?\nCALCEQUIPSET:0\.1'), '\n${sets.join('\n')}\nCALCEQUIPSET:0.1');
    final printed = <String>[], refused = <String>[];
    final r = <String, Object>{};
    late String saved;
    await guardedZone(() async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();
      final camp = Globals.getCampaignKeyed('3.5 RSRD') ??
          Globals.getCampaignList().firstWhere((c) => c.getDisplayName() == '3.5 RSRD');
      final loader = SourceFileLoader(NullDelegate(), <Campaign>[camp], '35e');
      await loader.run();
      loadedDataSet.value = loader.getDataSetFacade();
      final c = PCGCharacterIO.read(text, dataset: loadedDataSet.value);
      r['armour before'] = c.getArmorBonus();
      r['shield before'] = c.getShieldBonus();
      r['AC before'] = c.getAC();
      // As the equip tab's red X beside Off Hand (_unequipSlot).
      (c.toJson()['equippedSlots'] as Map).remove('Off Hand');
      c.rebuildBonuses(loadedDataSet.value);
      r['armour edited'] = c.getArmorBonus();
      r['shield edited'] = c.getShieldBonus();
      r['AC edited'] = c.getAC();
      saved = PCGCharacterIO.write(c);
      final again = PCGCharacterIO.read(saved, dataset: loadedDataSet.value);
      r['armour reopened'] = again.getArmorBonus();
      r['AC reopened'] = again.getAC();
      r['shield reopened'] = again.getShieldBonus();
      r['armour base edited'] = c.getArmorBaseBonus();
      r['armour base reopened'] = again.getArmorBaseBonus();
      r['slots reopened'] = '${again.toJson()['equippedSlots']}';
      r['carried reopened'] = '${again.toJson()['carriedItems']}';
    }, printed: printed, refused: refused);
    expect(refused, isEmpty, reason: 'the check touched a real user folder');

    expect(r['shield before'], 1, reason: '$r');
    expect(r['armour before'], 2, reason: 'Leather, as Java (FP-22): $r');
    expect(r['AC before'], 15, reason: "Java's sheet (FP-22): $r");
    expect(r['shield edited'], 0, reason: 'the buckler is off: $r');
    expect(r['AC edited'], (r['AC before'] as int) - 1, reason: 'only the buckler is gone: $r');
    // After save and reopen the character computes what it did after the edit.
    for (final k in ['AC', 'armour', 'shield', 'armour base']) {
      expect(r['$k reopened'], r['$k edited'], reason: '$k: $r');
    }
    expect('${r['carried reopened']}', isNot(contains('Buckler')),
        reason: 'taken off the set, not carried in it: $r');
    final lines = saved.split(RegExp(r'\r?\n')).where((l) => l.startsWith('EQUIPSET:')).toList();
    expect(lines, [
      'EQUIPSET:Default Set|ID:0.1|USETEMPMODS:Y',
      'EQUIPSET:Armor|ID:0.1.2|VALUE:Leather|QUANTITY:1.0|USETEMPMODS:Y',
      'EQUIPSET:Primary Hand|ID:0.1.3|VALUE:Shortspear|QUANTITY:1.0|USETEMPMODS:Y',
      "EQUIPSET:Torso|ID:0.1.4|VALUE:Outfit (Artisan's)|QUANTITY:1.0|USETEMPMODS:Y",
      ...sets,
    ], reason: 'the lines left keep their slot names and ids (W2)');
  });
}
