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

    // Leather and Buckler are off in Unarmored. (Java's sheet has 15 with
    // them; the port gives 13 there before and after FP-45, a separate gap.)
    expect(ac['Unarmored']!, lessThan(ac['Default Set']!), reason: '$ac');
    expect(ac['Default Set again'], ac['Default Set']);
    expect(ac['after loop'], ac['Default Set'], reason: 'the loop puts the active set back');
    expect(loop, '[Default Set ${ac['Default Set']}][Unarmored ${ac['Unarmored']}]');
  });
}
