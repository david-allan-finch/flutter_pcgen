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

// FP-192d (FP-192 D1b): "Download PCGen's latest data (not tested with this
// app)". The one path that reads PCGen's own GitHub; every other download
// comes from the team's copy (FP-192c).
//
// - The commit: the repository's default branch (GET repos/PCGen/pcgen),
//   then its head commit and date (GET repos/PCGen/pcgen/commits/<branch>).
// - The file list: GET repos/PCGen/pcgen/git/trees/<commit>?recursive=1 (every
//   path with its blob SHA-1 and size). A truncated answer is walked folder
//   by folder (only system, outputsheets, preview and data). That is 3 API
//   calls per run, a few more when truncated: GitHub allows 60 an hour
//   without a login.
// - The files: raw.githubusercontent.com/PCGen/pcgen/<commit>/<path> (not an
//   API call). Each file must have the tree's git blob SHA-1, so the trust
//   anchor is the commit resolved here, not a list from the team.
// - The sets: the same rules as the pack tool (set_closure.dart), for the
//   sets installed from the tested data. The port's own data fixes (the port
//   additions) are not applied: they are fixes against the tested commit.
// - Kept apart: installed into <appData>/latest (DataManager.latestFolder),
//   all or nothing (PackInstaller). Nothing outside that folder is written
//   until the user switches to it (ConfigurationSettings.dataChannel).

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_pcgen/src/data_pack/pack_downloader.dart';
import 'package:flutter_pcgen/src/data_pack/set_closure.dart';
import 'package:flutter_pcgen/src/gui2/startup/archive_paths.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_manager.dart';
import 'package:flutter_pcgen/src/gui2/startup/pack_metadata.dart';
import 'package:flutter_pcgen/src/gui2/ui_text.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:http/http.dart' as http;

/// The head commit of PCGen's default branch.
class LatestCommit {
  const LatestCommit(this.sha, this.branch, this.date);
  final String sha;
  final String branch;

  /// The commit's date as GitHub gives it (ISO 8601), e.g. 2026-11-30T10:00:00Z.
  final String date;

  String get short => sha.length > 10 ? sha.substring(0, 10) : sha;
  String get day => date.length >= 10 ? date.substring(0, 10) : date;
}

/// PCGen's GitHub: the API (commit, tree) and the raw files.
class GitHubSource {
  GitHubSource({Uri? api, Uri? raw, this.repo = 'PCGen/pcgen', http.Client? client, this.idle = PackDownloader.defaultIdle})
      : api = api ?? Uri.parse('https://api.github.com/'),
        raw = raw ?? Uri.parse('https://raw.githubusercontent.com/'),
        client = client ?? http.Client();

  final Uri api;
  final Uri raw;
  final String repo;
  final http.Client client;
  final Duration idle;

  /// Tests (and the app run) give a local stand-in here; never the internet.
  @visibleForTesting
  static GitHubSource Function()? forTest;

  static GitHubSource create() => forTest?.call() ?? GitHubSource();

  /// Closes the connections (call when done).
  void close() => client.close();

  /// The top folders a latest copy takes from the tree.
  static const List<String> topFolders = ['data', ...systemFolders];

  /// API calls made by this source (tests count them against GitHub's limit).
  int apiCalls = 0;

  /// The most API calls one run may make: GitHub allows 60 an hour without a
  /// login, and a few must be left for the next try (found in the app run: a
  /// tree truncated at every level takes hundreds of calls to walk).
  @visibleForTesting
  static int maxApiCalls = 40;

