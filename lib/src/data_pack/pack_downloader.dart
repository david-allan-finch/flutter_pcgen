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

// FP-192c (FP-192 D2, D2b, D4, D8): fetches a data set's zips from ONE base
// address and installs them into the app's data folder (FP-192a), all or
// nothing.
//
// - Trust: every zip is checked against the list the app carries
//   (assets/data_packs/packs.json, built by tool/pack_data.dart at the pin the
//   app was tested with), never against a list from the same server.
// - The base address is https, a local folder or a file:// path; http only
//   for this computer (127.0.0.1, localhost: tests, tool/serve_packs.dart).
// - A partial download sits in `<appData>/downloads/<zip>.<sha8>.part` and
//   resumes (HTTP Range). A file that fails its check is moved to
//   `downloads/rejected/<zip>` (the newest per zip name only), never
//   installed. A verified zip stays in `downloads/` as a cache.
// - A set's zips (its own, system, the port additions) are unpacked into
//   `<appData>/staging/<set>/new`, then moved into place under a journal;
//   any failure, or a journal left by a crash, is rolled back.
// Java has no downloader: it ships its data, and its Install Data reads a
// file (DataManager.installFromFile keeps that).

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_pcgen/src/data_pack/pack_list.dart';
import 'package:flutter_pcgen/src/gui2/startup/archive_paths.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_manager.dart';
import 'package:flutter_pcgen/src/gui2/startup/pack_metadata.dart';
import 'package:flutter_pcgen/src/gui2/ui_text.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

/// A download or install that did not finish. [resumable]: the bytes so far
/// are kept and the next try goes on from them.
class PackDownloadException implements Exception {
  PackDownloadException(this.message, {this.resumable = false});
  final String message;
  final bool resumable;
  @override
  String toString() => message;
}

/// HTTP 416: the server's file is not longer than the partial one.
class RangeRefused extends PackDownloadException {
  RangeRefused(super.message);
}

/// What a source serves for one request: the bytes from [start] on (0 when
/// a server ignored the range asked for).
class PackStream {
  PackStream(this.bytes, this.start, [this.total]);
  final Stream<List<int>> bytes;
  final int start;

  /// The whole file's size, when the source says (HTTP Content-Length or
  /// Content-Range), else null.
  final int? total;
}

/// Where the zips come from: the one base address (a setting).
abstract class PackSource {
  /// Hosts plain http may be used with (tests, tool/serve_packs.dart).
  static const Set<String> localHosts = {'127.0.0.1', 'localhost', '::1', '[::1]'};

  /// The source for the base address [base]: https://…, http:// on this
  /// computer only, file://…, or a local folder.
  static PackSource parse(String base, {http.Client? client}) {
    final b = base.trim();
    if (b.isEmpty) throw PackDownloadException(tr('fp_dlNoAddress'));
    final uri = Uri.tryParse(b);
    final scheme = uri?.scheme.toLowerCase() ?? '';
    if (scheme == 'https' || scheme == 'http') {
      if (scheme == 'http' && !localHosts.contains(uri!.host)) {
        throw PackDownloadException(tr('fp_dlHttpsOnly', [b]));
      }
      return HttpPackSource(uri!, client ?? http.Client());
    }
    if (scheme == 'file') return FolderPackSource(uri!.toFilePath());
    if (scheme.length > 1) throw PackDownloadException(tr('fp_dlNotAddress', [b]));
    // A folder must be a full path (a Windows drive letter parses as a
    // 1-letter scheme): `packs.example.com/pcgen` is not taken as a folder
    // under the working folder (FP-192c review N4).
    if (!p.isAbsolute(b)) {
      throw PackDownloadException(tr('fp_dlRelative', [b]));
    }
    return FolderPackSource(b);
  }

  /// [name]'s bytes from byte [from] on.
  Future<PackStream> open(String name, int from);
}

class HttpPackSource extends PackSource {
  HttpPackSource(Uri base, this.client, {this.idle = PackDownloader.defaultIdle})
      : base = base.path.endsWith('/') ? base : base.replace(path: '${base.path}/');
  final Uri base;
  final http.Client client;

