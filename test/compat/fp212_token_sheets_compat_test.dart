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

// Last changed: 2026-12-10, FP-212 part 3 R1 (this line only). Changes since
// part 0 R2 (b1f91f97), none of which moves the main figure when its
// variable is unset: part 1 exports with the token engine and names why a
// sheet failed (FP_TOKEN_SELFCHECK=other); part 2 adds FP_TOKEN_ONLY and
// FP_TOKEN_PORT_DUMP; parts 2-3 add FP_TOKEN_JAVA_BUGS (JB-31..34 copied,
// for the count of deliberate differences; the report's javaBugsCopied).
//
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
import 'package:flutter_pcgen/src/io/token_sheet/token_sheet_export.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/system/campaign_match.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';
import 'token_sheet_measure.dart';

/// The port's output of token sheet [template] for [c] (the token-sheet
/// engine, FP-212 part 1 on); null when it cannot export it.
String? portCharacterSheet(CharacterFacadeImpl c, String template) =>
    TokenSheetExport(template).character(c, dataset: loadedDataSet.value);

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
    final selfCheckMode = Platform.environment['FP_TOKEN_SELFCHECK'];
    // FP_TOKEN_ONLY: only sheets whose path has this text (a quick look);
    // FP_TOKEN_PORT_DUMP=1: the port's output written beside the report
    // (<report>/port-sheets/<group>/<stem>/<type>/<sheet>), to diff by hand.
    final only = Platform.environment['FP_TOKEN_ONLY'];
    final dump = Platform.environment['FP_TOKEN_PORT_DUMP'] == '1';
    // FP_TOKEN_JAVA_BUGS=JB-31,JB-32,JB-33,JB-34: the port copies those Java bugs, so a
    // second run counts the lines they change (deliberate differences).
    final javaBugs = {
      for (final b in (Platform.environment['FP_TOKEN_JAVA_BUGS'] ?? '').split(','))
        if (b.trim().isNotEmpty) b.trim(),
    };
    TokenSheetExport.javaBugs = javaBugs;
    final selfCheck = selfCheckMode == 'template';
    // The accidental-match floor (review N7): the "port" output is another
    // group's Java output of the same sheet in the same game mode; a pair with
    // no such partner yet is skipped.
    final otherCharacter = selfCheckMode == 'other';
    final lastByModeSheet = <String, (String, String)>{};
    final portErrors = <String, int>{};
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
        var groupMode = '';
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
          if (groupMode.isEmpty) groupMode = mode;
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
          if (only != null && !s.rel.contains(only)) continue;
          if (!s.ok) {
            javaFailed++;
            continue;
          }
          final javaFile = File('${dir.path}${Platform.pathSeparator}${s.stem}${Platform.pathSeparator}${s.type}${Platform.pathSeparator}${s.name}');
          if (!javaFile.existsSync()) continue;
          final template = '$base${Platform.pathSeparator}${s.rel.replaceAll('/', Platform.pathSeparator)}';
          final javaText = javaFile.readAsStringSync();
          String? port;
          if (otherCharacter) {
            final key = '$groupMode|${s.rel}|${s.party}';
            final partner = lastByModeSheet[key];
            lastByModeSheet[key] = (group, javaText);
            if (partner == null || partner.$1 == group) continue;
            port = partner.$2;
          }
          if (!otherCharacter) {
            try {
              if (selfCheck) {
                port = templateTextLines(templateText(template)).join('\n');
              } else if (s.party) {
                port = portPartySheet(open.values.toList(), template);
              } else {
                final c = open[s.stem];
                port = c == null ? null : portCharacterSheet(c, template);
              }
            } catch (e) {
              port = null;
              final k = '$e'.split('\n').first;
              final reason = k.length > 120 ? k.substring(0, 120) : k;
              portErrors[reason] = (portErrors[reason] ?? 0) + 1;
            }
          }
          final dirName = dir.uri.pathSegments.where((x) => x.isNotEmpty).last;
          final others = [
            for (final r in otherRuns)
              for (final f in [
                File('$r${Platform.pathSeparator}$dirName${Platform.pathSeparator}${s.stem}${Platform.pathSeparator}${s.type}${Platform.pathSeparator}${s.name}'),
              ])
                if (f.existsSync()) f.readAsStringSync(),
          ];
          if (dump && port != null) {
            final sep = Platform.pathSeparator;
            File('${reportDir()}${sep}port-sheets$sep$group$sep${s.stem}$sep${s.type}$sep${s.name}')
              ..parent.createSync(recursive: true)
              ..writeAsStringSync(port);
          }
          addKinds('java', s.rel, versionKinds(javaText, javaVersion));
          // The floor's "port" text is another character's Java output: Java's version.
          final portSideVersion = selfCheck ? null : (otherCharacter ? javaVersion : portVersion);
          if (port != null && !selfCheck && !otherCharacter) addKinds('port', s.rel, versionKinds(port, portVersion));
          final count = compareSheet(javaText, port, templateTextLines(templateText(template)),
              otherRuns: others, javaVersion: javaVersion, portVersion: portSideVersion);
          bySheet.putIfAbsent(s.rel, SheetCount.new).add(count);
          g.add(count);
          total.add(count);
        }
      }
    }, printed: printed, refused: refused);
    expect(refused, isEmpty, reason: 'the path guard refused a write');

    final report = {
      'inputs': inputsLine(),
      'selfCheck': selfCheckMode,
      'portErrors': portErrors,
      'otherJavaRuns': otherRuns,
      'javaVersion': javaVersion,
      'portVersion': portVersion,
      'versionMask': versionMaskUse,
      'javaBugsCopied': javaBugs.toList()..sort(),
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
    final topErrors = (portErrors.entries.toList()..sort((a, b) => b.value - a.value)).take(5).map((e) => '${e.value} x ${e.key}');
    // ignore: avoid_print
    if (portErrors.isNotEmpty) print('FP-212 port errors: ${topErrors.join('; ')}');
    // ignore: avoid_print
    print('FP-212 token sheets${selfCheck ? ' (SELF-CHECK: template text only)' : otherCharacter ? ' (FLOOR: another character\'s Java output)' : ''}: ${bySheet.length} sheets, '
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
