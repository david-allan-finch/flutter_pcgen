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

import 'package:flutter_pcgen/src/core/data_set.dart';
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
import 'package:flutter_pcgen/src/persistence/lst/load_drop_report.dart';
import 'package:flutter_pcgen/src/persistence/lst/lst_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';

/// File types that SourceFileLoader has a loader for. This MIRRORS its
/// `_loaders` map (source_file_loader.dart): when a loader is added there, add
/// its type here, or the check keeps calling that type "no loader". Any other
/// type listed in a .pcc is not loaded by the port at all.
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
  bool loadThrew = false;

  /// What the loaders reported dropping during this source's load
  /// (LoadDropReport), as "kind: detail" -> count.
  final Map<String, int> drops = {};

  /// `PCGen STUB` messages printed during this source's load -> count.
  final Map<String, int> stubPrints = {};

  /// Copies the loaders made from `.COPY` lines during this source's load
  /// (FP-15; LoadDropReport.made '.COPY made').
  int copiesMade = 0;

  /// Objects removed by `.FORGET` lines during this source's load (FP-16;
  /// LoadDropReport.made '.FORGET made').
  int forgetsMade = 0;

  /// Objects forgotten because another object of the type already had their
  /// key, per type (FP-54; Java storeObject forgets them too, so they are
  /// not drops; LoadDropReport.made 'Duplicate key forgotten').
  final Map<String, int> duplicatesForgotten = {};

  /// First objects replaced by a later duplicate with a later SOURCEDATE,
  /// per type (FP-50; Java storeObject; LoadDropReport.made
  /// 'Duplicate key forgotten (later SOURCEDATE kept)').
  final Map<String, int> replacedBySourceDate = {};

  /// .pcc file lines not loaded because their PRExxx fail, by file name
  /// (FP-51; Java SourceFileLoader.addQualifiedSources; LoadDropReport.made
  /// 'PCC file line skipped (its PRExxx fail)').
  final Map<String, int> pccLinesSkipped = {};

  /// Class-file lines whose first field is SUBCLASS:, SUBCLASSLEVEL:,
  /// SUBSTITUTIONCLASS: or SUBSTITUTIONLEVEL:. Read as Java reads them since
  /// FP-17; counted for information.
  int subclassLines = 0;

  /// Classes made from a line that is not a CLASS: line: named after a
  /// SUBCLASS/SUBSTITUTION line or a level line (`1:REPEATLEVEL:3`). Java
  /// makes none (FP-17, FP-38); each is a loss.
  int wrongClasses = 0;

  /// '' when the source was loaded; else why not: 'no GAMEMODE' (a .pcc with
  /// no GAMEMODE line, loadable only through a parent .pcc, as in Java) or
  /// 'game mode not shipped'.
  String notLoaded = '';
  SourceRow(this.source);

  int get unknownUses => unknownTokens.values.fold(0, (a, b) => a + b);
  int get dropCount => drops.values.fold(0, (a, b) => a + b);
  int get stubCount => stubPrints.values.fold(0, (a, b) => a + b);
  int dropsOfKind(String kind) =>
      drops.entries.where((e) => e.key.startsWith('$kind: ')).fold(0, (a, e) => a + e.value);

  Map<String, dynamic> toJson() => {
        'source': source, 'gameMode': gameMode, 'filesListed': filesListed,
        'filesRead': filesRead, 'filesFailed': filesFailed, 'filesNoLoader': filesNoLoader,
        'lines': lines, 'linesNoLoader': linesNoLoader, 'copyLines': copyLines,
        'modLines': modLines, 'forgetLines': forgetLines, 'unknownTokens': unknownTokens,
        'errors': errors, 'failedFiles': failedFiles, 'noLoaderTypes': noLoaderTypes,
        'loadThrew': loadThrew, 'notLoaded': notLoaded, 'drops': drops,
        'stubPrints': stubPrints, 'subclassLines': subclassLines, 'wrongClasses': wrongClasses,
        'copiesMade': copiesMade, 'forgetsMade': forgetsMade,
        'duplicatesForgotten': duplicatesForgotten,
        'replacedBySourceDate': replacedBySourceDate,
        'pccLinesSkipped': pccLinesSkipped,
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
              if (type == 'FILE_CLASS' &&
                  RegExp(r'^(SUBCLASS|SUBCLASSLEVEL|SUBSTITUTIONCLASS|SUBSTITUTIONLEVEL):').hasMatch(first)) {
                row.subclassLines++;
              }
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
        LoadDropReport.listener = (kind, detail) {
          final k = '$kind: $detail';
          row.drops[k] = (row.drops[k] ?? 0) + 1;
        };
        LoadDropReport.madeListener = (kind, detail) {
          if (kind == '.COPY made') row.copiesMade++;
          if (kind == '.FORGET made') row.forgetsMade++;
          if (kind == 'Duplicate key forgotten') {
            row.duplicatesForgotten[detail] = (row.duplicatesForgotten[detail] ?? 0) + 1;
          }
          if (kind == 'Duplicate key forgotten (later SOURCEDATE kept)') {
            row.replacedBySourceDate[detail] = (row.replacedBySourceDate[detail] ?? 0) + 1;
          }
          if (kind == 'PCC file line skipped (its PRExxx fail)') {
            row.pccLinesSkipped[detail] = (row.pccLinesSkipped[detail] ?? 0) + 1;
          }
        };
        try {
          final loader = SourceFileLoader(delegate, [c], mode);
          await loader.run();
          final ds = loader.getDataSetFacade();
          if (ds is DataSet) {
            row.wrongClasses = ds.classes
                .where((k) => RegExp(r'^(SUBCLASS|SUBCLASSLEVEL|SUBSTITUTIONCLASS|SUBSTITUTIONLEVEL):|^[0-9]+(:|$)')
                    .hasMatch(k.getKeyName()))
                .length;
          }
        } catch (e) {
          row.loadThrew = true;
          row.errors.add('load threw: $e');
        } finally {
          LoadDropReport.listener = null;
          LoadDropReport.madeListener = null;
        }
        for (final line in printed.sublist(before)) {
          if (line.startsWith('PCGen STUB')) {
            stubs.putIfAbsent(line, () => row.source);
            row.stubPrints[line] = (row.stubPrints[line] ?? 0) + 1;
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
    // "No visible loss": nothing the check can see was dropped. Data that is
    // stored but read by nothing (FP-3 1.5) cannot be seen this way.
    bool oldRule(SourceRow r) =>
        r.filesFailed == 0 &&
        r.filesNoLoader == 0 &&
        r.unknownTokens.isEmpty &&
        r.errors.isEmpty;
    bool noVisibleLoss(SourceRow r) =>
        oldRule(r) && r.dropCount == 0 && r.stubCount == 0 && r.wrongClasses == 0;
    final oldClean = loadedRows.where(oldRule).length;
    final clean = loadedRows.where(noVisibleLoss).length;
    final dupTotals = <String, int>{};
    for (final r in loadedRows) {
      r.duplicatesForgotten.forEach((k, v) => dupTotals[k] = (dupTotals[k] ?? 0) + v);
    }
    final replacedTotals = <String, int>{};
    for (final r in loadedRows) {
      r.replacedBySourceDate.forEach((k, v) => replacedTotals[k] = (replacedTotals[k] ?? 0) + v);
    }
    // Drops by kind and by kind+detail, over loaded sources.
    final dropKindSources = <String, int>{}, dropKindCount = <String, int>{};
    final dropDetailSources = <String, int>{}, dropDetailCount = <String, int>{};
    final stubSources = <String, int>{}, stubCount = <String, int>{};
    for (final r in loadedRows) {
      final kinds = <String>{};
      for (final e in r.drops.entries) {
        final kind = e.key.substring(0, e.key.indexOf(': '));
        kinds.add(kind);
        dropKindCount[kind] = (dropKindCount[kind] ?? 0) + e.value;
        dropDetailSources[e.key] = (dropDetailSources[e.key] ?? 0) + 1;
        dropDetailCount[e.key] = (dropDetailCount[e.key] ?? 0) + e.value;
      }
      for (final k in kinds) {
        dropKindSources[k] = (dropKindSources[k] ?? 0) + 1;
      }
      for (final e in r.stubPrints.entries) {
        stubSources[e.key] = (stubSources[e.key] ?? 0) + 1;
        stubCount[e.key] = (stubCount[e.key] ?? 0) + e.value;
      }
    }
    final withSubclass = loadedRows.where((r) => r.subclassLines > 0).toList();
    // Why sources that passed the old rule fail the new one (a source may
    // count under more than one reason).
    final whyNot = <String, int>{};
    for (final r in loadedRows.where((r) => oldRule(r) && !noVisibleLoss(r))) {
      final reasons = <String>{
        for (final e in r.drops.keys) e.substring(0, e.indexOf(': ')),
        if (r.stubCount > 0) 'PCGen STUB printed',
        if (r.wrongClasses > 0) 'class made from a SUBCLASS or level line',
      };
      for (final k in reasons) {
        whyNot[k] = (whyNot[k] ?? 0) + 1;
      }
    }

    final md = StringBuffer()
      ..writeln('# FP-6 LST coverage (made by test/compat/lst_coverage_test.dart)')
      ..writeln()
      ..writeln('Inputs: ${inputsLine()}.')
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
      ..writeln('| Loaded sources with **no visible loss** (none of: failed file, file without loader, generic token, '
          'error, loader-reported drop (e.g. a .COPY with no base), PCGen STUB print, class made from a SUBCLASS or level line) | **$clean** |')
      ..writeln('| ... by the FP-6 first rule (without drops, stubs and wrongly made classes) | $oldClean |')
      ..writeln('| Loaded sources with a loader-reported drop (LoadDropReport) | ${loadedRows.where((r) => r.dropCount > 0).length} |')
      ..writeln('| Loaded sources with a PCGen STUB print | ${loadedRows.where((r) => r.stubCount > 0).length} |')
      ..writeln('| Loaded sources with SUBCLASS/SUBSTITUTION lines (read as Java since FP-17) | '
          '${withSubclass.length} (${withSubclass.fold<int>(0, (a, r) => a + r.subclassLines)} lines) |')
      ..writeln('| Loaded sources with classes made from a SUBCLASS or level line (Java makes none) | '
          '${loadedRows.where((r) => r.wrongClasses > 0).length} (${loadedRows.fold<int>(0, (a, r) => a + r.wrongClasses)} classes) |')
      ..writeln('| Distinct data files listed | ${files.length} |')
      ..writeln('| Distinct files failed (missing or unreadable) | $distinctFailed |')
      ..writeln('| Distinct files of a type the port has no loader for | $distinctNoLoader ($distinctNoLoaderLines lines) |')
      ..writeln('| Data lines in distinct files read | ${fsum((s) => s.lines)} |')
      ..writeln('| .COPY lines | ${fsum((s) => s.copyLines)} |')
      ..writeln('| Copies made (summed over loaded sources) | ${loadedRows.fold<int>(0, (a, r) => a + r.copiesMade)} |')
      ..writeln('| .MOD lines (applied only if the target is found) | ${fsum((s) => s.modLines)} |')
      ..writeln('| .FORGET lines | ${fsum((s) => s.forgetLines)} |')
      ..writeln('| Objects forgotten (summed over loaded sources) | ${loadedRows.fold<int>(0, (a, r) => a + r.forgetsMade)} |')
      ..writeln('| Later objects with a key already taken, forgotten as Java (summed over loaded sources) | ${dupTotals.values.fold<int>(0, (a, b) => a + b)} (${(dupTotals.keys.toList()..sort()).map((k) => '$k ${dupTotals[k]}').join(', ')}) |')
      ..writeln('| Distinct tokens stored generically (EXTRA_TOKENS_MAP) | ${tokenSources.length} |')
      ..writeln('| Uses of those tokens (summed over sources) | ${tokenUses.values.fold(0, (a, b) => a + b)} |')
      ..writeln('| Loaded sources with errors printed | $withErrors |')
      ..writeln('| Distinct stub messages printed | ${stubs.length} |')
      ..writeln()
      ..writeln('Distinct files with no loader, by type: ${(distinctNoLoaderTypes.entries.toList()..sort((a, b) => b.value - a.value)).map((e) => '${e.key} ${e.value}').join(', ')}.')
      ..writeln()
      ..writeln('"No visible loss" means nothing the check can see was dropped. Data the port stores but '
          'nothing reads (FP-3 section 1.5) is not visible here. A source loaded alone lacks its parent '
          "source's objects, so some .MOD targets are missing for that reason, not because the app fails.")
      ..writeln()
      ..writeln('Sources that passed the first rule but not this one, by reason: '
          '${(whyNot.entries.toList()..sort((a, b) => b.value - a.value)).map((e) => '${e.key} ${e.value}').join(', ')}.')
      ..writeln()
      ..writeln('## What the loaders reported dropping (LoadDropReport), by kind')
      ..writeln()
      ..writeln('| Kind | Loaded sources | Count (summed over sources) |')
      ..writeln('|---|---|---|');
    for (final k in dropKindSources.keys.toList()..sort((a, b) => dropKindCount[b]! - dropKindCount[a]!)) {
      md.writeln('| $k | ${dropKindSources[k]} | ${dropKindCount[k]} |');
    }
    final topDetails = dropDetailSources.keys.toList()
      ..sort((a, b) => dropDetailSources[b] != dropDetailSources[a]
          ? dropDetailSources[b]! - dropDetailSources[a]!
          : a.compareTo(b));
    md
      ..writeln()
      ..writeln('Top 40 by number of sources:')
      ..writeln()
      ..writeln('| Kind: detail | Loaded sources | Count |')
      ..writeln('|---|---|---|');
    for (final k in topDetails.take(40)) {
      md.writeln('| `${k.replaceAll('|', '\\|')}` | ${dropDetailSources[k]} | ${dropDetailCount[k]} |');
    }
    md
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
      ..writeln('Class level-line stubs are printed once per run (a static set in the class loader); '
          'their per-source counts are in the drops table above ("ClassLevel token"). The others are '
          'printed every time and are counted per source here.')
      ..writeln()
      ..writeln('| Message | First seen in | Loaded sources printing it | Prints |')
      ..writeln('|---|---|---|---|');
    for (final s in stubs.keys.toList()..sort()) {
      md.writeln('| `$s` | ${stubs[s]} | ${stubSources[s] ?? 0} | ${stubCount[s] ?? 0} |');
    }
    md
      ..writeln()
      ..writeln("## The loader's own list of generic tags (GenericLoader.flushUnknownTagReport)")
      ..writeln()
      ..writeln(unknownGlobal.isEmpty ? '(empty)' : unknownGlobal.map((l) => '`$l`').join('\n'))
      ..writeln()
      ..writeln('## Per source')
      ..writeln()
      ..writeln('| Source | Game mode | Files | Read | Failed | No loader | Lines | .COPY | .MOD | .MOD no target | .FORGET | '
          'Generic tokens (uses) | KIT tokens dropped | COMPANIONMOD tokens dropped | ClassLevel tokens dropped/raw | '
          'STUB prints | SUBCLASS lines | Errors | No visible loss |')
      ..writeln('|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|');
    for (final r in rows) {
      md.writeln('| ${r.source} | ${r.notLoaded.isEmpty ? r.gameMode : 'not loaded: ${r.notLoaded}'} | '
          '${r.filesListed} | ${r.filesRead} | ${r.filesFailed} | '
          '${r.filesNoLoader} | ${r.lines} | ${r.copyLines} | ${r.modLines} | ${r.dropsOfKind('.MOD target not found')} | '
          '${r.forgetLines} | ${r.unknownTokens.length} (${r.unknownUses}) | ${r.dropsOfKind('KIT token')} | '
          '${r.dropsOfKind('COMPANIONMOD token')} | '
          '${r.dropsOfKind('ClassLevel token') + r.dropsOfKind('ClassLevel token stored raw, not used')} | '
          '${r.stubCount} | ${r.subclassLines} | ${r.errors.length} | '
          '${r.notLoaded.isNotEmpty ? '-' : noVisibleLoss(r) ? 'yes' : 'no'} |');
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
      'inputs': compatInputs(),
      'totals': {
        'pccFiles': rows.length,
        'loaded': loadedRows.length,
        'noGameMode': noGameMode,
        'gameModeNotShipped': notShipped.length,
        'noVisibleLoss': clean,
        'cleanByFirstRule': oldClean,
        'withSubclassLines': withSubclass.length,
        'distinctFiles': files.length,
        'distinctFailed': distinctFailed,
        'distinctNoLoader': distinctNoLoader,
        'distinctNoLoaderLines': distinctNoLoaderLines,
        'lines': fsum((s) => s.lines),
        'copyLines': fsum((s) => s.copyLines),
        'copiesMade': loadedRows.fold<int>(0, (a, r) => a + r.copiesMade),
        'wrongClasses': loadedRows.fold<int>(0, (a, r) => a + r.wrongClasses),
        'modLines': fsum((s) => s.modLines),
        'forgetLines': fsum((s) => s.forgetLines),
        'forgetsMade': loadedRows.fold<int>(0, (a, r) => a + r.forgetsMade),
        'duplicatesForgotten': dupTotals.values.fold<int>(0, (a, b) => a + b),
        'duplicatesForgottenByType': dupTotals,
        'replacedBySourceDate': replacedTotals.values.fold<int>(0, (a, b) => a + b),
        'replacedBySourceDateByType': replacedTotals,
        'pccLinesSkipped': loadedRows.fold<int>(0, (a, r) => a + r.pccLinesSkipped.values.fold<int>(0, (x, y) => x + y)),
        'distinctGenericTokens': tokenSources.length,
        'loadedWithErrors': withErrors,
        'stubMessages': stubs.length,
      },
      'gameModes': gmRows,
      'tokens': {for (final t in toks) t: {'sources': tokenSources[t], 'uses': tokenUses[t]}},
      'stubs': stubs,
      'dropsByKind': {for (final k in dropKindSources.keys) k: {'sources': dropKindSources[k], 'count': dropKindCount[k]}},
      'sources': [for (final r in rows) r.toJson()],
    }));

    // ignore: avoid_print
    print('LST coverage: ${rows.length} .pcc, ${loadedRows.length} loaded, $clean with no visible loss (first rule $oldClean); '
        '${files.length} distinct files, $distinctFailed failed, $distinctNoLoader without loader; '
        '${tokenSources.length} generic tokens; $withErrors loaded sources with errors. Report: $out');
  }, timeout: const Timeout(Duration(minutes: 60)));
}