  /// How long to wait for the response headers (FP-192c review F2: a server
  /// that accepts the connection and never answers does not hang the app).
  final Duration idle;

  /// Whether a redirect from [from] to [to] may be followed (review N3): the
  /// address rule holds for every hop (https, or http on this computer).
  static bool redirectAllowed(Uri from, Uri to) {
    final s = to.scheme.toLowerCase();
    if (s == 'https') return true;
    return s == 'http' && from.scheme.toLowerCase() == 'http' && PackSource.localHosts.contains(to.host);
  }

  @override
  Future<PackStream> open(String name, int from) async {
    var url = base.resolve(Uri.encodeComponent(name));
    http.StreamedResponse r;
    for (var hops = 0;; hops++) {
      final req = http.Request('GET', url)..followRedirects = false;
      if (from > 0) req.headers['Range'] = 'bytes=$from-';
      try {
        r = await client.send(req).timeout(idle);
      } on TimeoutException {
        throw PackDownloadException(tr('fp_dlNoAnswer', [base, '${idle.inSeconds}']), resumable: true);
      } catch (e) {
        throw PackDownloadException(tr('fp_dlCannotReach', [base, e]), resumable: true);
      }
      if (!r.isRedirect && !(r.statusCode >= 301 && r.statusCode <= 308 && r.headers['location'] != null)) break;
      unawaited(r.stream.drain<void>().catchError((_) {}));
      final next = url.resolve(r.headers['location']!);
      if (hops >= 5) throw PackDownloadException(tr('fp_dlRedirects', [name, base]));
      if (!redirectAllowed(url, next)) throw PackDownloadException(tr('fp_dlRedirectHttp', [name, base, next]));
      url = next;
    }
    if (r.statusCode == 206) {
      final m = RegExp(r'^bytes (\d+)-').firstMatch(r.headers['content-range'] ?? '');
      if (m == null || int.parse(m.group(1)!) != from) {
        unawaited(r.stream.drain<void>().catchError((_) {}));
        throw PackDownloadException(tr('fp_dlRange', [name]));
      }
      final total = RegExp(r'/(\d+)$').firstMatch(r.headers['content-range'] ?? '');
      return PackStream(r.stream, from, total == null ? null : int.parse(total.group(1)!));
    }
    if (r.statusCode == 200) return PackStream(r.stream, 0, r.contentLength); // no ranges: start again
    if (r.statusCode == 416 && from > 0) {
      // The server's file ends at or before `from` (review N2).
      unawaited(r.stream.drain<void>().catchError((_) {}));
      throw RangeRefused(tr('fp_dlNoBytes', [name, '$from']));
    }
    unawaited(r.stream.drain<void>().catchError((_) {}));
    throw PackDownloadException(tr('fp_dlHttp', [name, '${r.statusCode}', base]));
  }
}

class FolderPackSource extends PackSource {
  FolderPackSource(this.folder);
  final String folder;

  @override
  Future<PackStream> open(String name, int from) async {
    final f = File(p.join(folder, name));
    if (!f.existsSync()) throw PackDownloadException(tr('fp_dlNotInFolder', [name, folder]));
    final start = from <= f.lengthSync() ? from : 0;
    return PackStream(f.openRead(start), start);
  }
}

/// The interim Android "bundled" flavor's assets (FP-192f) as a source.
class AssetPackSource extends PackSource {
  AssetPackSource(this.bundle, this.folder);
  final AssetBundle bundle;
  final String folder;

  @override
  Future<PackStream> open(String name, int from) async {
    final data = await bundle.load('$folder/$name');
    final bytes = Uint8List.sublistView(data);
    final start = from <= bytes.length ? from : 0;
    return PackStream(Stream.value(bytes.sublist(start)), start);
  }
}

/// Fetches zips into a downloads folder and checks them against the app's
/// list.
class PackDownloader {
  PackDownloader(this.source, this.folder, {this.idle = defaultIdle});
  final PackSource source;
  final String folder;

