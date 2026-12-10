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
//
// Based on PCGen (pcgen.org)

// Character file save/load.
//
// Writes in PCGen PCG v2 format (compatible with the Java PCGen application).
// Reads both PCG v2 and our older JSON format for backwards compatibility.

import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/system/p_c_gen_settings.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/character_saver.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/system/character_manager.dart';

class CharacterFileIO {
  /// Tests set this to a temp folder, so no test lists or writes the real
  /// characters folder.
  @visibleForTesting
  static String? charDirForTest;

  /// The characters folder's path, for the test that checks it is not the
  /// real one (FP-69 review F1).
  @visibleForTesting
  static Future<String> charDirPathForTest() async => (await _getCharDir()).path;

  static Future<Directory> _getCharDir() async {
    if (charDirForTest != null) return Directory(charDirForTest!);
    // FP-192a: Java's setting pcgen.files.characters (PCGenSettings
    // .getPcgDir), default <Documents>/PCGen/characters as Java. Never a Java
    // install's data folder unless the user chose it.
    final dir = Directory(await PCGenSettings.getPcgDir());
    if (!dir.existsSync()) {
      ConfigurationSettings.checkWritable(dir.path);
      dir.createSync(recursive: true);
    }
    return dir;
  }

  /// Public alias used by the export dialog to produce a JSON preview.
  static Map<String, dynamic> sanitiseForJson(Map<String, dynamic> data) =>
      _sanitise(data);

  /// Produce a JSON-safe copy of [data] by dropping any values that are not
  /// a primitive, List, or Map. This guards against accidentally serialising
  /// CDOMObject instances that leaked into the data map.
  static Map<String, dynamic> _sanitise(Map<String, dynamic> data) {
    final out = <String, dynamic>{};
    for (final entry in data.entries) {
      final v = entry.value;
      if (v == null || v is bool || v is num || v is String) {
        out[entry.key] = v;
      } else if (v is List) {
        out[entry.key] = _sanitiseList(v);
      } else if (v is Map) {
        out[entry.key] = _sanitise(v.cast<String, dynamic>());
      }
      // Non-serialisable objects (CDOMObject instances) are silently dropped.
    }
    return out;
  }

  static List<dynamic> _sanitiseList(List<dynamic> list) => list.map((e) {
        if (e == null || e is bool || e is num || e is String) return e;
        if (e is List) return _sanitiseList(e);
        if (e is Map) return _sanitise(e.cast<String, dynamic>());
        return null; // drop non-serialisable items
      }).where((e) => e != null).toList();

  /// Sync the game mode and campaign KEYS from [character]'s own data set
  /// (FP-47: never another character's). Java writes campaign.getKeyName()
  /// (PCGVer2Creator appendCampaignLine) and getGameMode().getName(), the
  /// GAMEMODEKEY when there is one, e.g. Pathfinder_RPG.
  ///
  /// FP-53: the character's own campaign list is kept. Sources that are
  /// missing here, or a fallback loaded in their place, never change it:
  /// - a character with no campaigns (a new one) takes its data set's;
  /// - otherwise each name that is one of its loaded campaigns is written as
  ///   that campaign's key (the port's older saves wrote display names), and
  ///   every other name is written as it was read.
  /// Only [CharacterFacadeImpl.useSources], an explicit change of sources,
  /// replaces the list.
  static void _syncFromOwnDataSet(CharacterFacadeImpl character) {
    final dataset = dataSetFor(character);
    if (dataset == null) return; // nothing loaded for it: keep what it has
    final loaded = dataset.campaigns.toList();
    final own = character.getActiveCampaignNames();
    if (own.isEmpty) {
      final keys = loaded.map((c) => c.getKeyName()).where((n) => n.isNotEmpty).toList();
      if (keys.isNotEmpty) character.setActiveCampaignNames(keys);
    } else {
      String keyFor(String name) {
        final lower = name.trim().toLowerCase();
        final byKey = loaded.where((c) => c.getKeyName().toLowerCase() == lower);
        if (byKey.isNotEmpty) return byKey.first.getKeyName();
        final byName = loaded.where((c) => c.getDisplayName().toLowerCase() == lower).toList();
        return byName.length == 1 ? byName.single.getKeyName() : name;
      }
      character.setActiveCampaignNames([for (final n in own) keyFor(n)]);
    }
    if (dataset.pcgGameMode.isNotEmpty) {
      character.setGameMode(dataset.pcgGameMode);
    }
  }

