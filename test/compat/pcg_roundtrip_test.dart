// FP-6 part 2: PCG round trip through the app's real reader and writer.
//
// For each of upstream's test characters (pcgen-java code/testsuite/PCGfiles,
// read in place; FP_PCGEN_JAVA sets where pcgen-java is):
//   1. load the sources named on its CAMPAIGN lines, in its GAMEMODE, with the
//      app's SourceFileLoader (as the app does when sources are picked);
//   2. read the file with PCGCharacterIO.read(content, dataset:) (what
//      CharacterFileIO.load calls) and write it with PCGCharacterIO.write;
//   3. compare the written file with the original, line by line.
// The written files go to a temp folder this test makes; nothing else is
// written except the report (build/compat, or FP_COMPAT_OUT).
//
// Ignored in the comparison (Java itself writes these differently on save):
//   * blank lines;
//   * the value of VERSION (Java writes its own version number);
//   * FLUTTERPCG_* lines (the port's own extension tags; Java skips them).
// Marked, not ignored: a changed line whose only differing |-fields are ones
// Java 6.09.08 recomputes on save (COST, WT, FEATPOOL, SKILLSREMAINING, DESC;
// FP-3 report section 6). True golden files need Java to re-save the fixtures.
//
// Run:  flutter test --tags compat test/compat/pcg_roundtrip_test.dart

