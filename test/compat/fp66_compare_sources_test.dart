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

// FP-66: the sheet compare (pcg_roundtrip_test) opens each of Java's sample
// characters with its own sources, as the app and Java's test run do: the
// CAMPAIGN lines matched by KEY after the game mode's SOURCE migration rules
// for the file's VERSION (matchFileCampaigns, FP-53). Every sample with a
// game mode finds all its campaigns, and pf_Rogue (a Halfling, written by
// 6.01 with the old Pathfinder campaign names) gets a data set with her race.
//
// Run:  flutter test --tags compat --run-skipped test/compat/fp66_compare_sources_test.dart
// with USERPROFILE set to a test home folder. Runs inside guardedZone.
@Tags(['compat'])
library;

import 'dart:io';

import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/io/migration/migration_utils.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/system/campaign_match.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';

({String version, String gameMode, List<String> campaigns}) header(File f) {
  var version = '', gameMode = '';
  final campaigns = <String>[];
  for (final l in f.readAsStringSync().split(RegExp(r'\r\n?|\n'))) {
    if (l.startsWith('VERSION:')) version = l.substring(8).trim();
    if (l.startsWith('GAMEMODE:')) gameMode = l.substring(9).trim();
    if (l.startsWith('CAMPAIGN:')) campaigns.addAll(l.trim().substring(9).split('|CAMPAIGN:').map((s) => s.trim()));
  }
  return (version: version, gameMode: gameMode, campaigns: campaigns);
}

void main() {
  test('each sample character finds its own campaigns; pf_Rogue loads her Halfling', () async {
    final dir = Directory('${pcgenJavaDir()}/code/testsuite/PCGfiles');
    expect(dir.existsSync(), isTrue, reason: 'pcgen-java not found (set FP_PCGEN_JAVA)');
    final printed = <String>[], refused = <String>[];
    final missing = <String, List<String>>{};
    DataSet? rogue;
    await guardedZone(printed: printed, refused: refused, () async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();
      for (final f in dir.listSync().whereType<File>().where((f) => f.path.endsWith('.pcg'))) {
        final h = header(f);
        if (SystemCollections.getGameModeNamed(h.gameMode) == null) continue; // none_*.pcg
        final m = matchFileCampaigns(h.campaigns, h.gameMode, Globals.getCampaignList(),
            pcgVersion: MigrationUtils.convertVersionToNumber(h.version));
        if (m.missing.isNotEmpty) missing[f.uri.pathSegments.last] = m.missing;
        if (f.path.endsWith('pf_Rogue.pcg')) {
          final l = SourceFileLoader(NullDelegate(), m.found, h.gameMode);
          await l.run();
          rogue = l.getDataSetFacade() as DataSet;
        }
      }
    });
    expect(refused, isEmpty);
    expect(missing, isEmpty, reason: 'campaigns not found: $missing');
    expect(rogue?.findRace('Halfling'), isNotNull, reason: "pf_Rogue's sources have no Halfling");
  });
}
