// FP-192b: builds the data packs from a PCGen checkout at the pin, plus the
// port additions from the port's own commit (FP-192 D1, D2, D2b, D3, D5).
//
// Output (into [PackBuilder.out], never inside either repository):
//   <set id>.zip           one per set: the set's root folder, the folders
//                          its .pcc files include, licence files;
//   system.zip             system/, outputsheets/, preview/;
//   port-additions.zip     the files the port adds or changes;
//   packs.json             the file list (lib/src/data_pack/pack_list.dart).
//
// Zip paths are repository paths ('data/35e/...', 'system/...'), so the
// installer unpacks every zip into one folder.

import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_pcgen/src/data_pack/pack_list.dart';
import 'package:path/path.dart' as p;

import 'package:flutter_pcgen/src/data_pack/pcc_files.dart';
import 'package:flutter_pcgen/src/data_pack/set_closure.dart';

import 'git_tree.dart';
import 'stable_zip.dart';

export 'package:flutter_pcgen/src/data_pack/pcc_files.dart';
export 'package:flutter_pcgen/src/data_pack/set_closure.dart';


const String systemZip = 'system.zip';
const String additionsZip = 'port-additions.zip';
const String listFile = 'packs.json';

/// The pack tool's version: raise it when a change alters the zips' bytes
/// (FP-192b review N2).
const String packToolVersion = '1';

/// The archive package version this tool runs with (its Deflate makes the
/// zips' bytes): from the package config of the port repository (`--port`,
/// FP-192f review N3; the tool runs from it), whose `archive` entry is the
/// resolved `archive-<version>`.
Future<String> archiveVersion([String root = '.']) async {
  final config = File(p.join(root, '.dart_tool', 'package_config.json'));
  final j = jsonDecode(await config.readAsString()) as Map<String, Object?>;
  for (final pkg in (j['packages']! as List).cast<Map<String, Object?>>()) {
    if (pkg['name'] != 'archive') continue;
    final m = RegExp(r'archive-([0-9][^/]*)/?$').firstMatch(pkg['rootUri']! as String);
    if (m != null) return m.group(1)!;
  }
  throw StateError('Cannot tell the archive package version from ${config.path}');
}

class BuildResult {
  BuildResult(this.list, this.sets, this.additionsSkipped);
  final PackList list;
  final List<SetContents> sets;

  /// Port files changed against the pin but outside every shipped zip.
  final List<String> additionsSkipped;
}

class PackBuilder {
  PackBuilder({required this.pcgen, required this.pin, required this.port, required this.portRef, required this.out, this.sets = defaultSets});

  final String pcgen;
  final String pin;
  final String port;
  final String portRef;
  final String out;
  final List<SetSpec> sets;

  static String _canon(String dir) {
    final d = Directory(dir);
    return p.normalize(d.existsSync() ? d.resolveSymbolicLinksSync() : p.absolute(dir));
  }

  /// The one folder inside the port repository the tool may write to
  /// (FP-192f): the bundled Android flavor's assets, gitignored apart from
  /// its README.
  static const String bundledFolder = 'assets/bundled_packs';

  /// Refuses an output folder inside (or equal to) either repository, except
  /// the port's [bundledFolder] when git confirms its contents are ignored.
  /// Returns whether [out] is that bundled folder.
  bool checkOut() {
    final o = _canon(out);
    var bundled = false;
    for (final repo in [pcgen, port]) {
      final r = _canon(repo);
      if (p.equals(o, r) || p.isWithin(r, o)) {
        if (repo == port && p.equals(o, p.join(r, bundledFolder)) && _ignored(r, '$bundledFolder/$listFile')) {
          bundled = true;
          continue;
        }
        throw ArgumentError('The output folder $out is inside the repository $repo: the tool never writes there');
      }
    }
    return bundled;
  }

  /// Empties the bundled folder apart from its committed README, so no zip
  /// from an older run is bundled (FP-192f review N2). It holds only this
  /// tool's gitignored output.
  void _clearBundled() {
    for (final e in Directory(out).listSync()) {
      if (p.basename(e.path) == 'README.md') continue;
      e.deleteSync(recursive: true);
    }
  }

  static bool _ignored(String repo, String path) =>
      Process.runSync('git', ['-C', repo, 'check-ignore', '-q', '--no-index', path]).exitCode == 0;

