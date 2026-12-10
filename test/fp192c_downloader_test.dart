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

// FP-192c: the downloader. Fixture zips are served from a temp folder by a
// local HTTP server on 127.0.0.1 (never the internet), which can cut a
// download off, ignore Range, send wrong bytes, or be down. The data folder
// is a temp folder (DataManager.baseDirForTest).

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_pcgen/src/data_pack/pack_downloader.dart';
import 'package:flutter_pcgen/src/data_pack/pack_list.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_manager.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_packs_screen.dart';
import 'package:flutter_pcgen/src/gui2/startup/first_run_screen.dart';
import 'package:flutter_pcgen/src/gui2/startup/pack_metadata.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../tool/pack_data.dart' as pack_tool;
import 'data_packs_screen_test.dart' show pumpUntil;

Uint8List zipOf(Map<String, String> files) {
  final a = Archive();
  for (final e in files.entries) {
    final b = utf8.encode(e.value);
    a.addFile(ArchiveFile(e.key, b.length, b));
  }
  return Uint8List.fromList(ZipEncoder().encode(a));
}

PackZip zipEntry(String name, Uint8List bytes) =>
    PackZip(name: name, size: bytes.length, sha256: sha256.convert(bytes).toString(), files: 1);

/// The fixture: one set `s` needing system and the port additions.
final Map<String, Uint8List> served = {
  's.zip': zipOf({'data/gm/set/s.pcc': 'CAMPAIGN:S\n', 'data/gm/set/races.lst': 'Human\n', 'data/gm/set/old.lst': 'from set\n'}),
  'system.zip': zipOf({'system/gameModes/gm/miscinfo.lst': 'GAMEMODE:gm\n', 'system/settings.ini': 'x\n'}),
  'port-additions.zip': zipOf({'data/gm/set/races.lst': 'Human (port)\n', 'data/gm/set/extra.lst': 'extra\n'}),
};

PackList fixtureList() => PackList(
      pin: 'a' * 40,
      portCommit: 'b' * 40,
      zips: [for (final e in served.entries) zipEntry(e.key, e.value)],
      sets: const [
        PackSet(id: 's', name: 'Set S', gameMode: 'gm', source: 'data/gm/set', licence: 'OGL 1.0a', size: 0,
            needs: ['s.zip', 'system.zip', 'port-additions.zip'], folders: ['data/gm/set']),
      ],
      removes: const ['data/gm/set/gone.lst', 'data/gm/set/old.lst'], // old.lst: in s.zip, deleted by the port
    );

/// A local server for [served]. Switches: [cutAfter] bytes on the next
/// request, [ignoreRange], [tamper] (same size, other bytes), [extra] bytes.
class TestServer {
  late HttpServer server;
  int? cutAfter;
  bool ignoreRange = false, tamper = false, stall = false, wrongRange = false;
  int? truncate; // serve only this many bytes of each file
  String? redirectTo; // answer 302 to here
  int extra = 0;
  final List<String?> ranges = [];
  final List<String> asked = [];