@Tags(['compat'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/io/freemarker/character_export_action.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';

/// |-fields Java 6.09.08 recomputes when it saves (FP-3, section 6).
const Set<String> javaRecomputes = {'COST', 'WT', 'FEATPOOL', 'SKILLSREMAINING', 'DESC'};

List<String> normalise(String content) {
  final out = <String>[];
  for (final raw in content.split(RegExp(r'\r\n?|\n'))) {
    final line = raw.trimRight();
    if (line.trim().isEmpty) continue;
    if (line.startsWith('FLUTTERPCG_')) continue;
    if (line.startsWith('VERSION:')) {
      out.add('VERSION:<any>');
      continue;
    }
    out.add(line);
  }
  return out;
}

String _fieldName(String f) {
  final i = f.indexOf(':');
  return i < 0 ? f : f.substring(0, i);
}

/// True if [a] and [b] differ only in |-fields Java recomputes, or [b]'s tag
/// is one Java recomputes as a whole.
bool onlyRecomputed(String a, String b) {
  if (javaRecomputes.contains(pcgTag(a))) return true;
  final fa = a.split('|'), fb = b.split('|');
  final sa = fa.toSet(), sb = fb.toSet();
  final diff = sa.difference(sb).union(sb.difference(sa));
  return diff.isNotEmpty && diff.every((f) => javaRecomputes.contains(_fieldName(f)));
}

class PcgRow {
  final String file;
  String version = '', gameMode = '';
  final List<String> campaigns = [];
  final List<String> missingCampaigns = [];
  bool loaded = false;
  String error = '';
  int origLines = 0, outLines = 0, equal = 0, changed = 0, changedRecomputeOnly = 0;
  int lost = 0, added = 0;
  bool stable = false;
  // Part 3: export with base-xml.ftl against csheets/<name>.xml.
  bool hasSheet = false;
  String sheetError = '';
  int sheetLines = 0, sheetEqual = 0, sheetChanged = 0, sheetLost = 0, sheetAdded = 0;
  Map<String, int> lostByTag = {}, addedByTag = {}, changedByTag = {};
  List<String> samples = [];
  PcgRow(this.file);

  bool get is6x => version.startsWith('6.');

  Map<String, dynamic> toJson() => {
        'file': file, 'version': version, 'gameMode': gameMode, 'campaigns': campaigns,
        'missingCampaigns': missingCampaigns, 'loaded': loaded, 'error': error,
        'origLines': origLines, 'outLines': outLines, 'equal': equal, 'changed': changed,
        'changedRecomputeOnly': changedRecomputeOnly, 'lost': lost, 'added': added,
        'stable': stable, 'lostByTag': lostByTag, 'addedByTag': addedByTag,
        'changedByTag': changedByTag, 'samples': samples, 'hasSheet': hasSheet,
        'sheetError': sheetError, 'sheetLines': sheetLines, 'sheetEqual': sheetEqual,
        'sheetChanged': sheetChanged, 'sheetLost': sheetLost, 'sheetAdded': sheetAdded,
      };
}

Campaign? findCampaign(String name) {
  final k = Globals.getCampaignKeyed(name);
  if (k != null) return k;
  final lower = name.toLowerCase();
  for (final c in Globals.getCampaignList()) {
    if (c.getDisplayName().toLowerCase() == lower || c.getKeyName().toLowerCase() == lower) return c;
  }
  return null;
}

void main() {
  test('PCG round trip of upstream test characters', () async {
    final inDir = Directory('${pcgenJavaDir()}/code/testsuite/PCGfiles');
    expect(inDir.existsSync(), isTrue, reason: 'pcgen-java not found at ${inDir.path} (set FP_PCGEN_JAVA)');
    final files = inDir.listSync().whereType<File>().where((f) => f.path.endsWith('.pcg')).toList()
      ..sort((a, b) => a.path.toLowerCase().compareTo(b.path.toLowerCase()));

    final printed = <String>[], refused = <String>[];
    final rows = <PcgRow>[];
    final tmp = Directory.systemTemp.createTempSync('fp6_pcg_');
    expect(isForbiddenPath(tmp.path), isFalse);

    await guardedZone(() async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();

      for (final f in files) {
        final row = PcgRow(f.uri.pathSegments.last);
        rows.add(row);
        final content = f.readAsStringSync();
        for (final l in content.split(RegExp(r'\r\n?|\n'))) {
          if (l.startsWith('VERSION:')) row.version = l.substring(8).trim();
          if (l.startsWith('GAMEMODE:')) row.gameMode = l.substring(9).trim();
          if (l.startsWith('CAMPAIGN:')) {
            row.campaigns.addAll(l.trim().substring(9).split('|CAMPAIGN:').map((s) => s.trim()));
          }
        }
        final camps = <Campaign>[];
        for (final n in row.campaigns) {
          final c = findCampaign(n);
          if (c == null) {
            row.missingCampaigns.add(n);
          } else {
            camps.add(c);
          }
        }
        final gm = SystemCollections.getGameModeNamed(row.gameMode);
        if (gm == null) {
          row.error = 'game mode ${row.gameMode} not loaded';
          continue;
        }
        try {
          if (camps.isNotEmpty) {
            final loader = SourceFileLoader(NullDelegate(), camps, row.gameMode);
            await loader.run();
            loadedDataSet.value = loader.getDataSetFacade();
          } else {
            loadedDataSet.value = null;
          }
          final character = PCGCharacterIO.read(content, dataset: loadedDataSet.value);
          row.loaded = true;
          final written = PCGCharacterIO.write(character);
          File('${tmp.path}/${row.file}').writeAsStringSync(written);
          final again = PCGCharacterIO.write(PCGCharacterIO.read(written, dataset: loadedDataSet.value));
          row.stable = normalise(again).join('\n') == normalise(written).join('\n');

          final a = normalise(content), b = normalise(written);
          row.origLines = a.length;
          row.outLines = b.length;
          final d = diffLines(a, b, maxSamples: 15);
          row.equal = d.equal;
          row.changed = d.changed;
          row.lost = d.lost;
          row.added = d.added;
          row.lostByTag = d.lostByTag;
          row.addedByTag = d.addedByTag;
          row.changedByTag = d.changedByTag;
          row.samples = d.samples;
          // How many changed lines differ only in fields Java recomputes.
          final dd = diffLines(a, b, maxSamples: 100000);
          for (final s in dd.samples.where((s) => s.startsWith('~ '))) {
            final parts = s.substring(2).split('\n  => ');
            if (parts.length == 2 && onlyRecomputed(parts[0], parts[1])) row.changedRecomputeOnly++;
          }

          // Part 3: the export path against upstream's expected sheet.
          final sheet = File('${pcgenJavaDir()}/code/testsuite/csheets/${row.file.replaceAll('.pcg', '.xml')}');
          if (sheet.existsSync()) {
            row.hasSheet = true;
            try {
              final xml = CharacterExportAction(character, dataset: loadedDataSet.value)
                  .executeFromTemplate('${pcgenJavaDir()}/code/testsuite/base-xml.ftl');
              List<String> trimmed(String s) => s
                  .split(RegExp(r'\r\n?|\n'))
                  .map((l) => l.trim())
                  .where((l) => l.isNotEmpty)
                  .toList();
              File('${tmp.path}/${row.file.replaceAll('.pcg', '.xml')}').writeAsStringSync(xml);
              final e = trimmed(sheet.readAsStringSync()), g = trimmed(xml);
              final sd = diffLines(e, g, maxSamples: 0);
              row.sheetLines = e.length;
              row.sheetEqual = sd.equal;
              row.sheetChanged = sd.changed;
              row.sheetLost = sd.lost;
              row.sheetAdded = sd.added;
            } catch (e) {
              row.sheetError = '$e';
            }
          }
        } catch (e, st) {
          row.error = '$e ${st.toString().split('\n').take(2).join(' / ')}';
        }
      }
    }, printed: printed, refused: refused);

    expect(refused, isEmpty, reason: 'the check touched a real user folder');

    // ---- Report -------------------------------------------------------
    final out = reportDir();
    String pct(int a, int b) => b == 0 ? '-' : '${(100 * a / b).toStringAsFixed(1)}%';
    final md = StringBuffer()
      ..writeln('# FP-6 PCG round trip (made by test/compat/pcg_roundtrip_test.dart)')
      ..writeln()
      ..writeln('Input: `${inDir.path}`. Written files: `${tmp.path}`. ${DateTime.now().toIso8601String()}.')
      ..writeln()
      ..writeln('Compared after dropping blank lines and FLUTTERPCG_* lines, and the VERSION value. '
          '"Changed" pairs a lost and an added line with the same tag; "recompute only" counts changed lines '
          'whose differing |-fields are all ones Java recomputes on save (${javaRecomputes.join(', ')}).')
      ..writeln();
    final tagLost = <String, int>{}, tagAdded = <String, int>{}, tagChanged = <String, int>{};
    for (final group in [
      ('Saved by PCGen 6.x', rows.where((r) => r.is6x).toList()),
      ('Saved by older versions', rows.where((r) => !r.is6x).toList()),
    ]) {
      final g = group.$2;
      int sum(int Function(PcgRow) f) => g.fold(0, (a, r) => a + f(r));
      md
        ..writeln('## ${group.$1}: ${g.length} files')
        ..writeln()
        ..writeln('Loaded ${g.where((r) => r.loaded).length}; all sources found for '
            '${g.where((r) => r.missingCampaigns.isEmpty).length}; second write equal to first for '
            '${g.where((r) => r.stable).length}. Lines: ${sum((r) => r.origLines)} in the originals, '
            '${sum((r) => r.equal)} equal (${pct(sum((r) => r.equal), sum((r) => r.origLines))}), '
            '${sum((r) => r.changed)} changed (of which ${sum((r) => r.changedRecomputeOnly)} recompute only), '
            '${sum((r) => r.lost)} lost, ${sum((r) => r.added)} added.')
        ..writeln()
        ..writeln('| File | Version | Game mode | Sources missing | Loaded | Lines | Equal | Changed (recompute only) | Lost | Added | Stable |')
        ..writeln('|---|---|---|---|---|---|---|---|---|---|---|');
      for (final r in g) {
        md.writeln('| ${r.file} | ${r.version} | ${r.gameMode} | ${r.missingCampaigns.length} | '
            '${r.loaded ? 'yes' : '**no** ${r.error}'} | ${r.origLines} | ${r.equal} (${pct(r.equal, r.origLines)}) | '
            '${r.changed} (${r.changedRecomputeOnly}) | ${r.lost} | ${r.added} | ${r.stable ? 'yes' : 'no'} |');
        if (r.is6x) {
          r.lostByTag.forEach((k, v) => tagLost[k] = (tagLost[k] ?? 0) + v);
          r.addedByTag.forEach((k, v) => tagAdded[k] = (tagAdded[k] ?? 0) + v);
          r.changedByTag.forEach((k, v) => tagChanged[k] = (tagChanged[k] ?? 0) + v);
        }
      }
      md.writeln();
    }
    final withSheet = rows.where((r) => r.hasSheet).toList();
    md
      ..writeln('## Export with base-xml.ftl against csheets/*.xml: ${withSheet.length} files')
      ..writeln()
      ..writeln('Lines trimmed, blank lines dropped. "Changed" pairs a lost and an added line with the same text before the first ":" (for XML that is usually the whole line, so most differences count as lost plus added).')
      ..writeln()
      ..writeln('| File | Version | Expected lines | Equal | Changed | Lost | Added | Error |')
      ..writeln('|---|---|---|---|---|---|---|---|');
    for (final r in withSheet) {
      md.writeln('| ${r.file} | ${r.version} | ${r.sheetLines} | ${r.sheetEqual} (${pct(r.sheetEqual, r.sheetLines)}) | '
          '${r.sheetChanged} | ${r.sheetLost} | ${r.sheetAdded} | ${r.sheetError.isEmpty ? '' : r.sheetError.split('\n').first} |');
    }
    {
      final se = withSheet.fold<int>(0, (a, r) => a + r.sheetEqual);
      final st = withSheet.fold<int>(0, (a, r) => a + r.sheetLines);
      md
        ..writeln()
        ..writeln('Total: $se of $st expected lines equal (${pct(se, st)}).')
        ..writeln();
    }
    md
      ..writeln('## By tag, 6.x files')
      ..writeln()
      ..writeln('| Tag | Lost | Changed | Added |')
      ..writeln('|---|---|---|---|');
    final tags = {...tagLost.keys, ...tagAdded.keys, ...tagChanged.keys}.toList()
      ..sort((a, b) => ((tagLost[b] ?? 0) + (tagChanged[b] ?? 0) + (tagAdded[b] ?? 0))
          .compareTo((tagLost[a] ?? 0) + (tagChanged[a] ?? 0) + (tagAdded[a] ?? 0)));
    for (final t in tags) {
      md.writeln('| $t | ${tagLost[t] ?? 0} | ${tagChanged[t] ?? 0} | ${tagAdded[t] ?? 0} |');
    }
    md
      ..writeln()
      ..writeln('## Missing sources')
      ..writeln();
    for (final r in rows.where((r) => r.missingCampaigns.isNotEmpty)) {
      md.writeln('- ${r.file}: ${r.missingCampaigns.join('; ')}');
    }
    md
      ..writeln()
      ..writeln('## Samples (first 15 differences per 6.x file)')
      ..writeln();
    for (final r in rows.where((r) => r.is6x && r.samples.isNotEmpty)) {
      md
        ..writeln('### ${r.file}')
        ..writeln()
        ..writeln('```')
        ..writeln(r.samples.map((s) => s.length > 300 ? '${s.substring(0, 300)}...' : s).join('\n'))
        ..writeln('```')
        ..writeln();
    }
    File('$out${Platform.pathSeparator}FP-6-pcg-roundtrip.md').writeAsStringSync(md.toString());
    File('$out${Platform.pathSeparator}pcg_roundtrip.json').writeAsStringSync(
        const JsonEncoder.withIndent(' ').convert([for (final r in rows) r.toJson()]));
    final six = rows.where((r) => r.is6x).toList();
    final eq = six.fold<int>(0, (a, r) => a + r.equal), tot = six.fold<int>(0, (a, r) => a + r.origLines);
    // ignore: avoid_print
    print('PCG round trip: ${rows.length} files (${six.length} 6.x); 6.x loaded '
        '${six.where((r) => r.loaded).length}, lines equal $eq/$tot (${pct(eq, tot)}). Report: $out');
  }, timeout: const Timeout(Duration(minutes: 30)));
}
