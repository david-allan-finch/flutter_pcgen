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
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:flutter_pcgen/src/gui2/startup/archive_paths.dart';
import 'package:flutter_pcgen/src/gui2/startup/pack_metadata.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';

class DataManager {
  // ── Built-in catalogue ────────────────────────────────────────────────────
  // Update these URLs when you publish releases.

  static const List<CatalogueEntry> catalogue = [
    CatalogueEntry(
      metadata: PackMetadata(
        id: 'srd35',
        name: '3.5e SRD',
        version: '1.0.0',
        gameMode: '35e',
        description: 'D&D 3.5 System Reference Document — core rules and monsters',
        author: 'PCGen Community',
      ),
      url: 'https://github.com/david-allan-finch/flutter_pcgen/releases/download/pcglst-v1/srd35.pcglst',
      sizeMb: '~45 MB',
    ),
    CatalogueEntry(
      metadata: PackMetadata(
        id: 'pathfinder1e',
        name: 'Pathfinder 1e',
        version: '1.0.0',
        gameMode: 'Pathfinder',
        description: 'Pathfinder 1st Edition core rules',
        author: 'PCGen Community',
      ),
      url: 'https://github.com/david-allan-finch/flutter_pcgen/releases/download/pcglst-v1/pathfinder1e.pcglst',
      sizeMb: '~60 MB',
    ),
  ];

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

  static Future<File> get _manifestFile async =>
      File('${(await baseDir).path}/installed_packs.json');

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
  Future<void> recordInstalled(PackMetadata meta) async {
    final packs = await getInstalledPacks();
    packs.removeWhere((p) => p.metadata.id == meta.id);
    packs.add(InstalledPack(metadata: meta, installedAt: DateTime.now()));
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
    final base = await baseDir;
    return Directory('${base.path}/system').existsSync() ||
           Directory('${base.path}/data').existsSync();
  }

  /// Sets ConfigurationSettings data root to our base directory.
  Future<void> configureDataRoot() async {
    final base = await baseDir;
    ConfigurationSettings.setDataRoot(base.path);
    ConfigurationSettings.setPackRoot(base.path);
  }

  /// FP-69: on desktop the data root stays the app's own folder; the packs
  /// folder is scanned as well (CampaignFileLoader), as Java scans the
  /// folder its Install Data wrote to.
  Future<void> configurePackRoot() async {
    ConfigurationSettings.setPackRoot((await baseDir).path);
  }

  // ── Download + install from URL ───────────────────────────────────────────

  Future<void> downloadAndInstall(
    String url, {
    required void Function(double? progress, String status) onProgress,
  }) async {
    final base = await baseDir;
    final tmpFile = File('${base.path}/_download.pcglst');

    // Download
    onProgress(0.0, 'Connecting…');
    final request = http.Request('GET', Uri.parse(url));
    final response = await request.send();
    if (response.statusCode != 200) {
      throw Exception('Download failed: HTTP ${response.statusCode}');
    }

    final total = response.contentLength ?? 0;
    int received = 0;
    final sink = tmpFile.openWrite();
    await for (final chunk in response.stream) {
      sink.add(chunk);
      received += chunk.length;
      final frac = total > 0 ? received / total * 0.8 : null;
      onProgress(frac, 'Downloading… ${_mb(received)}${total > 0 ? " / ${_mb(total)}" : ""} MB');
    }
    await sink.flush();
    await sink.close();

    // Install from the downloaded file
    await installFromFile(tmpFile.path, onProgress: onProgress);
    await tmpFile.delete();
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
  Future<PackMetadata> installFromFile(
    String filePath, {
    required void Function(double? progress, String status) onProgress,
  }) async {
    onProgress(null, 'Reading pack…');
    final base = await baseDir;

    // Read pack.json from zip without full extraction first
    final pack = await readPackMetadata(filePath);
    final java = pack == null ? await readJavaDataSet(filePath) : null;
    final meta = pack ?? java;
    if (meta == null) {
      throw Exception('Not a data pack: no pack.json (.pcglst) and no '
          "install.lst (Java's .zip or .pcz data set)");
    }
    final only = java != null ? isJavaDataEntry : null;

    onProgress(null, 'Installing ${meta.name}…');
    await extractPack(File(filePath), base, only: only);
    // FP-69: the campaign scan reads this folder from now on.
    ConfigurationSettings.setPackRoot(base.path);

    // Update manifest
    final packs = await getInstalledPacks();
    packs.removeWhere((p) => p.metadata.id == meta.id); // replace if updating
    packs.add(InstalledPack(metadata: meta, installedAt: DateTime.now()));
    await _saveInstalledPacks(packs);

    onProgress(1.0, 'Installed ${meta.name}');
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

  String _mb(int bytes) => (bytes / 1048576).toStringAsFixed(1);
}
