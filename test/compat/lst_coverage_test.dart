// FP-6 part 1: LST coverage through the app's real loader.
//
// Loads every game mode in system/ (the app's GameModeFileLoader), discovers
// every .pcc in data/ (CampaignFileLoader), then loads each campaign ON ITS
// OWN through SourceFileLoader, as the app does when a user picks sources.
// Counts per source: files listed, read, failed, with no loader in the port;
// data lines; .COPY/.MOD/.FORGET lines; tokens that reached EXTRA_TOKENS_MAP
// (stored generically = not implemented); errors printed during the load.
//
// Run:  flutter test --tags compat test/compat/lst_coverage_test.dart
// Output: build/compat/FP-6-lst-coverage.md and lst_coverage.json
// (FP_COMPAT_OUT changes the folder). No network; nothing is written outside
// that folder.

@Tags(['compat'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/armor_prof.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/character/companion_mod.dart';
import 'package:flutter_pcgen/src/core/deity.dart';
import 'package:flutter_pcgen/src/core/domain.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/core/kit.dart';
import 'package:flutter_pcgen/src/core/language.dart';
import 'package:flutter_pcgen/src/core/pc_alignment.dart';
import 'package:flutter_pcgen/src/core/pc_check.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/pc_stat.dart';
import 'package:flutter_pcgen/src/core/pc_template.dart';
import 'package:flutter_pcgen/src/core/race.dart';
import 'package:flutter_pcgen/src/core/shield_prof.dart';
import 'package:flutter_pcgen/src/core/skill.dart';
import 'package:flutter_pcgen/src/core/spell/spell.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/core/weapon_prof.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/lst_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';

/// File types that SourceFileLoader has a loader for (mirrors its `_loaders`
/// map, source_file_loader.dart). Any other type listed in a .pcc is not
/// loaded by the port at all.
const Set<String> portLoadedTypes = {
  'FILE_CLASS', 'FILE_ABILITY', 'FILE_FEAT', 'FILE_KIT', 'FILE_COMPANION_MOD',
  'FILE_ABILITYCATEGORY', 'FILE_ABILITY_CATEGORY', 'FILE_STAT', 'FILE_SAVE',
  'FILE_ALIGNMENT', 'FILE_RACE', 'FILE_SKILL', 'FILE_DEITY', 'FILE_DOMAIN',
  'FILE_SPELL', 'FILE_LANGUAGE', 'FILE_TEMPLATE', 'FILE_EQUIP', 'FILE_EQUIP_MOD',
  'FILE_WEAPON_PROF', 'FILE_ARMOR_PROF', 'FILE_SHIELD_PROF', 'FILE_GLOBALMOD',
};

/// Game-mode files Java's GameModeFileLoader reads (pcgen-java
/// code/src/java/pcgen/persistence/GameModeFileLoader.java, 6.09.08).
/// pointbuymethods: Java reads pointbuymethods.lst, else pointbuymethods_system.lst.
const List<String> javaGameModeFiles = [
  'miscinfo.lst', 'level.lst', 'rules.lst', 'equipmentslots.lst', 'paperInfo.lst',
  'bio/traits.lst', 'bio/locations.lst', 'load.lst', 'sizeAdjustment.lst',
  'statsandchecks.lst', 'equipIcons.lst', 'codeControl.lst', 'pointbuymethods.lst',
  'pointbuymethods_system.lst', 'migration.lst', 'bio/biosettings.lst',
];

/// Game-mode files the port's GameModeFileLoader reads (game_mode_file_loader.dart).
const Set<String> portGameModeFiles = {
  'miscinfo.lst', 'level.lst', 'rules.lst', 'codeControl.lst', 'migration.lst',
  'statsandchecks.lst', 'sizeAdjustment.lst', 'load.lst', 'bio/biosettings.lst',
  'pointbuymethods.lst', 'bio/traits.lst', 'bio/locations.lst', 'equipmentslots.lst',
};

class SourceRow {
  final String source;
  String gameMode = '';
  int filesListed = 0, filesRead = 0, filesFailed = 0, filesNoLoader = 0;
  int lines = 0, linesNoLoader = 0, copyLines = 0, modLines = 0, forgetLines = 0;
  final Map<String, int> unknownTokens = {};
  final List<String> errors = [];
  final List<String> failedFiles = [];
  final Map<String, int> noLoaderTypes = {};
  int ms = 0;
  bool loadThrew = false;

  /// '' when the source was loaded; else why not: 'no GAMEMODE' (a .pcc with
  /// no GAMEMODE line, loadable only through a parent .pcc, as in Java) or
  /// 'game mode not shipped'.
  String notLoaded = '';
  SourceRow(this.source);

  int get unknownUses => unknownTokens.values.fold(0, (a, b) => a + b);

  Map<String, dynamic> toJson() => {
        'source': source, 'gameMode': gameMode, 'filesListed': filesListed,
        'filesRead': filesRead, 'filesFailed': filesFailed, 'filesNoLoader': filesNoLoader,
        'lines': lines, 'linesNoLoader': linesNoLoader, 'copyLines': copyLines,
        'modLines': modLines, 'forgetLines': forgetLines, 'unknownTokens': unknownTokens,
        'errors': errors, 'failedFiles': failedFiles, 'noLoaderTypes': noLoaderTypes,
        'ms': ms, 'loadThrew': loadThrew, 'notLoaded': notLoaded,
      };
}

/// One data file, counted once however many sources list it.
class FileStat {
  final String type;
  bool failed = false;
  int lines = 0, copyLines = 0, modLines = 0, forgetLines = 0;
  FileStat(this.type);
  bool get noLoader => !portLoadedTypes.contains(type);
}

String _filePath(String uri) {
  try {
    final u = Uri.parse(uri);
    if (u.scheme == 'file') return u.toFilePath();
  } catch (_) {}
  return uri;
}

String _rel(String path, String root) {
  final p = path.replaceAll('\\', '/');
  final r = root.replaceAll('\\', '/');
  return p.toLowerCase().startsWith('${r.toLowerCase()}/') ? p.substring(r.length + 1) : p;
}

bool _isError(String line) {
  final l = line.toLowerCase();
  return !line.startsWith('PCGen STUB') &&
      (l.contains('error') || l.contains('exception') || l.contains('failed'));
}

final _extraKey = CDOMObjectKey.getConstant<Map<String, List<String>>>('EXTRA_TOKENS_MAP');

void main() {
  test('LST coverage: every game mode and every .pcc on its own', () async {
    final printed = <String>[];
    final refused = <String>[];
    final rows = <SourceRow>[];
    final gmRows = <Map<String, dynamic>>[];
    final stubs = <String, String>{}; // stub message -> first source that printed it
    final files = <String, FileStat>{}; // file path -> stats, each file once
    final unknownGlobal = <String>[];
    late String dataDir, systemDir;

    await guardedZone(() async {
      systemDir = ConfigurationSettings.getSystemsDir();
      dataDir = ConfigurationSettings.getPccFilesDir();

      // ---- Game modes -------------------------------------------------
      await GameModeFileLoader().run();
      final loadedModes = {
        for (final g in SystemCollections.getUnmodifiableGameModeList()) g.getName().toLowerCase()
      };
      final gmDir = Directory('$systemDir${Platform.pathSeparator}gameModes');
      final modeDirs = gmDir.listSync().whereType<Directory>().toList()
        ..sort((a, b) => a.path.toLowerCase().compareTo(b.path.toLowerCase()));
      for (final d in modeDirs) {
        final name = d.uri.pathSegments.where((s) => s.isNotEmpty).last;
        final present = d
            .listSync(recursive: true)
            .whereType<File>()
            .map((f) => _rel(f.path, d.path))
            .where((p) => p.toLowerCase().endsWith('.lst'))
            .toList()
          ..sort();
        final javaReads = present.where((p) => javaGameModeFiles.contains(p)).toList();
        final portReads = present.where((p) => portGameModeFiles.contains(p)).toList();
        final javaOnly = javaReads.where((p) => !portGameModeFiles.contains(p)).toList();
        int lines(String p) => File('${d.path}/$p')
            .readAsLinesSync()
            .where((l) => l.trim().isNotEmpty && !l.trimLeft().startsWith('#'))
            .length;
        gmRows.add({
          'gameMode': name,
          'loaded': loadedModes.contains(name.toLowerCase()),
          'lstFiles': present.length,
          'javaReads': javaReads.length,
          'portReads': portReads.length,
          'javaOnly': javaOnly,
          'javaOnlyLines': javaOnly.fold<int>(0, (a, p) => a + lines(p)),
          'notReadByEither': present
              .where((p) => !javaGameModeFiles.contains(p) && !portGameModeFiles.contains(p))
              .toList(),
        });
      }

      // ---- Campaigns --------------------------------------------------
      await CampaignFileLoader().run();
      final campaigns = Globals.getCampaignList().toList()
        ..sort((a, b) => (a.getSourceUri()?.toString() ?? '')
            .toLowerCase()
            .compareTo((b.getSourceUri()?.toString() ?? '').toLowerCase()));
      final fileKeys = CampaignLoader.objectFileListKeys;

      for (final Campaign c in campaigns) {
        final srcPath = c.getSourceUri() == null ? c.getKeyName() : _filePath(c.getSourceUri().toString());
        final row = SourceRow(_rel(srcPath, dataDir));
        rows.add(row);
        final modes = c.getSafeListFor<String>(ListKey.getConstant<String>('GAMEMODES'));
        final mode = modes.firstWhere((m) => SystemCollections.getGameModeNamed(m) != null,
            orElse: () => '');
        row.gameMode = mode.isEmpty ? '(none of ${modes.join(',')})' : mode;

        // Files: listed, readable (the loader's own read call), lines.
        for (final lk in fileKeys) {
          final type = lk.toString();
          for (final CampaignSourceEntry e in c.getSafeListFor<CampaignSourceEntry>(lk)) {
            row.filesListed++;
            final path = _filePath(e.getURI()).toLowerCase();
            final fresh = !files.containsKey(path);
            final fs = files.putIfAbsent(path, () => FileStat(type));
            final content = await LstFileLoader.readFromURI(e.getURI());
            if (content == null) {
              row.filesFailed++;
              row.failedFiles.add(_rel(_filePath(e.getURI()), dataDir));
              fs.failed = true;
              continue;
            }
            row.filesRead++;
            final dataLines = content
                .split(RegExp(r'\r\n?|\n'))
                .where((l) => l.trim().isNotEmpty && !l.trimLeft().startsWith('#'))
                .toList();
            row.lines += dataLines.length;
            if (fresh) fs.lines = dataLines.length;
            if (!portLoadedTypes.contains(type)) {
              row.filesNoLoader++;
              row.linesNoLoader += dataLines.length;
              row.noLoaderTypes[type] = (row.noLoaderTypes[type] ?? 0) + 1;
              continue;
            }
            var copy = 0, mod = 0, forget = 0;
            for (final l in dataLines) {
              final first = l.split('\t').first.trim();
              if (first.contains('.COPY=')) copy++;
              if (first.endsWith('.MOD')) mod++;
              if (first.endsWith('.FORGET')) forget++;
            }
            row.copyLines += copy;
            row.modLines += mod;
            row.forgetLines += forget;
            if (fresh) {
              fs.copyLines = copy;
              fs.modLines = mod;
              fs.forgetLines = forget;
            }
          }
        }

        if (mode.isEmpty) {
          // Not an error of the port: Java also offers a .pcc only in the game
          // modes on its GAMEMODE line, and has no such game mode folder either.
          row.notLoaded = modes.isEmpty ? 'no GAMEMODE' : 'game mode not shipped (${modes.join(',')})';
          continue;
        }

        // The load itself, on its own, as the app does it.
        final before = printed.length;
        final delegate = NullDelegate();
        final sw = Stopwatch()..start();
        try {
          final loader = SourceFileLoader(delegate, [c], mode);
          await loader.run();
        } catch (e) {
          row.loadThrew = true;
          row.errors.add('load threw: $e');
        }
        row.ms = sw.elapsedMilliseconds;
        for (final line in printed.sublist(before)) {
          if (line.startsWith('PCGen STUB')) {
            stubs.putIfAbsent(line, () => row.source);
          } else if (_isError(line)) {
            row.errors.add(line);
          }
        }
        row.errors.addAll(delegate.messages.where((m) => m.startsWith('error')));

        // Tokens that reached EXTRA_TOKENS_MAP on the objects this load made.
        final gm = SystemCollections.getGameModeNamed(mode)!;
        final ref = gm.getModeContext().getReferenceContext();
        final objects = <CDOMObject>[
          ...ref.getAllConstructed<Race>(Race),
          ...ref.getAllConstructed<PCClass>(PCClass),
          ...ref.getAllConstructed<Skill>(Skill),
          ...ref.getAllConstructed<PCStat>(PCStat),
          ...ref.getAllConstructed<PCCheck>(PCCheck),
          ...ref.getAllConstructed<PCAlignment>(PCAlignment),
          ...ref.getAllConstructed<Deity>(Deity),
          ...ref.getAllConstructed<Domain>(Domain),
          ...ref.getAllConstructed<Language>(Language),
          ...ref.getAllConstructed<PCTemplate>(PCTemplate),
          ...ref.getAllConstructed<Equipment>(Equipment),
          ...ref.getAllConstructed<Spell>(Spell),
          ...ref.getAllConstructed<Ability>(Ability),
          ...ref.getAllConstructed<WeaponProf>(WeaponProf),
          ...ref.getAllConstructed<ArmorProf>(ArmorProf),
          ...ref.getAllConstructed<ShieldProf>(ShieldProf),
          ...ref.getAllConstructed<Kit>(Kit),
          ...ref.getAllConstructed<CompanionMod>(CompanionMod),
        ];
        for (final o in objects) {
          Map<String, List<String>>? m;
          try {
            m = o.getSafeObject(_extraKey);
          } catch (_) {}
          if (m == null) continue;
          for (final e in m.entries) {
            row.unknownTokens[e.key] = (row.unknownTokens[e.key] ?? 0) + e.value.length;
          }
        }
      }

      // The loader's own debug list of generically stored tags (static, all sources).
      final before = printed.length;
      GenericLoader.flushUnknownTagReport();
      unknownGlobal.addAll(printed.sublist(before));
    }, printed: printed, refused: refused);

    expect(refused, isEmpty, reason: 'the check touched a real user folder');

    // ---- Report -------------------------------------------------------
    final out = reportDir();
    final totals = SourceRow('TOTAL');
    final tokenSources = <String, int>{};
    final tokenUses = <String, int>{};
    for (final r in rows) {
      totals.filesListed += r.filesListed;
      totals.filesRead += r.filesRead;
      totals.filesFailed += r.filesFailed;
      totals.filesNoLoader += r.filesNoLoader;
      totals.lines += r.lines;
      totals.linesNoLoader += r.linesNoLoader;
      totals.copyLines += r.copyLines;
      totals.modLines += r.modLines;
      totals.forgetLines += r.forgetLines;
      for (final e in r.unknownTokens.entries) {
        tokenSources[e.key] = (tokenSources[e.key] ?? 0) + 1;
        tokenUses[e.key] = (tokenUses[e.key] ?? 0) + e.value;
      }
      r.noLoaderTypes.forEach((k, v) => totals.noLoaderTypes[k] = (totals.noLoaderTypes[k] ?? 0) + v);
    }
    final loadedRows = rows.where((r) => r.notLoaded.isEmpty).toList();
    final noGameMode = rows.where((r) => r.notLoaded == 'no GAMEMODE').length;
    final notShipped = rows.where((r) => r.notLoaded.startsWith('game mode not shipped')).toList();
    final withErrors = loadedRows.where((r) => r.errors.isNotEmpty).length;
    // Each data file once, however many sources list it.
    final fl = files.values;
    int fsum(int Function(FileStat) f) => fl.fold(0, (a, s) => a + f(s));
    final distinctFailed = fl.where((s) => s.failed).length;
    final distinctNoLoader = fl.where((s) => s.noLoader).length;
    final distinctNoLoaderLines = fsum((s) => s.noLoader ? s.lines : 0);
    final distinctNoLoaderTypes = <String, int>{};
    for (final s in fl.where((s) => s.noLoader)) {
      distinctNoLoaderTypes[s.type] = (distinctNoLoaderTypes[s.type] ?? 0) + 1;
    }
    final clean = loadedRows
        .where((r) =>
            r.filesFailed == 0 &&
            r.filesNoLoader == 0 &&
            r.unknownTokens.isEmpty &&
            r.errors.isEmpty &&
            r.copyLines == 0 &&
            r.forgetLines == 0)
        .length;

    final md = StringBuffer()
      ..writeln('# FP-6 LST coverage (made by test/compat/lst_coverage_test.dart)')
      ..writeln()
      ..writeln('Data: `$dataDir`. System: `$systemDir`. ${DateTime.now().toIso8601String()}.')
      ..writeln()
      ..writeln('## Totals')
      ..writeln()
      ..writeln('File counts are of distinct files: a file listed by several .pcc files (or merged in '
          'from a sub-campaign) counts once. The per-source table counts per source.')
      ..writeln()
      ..writeln('| Measure | Value |')
      ..writeln('|---|---|')
      ..writeln('| .pcc files found | ${rows.length} |')
      ..writeln('| Loaded on their own through SourceFileLoader | ${loadedRows.length} |')
      ..writeln('| Not loadable on their own: no GAMEMODE line (only through a parent .pcc; Java alike) | $noGameMode |')
      ..writeln('| Not loadable: GAMEMODE names a game mode that is not shipped | ${notShipped.length} (${notShipped.map((r) => r.source).join(', ')}) |')
      ..writeln('| Loaded sources with nothing missed (no failed file, no file without loader, no generic token, no error, no .COPY/.FORGET) | $clean |')
      ..writeln('| Distinct data files listed | ${files.length} |')
      ..writeln('| Distinct files failed (missing or unreadable) | $distinctFailed |')
      ..writeln('| Distinct files of a type the port has no loader for | $distinctNoLoader ($distinctNoLoaderLines lines) |')
      ..writeln('| Data lines in distinct files read | ${fsum((s) => s.lines)} |')
      ..writeln('| .COPY lines (not applied by the port) | ${fsum((s) => s.copyLines)} |')
      ..writeln('| .MOD lines (applied only if the target is found) | ${fsum((s) => s.modLines)} |')
      ..writeln('| .FORGET lines (not applied by the port) | ${fsum((s) => s.forgetLines)} |')
      ..writeln('| Distinct tokens stored generically (EXTRA_TOKENS_MAP) | ${tokenSources.length} |')
      ..writeln('| Uses of those tokens (summed over sources) | ${tokenUses.values.fold(0, (a, b) => a + b)} |')
      ..writeln('| Loaded sources with errors printed | $withErrors |')
      ..writeln('| Distinct stub messages printed | ${stubs.length} |')
      ..writeln()
      ..writeln('Distinct files with no loader, by type: ${(distinctNoLoaderTypes.entries.toList()..sort((a, b) => b.value - a.value)).map((e) => '${e.key} ${e.value}').join(', ')}.')
      ..writeln()
      ..writeln('## Game modes')
      ..writeln()
      ..writeln('| Game mode | Loaded | .lst files | Java reads | Port reads | Java reads, port does not (lines) | Read by neither |')
      ..writeln('|---|---|---|---|---|---|---|');
    for (final g in gmRows) {
      md.writeln('| ${g['gameMode']} | ${g['loaded'] ? 'yes' : '**no**'} | ${g['lstFiles']} | ${g['javaReads']} | '
          '${g['portReads']} | ${(g['javaOnly'] as List).join(', ')} (${g['javaOnlyLines']}) | ${(g['notReadByEither'] as List).join(', ')} |');
    }
    md
      ..writeln()
      ..writeln('## Tokens stored generically, by number of sources')
      ..writeln()
      ..writeln('| Token | Sources | Uses |')
      ..writeln('|---|---|---|');
    final toks = tokenSources.keys.toList()
      ..sort((a, b) => tokenSources[b]! != tokenSources[a]!
          ? tokenSources[b]! - tokenSources[a]!
          : a.compareTo(b));
    for (final t in toks) {
      md.writeln('| $t | ${tokenSources[t]} | ${tokenUses[t]} |');
    }
    md
      ..writeln()
      ..writeln('## Stub messages printed by the loaders')
      ..writeln()
      ..writeln('The app prints each of these once per run (a static set in the loader), so only the '
          'first source that hit it is known.')
      ..writeln()
      ..writeln('| Message | First seen in |')
      ..writeln('|---|---|');
    for (final s in stubs.keys.toList()..sort()) {
      md.writeln('| `$s` | ${stubs[s]} |');
    }
    md
      ..writeln()
      ..writeln("## The loader's own list of generic tags (GenericLoader.flushUnknownTagReport)")
      ..writeln()
      ..writeln(unknownGlobal.isEmpty ? '(empty)' : unknownGlobal.map((l) => '`$l`').join('\n'))
      ..writeln()
      ..writeln('## Per source')
      ..writeln()
      ..writeln('| Source | Game mode | Files | Read | Failed | No loader | Lines | .COPY | .MOD | .FORGET | Generic tokens (uses) | Errors | ms |')
      ..writeln('|---|---|---|---|---|---|---|---|---|---|---|---|---|');
    for (final r in rows) {
      md.writeln('| ${r.source} | ${r.notLoaded.isEmpty ? r.gameMode : 'not loaded: ${r.notLoaded}'} | '
          '${r.filesListed} | ${r.filesRead} | ${r.filesFailed} | '
          '${r.filesNoLoader} | ${r.lines} | ${r.copyLines} | ${r.modLines} | ${r.forgetLines} | '
          '${r.unknownTokens.length} (${r.unknownUses}) | ${r.errors.length} | ${r.ms} |');
    }
    md
      ..writeln()
      ..writeln('## Failed files')
      ..writeln();
    for (final r in rows.where((r) => r.failedFiles.isNotEmpty)) {
      md.writeln('- ${r.source}: ${r.failedFiles.join(', ')}');
    }
    md
      ..writeln()
      ..writeln('## Errors (first 5 per source)')
      ..writeln();
    for (final r in rows.where((r) => r.errors.isNotEmpty)) {
      md.writeln('- ${r.source}: ${r.errors.take(5).map((e) => '`${e.replaceAll('`', "'")}`').join('; ')}');
    }

    File('$out${Platform.pathSeparator}FP-6-lst-coverage.md').writeAsStringSync(md.toString());
    File('$out${Platform.pathSeparator}lst_coverage.json').writeAsStringSync(
        const JsonEncoder.withIndent(' ').convert({
      'totals': {
        'pccFiles': rows.length,
        'loaded': loadedRows.length,
        'noGameMode': noGameMode,
        'gameModeNotShipped': notShipped.length,
        'clean': clean,
        'distinctFiles': files.length,
        'distinctFailed': distinctFailed,
        'distinctNoLoader': distinctNoLoader,
        'distinctNoLoaderLines': distinctNoLoaderLines,
        'lines': fsum((s) => s.lines),
        'copyLines': fsum((s) => s.copyLines),
        'modLines': fsum((s) => s.modLines),
        'forgetLines': fsum((s) => s.forgetLines),
        'distinctGenericTokens': tokenSources.length,
        'loadedWithErrors': withErrors,
        'stubMessages': stubs.length,
      },
      'gameModes': gmRows,
      'tokens': {for (final t in toks) t: {'sources': tokenSources[t], 'uses': tokenUses[t]}},
      'stubs': stubs,
      'sources': [for (final r in rows) r.toJson()],
    }));

    // ignore: avoid_print
    print('LST coverage: ${rows.length} .pcc, ${loadedRows.length} loaded, $clean clean; '
        '${files.length} distinct files, $distinctFailed failed, $distinctNoLoader without loader; '
        '${tokenSources.length} generic tokens; $withErrors loaded sources with errors. Report: $out');
  }, timeout: const Timeout(Duration(minutes: 60)));
}
