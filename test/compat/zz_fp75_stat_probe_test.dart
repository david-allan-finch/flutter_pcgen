@Tags(['compat'])
library;

import 'dart:io';

import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/migration/migration_utils.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/system/campaign_match.dart';
import 'package:flutter_pcgen/src/rules/bonus_accumulator.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';

void main() {
  test('probe move', () async {
    final out = <String>[];
    final printed = <String>[], refused = <String>[];
    await guardedZone(printed: printed, refused: refused, () async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();
      for (final name in const String.fromEnvironment('SHEETS', defaultValue: '35e_Bard').split(',')) {
        final content = File('${pcgenJavaDir()}/code/testsuite/PCGfiles/$name.pcg').readAsStringSync();
        var mode = '', version = '';
        final camps = <String>[];
        for (final l in content.split(RegExp(r'\r\n?|\n'))) {
          if (l.startsWith('GAMEMODE:')) mode = l.substring(9).trim();
          if (l.startsWith('VERSION:')) version = l.substring(8).trim();
          if (l.startsWith('CAMPAIGN:')) camps.addAll(l.trim().substring(9).split('|CAMPAIGN:'));
        }
        final m = matchFileCampaigns(camps, mode, Globals.getCampaignList(),
            pcgVersion: MigrationUtils.convertVersionToNumber(version));
        final loader = SourceFileLoader(NullDelegate(), m.found, mode);
        await loader.run();
        loadedDataSet.value = loader.getDataSetFacade();
        final trace = <String>{};
        BonusAccumulator.debugTrace = (b, v) {
          if (b.category.toUpperCase() == 'STAT') trace.add('  STAT|${b.targets.join(',')}|${b.formula} = $v type=${b.bonusType} pres=${b.prereqs.length} $b');
        };
        final c = PCGCharacterIO.read(content, dataset: loadedDataSet.value) as CharacterFacadeImpl;

        c.restoreFromDataset(loadedDataSet.value);
        BonusAccumulator.debugTrace = null;
        out.add('== $name');
        out.addAll(trace);
        out.add('  STR..CHA misc: ${[for (final s in ['STR','DEX','CON','INT','WIS','CHA']) c.getStatMiscBonus(s)]}');
      }
    });
    // ignore: avoid_print
    print(out.join('\n'));
  });
}