  /// A download with no bytes for this long stops (resumable), so a stalled
  /// server cannot hang the app.
  final Duration idle;
  static const Duration defaultIdle = Duration(seconds: 30);

  String _key(PackZip z) => '${z.name}.${z.sha256.substring(0, 8)}';
  File verified(PackZip z) => File(p.join(folder, _key(z)));
  File partial(PackZip z) => File(p.join(folder, '${_key(z)}.part'));

  /// Where a file that failed its check is kept: the newest per zip name.
  File rejected(PackZip z) => File(p.join(folder, 'rejected', z.name));

  /// The verified zip [z]: from the cache, or fetched (resuming a partial
  /// file). Throws [PackDownloadException]; a bad file is kept apart first.
  Future<File> fetch(PackZip z, {void Function(int got, int total)? onBytes}) async {
    final done = verified(z);
    if (done.existsSync()) {
      if (await matches(done, z)) return done;
      _reject(done, z);
    }
    final part = partial(z)..parent.createSync(recursive: true);
    var have = part.existsSync() ? part.lengthSync() : 0;
    if (have > z.size) {
      _reject(part, z);
      have = 0;
    }
    if (have < z.size) {
      final PackStream s;
      try {
        s = await source.open(z.name, have);
      } on RangeRefused {
        // The server's file ends before the listed size: no retry can finish
        // it (review N2).
        _reject(part, z);
        throw PackDownloadException(tr('fp_dlShorter', [z.name, rejected(z).path]));
      }
      final total = s.total;
      if (total != null && total != z.size) {
        unawaited(s.bytes.drain<void>().catchError((_) {}));
        if (part.existsSync()) _reject(part, z);
        throw PackDownloadException(tr('fp_dlOtherSize', [z.name, '$total', '${z.size}']));
      }
      final sink = part.openWrite(mode: s.start == 0 ? FileMode.writeOnly : FileMode.writeOnlyAppend);
      var got = s.start;
      Object? cut;
      try {
        await for (final chunk in s.bytes.timeout(idle)) {
          sink.add(chunk);
          got += chunk.length;
          onBytes?.call(got, z.size);
          if (got > z.size) break; // more than listed: the check rejects it
        }
      } catch (e) {
        cut = e;
      } finally {
        await sink.close();
      }
      if (cut != null && got < z.size) {
        throw PackDownloadException(tr('fp_dlStopped', [z.name, '$got', '${z.size}', cut]), resumable: true);
      }
    }
    final len = part.lengthSync();
    if (len < z.size) {
      throw PackDownloadException(tr('fp_dlCutOff', [z.name, '$len', '${z.size}']), resumable: true);
    }
    if (!await matches(part, z)) {
      _reject(part, z);
      throw PackDownloadException(tr('fp_dlNoMatch', [z.name, rejected(z).path]));
    }
    part.renameSync(done.path);
    return done;
  }

  /// Whether [f] has [z]'s size and SHA-256.
  static Future<bool> matches(File f, PackZip z) async =>
      f.lengthSync() == z.size && (await sha256.bind(f.openRead()).first).toString() == z.sha256;

  void _reject(File f, PackZip z) {
    final r = rejected(z)..parent.createSync(recursive: true);
    if (r.existsSync()) r.deleteSync(); // the newest only: a bad server cannot fill the disk
    f.renameSync(r.path);
  }
}

/// Installs a set's files into the data folder [base], all or nothing.
///
/// FP-192d: each set's installed files are listed in
/// `installed_files/<set>.json` (written with the install, under the same
/// journal), so an update removes what the newer version dropped and
/// [remove] deletes the set. Only listed files are ever removed: a file the
/// user put in a set's folder is not in any list. A file another installed
/// set lists (system/, the port additions) stays until the last such set
/// goes.
class PackInstaller {
  PackInstaller(this.base);
  final String base;

  String get stagingRoot => p.join(base, 'staging');
  static const String listsFolder = 'installed_files';

  /// Tests: throw after this many commit steps (a move, or the record).
  @visibleForTesting
  static int? failAfterStepsForTest;

