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

// DataManager — installs and manages .pcglst data packs on mobile platforms.
//
// .pcglst format: a zip file containing:
//   pack.json        — PackMetadata (name, version, gameMode, etc.)
//   system/          — game mode files (optional)
//   data/            — LST source files (optional)
//
// Installed packs are tracked in <baseDir>/installed_packs.json.
// All packs are merged into the single <baseDir> tree so ConfigurationSettings
// can point @system and @data at it without needing to know about pack structure.

import 'package:flutter_pcgen/src/system/user_folders.dart';
import 'dart:convert';
import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;
import 'package:flutter_pcgen/src/gui2/startup/archive_paths.dart';
import 'package:flutter_pcgen/src/data_pack/pack_downloader.dart';
import 'package:flutter_pcgen/src/gui2/startup/pack_metadata.dart';
import 'package:flutter_pcgen/src/gui2/ui_text.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';

class DataManager {
  /// FP-192d: [latest] reads and records the "latest (not tested)" copy in
  /// `<baseDir>/latest`; otherwise the tested data in [baseDir].
  DataManager({this.latest = false});
  final bool latest;

  /// FP-192d: the folder of the "latest (not tested)" copy, under [baseDir].
  static const String latestFolder = 'latest';

  /// This manager's data folder: [baseDir], or its [latestFolder].
  Future<Directory> get root async =>
      latest ? Directory(p.join((await baseDir).path, latestFolder)) : await baseDir;

  /// FP-192d: the folder the app reads data from: the latest copy when the
  /// user chose it (ConfigurationSettings.dataChannel) and it is installed,
  /// else the tested data.
  static Future<Directory> get activeDir async {
    final base = await baseDir;
    if (ConfigurationSettings.usesLatest()) {
      final l = Directory(p.join(base.path, latestFolder));
      if (Directory(p.join(l.path, 'system')).existsSync()) return l;
    }
    return base;
  }
  // ── Paths ─────────────────────────────────────────────────────────────────

  /// FP-69: tests set this to a temp folder, so no test installs into, or
  /// reads, the user's real documents folder.
  static String? baseDirForTest;

  /// FP-192a (FP-192 D4): the app's own data folder ([UserFolders.appData]),
  /// no longer `<documents>/pcgen`, which on Windows sits beside Java
  /// PCGen's Documents\PCGen with the user's characters.
  static Future<Directory> get baseDir async {
    final forTest = baseDirForTest;
    final dir = forTest != null ? Directory(forTest) : await UserFolders.appData();
    if (!dir.existsSync()) await dir.create(recursive: true);
    return dir;
  }

  /// FP-192a: the packs folder an older build used (`<documents>/pcgen`),
  /// when it holds a packs list; else null. Only looked at, never moved,
  /// changed or deleted (the leader, 2026-12-08): the first-run screen
  /// shows a note with its path.
  static Future<String?> olderPacksFolder() async {
    final dir = Directory(p.join((await UserFolders.documents()).path, 'pcgen'));
    return File(p.join(dir.path, 'installed_packs.json')).existsSync() ? dir.path : null;
  }

  Future<File> get _manifestFile async =>
      File('${(await root).path}/installed_packs.json');

  // ── Installed pack management ─────────────────────────────────────────────