  Future<Map<String, Object?>> _api(String path) async {
    if (apiCalls >= maxApiCalls) {
      throw PackDownloadException(tr('fp_ghTooLarge', ['$apiCalls']));
    }
    apiCalls++;
    final url = api.resolve(path);
    final http.Response r;
    try {
      r = await client.get(url, headers: {'Accept': 'application/vnd.github+json'}).timeout(idle);
    } on TimeoutException {
      throw PackDownloadException(tr('fp_ghNoAnswer', ['${idle.inSeconds}']), resumable: true);
    } catch (e) {
      throw PackDownloadException(tr('fp_ghCannotReach', [e]), resumable: true);
    }
    if ((r.statusCode == 403 || r.statusCode == 429) && r.headers['x-ratelimit-remaining'] == '0') {
      final reset = int.tryParse(r.headers['x-ratelimit-reset'] ?? '');
      final at = reset == null ? null : DateTime.fromMillisecondsSinceEpoch(reset * 1000);
      final when = at == null ? tr('fp_ghAnHour') : '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
      throw PackDownloadException(tr('fp_ghLimit', [when]));
    }
    if (r.statusCode != 200) throw PackDownloadException(tr('fp_ghHttp', ['${r.statusCode}', path]));
    return jsonDecode(r.body) as Map<String, Object?>;
  }

  /// The default branch's head commit and date.
  Future<LatestCommit> resolve() async {
    final branch = (await _api('repos/$repo'))['default_branch'] as String? ??
        (throw PackDownloadException(tr('fp_ghNoBranch', [repo])));
    final c = await _api('repos/$repo/commits/${Uri.encodeComponent(branch)}');
    final sha = c['sha'] as String? ?? (throw PackDownloadException(tr('fp_ghNoCommit', [branch])));
    final commit = c['commit'] as Map<String, Object?>? ?? const {};
    final date = ((commit['committer'] ?? commit['author']) as Map<String, Object?>?)?['date'] as String? ?? '';
    return LatestCommit(sha, branch, date);
  }

  /// The files of [commit] under [topFolders].
  Future<LatestTree> tree(LatestCommit commit) async {
    final blobs = <String, ({String sha, int size})>{};
    Future<void> walk(String sha, String prefix) async {
      final j = await _api('repos/$repo/git/trees/$sha?recursive=1');
      final truncated = j['truncated'] == true;
      final entries = (j['tree']! as List).cast<Map<String, Object?>>();
      if (!truncated) {
        for (final e in entries) {
          final path = prefix + (e['path']! as String);
          if (e['type'] == 'blob' && GitHubSource.topFolders.any((t) => path.startsWith('$t/'))) {
            blobs[path] = (sha: e['sha']! as String, size: (e['size'] as num?)?.toInt() ?? -1);
          }
        }
        return;
      }
      // Truncated: this folder's own entries, then each subfolder alone.
      final top = await _api('repos/$repo/git/trees/$sha');
      for (final e in (top['tree']! as List).cast<Map<String, Object?>>()) {
        final path = prefix + (e['path']! as String);
        if (prefix.isEmpty && !GitHubSource.topFolders.contains(path)) continue;
        if (e['type'] == 'tree') {
          await walk(e['sha']! as String, '$path/');
        } else if (e['type'] == 'blob' && prefix.isNotEmpty) {
          blobs[path] = (sha: e['sha']! as String, size: (e['size'] as num?)?.toInt() ?? -1);
        }
      }
    }

    await walk(commit.sha, '');
    if (blobs.isEmpty) throw PackDownloadException(tr('fp_ghNoFiles', [commit.short]));
    return LatestTree(this, commit, blobs);
  }

  /// [path]'s bytes at [commit] (raw, not an API call).
  Future<Uint8List> file(LatestCommit commit, String path) async {
    final url = raw.resolve('$repo/${commit.sha}/${path.split('/').map(Uri.encodeComponent).join('/')}');
    final http.Response r;
    try {
      r = await client.get(url).timeout(idle);
    } on TimeoutException {
      throw PackDownloadException(tr('fp_ghNoFile', [path, '${idle.inSeconds}']), resumable: true);
    } catch (e) {
      throw PackDownloadException(tr('fp_ghCannotReach', [e]), resumable: true);
    }
    if (r.statusCode != 200) throw PackDownloadException(tr('fp_ghHttp', ['${r.statusCode}', path]));
    return r.bodyBytes;
  }
}

/// Git's blob hash: SHA-1 of `blob <size>\0` and the bytes.
String gitBlobSha(List<int> bytes) =>
    sha1.convert([...utf8.encode('blob ${bytes.length}\u0000'), ...bytes]).toString();

