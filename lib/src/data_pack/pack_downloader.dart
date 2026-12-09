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
    if (b.isEmpty) throw PackDownloadException('No data download address is set');
    final uri = Uri.tryParse(b);
    final scheme = uri?.scheme.toLowerCase() ?? '';
    if (scheme == 'https' || scheme == 'http') {
      if (scheme == 'http' && !localHosts.contains(uri!.host)) {
        throw PackDownloadException('A data download address must be https ($b); http is only for this computer');
      }
      return HttpPackSource(uri!, client ?? http.Client());
    }
    if (scheme == 'file') return FolderPackSource(uri!.toFilePath());
    if (scheme.length > 1) throw PackDownloadException('Not a data download address: $b');
    // A folder must be a full path (a Windows drive letter parses as a
    // 1-letter scheme): `packs.example.com/pcgen` is not taken as a folder
    // under the working folder (FP-192c review N4).
    if (!p.isAbsolute(b)) {
      throw PackDownloadException('Not a data download address: $b. Give https://…, file://…, or a full folder path');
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
        throw PackDownloadException('$base did not answer within ${idle.inSeconds} s', resumable: true);
      } catch (e) {
        throw PackDownloadException('Cannot reach $base ($e)', resumable: true);
      }
      if (!r.isRedirect && !(r.statusCode >= 301 && r.statusCode <= 308 && r.headers['location'] != null)) break;
      unawaited(r.stream.drain<void>().catchError((_) {}));
      final next = url.resolve(r.headers['location']!);
      if (hops >= 5) throw PackDownloadException('$name: too many redirects from $base');
      if (!redirectAllowed(url, next)) throw PackDownloadException('$name: $base redirects to $next, which is not https');
      url = next;
    }
    if (r.statusCode == 206) {
      final m = RegExp(r'^bytes (\d+)-').firstMatch(r.headers['content-range'] ?? '');
      if (m == null || int.parse(m.group(1)!) != from) {
        unawaited(r.stream.drain<void>().catchError((_) {}));
        throw PackDownloadException('$name: the server sent another range than asked for');
      }
      final total = RegExp(r'/(\d+)$').firstMatch(r.headers['content-range'] ?? '');
      return PackStream(r.stream, from, total == null ? null : int.parse(total.group(1)!));
    }
    if (r.statusCode == 200) return PackStream(r.stream, 0, r.contentLength); // no ranges: start again
    if (r.statusCode == 416 && from > 0) {
      // The server's file ends at or before `from` (review N2).
      unawaited(r.stream.drain<void>().catchError((_) {}));
      throw RangeRefused('$name: the server has no bytes past $from');
    }
    unawaited(r.stream.drain<void>().catchError((_) {}));
    throw PackDownloadException('$name: HTTP ${r.statusCode} from $base');
  }
}

class FolderPackSource extends PackSource {
  FolderPackSource(this.folder);
  final String folder;