  Future<List<InstalledPack>> getInstalledPacks() async {
    try {
      final f = await _manifestFile;
      if (!f.existsSync()) return [];
      final json = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      return (json['installedPacks'] as List? ?? [])
          .map((e) => InstalledPack.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveInstalledPacks(List<InstalledPack> packs) async {
    final f = await _manifestFile;
    ConfigurationSettings.checkWritable(f.path); // FP-192a
    await f.writeAsString(jsonEncode({
      'installedPacks': packs.map((p) => p.toJson()).toList(),
    }));
  }

  /// Records [meta] as installed (replacing an older record of the same id),
  /// for packs installed by another path (FP-192f: the bundled packs).
  /// FP-192c: a downloaded set also records its [pin], [portCommit] and
  /// [zips] (name to SHA-256).
  Future<void> recordInstalled(PackMetadata meta, {String? pin, String? portCommit, Map<String, String>? zips}) async {
    final packs = await getInstalledPacks();
    packs.removeWhere((p) => p.metadata.id == meta.id);
    packs.add(InstalledPack(metadata: meta, installedAt: DateTime.now(), pin: pin, portCommit: portCommit, zips: zips));
    await _saveInstalledPacks(packs);
  }

  Future<bool> isPackInstalled(String id) async {
    final installed = await getInstalledPacks();
    return installed.any((p) => p.metadata.id == id);
  }

  Future<void> removePack(String id) async {
    final packs = await getInstalledPacks();
    await _saveInstalledPacks(packs.where((p) => p.metadata.id != id).toList());
    // Note: we don't delete the extracted files because multiple packs share
    // the same directory tree. A full reinstall is needed if files must be removed.
  }

  // ── Ready check ───────────────────────────────────────────────────────────

  /// True if at least one data pack is installed and the system/ dir exists.
  Future<bool> isDataReady() async {
    final packs = await getInstalledPacks();
    if (packs.isEmpty) return false;
    final base = await root;
    return Directory('${base.path}/system').existsSync() ||
           Directory('${base.path}/data').existsSync();
  }

  /// Sets ConfigurationSettings data root to our base directory.
  Future<void> configureDataRoot() async {
    final base = await activeDir; // FP-192d
    ConfigurationSettings.setDataRoot(base.path);
    ConfigurationSettings.setPackRoot(base.path);
  }

  /// FP-69: on desktop the data root stays the app's own folder; the packs
  /// folder is scanned as well (CampaignFileLoader), as Java scans the
  /// folder its Install Data wrote to.
  Future<void> configurePackRoot() async {
    ConfigurationSettings.setPackRoot((await activeDir).path); // FP-192d
  }

  // ── Install from a local file ─────────────────────────────────────────────

  /// The folder the campaign scan reads installed data from (FP-69): the
  /// `data` folder of [baseDir].
  static Future<String> get installedDataDir async =>
      p.join((await baseDir).path, 'data');

  /// Installs a data pack from a file (FP-69, as Java's Install Data):
  /// - the port's .pcglst (pack.json; its system/ and data/ are extracted);
  /// - Java's data set, a .zip or .pcz with an install.lst manifest: only its
  ///   data/ entries are installed, into the packs folder's data folder (Java
  ///   writes them to the data or vendor data folder; see FP-69's report).
  ///   Its other entries (outputsheets/, or ones Java asks about) are not
  ///   installed, and the returned description says how many.
  ///
  /// FP-192c review N8: in the one install queue, never beside a download.
  Future<PackMetadata> installFromFile(
    String filePath, {
    required void Function(double? progress, String status) onProgress,
  }) =>
      DataDownloads.exclusive(() => _installFromFile(filePath, onProgress),
          onQueued: () => onProgress(null, DataDownloads.queuedStatus));

  Future<PackMetadata> _installFromFile(String filePath, void Function(double? progress, String status) onProgress) async {
    onProgress(null, tr('fp_packReading'));
    final base = await baseDir;

    // Read pack.json from zip without full extraction first
    final pack = await readPackMetadata(filePath);
    final java = pack == null ? await readJavaDataSet(filePath) : null;
    final meta = pack ?? java;
    if (meta == null) {
      throw Exception(tr('fp_notDataPack'));
    }
    final only = java != null ? isJavaDataEntry : null;

    onProgress(null, tr('fp_packInstalling', [meta.name]));
    await extractPack(File(filePath), base, only: only);
    // FP-69: the campaign scan reads this folder from now on.
    ConfigurationSettings.setPackRoot((await activeDir).path); // FP-192d: the latest copy stays in use if chosen

    // Update manifest
    final packs = await getInstalledPacks();
    packs.removeWhere((p) => p.metadata.id == meta.id); // replace if updating
    packs.add(InstalledPack(metadata: meta, installedAt: DateTime.now()));
    await _saveInstalledPacks(packs);

    onProgress(1.0, tr('fp_packInstalledName', [meta.name]));
    return meta;
  }

  /// An entry of a Java data set that is installed: one under data/.
  static bool isJavaDataEntry(String name) =>
      name.replaceAll('\\', '/').toLowerCase().startsWith('data/') &&
      name.replaceAll('\\', '/').length > 5;

  /// Reads a Java data set's install.lst (FP-69): its CAMPAIGN is the name.
  /// Null when the archive has no install.lst.
  Future<PackMetadata?> readJavaDataSet(String filePath) async {
    try {
      final bytes = await File(filePath).readAsBytes();
      final archive = ZipDecoder().decodeBytes(bytes, throwOnError: true);
      final manifest = archive.files
          .where((f) => f.isFile && f.name.toLowerCase() == 'install.lst')
          .firstOrNull;
      if (manifest == null) return null;
      final text = utf8.decode(manifest.content as List<int>, allowMalformed: true);
      String? campaign;
      for (final line in const LineSplitter().convert(text)) {
        final t = line.trim();
        if (t.startsWith('CAMPAIGN:')) campaign = t.substring(9).trim();
      }
      final name = (campaign == null || campaign.isEmpty)
          ? p.basenameWithoutExtension(filePath)
          : campaign;
      final skipped = archive.files
          .where((f) => f.isFile && f.name.toLowerCase() != 'install.lst' && !isJavaDataEntry(f.name))
          .length;
      return PackMetadata(
        id: 'java-data-set:${name.toLowerCase()}',
        name: name,
        version: '-',
        description: "Java data set (install.lst); its data/ files are installed"
            "${skipped > 0 ? '; $skipped file(s) outside data/ are not' : ''}",
      );
    } catch (_) {
      return null;
    }
  }

  /// Reads only the pack.json from a .pcglst zip without full extraction.
  Future<PackMetadata?> readPackMetadata(String filePath) async {
    try {
      final bytes = await File(filePath).readAsBytes();
      final archive = ZipDecoder().decodeBytes(bytes, throwOnError: true);
      final entry = archive.findFile('pack.json');
      if (entry == null) return null;
      final json = jsonDecode(utf8.decode(entry.content as List<int>));
      return PackMetadata.fromJson(json as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  /// Extracts a data pack into [dest] (FP-7). Every entry is checked first:
  /// one that would land outside [dest] ("zip slip"), or in its characters
  /// folder (on Windows the data root Documents\pcgen is the same folder as
  /// Documents\PCGen, where the user's characters live), refuses the whole
  /// pack before anything is written.
  /// [only], when given, picks the entries that are extracted (FP-69: a
  /// Java data set's data/ entries).
  static Future<void> extractPack(File zipFile, Directory dest,
      {bool Function(String name)? only}) async {
    final inputStream = InputFileStream(zipFile.path);
    try {
      final archive = ZipDecoder().decodeStream(inputStream, throwOnError: true);
      final entries = archive.files
          .where((f) => f.name != 'pack.json' && (only == null || only(f.name)));
      checkArchiveEntries(dest.path, entries.map((f) => f.name));
      ConfigurationSettings.checkWritable(dest.path); // FP-192a: never into a Java install
      final characters = p.join(p.normalize(p.absolute(dest.path)), 'characters');
      final intoCharacters = [
        for (final f in entries)
          if (p.equals(safeEntryPath(dest.path, f.name)!, characters) ||
              p.isWithin(characters, safeEntryPath(dest.path, f.name)!))
            f.name
      ];
      if (intoCharacters.isNotEmpty) {
        throw UnsafeArchiveEntryException(intoCharacters, characters);
      }
      for (final file in entries) {
        final outPath = safeEntryPath(dest.path, file.name)!;
        if (file.isFile) {
          final outFile = File(outPath);
          await outFile.create(recursive: true);
          final outStream = OutputFileStream(outPath);
          file.writeContent(outStream);
          await outStream.close();
        } else {
          await Directory(outPath).create(recursive: true);
        }
      }
    } finally {
      await inputStream.close();
    }
  }

}