  static bool _under(String path, String folder) => path.startsWith('$folder/');

  /// What [spec]'s .pcc files reach in [tree] (the rules are shared with
  /// the app's "latest" download, FP-192d: lib/src/data_pack/set_closure.dart).
  Future<SetContents> contents(GitTree tree, SetSpec spec) => setContents(tree, spec);


  Future<({PackZip zip, Uint8List bytes})> _zip(GitTree tree, String name, Iterable<String> paths, DateTime time) async {
    final zip = StableZip(time);
    final bytes = await tree.read(paths);
    bytes.forEach(zip.add);
    final data = zip.encode();
    return (zip: PackZip(name: name, size: data.length, sha256: sha256.convert(data).toString(), files: zip.length), bytes: data);
  }

  Future<BuildResult> build() async {
    final bundled = checkOut();
    final pinTree = await GitTree.open(pcgen, pin);
    final portTree = await GitTree.open(port, portRef);
    final time = DateTime.fromMillisecondsSinceEpoch(pinTree.commitTime * 1000, isUtc: true);
    Directory(out).createSync(recursive: true);
    if (bundled) _clearBundled();
    final zips = <PackZip>[];
    final packSets = <PackSet>[];
    final reached = <SetContents>[];
    final shipped = <String>{};

    for (final spec in sets) {
      final c = await contents(pinTree, spec);
      reached.add(c);
      shipped.addAll(c.files);
      final z = await _zip(pinTree, '${spec.id}.zip', c.files, time);
      File(p.join(out, z.zip.name)).writeAsBytesSync(z.bytes);
      zips.add(z.zip);
      packSets.add(PackSet(
        id: spec.id,
        name: spec.name,
        gameMode: spec.gameMode,
        source: spec.root,
        licence: c.licence,
        size: z.zip.size,
        needs: ['${spec.id}.zip', systemZip, additionsZip],
        folders: c.extraFolders.toList()..sort(),
      ));
    }

    final systemFiles = [for (final f in pinTree.blobs.keys) if (systemFolders.any((s) => _under(f, s))) f];
    shipped.addAll(systemFiles);
    final sys = await _zip(pinTree, systemZip, systemFiles, time);
    File(p.join(out, systemZip)).writeAsBytesSync(sys.bytes);
    zips.add(sys.zip);

    // The port additions: files of the port's data/ and system folders that
    // are new at the pin or differ from it (git blob hashes: the content
    // after git's line-ending normalisation).
    final compared = [dataDir, ...systemFolders];
    // The folders the shipped zips cover: set roots and system folders whole,
    // and each set's extra folders at their own level.
    final wholeFolders = [for (final s in sets) s.root, ...systemFolders];
    final levelFolders = {for (final c in reached) ...c.extraFolders};
    bool inShippedFolder(String f) =>
        wholeFolders.any((w) => _under(f, w)) || levelFolders.contains(p.posix.dirname(f));
    final added = <String>[];
    final skipped = <String>[];
    for (final e in portTree.blobs.entries) {
      if (!compared.any((s) => _under(e.key, s))) continue;
      final pinHash = pinTree.blobs[e.key];
      if (pinHash == e.value) continue;
      // A changed file a shipped zip holds, or a new file in a shipped
      // folder; any other change is left out and listed (FP-192b blind check).
      if (pinHash == null ? inShippedFolder(e.key) : shipped.contains(e.key)) {
        added.add(e.key);
      } else {
        skipped.add(e.key);
      }
    }
    final add = await _zip(portTree, additionsZip, added, time);
    File(p.join(out, additionsZip)).writeAsBytesSync(add.bytes);
    zips.add(add.zip);

    // Pin files of the shipped data and game modes that the port removed.
    final removes = [
      for (final f in shipped)
        if ((_under(f, dataDir) || _under(f, 'system')) && !portTree.blobs.containsKey(f)) f,
    ]..sort();

    final list = PackList(
      pin: pinTree.commit,
      portCommit: portTree.commit,
      zips: zips,
      sets: packSets,
      removes: removes,
      builtWith: {'archive': await archiveVersion(port), 'packTool': packToolVersion},
    );
    File(p.join(out, listFile)).writeAsStringSync(list.encode());
    skipped.sort();
    return BuildResult(list, reached, skipped);
  }
}