  String get base => 'http://127.0.0.1:${server.port}/packs/';

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final name = req.uri.pathSegments.last;
      asked.add(name);
      var bytes = served[name];
      if (bytes == null) {
        req.response.statusCode = 404;
        await req.response.close();
        return;
      }
      final to = redirectTo;
      if (to != null) {
        req.response.statusCode = 302;
        req.response.headers.set('location', to);
        await req.response.close();
        return;
      }
      if (tamper) bytes = Uint8List.fromList(bytes.map((b) => b ^ 1).toList());
      final t = truncate;
      if (t != null) bytes = bytes.sublist(0, t);
      if (extra > 0) bytes = Uint8List.fromList([...bytes, ...List.filled(extra, 7)]);
      final range = req.headers.value('range');
      ranges.add(range);
      var from = 0;
      final m = RegExp(r'^bytes=(\d+)-$').firstMatch(range ?? '');
      if (m != null && !ignoreRange) {
        from = int.parse(m.group(1)!);
        if (from >= bytes.length) {
          req.response.statusCode = 416;
          await req.response.close();
          return;
        }
        req.response.statusCode = 206;
        if (wrongRange) from = 0; // says 206, but from byte 0
        req.response.headers.set('content-range', 'bytes $from-${bytes.length - 1}/${bytes.length}');
      }
      final body = bytes.sublist(from);
      req.response.contentLength = body.length;
      if (stall) {
        stall = false;
        req.response.add(body.sublist(0, 50));
        await req.response.flush();
        await Future<void>.delayed(const Duration(seconds: 20)); // longer than the test waits
        try {
          await req.response.close();
        } catch (_) {}
        return;
      }
      final cut = cutAfter;
      if (cut != null && cut < body.length) {
        cutAfter = null;
        final socket = await req.response.detachSocket();
        socket.add(body.sublist(0, cut));
        await socket.flush();
        socket.destroy();
        return;
      }
      req.response.add(body);
      await req.response.close();
    });
  }
}