  /// The exact text every save writes for [character]: its own data set's
  /// campaign keys and game mode are synced onto it, then it is written in
  /// PCG v2 format.
  /// Public so the compatibility check (test/compat) goes through the same
  /// step as a real save without touching the disk.
  static String saveText(CharacterFacadeImpl character) {
    _syncFromOwnDataSet(character);
    return PCGCharacterIO.write(character);
  }

  /// A [SaveTarget] for [character] in PCG v2 format: its text is
  /// [saveText], so the app and the compatibility check share one save step.
  static SaveTarget pcgTarget(CharacterFacadeImpl character) =>
      _CharacterTarget(character, () => saveText(character));

  /// A [SaveTarget] for [character] as JSON (debugging or backup).
  static SaveTarget jsonTarget(CharacterFacadeImpl character) =>
      _CharacterTarget(
          character,
          () => const JsonEncoder.withIndent('  ')
              .convert(_sanitise(character.toJson())));

  /// Save [character] back to its own file, or through the chooser when it
  /// has none (FP-7). Returns the path written, or null.
  static Future<String?> save(
          CharacterSaver saver, CharacterFacadeImpl character) =>
      saver.save(pcgTarget(character));

  /// Save As: always through the chooser. Returns the path written, or null.
  static Future<String?> saveAs(
          CharacterSaver saver, CharacterFacadeImpl character) =>
      saver.saveAs(pcgTarget(character));

  /// Save [character] to a new file named [suggestedName] beside its own
  /// file. The UUID is preserved: a checkpoint of the same character.
  static Future<String?> saveNewVersion(CharacterSaver saver,
          CharacterFacadeImpl character, String suggestedName) =>
      saver.saveNewVersion(pcgTarget(character), suggestedName);

  /// Save [character] as JSON, through the chooser.
  static Future<String?> saveJson(
          CharacterSaver saver, CharacterFacadeImpl character) =>
      saver.saveAs(jsonTarget(character), extension: 'json');

  /// Load a character from [path].
  /// Supports both PCG v2 format (Java PCGen compatible) and legacy JSON.
  /// Reconstructs live object references via [dataset], the data set of
  /// the file's game mode (FP-47). Without one, the character is opened
  /// with none, not with another's; the shown data set is used only when a
  /// caller asks with [fallbackToShown] (review N3).
  ///
  /// FP-134: the characters already open ([openCharacters], by default the
  /// app's, Java's Globals.getPCList) are passed to the reader, so a
  /// companion opened after its master gets the master's companion mods
  /// (Java getMasterPC). A master opened after its companion changes
  /// nothing on the companion, as Java: the master's
  /// CompanionSupportFacadeImpl makes stubs for its followers and links only
  /// characters opened later (elementAdded -> linkCompanion), and
  /// refreshCompanionData skips stubs.
  static Future<CharacterFacadeImpl?> load(String path,
      {DataSet? dataset, bool fallbackToShown = false, List<CharacterFacadeImpl>? openCharacters}) async {
    try {
      final file = File(path);
      if (!file.existsSync()) return null;
      final content = await file.readAsString();
      if (fallbackToShown) dataset ??= loadedDataSet.value;

      CharacterFacadeImpl character;
      if (PCGCharacterIO.isPCGFormat(content)) {
        // Native PCGen PCG v2 format
        // FP-63: the path and the characters folder, to find followers' files.
        character = PCGCharacterIO.read(content,
            dataset: dataset,
            path: path,
            pcgDir: (await _getCharDir()).path,
            openCharacters: openCharacters ??
                [for (final c in CharacterManager.getCharacters().getContents()) if (c is CharacterFacadeImpl) c]);
      } else {
        // Legacy JSON format (older saves from this app)
        try {
          final json = jsonDecode(content) as Map<String, dynamic>;
          character = CharacterFacadeImpl.fromJson(json);
          character.restoreFromDataset(dataset);
        } catch (_) {
          print('CharacterFileIO.load: unrecognised format in $path');
          return null;
        }
      }

      character.setFilePath(path);
      return character;
    } catch (e) {
      print('CharacterFileIO.load error: $e');
      return null;
    }
  }