  /// Tests: false leaves a failure as a crash would (no rollback), for
  /// [recover].
  @visibleForTesting
  static bool rollbackForTest = true;

  int _steps = 0;
  void _step() {
    _steps++;
    final n = failAfterStepsForTest;
    if (n != null && _steps > n) throw StateError('test failure after $n steps');
  }

  String _listPath(String setId) => p.posix.join(listsFolder, '$setId.json');

  /// The files set [setId] installed (empty when it has no list: not
  /// installed, or installed before FP-192d).
  List<String> filesOf(String setId) {
    final f = File(p.join(base, _listPath(setId)));
    if (!f.existsSync()) return const [];
    return (jsonDecode(f.readAsStringSync()) as List).cast<String>();
  }

  /// The files every installed set other than [setId] lists.
  Set<String> claimedExcept(String setId) {
    final dir = Directory(p.join(base, listsFolder));
    if (!dir.existsSync()) return {};
    return {
      for (final f in dir.listSync().whereType<File>())
        if (f.path.endsWith('.json') && p.basenameWithoutExtension(f.path) != setId)
          ...(jsonDecode(f.readAsStringSync()) as List).cast<String>(),
    };
  }

  /// Rolls back any install a crash left half done.
  Future<void> recover() async {
    final root = Directory(stagingRoot);
    if (!root.existsSync()) return;
    for (final d in root.listSync().whereType<Directory>()) {
      final journal = File(p.join(d.path, 'journal.json'));
      if (journal.existsSync()) {
        final plan = jsonDecode(journal.readAsStringSync()) as Map<String, Object?>;
        // A committed journal: every file is in place; only the record may be
        // missing (the next install of the set writes it). FP-192c review N1.
        if (plan['committed'] != true) _rollback(d.path, plan);
      }
      d.deleteSync(recursive: true);
    }
    if (root.listSync().isEmpty) root.deleteSync();
  }

  /// Installs set [setId]: [stage] puts its files into a staging folder
  /// (later files win), then they are moved into place, [removes] (files the
  /// port deleted) and the files the set's older version had and this one
  /// does not are deleted, and [record] is called. On any failure the data
  /// folder is left as it was.
  Future<void> install(String setId, Future<void> Function(Directory newDir) stage, List<String> removes,
      Future<void> Function() record) async {
    await recover();
    final stageDir = p.join(stagingRoot, setId);
    ConfigurationSettings.checkWritable(stageDir); // before anything is made
    final newDir = Directory(p.join(stageDir, 'new'))..createSync(recursive: true);
    try {
      await stage(newDir);
    } catch (_) {
      // Nothing was moved yet: drop the staged files.
      Directory(stageDir).deleteSync(recursive: true);
      _removeEmptyStaging();
      rethrow;
    }
    // `removes`: files the port deleted. A zip from the pin may still carry
    // one; it is not installed, and an installed copy is removed.
    final removed = {for (final r in removes) if (safeEntryPath(base, r) != null) r};
    final rels = <String>[];
    for (final f in newDir.listSync(recursive: true).whereType<File>()) {
      final rel = p.posix.joinAll(p.split(p.relative(f.path, from: newDir.path)));
      if (removed.contains(rel)) {
        f.deleteSync();
      } else {
        rels.add(rel);
      }
    }
    rels.sort();
    final keep = {...rels, ...claimedExcept(setId)};
    final dropped = [for (final f in filesOf(setId)) if (!keep.contains(f)) f];
    File(p.join(newDir.path, _listPath(setId)))
      ..createSync(recursive: true)
      ..writeAsStringSync(jsonEncode(rels));
    await _commit(stageDir, setId, newDir, {...removed, ...dropped}, record);
  }

  /// Removes set [setId]: the files it lists that no other installed set
  /// lists, and its list; then [record] (dropping its record). All or
  /// nothing, as [install].
  Future<void> remove(String setId, Future<void> Function() record) async {
    await recover();
    final stageDir = p.join(stagingRoot, setId);
    final claimed = claimedExcept(setId);
    final gone = {for (final f in filesOf(setId)) if (!claimed.contains(f)) f, _listPath(setId)};
    await _commit(stageDir, setId, null, gone, record);
    _pruneEmpty(gone);
  }

