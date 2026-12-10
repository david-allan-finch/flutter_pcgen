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

// FP-212 part 0: Java 798's token output sheets (csheet_*/psheet_* that are
// not FreeMarker) against the port's, for the public java-built characters.
//
//   FP_TOKEN_JAVA_OUT  auditor-work/FP-212/out (Java's outputs; logs beside it)
//   FP_TOKEN_DATA      the data folder Java read (its settings' pccFilesPath)
//   FP_TESTDATA        the team's testdata (java-built characters), as other sets
//
//   FP_TOKEN_JAVA_RUNS other Java runs' out folders, ';'-separated (run2/out,
//                      ...): a Java line not the same in all is unstable and
//                      left out of the main figure (Java's own variance)
// The program's version is masked by value (R2): Java's EXPORT.VERSION as
// its own output shows it (one value, checked against PCGenProp.properties),
// the port's from its EXPORT.VERSION token; the report lists every sheet and
// line kind where it applied (versionMask).
//
//   FP_TOKEN_SELFCHECK=template  the measure's own check (R1 F1): the port's
//                      output is replaced by the template's fixed lines, so
//                      the main figure (token lines) must stay near 0.
//
// The report goes to <FP_COMPAT_OUT>/fp212_token_sheets.json: per sheet, per
// character group, and in total (see token_sheet_measure.dart for the
// count). The main figure is tokenEqual of tokenLines; tokenOrdered is the
// same in Java's order; equal/ordered are over all lines. Part 0 only measures: the port has no token engine yet
// (PCGenExportHandler throws), so every pair counts as not exported. Each
// later part reports the totals before and after.
@Tags(['compat'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/migration/migration_utils.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/system/campaign_match.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';
import 'token_sheet_measure.dart';

/// The port's output of token sheet [template] for [c]; null when it cannot
/// export it. Part 0: the port has no token engine (PCGenExportHandler
/// throws "not yet implemented"); part 1 routes this to it.
String? portCharacterSheet(CharacterFacadeImpl c, String template) => null;

/// The port's output of party sheet [template] for the open [party]; null
/// when it cannot. Part 6 routes this to the engine.
String? portPartySheet(List<CharacterFacadeImpl> party, String template) => null;

void main() {
  test('FP-212 token sheets: the port against Java 798', () async {
    final out = Platform.environment['FP_TOKEN_JAVA_OUT'] ?? '';
    final data = Platform.environment['FP_TOKEN_DATA'] ?? '';
    if (out.isEmpty || !Directory(out).existsSync() || data.isEmpty || !Directory(data).existsSync()) {
      markTestSkipped('set FP_TOKEN_JAVA_OUT (Java outputs) and FP_TOKEN_DATA (the data Java read)');
      return;
    }
    final corpus = '${teamTestdataDir()}${Platform.pathSeparator}java-built';
    final selfCheck = Platform.environment['FP_TOKEN_SELFCHECK'] == 'template';
    final otherRuns = [
      for (final d in (Platform.environment['FP_TOKEN_JAVA_RUNS'] ?? '').split(';'))
        if (d.trim().isNotEmpty) d.trim(),
    ];
    for (final d in otherRuns) {
      expect(Directory(d).existsSync(), isTrue, reason: 'FP_TOKEN_JAVA_RUNS: $d not found');
    }
    final templates = <String, String>{};
    String templateText(String path) => templates[path] ??= File(path).readAsStringSync();
    exportClock = () => DateTime.utc(2000, 1, 1); // masked in the compare as well
    addTearDown(() => exportClock = DateTime.now);

    // Java's EXPORT.VERSION, from its own output (R2).
    final javaVersions = <String>{};
    for (final MapEntry(value: (dir, run)) in javaGroups(out).entries) {
      final base = run.base;
      if (base == null) continue;
      for (final s in run.sheets) {
        final template = '$base${Platform.pathSeparator}${s.rel.replaceAll('/', Platform.pathSeparator)}';
        final javaFile = File('${dir.path}${Platform.pathSeparator}${s.stem}${Platform.pathSeparator}${s.type}${Platform.pathSeparator}${s.name}');
        if (!s.ok || !javaFile.existsSync() || !templateText(template).contains('|EXPORT.VERSION|')) continue;
        final v = versionFromOutput(templateText(template), javaFile.readAsStringSync());
        if (v != null) javaVersions.add(v);
      }
    }
    expect(javaVersions.length, 1, reason: 'Java EXPORT.VERSION values found: $javaVersions');
    final javaVersion = javaVersions.single;
    final props = File([pcgenJavaDir(), 'code', 'src', 'resources', 'pcgen', 'system', 'prop', 'PCGenProp.properties']
        .join(Platform.pathSeparator));
    if (props.existsSync()) {
      final line = props.readAsLinesSync().firstWhere((l) => l.startsWith('VersionNumber='), orElse: () => '');
      expect(javaVersion, line.isEmpty ? javaVersion : line.substring('VersionNumber='.length).trim(),
          reason: 'the value in Java output is its PCGenProp VersionNumber');
    }
    String? portVersion;
    final versionMaskUse = <String, Map<String, Map<String, int>>>{'java': {}, 'port': {}};
    void addKinds(String side, String rel, Map<String, int> kinds) {
      if (kinds.isEmpty) return;
      final m = versionMaskUse[side]!.putIfAbsent(rel, () => {});
      kinds.forEach((k, n) => m[k] = (m[k] ?? 0) + n);
    }

    final bySheet = <String, SheetCount>{}, byGroup = <String, SheetCount>{};
    final total = SheetCount();
    final notOpened = <String>[];
    var javaFailed = 0;
    final printed = <String>[], refused = <String>[];

    await guardedZone(() async {
      ConfigurationSettings.getInstance()
        ..setProperty(ConfigurationSettings.systemsDir, '${pcgenJavaDir()}${Platform.pathSeparator}system')
        ..setProperty(ConfigurationSettings.pccFilesDir, data);
      Globals.emptyLists();
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();

      for (final MapEntry(key: group, value: (dir, run)) in javaGroups(out).entries) {
        final g = byGroup.putIfAbsent(group, SheetCount.new);
        final base = run.base;
        if (base == null) continue;
        // The group's characters, in the driver's order (master first).
        final stems = <String>{for (final s in run.sheets) if (!s.party) s.stem}.toList();
        final open = <String, CharacterFacadeImpl>{};
        for (final stem in stems) {
          final f = File('$corpus${Platform.pathSeparator}$stem.pcg');
          if (!f.existsSync()) {
            notOpened.add(stem);
            continue;
          }
          final content = f.readAsStringSync();
          String version = '', mode = '';
          final campaigns = <String>[];
          for (final l in content.split(RegExp(r'\r\n?|\n'))) {
            if (l.startsWith('VERSION:')) version = l.substring(8).trim();
            if (l.startsWith('GAMEMODE:')) mode = l.substring(9).trim();
            if (l.startsWith('CAMPAIGN:')) campaigns.addAll(l.trim().substring(9).split('|CAMPAIGN:').map((s) => s.trim()));
          }
          if (open.isEmpty) {
            // One source load per group, as the Java run: the first file's.
            final List<Campaign> camps = matchFileCampaigns(campaigns, mode, Globals.getCampaignList(),
                    pcgVersion: MigrationUtils.convertVersionToNumber(version))
                .found;
            if (SystemCollections.getGameModeNamed(mode) == null || camps.isEmpty) {
              notOpened.add(stem);
              continue;
            }
            final loader = SourceFileLoader(NullDelegate(), camps, mode);
            await loader.run();
            loadedDataSet.value = loader.getDataSetFacade();
          }
          try {
            open[stem] = PCGCharacterIO.read(content, dataset: loadedDataSet.value, path: f.path, pcgDir: f.parent.path);
            portVersion ??= PcgenTokenContext(open[stem]!, loadedDataSet.value).pcstring('EXPORT.VERSION');
          } catch (_) {
            notOpened.add(stem);
          }
        }

        for (final s in run.sheets) {
          if (!s.ok) {
            javaFailed++;
            continue;
          }
          final javaFile = File('${dir.path}${Platform.pathSeparator}${s.stem}${Platform.pathSeparator}${s.type}${Platform.pathSeparator}${s.name}');
          if (!javaFile.existsSync()) continue;
          final template = '$base${Platform.pathSeparator}${s.rel.replaceAll('/', Platform.pathSeparator)}';
          String? port;
          try {
            if (selfCheck) {
              port = templateTextLines(templateText(template)).join('\n');
            } else if (s.party) {
              port = portPartySheet(open.values.toList(), template);
            } else {
              final c = open[s.stem];
              port = c == null ? null : portCharacterSheet(c, template);
            }
          } catch (_) {
            port = null;
          }
          final dirName = dir.uri.pathSegments.where((x) => x.isNotEmpty).last;
          final others = [
            for (final r in otherRuns)
              for (final f in [
                File('$r${Platform.pathSeparator}$dirName${Platform.pathSeparator}${s.stem}${Platform.pathSeparator}${s.type}${Platform.pathSeparator}${s.name}'),
              ])
                if (f.existsSync()) f.readAsStringSync(),
          ];
          final javaText = javaFile.readAsStringSync();
          addKinds('java', s.rel, versionKinds(javaText, javaVersion));
          if (port != null && !selfCheck) addKinds('port', s.rel, versionKinds(port, portVersion));
          final count = compareSheet(javaText, port, templateTextLines(templateText(template)),
              otherRuns: others, javaVersion: javaVersion, portVersion: selfCheck ? null : portVersion);
          bySheet.putIfAbsent(s.rel, SheetCount.new).add(count);
          g.add(count);
          total.add(count);
        }
      }
    }, printed: printed, refused: refused);
    expect(refused, isEmpty, reason: 'the path guard refused a write');

    final report = {
      'inputs': inputsLine(),
      'selfCheck': selfCheck ? 'template' : null,
      'otherJavaRuns': otherRuns,
      'javaVersion': javaVersion,
      'portVersion': portVersion,
      'versionMask': versionMaskUse,
      'javaOut': out,
      'data': data,
      'total': total.toJson(),
      'javaFailed': javaFailed,
      'notOpened': notOpened,
      'bySheet': {for (final e in (bySheet.entries.toList()..sort((a, b) => a.key.compareTo(b.key)))) e.key: e.value.toJson()},
      'byGroup': {for (final e in byGroup.entries) e.key: e.value.toJson()},
    };
    File('${reportDir()}${Platform.pathSeparator}fp212_token_sheets.json')
        .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(report));
    // ignore: avoid_print
    print('FP-212 token sheets${selfCheck ? ' (SELF-CHECK: template text only)' : ''}: ${bySheet.length} sheets, '
        '${total.pairs} pairs (${total.portFailed} not exported by the port); '
        'token lines ${total.tokenLines}: equal ${total.tokenEqual}, in order ${total.tokenOrdered} '
        '(Java lines unstable across ${otherRuns.length + 1} runs: ${total.unstable}); '
        'all lines ${total.javaLines}: equal ${total.equal}, in order ${total.ordered}, lost ${total.lost}, added ${total.added}; '
        'Java failed $javaFailed; not opened ${notOpened.length}; '
        'version masked: Java "$javaVersion" in ${versionMaskUse['java']!.length} sheets, '
        'port "$portVersion" in ${versionMaskUse['port']!.length} sheets');
    expect(total.pairs, greaterThan(0), reason: 'no Java outputs found in $out');
  }, timeout: const Timeout(Duration(minutes: 60)));
}
