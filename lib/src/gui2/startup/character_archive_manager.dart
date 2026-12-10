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

// CharacterArchiveManager — export/import character collections as .pcgch files.
//
// .pcgch format: a zip file containing:
//   characters.json  — CharacterArchiveMetadata (summary of included characters)
//   *.pcg            — individual character files in PCG v2 format

import 'package:flutter_pcgen/src/system/user_folders.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/system/p_c_gen_settings.dart';
import 'dart:convert';
import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;
import 'package:flutter_pcgen/src/gui2/startup/archive_paths.dart';
import 'package:flutter_pcgen/src/gui2/startup/pack_metadata.dart';
import 'package:flutter_pcgen/src/io/character_saver.dart';
import 'package:flutter_pcgen/src/version.dart';

class CharacterArchiveManager {
  // ── Character directory ───────────────────────────────────────────────────

  static Future<Directory> get charDir async {
    // FP-192a: Java's character folder setting (PCGenSettings.getPcgDir).
    final dir = Directory(await PCGenSettings.getPcgDir());
    if (!dir.existsSync()) {
      ConfigurationSettings.checkWritable(dir.path);
      await dir.create(recursive: true);
    }
    return dir;
  }

  // ── Export ────────────────────────────────────────────────────────────────

  /// Export [pcgFiles] (or all .pcg files if null) to a .pcgch archive.
  /// Returns the path of the created archive.
  Future<String> export({
    List<File>? pcgFiles,
    String? outputPath,
    void Function(double? progress, String status)? onProgress,
  }) async {
    // Gather files
    final files = pcgFiles ?? await _allPcgFiles();
    if (files.isEmpty) throw Exception('No character files to export');

    // Build metadata
    final summaries = <CharacterSummary>[];
    for (final f in files) {
      summaries.add(_summariseFile(f));
    }
    final meta = CharacterArchiveMetadata(
      version: '1.0.0',
      appVersion: kVersionString,
      exportDate: _isoDate(DateTime.now()),
      characters: summaries,
    );

    // Determine output path
    final outPath = outputPath ?? await _defaultExportPath();
    final archive = Archive();

    // Add metadata
    final metaBytes = utf8.encode(
      const JsonEncoder.withIndent('  ').convert(meta.toJson()),
    );
    archive.addFile(ArchiveFile('characters.json', metaBytes.length, metaBytes));

    // Add PCG files
    for (var i = 0; i < files.length; i++) {
      final f = files[i];
      onProgress?.call(i / files.length, 'Adding ${p.basename(f.path)}…');
      final bytes = await f.readAsBytes();
      archive.addFile(ArchiveFile(p.basename(f.path), bytes.length, bytes));
    }

    // Write zip
    onProgress?.call(null, 'Writing archive…');
    final outFile = File(outPath);
    await outFile.parent.create(recursive: true);
    final encoder = ZipEncoder();
    final outBytes = encoder.encode(archive);
    await outFile.writeAsBytes(outBytes);

    onProgress?.call(1.0, 'Export complete');
    return outPath;
  }

  // ── Preview ───────────────────────────────────────────────────────────────

  /// Read metadata from a .pcgch file without extracting characters.
  Future<CharacterArchiveMetadata?> readMetadata(String filePath) async {
    try {
      final bytes = await File(filePath).readAsBytes();
      final archive = ZipDecoder().decodeBytes(bytes, throwOnError: true);
      final entry = archive.findFile('characters.json');
      if (entry == null) return null;
      final json = jsonDecode(utf8.decode(entry.content as List<int>));
      return CharacterArchiveMetadata.fromJson(json as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  // ── Import ────────────────────────────────────────────────────────────────

  /// Extract all character files (.pcg, .pcgft) from [filePath] into
  /// [destination], the folder the user chose (FP-7: never a default folder).
  /// Each is written as `<name>.pcgft` (FP-30: the port never writes a .pcg);
  /// the bytes are unchanged. Entries that would land
  /// outside it refuse the whole import before anything is written. An
  /// existing file is not replaced unless [overwrite]; then its old content
  /// is kept as <name>.bak. Without [overwrite] a free "_imported" name is
  /// used. Returns the list of imported character names.
  Future<List<String>> import(
    String filePath, {
    required String destination,
    bool overwrite = false,
    void Function(double? progress, String status)? onProgress,
  }) async {
    onProgress?.call(null, 'Reading archive…');
    final bytes = await File(filePath).readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes, throwOnError: true);
    final imported = <String>[];

    final pcgFiles = archive.files
        .where((f) => f.isFile && CharacterSaver.isCharacterFile(f.name))
        .toList();
    checkArchiveEntries(destination, pcgFiles.map((f) => f.name));
    // FP-192a R1 N3: never into a Java install's folders, like every writer.
    ConfigurationSettings.checkWritable(destination);

    for (var i = 0; i < pcgFiles.length; i++) {
      final entry = pcgFiles[i];
      onProgress?.call(i / pcgFiles.length, 'Importing ${entry.name}…');
      var outFile = File(CharacterSaver.savePathFor(
          safeEntryPath(destination, entry.name)!));
      final base = p.basenameWithoutExtension(outFile.path);
      if (outFile.existsSync()) {
        if (overwrite) {
          CharacterSaver.backupFor(outFile);
        } else {
          // Avoid overwriting: a free "_imported" name beside it
          var n = 1;
          do {
            final suffix = n == 1 ? '_imported' : '_imported_$n';
            outFile = File(p.join(outFile.parent.path,
                '$base$suffix.${CharacterSaver.saveExtension}'));
            n++;
          } while (outFile.existsSync());
        }
      }
      await outFile.parent.create(recursive: true);
      await outFile.writeAsBytes(entry.content as List<int>);
      imported.add(base);
    }

    onProgress?.call(1.0, 'Imported ${imported.length} character(s)');
    return imported;
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  Future<List<File>> _allPcgFiles() async {
    final dir = await charDir;
    return dir
        .listSync()
        .whereType<File>()
        .where((f) => CharacterSaver.isCharacterFile(f.path))
        .toList();
  }

  CharacterSummary _summariseFile(File f) {
    // Parse just enough from the PCG file to fill the summary.
    // PCG files are text; we scan for key lines.
    String name = p.basenameWithoutExtension(f.path);
    String race = '';
    String classes = '';
    int level = 0;

    try {
      final lines = f.readAsLinesSync();
      for (final line in lines) {
        if (line.startsWith('CHARACTERNAME:')) name = line.substring(14).trim();
        if (line.startsWith('RACE:')) race = line.substring(5).trim();
        if (line.startsWith('CLASS:')) {
          // CLASS:Fighter=4 CLASS:Wizard=3 ...
          final parts = line.split('\t');
          final clsList = <String>[];
          for (final part in parts) {
            if (part.startsWith('CLASS:')) {
              final inner = part.substring(6);
              final eq = inner.indexOf('=');
              if (eq > 0) {
                final cn = inner.substring(0, eq);
                final lv = int.tryParse(inner.substring(eq + 1)) ?? 0;
                clsList.add('$cn $lv');
                level += lv;
              }
            }
          }
          if (clsList.isNotEmpty) classes = clsList.join('/');
        }
      }
    } catch (_) {}

    return CharacterSummary(
      file: p.basename(f.path),
      name: name,
      race: race,
      classes: classes,
      level: level,
    );
  }

  Future<String> _defaultExportPath() async {
    final docs = await UserFolders.documents();
    final date = _isoDate(DateTime.now());
    return p.join(docs.path, 'PCGen', 'characters_$date.pcgch');
  }

  String _isoDate(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
}