  Future<void> _commit(String stageDir, String setId, Directory? newDir, Set<String> removeSet, Future<void> Function() record) async {
    ConfigurationSettings.checkWritable(base);
    final installs = <Map<String, Object?>>[];
    final newDirs = <String>{};
    if (newDir != null) {
      for (final f in newDir.listSync(recursive: true).whereType<File>()) {
        final rel = p.posix.joinAll(p.split(p.relative(f.path, from: newDir.path)));
        installs.add({'path': rel, 'existed': File(_target(rel)).existsSync()});
        for (var d = p.posix.dirname(rel); d != '.'; d = p.posix.dirname(d)) {
          if (!Directory(_target(d)).existsSync()) newDirs.add(d);
        }
      }
    }
    installs.sort((a, b) => (a['path']! as String).compareTo(b['path']! as String));
    final installed = {for (final i in installs) i['path']};
    final gone = [for (final r in removeSet) if (!installed.contains(r) && File(_target(r)).existsSync()) r]..sort();
    final plan = <String, Object?>{'set': setId, 'installs': installs, 'removes': gone, 'newDirs': newDirs.toList()..sort()};
    Directory(stageDir).createSync(recursive: true);
    final journal = File(p.join(stageDir, 'journal.json'));
    File('${journal.path}.tmp')
      ..writeAsStringSync(jsonEncode(plan), flush: true)
      ..renameSync(journal.path);
    _steps = 0;
    try {
      for (final i in installs) {
        final rel = i['path']! as String;
        final target = File(_target(rel));
        if (i['existed'] == true) {
          _move(target, File(p.join(stageDir, 'backup', rel)));
          _step();
        }
        _move(File(p.join(newDir!.path, rel)), target);
        _step();
      }
      for (final rel in gone) {
        _move(File(_target(rel)), File(p.join(stageDir, 'backup', rel)));
        _step();
      }
      _step();
      // Committed: from here a crash keeps the files (FP-192c review N1).
      plan['committed'] = true;
      File('${journal.path}.tmp')
        ..writeAsStringSync(jsonEncode(plan), flush: true)
        ..renameSync(journal.path);
      await record(); // last: a set is recorded only once it is all in place
    } catch (_) {
      if (rollbackForTest) {
        _rollback(stageDir, plan);
        Directory(stageDir).deleteSync(recursive: true);
        _removeEmptyStaging();
      }
      rethrow;
    }
    journal.deleteSync(); // done: the install stands
    Directory(stageDir).deleteSync(recursive: true);
    _removeEmptyStaging();
  }

  String _target(String rel) => safeEntryPath(base, rel) ?? (throw StateError('Unsafe path $rel'));

  /// Folders left empty by a removal (never [base] itself).
  void _pruneEmpty(Iterable<String> removed) {
    final dirs = {for (final r in removed) for (var d = p.posix.dirname(r); d != '.'; d = p.posix.dirname(d)) d}.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final d in dirs) {
      final dir = Directory(_target(d));
      if (dir.existsSync() && dir.listSync().isEmpty) dir.deleteSync();
    }
  }

  void _removeEmptyStaging() {
    final root = Directory(stagingRoot);
    if (root.existsSync() && root.listSync().isEmpty) root.deleteSync();
  }

  static void _move(File from, File to) {
    to.parent.createSync(recursive: true);
    from.renameSync(to.path);
  }

  void _rollback(String stage, Map<String, Object?> plan) {
    for (final rel in (plan['removes']! as List).cast<String>()) {
      final b = File(p.join(stage, 'backup', rel));
      if (b.existsSync()) _move(b, File(_target(rel)));
    }
    for (final i in (plan['installs']! as List).cast<Map<String, Object?>>()) {
      final rel = i['path']! as String;
      final target = File(_target(rel));
      final b = File(p.join(stage, 'backup', rel));
      if (i['existed'] == true) {
        if (b.existsSync()) {
          if (target.existsSync()) target.deleteSync();
          _move(b, target);
        }
      } else if (target.existsSync()) {
        target.deleteSync();
      }
    }
    final dirs = (plan['newDirs']! as List).cast<String>().toList()..sort((a, b) => b.length.compareTo(a.length));
    for (final d in dirs) {
      final dir = Directory(_target(d));
      if (dir.existsSync() && dir.listSync().isEmpty) dir.deleteSync();
    }
  }
}

