// FP-53 (ac-check 3): with the real game modes loaded, Pathfinder's
// migration.lst SOURCE rules move an old Java CAMPAIGN key to its new key,
// for a file of an older PCGen version, as PCGVer2Parser.getCampaignList.
//
// Run:  flutter test --tags compat --run-skipped test/compat/source_migration_compat_test.dart
// with USERPROFILE set to a test home folder.
@Tags(['compat'])
library;

import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/io/migration/source_migration.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/system/campaign_match.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';

void main() {
  setUpAll(initGuard);

  test("Pathfinder: an old key is found under its new key, by the file's game mode key", () async {
    await GameModeFileLoader().run();
    await CampaignFileLoader().run();
    const old = "PF - Demon Hunter's Handbook"; // MAXVER:6.07.05
    const now = "Demon Hunter's Handbook";
    expect(SourceMigration.getNewSourceKey(old, [6, 6, 0], 'Pathfinder_RPG'), now);
    expect(SourceMigration.getNewSourceKey(old, [6, 8, 0], 'Pathfinder_RPG'), old);

    final installed = Globals.getCampaignList().where((c) => c.getKeyName() == now).toList();
    // ignore: avoid_print
    print('FP-53: "$now" installed: ${installed.isNotEmpty}');
    if (installed.isNotEmpty) {
      final m = matchFileCampaigns([old], 'Pathfinder_RPG', Globals.getCampaignList(), pcgVersion: [6, 6, 0]);
      expect(m.found.map((c) => c.getKeyName()), [now]);
      expect(m.missing, isEmpty);
    }
  });
}