/// A GitHub tree as the set rules read it. Files read are checked against
/// the tree's blob SHA-1 and kept, so a .pcc read for the closure is not
/// fetched again.
class LatestTree implements SourceTree {
  LatestTree(this.source, this.latest, this.blobs);
  final GitHubSource source;
  final LatestCommit latest;
  final Map<String, ({String sha, int size})> blobs;
  final Map<String, Uint8List> _read = {};

  @override
  String get commit => latest.sha;
  @override
  Iterable<String> get paths => blobs.keys;
  @override
  bool has(String path) => blobs.containsKey(path);

  @override
  Future<Map<String, Uint8List>> read(Iterable<String> paths) async {
    final want = paths.toList();
    for (var i = 0; i < want.length; i += 8) {
      await Future.wait([
        for (final path in want.skip(i).take(8))
          if (!_read.containsKey(path))
            source.file(latest, path).then((bytes) {
              if (gitBlobSha(bytes) != blobs[path]?.sha) {
                throw PackDownloadException(tr('fp_ghHash', [path]));
              }
              _read[path] = bytes;
            }),
      ]);
    }
    return {for (final path in want) path: _read[path]!};
  }
}

/// FP-192d: the latest copy.
class LatestData {
  LatestData._();

  /// The set id the latest copy's files are listed under.
  static const String unit = 'latest';

  /// Builds the sets [sets] (and system, output sheets, preview) at
  /// [commit] into the latest folder, all or nothing. Returns the number of
  /// files.
  static Future<int> install(GitHubSource gh, LatestCommit commit, List<SetSpec> sets,
          {void Function(double? progress, String status)? onProgress}) =>
      DataDownloads.exclusive(() async {
        onProgress?.call(null, tr('fp_latestFileList', [commit.short]));
        final tree = await gh.tree(commit);
        final files = <String>{
          for (final f in tree.paths)
            if (systemFolders.any((s) => f.startsWith('$s/'))) f,
        };
        for (final s in sets) {
          onProgress?.call(null, s.name);
          files.addAll((await setContents(tree, s)).files);
        }
        final list = files.toList()..sort();
        final dm = DataManager(latest: true);
        final root = await dm.root;
        ConfigurationSettings.checkWritable(root.path); // before anything is made
        root.createSync(recursive: true);
        await PackInstaller(root.path).install(unit, (newDir) async {
          for (var i = 0; i < list.length; i += 64) {
            final batch = list.skip(i).take(64).toList();
            onProgress?.call(i / list.length, batch.first);
            final bytes = await tree.read(batch);
            for (final e in bytes.entries) {
              final out = safeEntryPath(newDir.path, e.key) ?? (throw PackDownloadException(tr('fp_ghUnsafe', [e.key])));
              File(out)
                ..parent.createSync(recursive: true)
                ..writeAsBytesSync(e.value);
            }
          }
        }, const [], () async {
          for (final s in sets) {
            await dm.recordInstalled(
                PackMetadata(
                  id: s.id,
                  name: s.name,
                  version: commit.short,
                  gameMode: s.gameMode,
                  description: tr('fp_latestDescription', [commit.branch, commit.day]),
                ),
                pin: commit.sha);
          }
        });
        onProgress?.call(1, '');
        return list.length;
      }, onQueued: () => onProgress?.call(null, DataDownloads.queuedStatus));

  /// The latest copy's commit, or null when there is none.
  static Future<String?> installedCommit() async {
    final packs = await DataManager(latest: true).getInstalledPacks();
    return packs.isEmpty ? null : packs.first.pin;
  }

  /// Removes the latest copy (its listed files and records). The tested
  /// data is not touched. The user goes back to the tested data first.
  static Future<void> remove() => DataDownloads.exclusive(() async {
        final dm = DataManager(latest: true);
        final root = (await dm.root).path;
        if (!Directory(root).existsSync()) return;
        final ids = [for (final r in await dm.getInstalledPacks()) r.metadata.id];
        await PackInstaller(root).remove(unit, () async {
          for (final id in ids) {
            await dm.removePack(id);
          }
        });
      });
}