/// The downloads, one path on desktop and mobile.
class DataDownloads {
  DataDownloads._();

  /// The list the app carries (FP-192b criterion 3): the sets it offers and
  /// the size and SHA-256 every download is checked against.
  static const String listAsset = 'assets/data_packs/packs.json';

  static Future<PackList> appList([AssetBundle? bundle]) async =>
      PackList.decode(await (bundle ?? rootBundle).loadString(listAsset, cache: false));

  /// At start-up, before the data is read: rolls back an install a crash
  /// left half done. Never stops the start (a folder that cannot be set up
  /// is FP-192a's error screen).
  static Future<void> recoverAtStart() async {
    try {
      final base = (await DataManager.baseDir).path;
      await PackInstaller(base).recover();
      await PackInstaller(p.join(base, DataManager.latestFolder)).recover(); // FP-192d
    } catch (e) {
      // ignore: avoid_print
      print('PCGen: could not roll back an unfinished data install ($e)');
    }
  }

  /// The zips set [setId] installs, in order: its own, then those it needs.
  static List<PackZip> zipsFor(PackList list, String setId) {
    final set = list.sets.firstWhere((s) => s.id == setId, orElse: () => throw PackDownloadException(tr('fp_dlNoSet', [setId])));
    return [
      for (final n in set.needs) list.zip(n) ?? (throw PackDownloadException(tr('fp_dlUnlisted', [n]))),
    ];
  }