  @override
  Future<PackStream> open(String name, int from) async {
    final f = File(p.join(folder, name));
    if (!f.existsSync()) throw PackDownloadException('$name is not in $folder');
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
        throw PackDownloadException("${z.name} on the server is shorter than the app's data list says. "
            'It was not installed; it is kept apart in ${rejected(z).path}');
      }
      final total = s.total;
      if (total != null && total != z.size) {
        unawaited(s.bytes.drain<void>().catchError((_) {}));
        if (part.existsSync()) _reject(part, z);
        throw PackDownloadException("${z.name} on the server is $total bytes; the app's data list says ${z.size}. It was not installed");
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
        throw PackDownloadException('${z.name}: the download stopped at $got of ${z.size} bytes ($cut); it goes on from there next time',
            resumable: true);
      }
    }
    final len = part.lengthSync();
    if (len < z.size) {
      throw PackDownloadException('${z.name}: cut off at $len of ${z.size} bytes; it goes on from there next time', resumable: true);
    }
    if (!await matches(part, z)) {
      _reject(part, z);
      throw PackDownloadException("${z.name} does not match the app's data list (size or SHA-256). It was not installed; "
          'it is kept apart in ${rejected(z).path}');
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

/// Installs a set's zips into the data folder [base], all or nothing.
class PackInstaller {
  PackInstaller(this.base);
  final String base;

  String get stagingRoot => p.join(base, 'staging');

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

  /// Rolls back any install a crash left half done.
  Future<void> recover() async {
    final root = Directory(stagingRoot);
    if (!root.existsSync()) return;
    for (final d in root.listSync().whereType<Directory>()) {
      final journal = File(p.join(d.path, 'journal.json'));
      if (journal.existsSync()) {
        final plan = jsonDecode(journal.readAsStringSync()) as Map<String, Object?>;
        // A committed journal: every file is in place; only the record may be
        // missing (the next install of the set writes it).
        if (plan['committed'] != true) _rollback(d.path, plan);
      }
      d.deleteSync(recursive: true);
    }
    if (root.listSync().isEmpty) root.deleteSync();
  }

  /// Unpacks [zips] in order (later ones win) into staging, then moves the
  /// files into place, deletes [removes], and calls [record]. On any
  /// failure the data folder is left as it was.
  Future<void> install(String setId, List<File> zips, List<String> removes, Future<void> Function() record) async {
    await recover();
    _steps = 0;
    final stage = p.join(stagingRoot, setId);
    final newDir = Directory(p.join(stage, 'new'));
    for (final z in zips) {
      await DataManager.extractPack(z, newDir);
    }
    // `removes`: files the port deleted. A zip from the pin may still carry
    // one; it is not installed, and an installed copy is removed.
    final removed = {for (final r in removes) if (safeEntryPath(base, r) != null) r};
    final installs = <Map<String, Object?>>[];
    final newDirs = <String>{};
    for (final f in newDir.listSync(recursive: true).whereType<File>()) {
      final rel = p.posix.joinAll(p.split(p.relative(f.path, from: newDir.path)));
      if (removed.contains(rel)) continue;
      final target = _target(rel);
      installs.add({'path': rel, 'existed': File(target).existsSync()});
      for (var d = p.posix.dirname(rel); d != '.'; d = p.posix.dirname(d)) {
        if (!Directory(_target(d)).existsSync()) newDirs.add(d);
      }
    }
    installs.sort((a, b) => (a['path']! as String).compareTo(b['path']! as String));
    final gone = [for (final r in removed) if (File(_target(r)).existsSync()) r]..sort();
    final plan = <String, Object?>{'set': setId, 'installs': installs, 'removes': gone, 'newDirs': newDirs.toList()..sort()};
    final journal = File(p.join(stage, 'journal.json'));
    File('${journal.path}.tmp')
      ..writeAsStringSync(jsonEncode(plan), flush: true)
      ..renameSync(journal.path);
    try {
      for (final i in installs) {
        final rel = i['path']! as String;
        final target = File(_target(rel));
        if (i['existed'] == true) {
          _move(target, File(p.join(stage, 'backup', rel)));
          _step();
        }
        _move(File(p.join(newDir.path, rel)), target);
        _step();
      }
      for (final rel in gone) {
        _move(File(_target(rel)), File(p.join(stage, 'backup', rel)));
        _step();
      }
      _step();
      // Committed: from here a crash keeps the files (review N1).
      plan['committed'] = true;
      File('${journal.path}.tmp')
        ..writeAsStringSync(jsonEncode(plan), flush: true)
        ..renameSync(journal.path);
      await record(); // last: a set is recorded only once it is all in place
    } catch (_) {
      if (rollbackForTest) {
        _rollback(stage, plan);
        Directory(stage).deleteSync(recursive: true);
        _removeEmptyStaging();
      }
      rethrow;
    }
    journal.deleteSync(); // done: the install stands
    Directory(stage).deleteSync(recursive: true);
    _removeEmptyStaging();
  }

  String _target(String rel) => safeEntryPath(base, rel) ?? (throw StateError('Unsafe path $rel'));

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
      await PackInstaller((await DataManager.baseDir).path).recover();
    } catch (e) {
      // ignore: avoid_print
      print('PCGen: could not roll back an unfinished data install ($e)');
    }
  }

  /// The zips set [setId] installs, in order: its own, then those it needs.
  static List<PackZip> zipsFor(PackList list, String setId) {
    final set = list.sets.firstWhere((s) => s.id == setId, orElse: () => throw PackDownloadException('No data set $setId'));
    return [
      for (final n in set.needs) list.zip(n) ?? (throw PackDownloadException('The data list names $n but does not list it')),
    ];
  }

  /// Fetches and installs set [setId] of [list] from [source] into
  /// [DataManager.baseDir], and records it with the pin it came from.
  /// [keepCache] false deletes the verified zips after the install (the
  /// bundled flavor: they are in the app already).
  static Future<void> installSet(DataManager dm, PackList list, String setId, PackSource source,
      {void Function(double? progress, String status)? onProgress, bool keepCache = true}) =>
      exclusive(() => _installSet(dm, list, setId, source, onProgress: onProgress, keepCache: keepCache),
          onQueued: () => onProgress?.call(null, queuedStatus));

  /// The status shown while an install waits for another to finish.
  static const String queuedStatus = 'Queued';

  static Future<void> _tail = Future.value();
  static int _waiting = 0;

  /// Whether an install is running or waiting.
  static bool get busy => _waiting > 0;

  /// Runs [job] when every earlier one has finished: one install at a time
  /// (FP-192c review F1: sets share the system and additions downloads, and
  /// an install's recovery must not touch another's staging folder).
  static Future<T> exclusive<T>(Future<T> Function() job, {void Function()? onQueued}) async {
    final before = _tail;
    final done = Completer<void>();
    _tail = done.future;
    if (_waiting++ > 0) onQueued?.call();
    try {
      await before;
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
    await PackInstaller(base).install(setId, files, list.removes, () => dm.recordInstalled(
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
    onProgress?.call(1, set.name);
  }
}
