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

// FP-186: a character exported with the Metric unit set chosen, against
// Java 798 exporting it with Metric chosen (same template, base-xml.ftl).
//
// For each file the unit set is chosen as the app does: the settings key
// pcgen.options.gameMode.<mode>.unitSetName, read by SettingsHandler.setGame
// when the sources load. The port's sheets are written to
// build/fp186/<unit>/<file>.xml. Java's sheets are read from FP186_JAVA
// (a folder with java-Imperial/ and java-Metric/), when set:
//   * the lines Java changes between Imperial and Metric ("unit lines");
//   * how many of them the port's Metric sheet has, and the ones it lacks.
// The check fails when the port's Metric sheet lacks a unit line, or when
// its Imperial and Metric sheets differ where Java's do not.
//
// Run: FP186_JAVA=<folder> flutter test --tags compat --run-skipped test/compat/fp186_metric_compat_test.dart
@Tags(['compat'])
library;

import 'dart:io';

import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/io/freemarker/character_export_action.dart';
import 'package:flutter_pcgen/src/io/migration/migration_utils.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/system/campaign_match.dart';
import 'package:flutter_pcgen/src/system/legacy_settings.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';

const units = ['Imperial', 'Metric'];

Future<CharacterFacadeImpl> _open(String file, Directory tmp, String unit) async {
  final text = File('${pcgenJavaDir()}/code/testsuite/PCGfiles/$file').readAsStringSync();
  var gameMode = '', version = '';
  final names = <String>[];
  for (final l in text.split(RegExp(r'\r\n?|\n'))) {
    if (l.startsWith('GAMEMODE:')) gameMode = l.substring(9).trim();
    if (l.startsWith('VERSION:')) version = l.substring(8).trim();
    if (l.startsWith('CAMPAIGN:')) names.addAll(l.trim().substring(9).split('|CAMPAIGN:').map((s) => s.trim()));
  }
  // The setting the app reads at start (legacy.ini), as Preferences writes it.
  LegacySettings.getInstance().setProperty('pcgen.options.gameMode.$gameMode.unitSetName', unit);
  final match = matchFileCampaigns(names, gameMode, Globals.getCampaignList(),
      pcgVersion: MigrationUtils.convertVersionToNumber(version));
  final loader = SourceFileLoader(NullDelegate(), match.found, gameMode);
  await loader.run();
  registerLoadedSources(gameMode, loader.getDataSetFacade()!, match.found.map((c) => c.getDisplayName()));
  final f = File('${tmp.path}/$file')..writeAsStringSync(text);
  return (await CharacterFileIO.load(f.path, dataset: datasetRegistry[gameMode.toLowerCase()]))!;
}

List<String> _trimmed(String s) =>
    s.split(RegExp(r'\r\n?|\n')).map((l) => l.trim()).where((l) => l.isNotEmpty).toList();

/// Lines of [a] not in [b], as a multiset.
List<String> _minus(List<String> a, List<String> b) {
  final left = <String, int>{};
  for (final l in b) {
    left[l] = (left[l] ?? 0) + 1;
  }
  final out = <String>[];
  for (final l in a) {
    final n = left[l] ?? 0;
    if (n > 0) {
      left[l] = n - 1;
    } else {
      out.add(l);
    }
  }
  return out;
}

void main() {
  final files = (Platform.environment['FP186_FILES'] ?? '35e_Alice,35e_Gordon').split(',');
  final javaDir = Platform.environment['FP186_JAVA'];
  late Directory tmp;
  final sheets = <String, List<String>>{}; // '<unit>/<file>' -> lines
  // R1 F1: Pathfinder and Starfinder take the face from MODIFY:Face|SET (the
  // FACE code control); each with its mode's default set, Imperial.
  const faceFiles = {'pf_Cleric': 'Imperial', 'sf_soldier': 'Imperial'};

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp186_compat_');
    expect(isForbiddenPath(tmp.path), isFalse);
    final printed = <String>[], refused = <String>[];
    await guardedZone(() async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();
      for (final f in files) {
        for (final u in units) {
          final c = await _open('$f.pcg', tmp, u);
          final xml = CharacterExportAction(c, dataset: loadedDataSet.value)
              .executeFromTemplate('${pcgenJavaDir()}/code/testsuite/base-xml.ftl');
          final out = File('build/fp186/$u/$f.xml')..createSync(recursive: true);
          out.writeAsStringSync(xml);
          sheets['$u/$f'] = _trimmed(xml);
        }
      }
      for (final e in faceFiles.entries) {
        final c = await _open('${e.key}.pcg', tmp, e.value);
        sheets['face/${e.key}'] = _trimmed(CharacterExportAction(c, dataset: loadedDataSet.value)
            .executeFromTemplate('${pcgenJavaDir()}/code/testsuite/base-xml.ftl'));
      }
    }, printed: printed, refused: refused);
    expect(refused, isEmpty, reason: 'the check touched a real user folder');
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  test('the FACE code control: Pathfinder and Starfinder have it, 3.5e not (codeControl.lst FACE:Face)', () {
    for (final m in ['Pathfinder', 'Starfinder']) {
      expect(SystemCollections.getGameModeNamed(m)!.hasCodeControl('FACE'), isTrue, reason: m);
      expect(SystemCollections.getGameModeNamed(m)!.getFaceLabel(), 'Face', reason: m);
    }
    expect(SystemCollections.getGameModeNamed('35e')!.hasCodeControl('FACE'), isFalse);
  });

  for (final f in faceFiles.keys) {
    test("$f: the face block as Java's csheet", () {
      List<String> block(List<String> lines) {
        final i = lines.indexOf('<face>');
        return i < 0 ? const [] : lines.sublist(i, i + 5);
      }

      final java = block(_trimmed(File('${pcgenJavaDir()}/code/testsuite/csheets/$f.xml').readAsStringSync()));
      expect(java, hasLength(5));
      expect(block(sheets['face/$f']!), java);
    });
  }

  for (final f in files) {
    test('$f: Metric as Java', () {
      if (javaDir == null) {
        markTestSkipped('FP186_JAVA not set');
        return;
      }
      final ji = _trimmed(File('$javaDir/java-Imperial/$f.xml').readAsStringSync());
      final jm = _trimmed(File('$javaDir/java-Metric/$f.xml').readAsStringSync());
      final pi = sheets['Imperial/$f']!, pm = sheets['Metric/$f']!;
      final unitLines = _minus(jm, ji); // Java's Metric lines that Imperial lacks
      final portLacks = _minus(unitLines, _minus(pm, pi));
      final portOnly = _minus(_minus(pm, pi), unitLines); // the port changes, Java does not
      final metricEq = diffLines(jm, pm, maxSamples: 0).equal, imperialEq = diffLines(ji, pi, maxSamples: 0).equal;
      // ignore: avoid_print
      print('FP186 $f: Java unit lines ${unitLines.length}, port has ${unitLines.length - portLacks.length}; '
          'port-only changes ${portOnly.length}; sheet equal Imperial $imperialEq / Metric $metricEq of ${jm.length}');
      for (final l in portLacks) {
        // ignore: avoid_print
        print('  lacks: $l');
      }
      for (final l in portOnly) {
        // ignore: avoid_print
        print('  port-only: $l');
      }
      expect(portLacks, isEmpty, reason: 'Java Metric lines the port lacks');
      expect(portOnly, isEmpty, reason: 'lines the port changes with Metric where Java does not');
    });
  }
}