  /// FP-192d (found in the app run): whether entry [name] of a shared zip is
  /// installed with [set] (the set's own zip is installed whole). The port
  /// additions zip is shared by every set and carries
  /// fixes for all of them; a set takes only the data files under its own
  /// folders (its root and the folders its .pcc files include), so installing
  /// 3.5e does not bring in a 5e campaign. Files outside data/ (system,
  /// output sheets, preview) are taken by every set.
  static bool belongsTo(PackSet set, String name) {
    final n = name.replaceAll(r'\', '/');
    if (!n.startsWith('data/')) return true;
    return [set.source, ...set.folders].any((f) => n.startsWith('$f/'));
  }

  /// FP-192d: whether the app's list offers set [record]'s set at another
  /// tested pin, or with other zips (the port additions can change while
  /// the pin stays). Null when the list does not offer the set, or the
  /// record is not a downloaded set.
  static bool? updateAvailable(PackList list, InstalledPack record) {
    if (record.pin == null || !list.sets.any((s) => s.id == record.metadata.id)) return null;
    final now = {for (final z in zipsFor(list, record.metadata.id)) z.name: z.sha256};
    return record.pin != list.pin || !mapEquals(record.zips, now);
  }

  /// Fetches and installs set [setId] of [list] from [source] into
  /// [DataManager.baseDir], and records it with the pin it came from.
  /// [keepCache] false deletes the verified zips after the install (the
  /// bundled flavor: they are in the app already).
  static Future<void> installSet(DataManager dm, PackList list, String setId, PackSource source,
      {void Function(double? progress, String status)? onProgress, bool keepCache = true}) =>
      exclusive(() => _installSet(dm, list, setId, source, onProgress: onProgress, keepCache: keepCache),
          onQueued: () => onProgress?.call(null, queuedStatus));

  /// The status shown while an install waits for another to finish (a
  /// LanguageBundle text: FP-192c review N7).
  static String get queuedStatus => tr('fp_packsQueued');

  static Future<void> _tail = Future.value();
  static int _waiting = 0;

  /// Whether an install is running or waiting.
  static bool get busy => _waiting > 0;

  /// Runs [job] when every earlier one has finished: one install at a time
  /// (FP-192c review F1: sets share the system and additions downloads, and
  /// an install's recovery must not touch another's staging folder).
  static Future<T> exclusive<T>(Future<T> Function() job, {void Function()? onQueued}) async {
    // Nothing running: start at once. (Not awaiting a finished job's future
    // also keeps a job from waiting on a zone that is gone, as a test's.)
    final before = _waiting > 0 ? _tail : null;
    final done = Completer<void>();
    _tail = done.future;
    if (_waiting++ > 0) onQueued?.call();
    try {
      if (before != null) await before;
      return await job();
    } finally {
      _waiting--;
      done.complete();
    }
  }

  static Future<void> _installSet(DataManager dm, PackList list, String setId, PackSource source,
      {void Function(double? progress, String status)? onProgress, bool keepCache = true}) async {
    final base = (await DataManager.baseDir).path;
    final set = list.sets.firstWhere((s) => s.id == setId);
    final zips = zipsFor(list, setId);
    final total = zips.fold<int>(0, (n, z) => n + z.size);
    final downloader = PackDownloader(source, p.join(base, 'downloads'));
    final files = <File>[];
    var before = 0;
    for (final z in zips) {
      final at = before;
      files.add(await downloader.fetch(z, onBytes: (got, _) => onProgress?.call(total == 0 ? null : (at + got) / total * 0.9, z.name)));
      before += z.size;
    }
    onProgress?.call(0.9, set.name);
    await PackInstaller(base).install(setId, (newDir) async {
      for (var i = 0; i < files.length; i++) {
        // The set's own zip is installed whole (its closure also carries
        // single files outside its folders: LOGO/COVER, an OGL.txt above);
        // only the shared zips are filtered to the set (192d review N1).
        final own = zips[i].name == set.needs.first;
        await DataManager.extractPack(files[i], newDir, only: own ? null : (name) => belongsTo(set, name));
      }
    }, list.removes, () => dm.recordInstalled(
          PackMetadata(
            id: set.id,
            name: set.name,
            version: list.pin.length > 10 ? list.pin.substring(0, 10) : list.pin,
            gameMode: set.gameMode,
            description: set.licence,
          ),
          pin: list.pin,
          portCommit: list.portCommit,
          zips: {for (final z in zips) z.name: z.sha256},
        ));
    if (!keepCache) {
      for (final f in files) {
        if (f.existsSync()) f.deleteSync();
      }
    }
    cleanCache(base, list); // FP-192c review N6
    onProgress?.call(1, set.name);
  }

  /// FP-192d: removes set [setId] (its files no other set lists, its
  /// record), and its own zip from the download cache.
  static Future<void> removeSet(DataManager dm, String setId, {PackList? list}) => exclusive(() async {
        final base = (await DataManager.baseDir).path;
        final set = list?.sets.where((s) => s.id == setId).firstOrNull;
        await PackInstaller(base).remove(setId, () => dm.removePack(setId));
        final own = set?.needs.first;
        final z = own == null ? null : list!.zip(own);
        if (z != null) {
          final cached = PackDownloader(FolderPackSource(base), p.join(base, 'downloads')).verified(z);
          if (cached.existsSync()) cached.deleteSync();
        }
        cleanCache(base, list);
      });

  /// FP-192c review N6: drops cached zips the list no longer names (an
  /// older pin's), and partial files of them. The rejected files stay
  /// (at most one per zip name).
  static void cleanCache(String base, PackList? list) {
    if (list == null) return;
    final dir = Directory(p.join(base, 'downloads'));
    if (!dir.existsSync()) return;
    final keep = {for (final z in list.zips) '${z.name}.${z.sha256.substring(0, 8)}'};
    for (final f in dir.listSync().whereType<File>()) {
      final name = p.basename(f.path);
      final key = name.endsWith('.part') ? name.substring(0, name.length - 5) : name;
      if (!keep.contains(key)) f.deleteSync();
    }
  }
}