/// Every file under [dir] with its SHA-256, and every folder.
Map<String, String> snapshot(Directory dir) => {
      if (dir.existsSync())
        for (final e in dir.listSync(recursive: true))
          p.relative(e.path, from: dir.path).replaceAll(r'\', '/'):
              e is File ? sha256.convert(e.readAsBytesSync()).toString() : 'dir',
    };

void main() {
  late Directory tmp, base;
  late TestServer srv;
  final list = fixtureList();

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('fp192c_');
    base = Directory(p.join(tmp.path, 'appdata'));
    DataManager.baseDirForTest = base.path;
    // The widget test binding answers every HttpClient with 400: these tests
    // talk to their own server on 127.0.0.1.
    HttpOverrides.global = null;
    srv = TestServer();
    await srv.start();
  });
  tearDown(() async {
    PackInstaller.failAfterStepsForTest = null;
    PackInstaller.rollbackForTest = true;
    DataManager.baseDirForTest = null;
    await srv.server.close(force: true);
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* released when the test process ends */}
  });

  String read(String rel) => File(p.join(base.path, rel)).readAsStringSync();
  bool has(String rel) => File(p.join(base.path, rel)).existsSync();
  Future<void> install([PackSource? source]) =>
      DataDownloads.installSet(DataManager(), list, 's', source ?? PackSource.parse(srv.base));

  group('the base address', () {
    test('https, a local folder or file://; http only on this computer', () {
      expect(PackSource.parse('https://example.org/packs/'), isA<HttpPackSource>());
      expect(PackSource.parse('http://127.0.0.1:8123/p'), isA<HttpPackSource>());
      expect(PackSource.parse('http://localhost:8123/p'), isA<HttpPackSource>());
      expect(PackSource.parse(Uri.directory(tmp.path).toString()), isA<FolderPackSource>());
      expect(PackSource.parse(tmp.path), isA<FolderPackSource>());
      expect(PackSource.parse(r'C:\packs'), isA<FolderPackSource>(), reason: 'a drive letter is not a scheme');
      for (final bad in ['http://example.org/packs/', 'http://192.168.1.2/p', 'ftp://example.org/p', '', '  ',
        'packs.example.com/pcgen', 'packs', r'.\packs']) { // review N4: no relative folder
        expect(() => PackSource.parse(bad), throwsA(isA<PackDownloadException>()), reason: bad);
      }
    });

    test('the setting is the one base address', () {
      final before = ConfigurationSettings.getDataBaseUrl();
      addTearDown(() => ConfigurationSettings.setDataBaseUrl(before));
      ConfigurationSettings.setDataBaseUrl('  https://example.org/p/ ');
      expect(ConfigurationSettings.getDataBaseUrl(), 'https://example.org/p/');
      expect(ConfigurationSettings.dataBaseUrl, 'fpDataBaseUrl');
    });
  });

  group('download and install', () {
    test('review F1: two installs at once run one after the other; both sets installed', () async {
      final tBytes = zipOf({'data/gm/t/t.pcc': 'CAMPAIGN:T\n'});
      served['t.zip'] = tBytes;
      addTearDown(() => served.remove('t.zip'));
      final two = PackList(
        pin: list.pin,
        portCommit: list.portCommit,
        zips: [...list.zips, zipEntry('t.zip', tBytes)],
        sets: [
          ...list.sets,
          const PackSet(id: 't', name: 'Set T', gameMode: 'gm', source: 'data/gm/t', licence: 'OGL 1.0a', size: 0,
              needs: ['t.zip', 'system.zip', 'port-additions.zip'], folders: ['data/gm/t']),
        ],
        removes: list.removes,
      );
      final source = PackSource.parse(srv.base);
      final status = <String>[];
      expect(DataDownloads.busy, isFalse);
      await Future.wait([
        DataDownloads.installSet(DataManager(), two, 'nope', source).then<void>((_) => fail('no such set'), onError: (Object _) {}),
        DataDownloads.installSet(DataManager(), two, 's', source),
        DataDownloads.installSet(DataManager(), two, 't', source, onProgress: (_, s) => status.add(s)),
      ]);
      expect(status.first, DataDownloads.queuedStatus, reason: 'the screen shows it queued');
      expect(read('data/gm/set/races.lst'), 'Human (port)\n');
      expect(read('data/gm/t/t.pcc'), 'CAMPAIGN:T\n');
      expect((await DataManager().getInstalledPacks()).map((x) => x.metadata.id).toSet(), {'s', 't'});
      expect(Directory(p.join(base.path, 'staging')).existsSync(), isFalse);
      expect(Directory(p.join(base.path, 'downloads', 'rejected')).existsSync(), isFalse, reason: 'no download spoilt another');
      expect(DataDownloads.busy, isFalse);
    });

    test('good: the set, system and the port additions over them; the pin recorded', () async {
      File(p.join(base.path, 'data/gm/set/gone.lst'))
        ..createSync(recursive: true)
        ..writeAsStringSync('removed by the port');
      await install();
      expect(read('data/gm/set/s.pcc'), 'CAMPAIGN:S\n');
      expect(read('data/gm/set/races.lst'), 'Human (port)\n', reason: 'the additions come last');
      expect(read('system/gameModes/gm/miscinfo.lst'), 'GAMEMODE:gm\n');
      expect(has('data/gm/set/gone.lst'), isFalse, reason: 'removes');
      expect(has('data/gm/set/old.lst'), isFalse, reason: 'a removed file a zip carries is not installed');
      expect(Directory(p.join(base.path, 'staging')).existsSync(), isFalse);
      final rec = (await DataManager().getInstalledPacks()).single;
      expect(rec.metadata.id, 's');
      expect(rec.pin, 'a' * 40);
      expect(rec.portCommit, 'b' * 40);
      expect(rec.zips, {for (final z in list.zips) z.name: z.sha256});
      expect(await DataManager().isDataReady(), isTrue);
      // The verified zips stay as a cache: a second install fetches nothing.
      final n = srv.ranges.length;
      await install();
      expect(srv.ranges.length, n);
      expect(Directory(p.join(base.path, 'downloads')).listSync().whereType<File>().map((f) => p.basename(f.path)).toSet(),
          {for (final z in list.zips) '${z.name}.${z.sha256.substring(0, 8)}'});
    });

    test('a local folder and file:// give the same install', () async {
      final folder = Directory(p.join(tmp.path, 'served'))..createSync();
      for (final e in served.entries) {
        File(p.join(folder.path, e.key)).writeAsBytesSync(e.value);
      }
      await install(PackSource.parse(folder.path));
      final a = snapshot(Directory(p.join(base.path, 'data')));
      base.deleteSync(recursive: true);
      await install(PackSource.parse(Uri.directory(folder.path).toString()));
      expect(snapshot(Directory(p.join(base.path, 'data'))), a);
      expect(read('data/gm/set/races.lst'), 'Human (port)\n');
    });

    test('bad hash: refused, kept apart (the newest only), never installed', () async {
      srv.tamper = true;
      await expectLater(install(), throwsA(isA<PackDownloadException>().having((e) => '$e', 'message', contains('s.zip'))));
      expect(Directory(p.join(base.path, 'data')).existsSync(), isFalse);
      expect(Directory(p.join(base.path, 'system')).existsSync(), isFalse);
      expect(await DataManager().getInstalledPacks(), isEmpty);
      final rejected = Directory(p.join(base.path, 'downloads', 'rejected'));
      expect(rejected.listSync().map((f) => p.basename(f.path)), ['s.zip']);
      await expectLater(install(), throwsA(isA<PackDownloadException>()));
      expect(rejected.listSync(), hasLength(1), reason: 'a bad server cannot fill the disk');
      srv.tamper = false;
      await install();
      expect(read('data/gm/set/races.lst'), 'Human (port)\n');
    });

    test('more bytes than listed: refused (the server says its size), not resumable', () async {
      srv.extra = 10;
      await expectLater(install(), throwsA(isA<PackDownloadException>()
          .having((e) => e.resumable, 'resumable', isFalse)
          .having((e) => '$e', 'message', contains("the app's data list says"))));
      expect(Directory(p.join(base.path, 'data')).existsSync(), isFalse);
    });

    test('cut off: the partial file is kept apart and the next try resumes it', () async {
      final s = list.zip('s.zip')!;
      srv.cutAfter = 100;
      await expectLater(install(), throwsA(isA<PackDownloadException>().having((e) => e.resumable, 'resumable', isTrue)));
      final part = File(p.join(base.path, 'downloads', 's.zip.${s.sha256.substring(0, 8)}.part'));
      expect(part.lengthSync(), 100);
      expect(Directory(p.join(base.path, 'data')).existsSync(), isFalse, reason: 'never installed');
      await install();
      expect(srv.ranges, contains('bytes=100-'), reason: 'resumed with a Range request');
      expect(part.existsSync(), isFalse);
      expect(read('data/gm/set/s.pcc'), 'CAMPAIGN:S\n');
    });

    test('a stalled server: the download stops after the idle time and resumes', () async {
      final s = list.zip('s.zip')!;
      srv.stall = true;
      final d = PackDownloader(PackSource.parse(srv.base), p.join(base.path, 'downloads'), idle: const Duration(milliseconds: 500));
      // The server holds on for 20 s: only the idle time stops the download.
      await expectLater(d.fetch(s).timeout(const Duration(seconds: 8)),
          throwsA(isA<PackDownloadException>().having((e) => e.resumable, 'resumable', isTrue)));
      final kept = d.partial(s).lengthSync(); // what arrived before the stall (buffering decides)
      expect(kept, lessThanOrEqualTo(50));
      expect(await PackDownloader.matches(await d.fetch(s), s), isTrue);
      expect(srv.ranges.last, kept > 0 ? 'bytes=$kept-' : null);
    });

    test('a source that ends early: kept, not rejected, and resumed', () async {
      final s = list.zip('s.zip')!;
      final folder = Directory(p.join(tmp.path, 'short'))..createSync();
      final f = File(p.join(folder.path, 's.zip'))..writeAsBytesSync(served['s.zip']!.sublist(0, 100));
      final d = PackDownloader(PackSource.parse(folder.path), p.join(base.path, 'downloads'));
      await expectLater(d.fetch(s), throwsA(isA<PackDownloadException>().having((e) => e.resumable, 'resumable', isTrue)));
      expect(d.partial(s).lengthSync(), 100);
      expect(d.rejected(s).existsSync(), isFalse);
      f.writeAsBytesSync(served['s.zip']!);
      expect(await PackDownloader.matches(await d.fetch(s), s), isTrue);
    });

    test('a 206 for another range than asked: refused, the partial file kept', () async {
      final s = list.zip('s.zip')!;
      srv.cutAfter = 100;
      final d = PackDownloader(PackSource.parse(srv.base), p.join(base.path, 'downloads'));
      await expectLater(d.fetch(s), throwsA(isA<PackDownloadException>()));
      srv.wrongRange = true;
      await expectLater(d.fetch(s), throwsA(isA<PackDownloadException>().having((e) => '$e', 'message', contains('another range'))));
      expect(d.partial(s).lengthSync(), 100);
      srv.wrongRange = false;
      expect(await PackDownloader.matches(await d.fetch(s), s), isTrue);
    });

    test('review N2: a server file shorter than the partial one (416) is refused, not looped', () async {
      final s = list.zip('s.zip')!;
      final d = PackDownloader(PackSource.parse(srv.base), p.join(base.path, 'downloads'));
      srv.cutAfter = 100;
      await expectLater(d.fetch(s), throwsA(isA<PackDownloadException>()));
      srv.truncate = 80;
      await expectLater(d.fetch(s), throwsA(isA<PackDownloadException>()
          .having((e) => e.resumable, 'resumable', isFalse)
          .having((e) => '$e', 'message', contains('shorter'))));
      expect(d.partial(s).existsSync(), isFalse, reason: 'kept apart, so the next try does not ask for byte 100 again');
      expect(d.rejected(s).lengthSync(), 100);
      await expectLater(d.fetch(s), throwsA(isA<PackDownloadException>().having((e) => e.resumable, 'resumable', isFalse)),
          reason: 'from 0, the size the server gives is refused at once');
      srv.truncate = null;
      expect(await PackDownloader.matches(await d.fetch(s), s), isTrue);
    });

    test('review F2: a server that never sends headers stops after the idle time', () async {
      final silent = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final held = <Socket>[];
      silent.listen(held.add); // accepts, never answers
      addTearDown(() async {
        for (final s in held) {
          s.destroy();
        }
        await silent.close();
      });
      final source = HttpPackSource(Uri.parse('http://127.0.0.1:${silent.port}/'), http.Client(), idle: const Duration(milliseconds: 500));
      final d = PackDownloader(source, p.join(base.path, 'downloads'));
      await expectLater(d.fetch(list.zip('s.zip')!).timeout(const Duration(seconds: 8)),
          throwsA(isA<PackDownloadException>().having((e) => e.resumable, 'resumable', isTrue).having((e) => '$e', 'message', contains('did not answer'))));
    });

    test('review N3: a redirect must keep to the address rule', () async {
      expect(HttpPackSource.redirectAllowed(Uri.parse('https://a.org/p/x'), Uri.parse('https://b.org/x')), isTrue);
      expect(HttpPackSource.redirectAllowed(Uri.parse('https://a.org/p/x'), Uri.parse('http://b.org/x')), isFalse);
      expect(HttpPackSource.redirectAllowed(Uri.parse('https://a.org/p/x'), Uri.parse('http://127.0.0.1/x')), isFalse,
          reason: 'never from https down to http');
      expect(HttpPackSource.redirectAllowed(Uri.parse('http://127.0.0.1/p'), Uri.parse('http://localhost/x')), isTrue);
      expect(HttpPackSource.redirectAllowed(Uri.parse('http://127.0.0.1/p'), Uri.parse('file:///c/x')), isFalse);
      srv.redirectTo = 'http://example.org/s.zip';
      await expectLater(install(), throwsA(isA<PackDownloadException>().having((e) => '$e', 'message', contains('not https'))));
      srv.redirectTo = null;
      await install();
    });

    test('a server that ignores Range: the download starts again', () async {
      srv.cutAfter = 100;
      await expectLater(install(), throwsA(isA<PackDownloadException>()));
      srv.ignoreRange = true;
      await install();
      expect(read('data/gm/set/s.pcc'), 'CAMPAIGN:S\n');
    });

    test('no network: a clear error, nothing written to the data', () async {
      final port = srv.server.port;
      await srv.server.close(force: true);
      final source = PackSource.parse('http://127.0.0.1:$port/packs/');
      await expectLater(DataDownloads.installSet(DataManager(), list, 's', source),
          throwsA(isA<PackDownloadException>().having((e) => '$e', 'message', contains('Cannot reach'))));
      expect(Directory(p.join(base.path, 'data')).existsSync(), isFalse);
      expect(Directory(p.join(base.path, 'system')).existsSync(), isFalse);
      await srv.start(); // for tearDown
    });
  });

  group('all or nothing', () {
    /// An older install: files the new one replaces, one it removes, one of
    /// the user's own it leaves.
    void older() {
      for (final e in {
        'data/gm/set/races.lst': 'Human (older)\n',
        'data/gm/set/gone.lst': 'removed by the port\n',
        'data/other/mine.lst': 'not in any set\n',
        'system/settings.ini': 'older\n',
      }.entries) {
        File(p.join(base.path, e.key))
          ..createSync(recursive: true)
          ..writeAsStringSync(e.value);
      }
    }

    /// The zips in the cache, so the steps count only the install.
    Future<void> fillCache() async {
      final d = PackDownloader(PackSource.parse(srv.base), p.join(base.path, 'downloads'));
      for (final z in list.zips) {
        await d.fetch(z);
      }
    }

    /// Back to the older install, keeping the cache.
    void reset() {
      for (final d in ['data', 'system', 'staging']) {
        final dir = Directory(p.join(base.path, d));
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      }
      final rec = File(p.join(base.path, 'installed_packs.json'));
      if (rec.existsSync()) rec.deleteSync();
      older();
    }

    test('a failure at every step leaves the data folder byte-identical', () async {
      await fillCache();
      var k = 0;
      for (;; k++) {
        reset();
        await DataManager().recordInstalled(const PackMetadata(id: 'older', name: 'Older', version: '1'));
        final before = snapshot(base);
        PackInstaller.failAfterStepsForTest = k;
        try {
          await install();
          break; // k is past the last step
        } on StateError {
          expect(snapshot(base), before, reason: 'failure after $k steps');
        }
      }
      expect(k, 10, reason: '5 files and (FP-192d) the set file list moved in, 2 replacing older ones (a move each to backup), 1 remove, the record');
      expect(read('data/gm/set/races.lst'), 'Human (port)\n');
      expect(read('data/other/mine.lst'), 'not in any set\n');
      expect(has('data/gm/set/gone.lst'), isFalse);
      expect((await DataManager().getInstalledPacks()).map((x) => x.metadata.id), ['older', 's']);
    });

    test('review N1: a crash after the record keeps the files and the record', () async {
      await fillCache();
      reset();
      PackInstaller.rollbackForTest = false;
      await expectLater(DataDownloads.installSet(_CrashAfterRecord(), list, 's', PackSource.parse(srv.base)), throwsStateError);
      PackInstaller.rollbackForTest = true;
      expect(File(p.join(base.path, 'staging', 's', 'journal.json')).existsSync(), isTrue, reason: 'left as by a crash');
      await DataDownloads.recoverAtStart();
      expect(read('data/gm/set/races.lst'), 'Human (port)\n', reason: 'committed: not rolled back');
      expect((await DataManager().getInstalledPacks()).map((x) => x.metadata.id), ['s']);
      expect(Directory(p.join(base.path, 'staging')).existsSync(), isFalse);
    });

    test('a crash at every step is rolled back at the next start', () async {
      await fillCache();
      for (var k = 0;; k++) {
        reset();
        final start = snapshot(base);
        PackInstaller.failAfterStepsForTest = k;
        PackInstaller.rollbackForTest = false;
        var crashed = false;
        try {
          await install();
        } on StateError {
          crashed = true;
        }
        PackInstaller.failAfterStepsForTest = null;
        PackInstaller.rollbackForTest = true;
        if (!crashed) break;
        expect(File(p.join(base.path, 'staging', 's', 'journal.json')).existsSync(), isTrue, reason: 'left as by a crash');
        await DataDownloads.recoverAtStart(); // what the app does at its next start
        expect(snapshot(base), start, reason: 'crash after $k steps');
      }
    });
  });

  group('the list the app carries', () {
    test('is an asset, built at the pin the app is tested with, and every set has its zips', () async {
      expect(File('pubspec.yaml').readAsStringSync(), contains('    - assets/data_packs/'));
      final l = PackList.decode(File(DataDownloads.listAsset).readAsStringSync());
      expect(l.pin, startsWith(pack_tool.defaultPin));
      expect(l.sets.map((s) => s.id), containsAll(['35e_rsrd', 'pf1_core']));
      for (final s in l.sets) {
        expect(DataDownloads.zipsFor(l, s.id).map((z) => z.name), s.needs);
      }
    });

    test('review N5: the carried list matches the port data at HEAD', () {
      final l = PackList.decode(File(DataDownloads.listAsset).readAsStringSync());
      final r = Process.runSync('git', ['diff', '--quiet', l.portCommit, 'HEAD', '--', 'data', 'system', 'outputsheets', 'preview']);
      expect(r.exitCode, 0,
          reason: 'The port data changed since ${l.portCommit}: rerun tool/pack_data.dart and copy its packs.json to '
              '${DataDownloads.listAsset} (docs/data-downloads.md)');
    });

    test('downloads are checked against it, not against a list from the server', () async {
      // The server also offers a packs.json naming the tampered bytes: unused.
      srv.tamper = true;
      final tampered = Uint8List.fromList(served['s.zip']!.map((b) => b ^ 1).toList());
      served['packs.json'] = Uint8List.fromList(utf8.encode(PackList(
              pin: list.pin, portCommit: list.portCommit, zips: [zipEntry('s.zip', tampered)], sets: list.sets)
          .encode()));
      addTearDown(() => served.remove('packs.json'));
      await expectLater(install(), throwsA(isA<PackDownloadException>()));
      expect(srv.asked, isNot(contains('packs.json')), reason: 'only zips are asked for');
      expect(await DataManager().getInstalledPacks(), isEmpty);
    });

    test('the pcglst-v1 catalogue and its links are gone; .pcglst files still install', () {
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
        final s = f.readAsStringSync();
        expect(s, isNot(contains('pcglst-v1')), reason: f.path);
        expect(s, isNot(contains('releases/download')), reason: f.path);
        expect(s, isNot(contains('CatalogueEntry')), reason: f.path);
      }
      expect(File('lib/src/gui2/startup/data_download_screen.dart').existsSync(), isFalse);
      expect(File('lib/src/gui2/startup/data_manager.dart').readAsStringSync(), contains('.pcglst'),
          reason: 'install from file keeps the format');
    });

    test('an installed_packs.json written before FP-192c still reads', () {
      final old = InstalledPack.fromJson({
        'metadata': {'id': 'srd35', 'name': '3.5e SRD', 'version': '1.0.0'},
        'installedAt': '2026-01-01T00:00:00.000',
      });
      expect(old.pin, isNull);
      expect(old.zips, isNull);
      expect(old.toJson().containsKey('pin'), isFalse);
    });
  });

  group('one path on desktop and mobile', () {
    late _Bundle bundle;
    late Directory folder;
    final before = ConfigurationSettings.getDataBaseUrl();
    final accepted = ConfigurationSettings.getInstance().getProperty(ConfigurationSettings.licenceAccepted);

    setUp(() {
      folder = Directory(p.join(tmp.path, 'served'))..createSync();
      for (final e in served.entries) {
        File(p.join(folder.path, e.key)).writeAsBytesSync(e.value);
      }
      bundle = _Bundle({
        DataDownloads.listAsset: utf8.encode(list.encode()),
        DataPacksScreen.oglAsset: File(DataPacksScreen.oglAsset).readAsBytesSync(), // FP-192d
      });
      DataPacksScreen.bundleForTest = bundle;
    });
    tearDown(() {
      DataPacksScreen.bundleForTest = null;
      FirstRunScreen.mobileForTest = null;
      ConfigurationSettings.setDataBaseUrl(before);
      ConfigurationSettings.getInstance().setProperty(ConfigurationSettings.licenceAccepted, accepted ?? '');
    });

    Future<void> pump(WidgetTester tester, Widget w) async {
      tester.view.physicalSize = const Size(1200, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(home: w));
      await pumpUntil(tester, () => find.byType(CircularProgressIndicator).evaluate().isEmpty);
    }

    testWidgets('no address: the sets are listed, Download is off, the file install stays', (tester) async {
      ConfigurationSettings.setDataBaseUrl('');
      await pump(tester, const DataPacksScreen());
      expect(find.textContaining('Not set'), findsOneWidget);
      // FP-192d: a set is chosen with its box, then "Download selected".
      expect(tester.widget<Checkbox>(find.byKey(const Key('choose_s'))).onChanged, isNull);
      expect(tester.widget<FilledButton>(find.byKey(const Key('download_selected'))).onPressed, isNull);
      expect(find.byKey(const Key('install_from_file')), findsOneWidget);
    });

    testWidgets('Download installs the set from the address and shows it installed', (tester) async {
      ConfigurationSettings.setDataBaseUrl(folder.path);
      await pump(tester, const DataPacksScreen());
      expect(find.textContaining('OGL 1.0a'), findsOneWidget);
      ConfigurationSettings.getInstance().setProperty(ConfigurationSettings.licenceAccepted, 's'); // FP-192d tests the licence
      await tester.tap(find.byKey(const Key('choose_s')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('download_selected')));
      final installed = find.descendant(of: find.byKey(const Key('pack_set_s')), matching: find.text('Installed'));
      for (var i = 0; i < 200 && installed.evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
      expect(find.descendant(of: find.byKey(const Key('pack_set_s')), matching: find.text('Installed')), findsOneWidget);
      expect(File(p.join(base.path, 'data/gm/set/races.lst')).readAsStringSync(), 'Human (port)\n');
    });

    testWidgets('the first-run screen offers the download on desktop and mobile; Java and folder only on desktop', (tester) async {
      FirstRunScreen.mobileForTest = false;
      await pump(tester, FirstRunScreen(onComplete: () {}));
      for (final k in ['firstRunDownload', 'firstRunFile', 'firstRunJava', 'firstRunFolder']) {
        expect(find.byKey(ValueKey(k)), findsOneWidget, reason: k);
      }
      FirstRunScreen.mobileForTest = true;
      await pump(tester, FirstRunScreen(key: UniqueKey(), onComplete: () {}));
      expect(find.byKey(const ValueKey('firstRunDownload')), findsOneWidget);
      expect(find.byKey(const ValueKey('firstRunFile')), findsOneWidget);
      expect(find.byKey(const ValueKey('firstRunJava')), findsNothing);
      expect(find.byKey(const ValueKey('firstRunFolder')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('firstRunDownload')));
      await pumpUntil(tester, () => find.byType(DataPacksScreen).evaluate().isNotEmpty);
      expect(find.byType(DataPacksScreen), findsOneWidget);
    });
  });
}

/// Writes the record, then fails as a crash would.
class _CrashAfterRecord extends DataManager {
  @override
  Future<void> recordInstalled(PackMetadata meta, {String? pin, String? portCommit, Map<String, String>? zips}) async {
    await super.recordInstalled(meta, pin: pin, portCommit: portCommit, zips: zips);
    throw StateError('crash after the record');
  }
}

class _Bundle extends CachingAssetBundle {
  _Bundle(this.files);
  final Map<String, List<int>> files;

  @override
  Future<ByteData> load(String key) async {
    final f = files[key];
    if (f == null) throw FlutterError('Unable to load asset: $key');
    return ByteData.sublistView(Uint8List.fromList(f));
  }
}