  /// List all saved character files (.pcg, .pcgft and .json) ordered
  /// newest-first.
  static Future<List<File>> listSaved() async {
    try {
      final dir = await _getCharDir();
      return dir
          .listSync()
          .whereType<File>()
          .where((f) =>
              CharacterSaver.isCharacterFile(f.path) ||
              f.path.endsWith('.json'))
          .toList()
        ..sort(
            (a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    } catch (_) {
      return [];
    }
  }

  static Future<String> getCharDir() async =>
      (await _getCharDir()).path;

  /// "Update Character Files" re-saved every .pcg in the characters folder
  /// in place. It is switched off (FP-7) until the PCG writer round-trips
  /// every tag (FP-3 found 15 of 90): each pass would lose data, and a second
  /// pass would also replace the .bak of the first. Java PCGen has no such
  /// action.
  static const bool migrationEnabled = false;

  /// Re-save all character files (as .pcgft, FP-30) whose game mode matches the current
  /// loaded dataset, updating their CAMPAIGN: headers to include all active
  /// source books. Returns counts of (migrated, skipped, failed).
  ///
  /// Call this once after loading the correct sources to fix character files
  /// that were saved before build-103 (which only wrote one CAMPAIGN: line).
  ///
  /// Switched off: throws a [StateError] while [migrationEnabled] is false.
  static Future<({int migrated, int skipped, int failed})> migrateAllCharacters() async {
    if (!migrationEnabled) {
      throw StateError('Updating character files is switched off (FP-7).');
    }
    final dataset = loadedDataSet.value;
    if (dataset == null) return (migrated: 0, skipped: 0, failed: 0);
    final currentMode = dataset.gameModeStr.toLowerCase();

    int migrated = 0, skipped = 0, failed = 0;
    final files = await listSaved();
    for (final file in files.where((f) => CharacterSaver.isCharacterFile(f.path))) {
      try {
        final content = await file.readAsString();
        final header = PCGCharacterIO.peekHeader(content);
        final fileMode = (header['gameMode'] ?? '').toLowerCase();
        // Only migrate files whose game mode matches the current dataset.
        if (fileMode.isNotEmpty && fileMode != currentMode) {
          skipped++;
          continue;
        }
        final character = await load(file.path);
        if (character == null) { failed++; continue; }
        // FP-30: the result goes to <name>.pcgft beside the file; a Java
        // .pcg is never written or backed up over.
        final target = migrationTarget(file.path);
        CharacterSaver.backupFor(target);
        await target.writeAsString(saveText(character), flush: true);
        migrated++;
      } catch (_) {
        failed++;
      }
    }
    return (migrated: migrated, skipped: skipped, failed: failed);
  }

  /// Where [migrateAllCharacters] writes the file it read from [sourcePath]
  /// (FP-30: `<name>.pcgft` beside it), after the write guard (FP-192a): it
  /// throws for a file in a Java install. FP-203: on its own so a test can
  /// check the guard without migrating.
  static File migrationTarget(String sourcePath) {
    final target = File(CharacterSaver.savePathFor(sourcePath));
    ConfigurationSettings.checkWritable(target.path); // FP-192a
    return target;
  }
}

class _CharacterTarget implements SaveTarget {
  _CharacterTarget(this._character, this._content);
  final CharacterFacadeImpl _character;
  final String Function() _content;

  @override
  String? get filePath => _character.getFilePath();
  @override
  set filePath(String? path) => _character.setFilePath(path);
  @override
  String get name => _character.getName();
  @override
  String content() => _content();
}
