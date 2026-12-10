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

// FP-192d: the data screen. Choosing sets, the licence before a first
// download, updates to a newer tested pin, removing a set, and "latest (not
// tested)" from a local stand-in for PCGen's GitHub (never the internet).
// The data folder is a temp folder (DataManager.baseDirForTest).

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_pcgen/src/data_pack/latest_data.dart';
import 'package:flutter_pcgen/src/data_pack/pack_downloader.dart';
import 'package:flutter_pcgen/src/data_pack/pack_list.dart';
import 'package:flutter_pcgen/src/data_pack/set_closure.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_manager.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_packs_screen.dart';
import 'package:flutter_pcgen/src/gui2/startup/pack_metadata.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../tool/pack_data.dart' as pack_tool;

Uint8List zipOf(Map<String, String> files) {
  final a = Archive();
  for (final e in files.entries) {
    final b = utf8.encode(e.value);
    a.addFile(ArchiveFile(e.key, b.length, b));
  }
  return Uint8List.fromList(ZipEncoder().encode(a));
}

PackZip entry(String name, Uint8List bytes) =>
    PackZip(name: name, size: bytes.length, sha256: sha256.convert(bytes).toString(), files: 1);

PackSet setOf(String id, String root) => PackSet(
    id: id, name: 'Set ${id.toUpperCase()}', gameMode: 'gm', source: root, licence: 'OGL 1.0a', size: 0,
    needs: ['$id.zip', 'system.zip', 'port-additions.zip'], folders: const []);

/// A tested list: zips for sets s and t, system and the additions.
({PackList list, Map<String, Uint8List> zips}) tested(String pin, Map<String, Map<String, String>> content) {
  final zips = {for (final e in content.entries) e.key: zipOf(e.value)};
  return (
    list: PackList(
      pin: pin,
      portCommit: 'c' * 40,
      zips: [for (final e in zips.entries) entry(e.key, e.value)],
      sets: [setOf('s', 'data/gm/s'), setOf('t', 'data/gm/t')],
    ),
    zips: zips,
  );
}

final v1 = tested('1' * 40, {
  's.zip': {'data/gm/s/s.pcc': 'CAMPAIGN:S\n', 'data/gm/s/a.lst': 'a1\n', 'data/gm/s/old.lst': 'dropped in v2\n'},
  't.zip': {'data/gm/t/t.pcc': 'CAMPAIGN:T\n'},
  'system.zip': {'system/gameModes/gm/miscinfo.lst': 'GM 1\n'},
  'port-additions.zip': {'data/gm/s/a.lst': 'a1 (port)\n', 'data/gm/t/fix.lst': 't fix\n', 'preview/gm.html.ftl': 'preview\n'},
});
final v2 = tested('2' * 40, {
  's.zip': {'data/gm/s/s.pcc': 'CAMPAIGN:S\n', 'data/gm/s/a.lst': 'a2\n', 'data/gm/s/new.lst': 'new in v2\n'},
  't.zip': {'data/gm/t/t.pcc': 'CAMPAIGN:T\n'},
  'system.zip': {'system/gameModes/gm/miscinfo.lst': 'GM 2\n'},
  'port-additions.zip': {'data/gm/s/a.lst': 'a2 (port)\n'},
});

/// Every file under [dir] with its SHA-256, and every folder.
Map<String, String> snapshot(Directory dir, {bool Function(String rel)? skip}) => {
      if (dir.existsSync())
        for (final e in dir.listSync(recursive: true))
          if (skip == null || !skip(p.relative(e.path, from: dir.path).replaceAll(r'\', '/')))
            p.relative(e.path, from: dir.path).replaceAll(r'\', '/'):
                e is File ? sha256.convert(e.readAsBytesSync()).toString() : 'dir',
    };

/// A local stand-in for PCGen's GitHub: the API (repository, commit, trees)
/// and raw files, from [files] at one commit.
class GitHubStandIn {
  GitHubStandIn(this.files);
  final Map<String, String> files;
  late HttpServer server;
  final String sha = 'f' * 40;
  bool truncate = false, rateLimited = false;
  String? badBlob;
  final List<String> asked = [];

  Uri get api => Uri.parse('http://127.0.0.1:${server.port}/api/');
  Uri get raw => Uri.parse('http://127.0.0.1:${server.port}/raw/');
  GitHubSource source() => GitHubSource(api: api, raw: raw);

  /// The tree entries directly in [folder] ('' for the root).
  List<Map<String, Object?>> _level(String folder) {
    final pre = folder.isEmpty ? '' : '$folder/';
    final out = <String, Map<String, Object?>>{};
    for (final f in files.keys.where((f) => f.startsWith(pre))) {
      final rest = f.substring(pre.length);
      final i = rest.indexOf('/');
      out[i < 0 ? rest : rest.substring(0, i)] = i < 0
          ? {'path': rest, 'type': 'blob', 'sha': gitBlobSha(utf8.encode(files[f]!)), 'size': utf8.encode(files[f]!).length}
          : {'path': rest.substring(0, i), 'type': 'tree', 'sha': 'tree:$pre${rest.substring(0, i)}'};
    }
    return out.values.toList();
  }

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final path = req.uri.path;
      asked.add(req.uri.toString());
      final res = req.response;
      Future<void> json(Object o) async {
        res.headers.contentType = ContentType.json;
        res.write(jsonEncode(o));
        await res.close();
      }

      if (path.startsWith('/api/') && rateLimited) {
        res.statusCode = 403;
        res.headers.set('x-ratelimit-remaining', '0');
        res.headers.set('x-ratelimit-reset', '${DateTime(2026, 12, 9, 15, 30).millisecondsSinceEpoch ~/ 1000}');
        await res.close();
        return;
      }
      if (path == '/api/repos/PCGen/pcgen') return json({'default_branch': 'main'});
      if (path == '/api/repos/PCGen/pcgen/commits/main') {
        return json({'sha': sha, 'commit': {'committer': {'date': '2026-11-30T10:00:00Z'}}});
      }
      if (path.startsWith('/api/repos/PCGen/pcgen/git/trees/')) {
        final id = Uri.decodeComponent(path.substring('/api/repos/PCGen/pcgen/git/trees/'.length));
        final folder = id == sha ? '' : id.substring('tree:'.length);
        final recursive = req.uri.queryParameters['recursive'] == '1';
        if (recursive && truncate && folder.split('/').length < 2) {
          return json({'sha': id, 'tree': _level(folder).take(1).toList(), 'truncated': true});
        }
        if (!recursive) return json({'sha': id, 'tree': _level(folder), 'truncated': false});
        final pre = folder.isEmpty ? '' : '$folder/';
        return json({
          'sha': id,
          'truncated': false,
          'tree': [
            for (final f in files.keys.where((f) => f.startsWith(pre)))
              {'path': f.substring(pre.length), 'type': 'blob', 'sha': gitBlobSha(utf8.encode(files[f]!)), 'size': files[f]!.length},
          ],
        });
      }
      if (path.startsWith('/raw/PCGen/pcgen/$sha/')) {
        final f = Uri.decodeComponent(path.substring('/raw/PCGen/pcgen/$sha/'.length));
        final text = files[f];
        if (text == null) {
          res.statusCode = 404;
          await res.close();
          return;
        }
        res.add(utf8.encode(f == badBlob ? '$text tampered' : text));
        await res.close();
        return;
      }
      res.statusCode = 404;
      await res.close();
    });
  }
}

/// PCGen at the "latest" commit: set s (whose .pcc names a file in
/// another folder), system, output sheets, and data no set takes.
final latestFiles = {
  'data/gm/s/s.pcc': 'CAMPAIGN:S\nRACE:@/gm/other/races.lst\n',
  'data/gm/s/a.lst': 'a latest\n',
  'data/gm/other/races.lst': 'Elf\n',
  'data/unrelated/u.lst': 'not in any set\n',
  'system/gameModes/gm/miscinfo.lst': 'GM latest\n',
  'outputsheets/d20/x.ftl': 'sheet\n',
  'code/Main.java': 'class Main {}\n',
};
const specS = SetSpec('s', 'Set S', 'gm', 'data/gm/s');

void main() {
  late Directory tmp, base, served;
  final settings = ConfigurationSettings.getInstance();
  final before = {
    for (final k in [ConfigurationSettings.dataBaseUrl, ConfigurationSettings.dataChannel, ConfigurationSettings.licenceAccepted,
      ConfigurationSettings.javaInstallPath])
      k: settings.getProperty(k),
  };

  void serve(Map<String, Uint8List> zips) {
    for (final e in zips.entries) {
      File(p.join(served.path, e.key)).writeAsBytesSync(e.value);
    }
  }

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('fp192d_');
    base = Directory(p.join(tmp.path, 'appdata'));
    served = Directory(p.join(tmp.path, 'served'))..createSync();
    DataManager.baseDirForTest = base.path;
    HttpOverrides.global = null; // the stand-in servers are real, on 127.0.0.1
  });
  tearDown(() {
    DataManager.baseDirForTest = null;
    GitHubSource.forTest = null;
    DataPacksScreen.bundleForTest = null;
    PackInstaller.failAfterStepsForTest = null;
    for (final e in before.entries) {
      settings.setProperty(e.key, e.value ?? '');
    }
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* released when the test process ends */}
  });

  String read(String rel) => File(p.join(base.path, rel)).readAsStringSync();
  bool has(String rel) => File(p.join(base.path, rel)).existsSync();
  Future<void> install(({PackList list, Map<String, Uint8List> zips}) v, String id) async {
    serve(v.zips);
    await DataDownloads.installSet(DataManager(), v.list, id, FolderPackSource(served.path));
  }

  group('criterion 2: a newer tested pin is offered, and the update replaces the set', () {
    test('updateAvailable compares the carried list with the installed record', () async {
      await install(v1, 's');
      final rec = (await DataManager().getInstalledPacks()).single;
      expect(DataDownloads.updateAvailable(v1.list, rec), isFalse);
      expect(DataDownloads.updateAvailable(v2.list, rec), isTrue, reason: 'a newer pin');
      final additionsOnly = PackList(pin: v1.list.pin, portCommit: v1.list.portCommit, sets: v1.list.sets, zips: [
        for (final z in v1.list.zips) z.name == 'port-additions.zip' ? entry(z.name, zipOf({'x': 'y'})) : z,
      ]);
      expect(DataDownloads.updateAvailable(additionsOnly, rec), isTrue, reason: 'same pin, new port additions');
      final fromFile = InstalledPackFor.file('s');
      expect(DataDownloads.updateAvailable(v2.list, fromFile), isNull, reason: 'installed from a file');
    });

    test('the update drops files the newer version does not have; a user file stays', () async {
      await install(v1, 's');
      File(p.join(base.path, 'data/gm/s/mine.lst')).writeAsStringSync('my own\n');
      final oldCache = File(p.join(base.path, 'downloads', 's.zip.${v1.list.zip('s.zip')!.sha256.substring(0, 8)}'));
      expect(oldCache.existsSync(), isTrue);
      await install(v2, 's');
      expect(read('data/gm/s/a.lst'), 'a2 (port)\n');
      expect(read('data/gm/s/new.lst'), 'new in v2\n');
      expect(has('data/gm/s/old.lst'), isFalse, reason: 'v1 had it, v2 does not');
      expect(read('data/gm/s/mine.lst'), 'my own\n', reason: 'not in any list');
      expect(read('system/gameModes/gm/miscinfo.lst'), 'GM 2\n');
      expect((await DataManager().getInstalledPacks()).single.pin, '2' * 40);
      expect(oldCache.existsSync(), isFalse, reason: "192c review N6: the older pin's cached zips go");
    });
  });

  test("192d review N1: a set's own zip installs every file it carries, also outside its folders", () async {
    final own = zipOf({'data/gm/s/s.pcc': 'CAMPAIGN:S\n', 'data/publisher_logos/pub.png': 'logo', 'data/gm/OGL.txt': 'ogl'});
    final shared = zipOf({'data/publisher_logos/other.png': 'not for s', 'system/x.lst': 'x'});
    final list = PackList(pin: '1' * 40, portCommit: 'c' * 40, zips: [entry('s.zip', own), entry('port-additions.zip', shared)], sets: [
      const PackSet(id: 's', name: 'S', gameMode: 'gm', source: 'data/gm/s', licence: 'OGL 1.0a', size: 0,
          needs: ['s.zip', 'port-additions.zip'], folders: []),
    ]);
    serve({'s.zip': own, 'port-additions.zip': shared});
    await DataDownloads.installSet(DataManager(), list, 's', FolderPackSource(served.path));
    expect(read('data/publisher_logos/pub.png'), 'logo', reason: "the set's own zip, whole");
    expect(read('data/gm/OGL.txt'), 'ogl');
    expect(has('data/publisher_logos/other.png'), isFalse, reason: 'a shared zip is filtered to the set');
    expect(read('system/x.lst'), 'x');
  });

  test("found in the app run: installing a set does not bring in another set's data from the shared additions", () async {
    await install(v1, 's');
    expect(has('data/gm/s/a.lst'), isTrue);
    expect(has('data/gm/t/fix.lst'), isFalse, reason: 'no t files without t');
    expect(has('preview/gm.html.ftl'), isTrue, reason: 'outside data/: every set takes it');
  });

  group('criterion 1: removing a set', () {
    test('only its own listed files go; shared files stay until the last set; user files stay', () async {
      await install(v1, 's');
      await install(v1, 't');
      File(p.join(base.path, 'data/gm/s/mine.lst')).writeAsStringSync('my own\n');
      expect(has('data/gm/t/fix.lst'), isTrue, reason: "t's fix, from the shared additions");
      expect(jsonDecode(File(p.join(base.path, 'installed_files', 's.json')).readAsStringSync()), isNot(contains('data/gm/t/fix.lst')),
          reason: "s does not take t's data files from the shared additions");
      expect(jsonDecode(File(p.join(base.path, 'installed_files', 's.json')).readAsStringSync()), contains('preview/gm.html.ftl'));
      await DataDownloads.removeSet(DataManager(), 's', list: v1.list);
      expect(has('data/gm/s/s.pcc'), isFalse);
      expect(has('data/gm/s/a.lst'), isFalse);
      expect(read('data/gm/s/mine.lst'), 'my own\n', reason: 'a file the user put in the set folder');
      expect(read('data/gm/t/t.pcc'), 'CAMPAIGN:T\n');
      expect(read('system/gameModes/gm/miscinfo.lst'), 'GM 1\n', reason: 't still uses system');
      expect((await DataManager().getInstalledPacks()).map((r) => r.metadata.id), ['t']);
      expect(File(p.join(base.path, 'downloads', 's.zip.${v1.list.zip('s.zip')!.sha256.substring(0, 8)}')).existsSync(), isFalse);
      await DataDownloads.removeSet(DataManager(), 't', list: v1.list);
      expect(has('system/gameModes/gm/miscinfo.lst'), isFalse, reason: 'the last set took system with it');
      expect(Directory(p.join(base.path, 'data/gm/t')).existsSync(), isFalse, reason: 'empty folders go');
      expect(read('data/gm/s/mine.lst'), 'my own\n');
      expect(await DataManager().getInstalledPacks(), isEmpty);
    });

    test('a failure at every step of a removal leaves the folder byte-identical', () async {
      await install(v1, 's');
      await install(v1, 't');
      for (var k = 0;; k++) {
        final start = snapshot(base);
        PackInstaller.failAfterStepsForTest = k;
        try {
          await DataDownloads.removeSet(DataManager(), 's');
          break;
        } on StateError {
          expect(snapshot(base), start, reason: 'failure after $k steps');
        } finally {
          PackInstaller.failAfterStepsForTest = null;
        }
      }
      expect(has('data/gm/s/s.pcc'), isFalse);
    });
  });

  group('192c review N7 and N8', () {
    test("N7: the queued status is the bundle's text, not code English", () {
      final en = jsonDecode(File('assets/lang/port/en.json').readAsStringSync()) as Map<String, Object?>;
      expect(DataDownloads.queuedStatus, en['fp_packsQueued']);
      expect(File('lib/src/data_pack/pack_downloader.dart').readAsStringSync(), isNot(contains("'Queued'")));
    });

    test('N8: install from a file waits in the one install queue', () async {
      final pack = File(p.join(tmp.path, 'mine.pcglst'))
        ..writeAsBytesSync(zipOf({
          'pack.json': jsonEncode({'id': 'mine', 'name': 'Mine', 'version': '1', 'gameMode': 'gm'}),
          'data/gm/mine/mine.pcc': 'CAMPAIGN:Mine\n',
        }));
      final release = Completer<void>();
      final holding = DataDownloads.exclusive(() => release.future); // an install running
      addTearDown(() async {
        if (!release.isCompleted) release.complete(); // a failure here must not hold the queue
        await holding;
      });
      final status = <String>[];
      var done = false;
      final file = DataManager().installFromFile(pack.path, onProgress: (_, s) => status.add(s)).then((_) => done = true);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(status, [DataDownloads.queuedStatus], reason: 'queued, not run beside the other install');
      expect(done, isFalse);
      expect(has('data/gm/mine/mine.pcc'), isFalse);
      release.complete();
      await holding;
      await file;
      expect(has('data/gm/mine/mine.pcc'), isTrue);
      expect(DataDownloads.busy, isFalse);
    });
  });

  group('criterion 4: the licence', () {
    test("the app's OGL text is byte-equal to PCGen's at the pin, and listed as an asset", () {
      final r = Process.runSync('git', ['-C', p.join('..', 'pcgen-java'), 'show', '${pack_tool.defaultPin}:system/opengaminglicense.10a.txt'],
          stdoutEncoding: null);
      expect(r.exitCode, 0, reason: '${r.stderr}');
      expect(File(DataPacksScreen.oglAsset).readAsBytesSync(), r.stdout as List<int>);
      expect(File('pubspec.yaml').readAsStringSync(), contains('    - assets/licences/'));
      expect(File('.gitattributes').readAsStringSync(), contains('assets/licences/ogl_1.0a.txt -text'),
          reason: 'no line-ending change on any checkout');
    });
  });

  group('criterion 3: latest (not tested), from a local stand-in', () {
    late GitHubStandIn gh;
    setUp(() async {
      gh = GitHubStandIn(latestFiles);
      await gh.start();
    });
    tearDown(() => gh.server.close(force: true));

    test('the blob hash is git\'s', () {
      final f = File(p.join(tmp.path, 'blob.txt'))..writeAsStringSync('Elf\n');
      final r = Process.runSync('git', ['hash-object', '--no-filters', f.path]);
      expect(gitBlobSha(f.readAsBytesSync()), (r.stdout as String).trim());
    });

    test('the default branch is read (not "master"); the commit and its date', () async {
      final c = await gh.source().resolve();
      expect(c.branch, 'main');
      expect(c.sha, gh.sha);
      expect(c.day, '2026-11-30');
    });

    test('builds the set by the pack rules into <appData>/latest only; 3 API calls', () async {
      await install(v1, 's');
      final tested = snapshot(base);
      final src = gh.source();
      final c = await src.resolve();
      final n = await LatestData.install(src, c, [specS]);
      expect(src.apiCalls, 3, reason: 'repository, commit, tree');
      final latest = Directory(p.join(base.path, DataManager.latestFolder));
      String l(String rel) => File(p.join(latest.path, rel)).readAsStringSync();
      expect(l('data/gm/s/a.lst'), 'a latest\n');
      expect(l('data/gm/other/races.lst'), 'Elf\n', reason: 'named by the .pcc: the closure');
      expect(l('system/gameModes/gm/miscinfo.lst'), 'GM latest\n');
      expect(l('outputsheets/d20/x.ftl'), 'sheet\n');
      expect(File(p.join(latest.path, 'data/unrelated/u.lst')).existsSync(), isFalse);
      expect(File(p.join(latest.path, 'code/Main.java')).existsSync(), isFalse);
      expect(n, 5);
      expect(snapshot(base, skip: (r) => r == DataManager.latestFolder || r.startsWith('${DataManager.latestFolder}/')), tested,
          reason: 'nothing outside <appData>/latest is written');
      expect(ConfigurationSettings.usesLatest(), isFalse, reason: 'not used until switched');
      expect((await DataDownloads.appList(_Bundle.list(v1.list))).pin, v1.list.pin);
      expect(await LatestData.installedCommit(), gh.sha);
      expect((await DataManager(latest: true).getInstalledPacks()).single.metadata.description, contains('Not tested'));
    });

    test('a truncated tree is walked folder by folder, within the hourly limit', () async {
      gh.truncate = true;
      final src = gh.source();
      await LatestData.install(src, await src.resolve(), [specS]);
      expect(File(p.join(base.path, 'latest', 'data/gm/other/races.lst')).existsSync(), isTrue);
      expect(src.apiCalls, lessThan(60));
      expect(src.apiCalls, greaterThan(3));
    });

    test('a walk that would use up the hourly limit stops with a clear message', () async {
      gh.truncate = true;
      GitHubSource.maxApiCalls = 4;
      addTearDown(() => GitHubSource.maxApiCalls = 40);
      final src = gh.source();
      await expectLater(LatestData.install(src, await src.resolve(), [specS]),
          throwsA(isA<PackDownloadException>().having((e) => '$e', 'message', contains('too large to read'))));
      expect(src.apiCalls, 4);
      expect(Directory(p.join(base.path, 'latest', 'data')).existsSync(), isFalse);
    });

    test('the hourly limit: a clear message, nothing written', () async {
      gh.rateLimited = true;
      await expectLater(gh.source().resolve(),
          throwsA(isA<PackDownloadException>().having((e) => '$e', 'message', allOf(contains('60 requests an hour'), contains('15:30')))));
      expect(base.existsSync() && Directory(p.join(base.path, 'latest')).existsSync(), isFalse);
    });

    test('a file that does not match the tree: nothing installed', () async {
      gh.badBlob = 'data/gm/other/races.lst';
      final src = gh.source();
      await expectLater(LatestData.install(src, await src.resolve(), [specS]), throwsA(isA<PackDownloadException>()));
      final latest = Directory(p.join(base.path, 'latest'));
      expect(Directory(p.join(latest.path, 'data')).existsSync(), isFalse);
      expect(Directory(p.join(latest.path, 'staging')).existsSync(), isFalse);
    });

    test('the write guard: never into a read-only Java install', () async {
      final java = Directory(p.join(tmp.path, 'java'));
      for (final f in ['system/gameModes', 'data']) {
        Directory(p.join(java.path, f)).createSync(recursive: true);
      }
      settings.setProperty(ConfigurationSettings.javaInstallPath, java.path);
      DataManager.baseDirForTest = p.join(java.path, 'data', 'appdata'); // inside the read-only install
      final src = gh.source();
      await expectLater(LatestData.install(src, await src.resolve(), [specS]), throwsA(isA<FileSystemException>()));
      expect(Directory(p.join(java.path, 'data', 'appdata', 'latest')).existsSync(), isFalse, reason: 'not even the folder');
    });

    test('use it, and back to the tested version: the tested data is never touched', () async {
      await install(v1, 's');
      final tested = snapshot(base);
      final src = gh.source();
      await LatestData.install(src, await src.resolve(), [specS]);
      expect((await DataManager.activeDir).path, base.path);
      ConfigurationSettings.setUseLatest(true);
      expect((await DataManager.activeDir).path, p.join(base.path, 'latest'));
      await DataManager().configurePackRoot();
      expect(ConfigurationSettings.packRoot, p.join(base.path, 'latest'));
      ConfigurationSettings.setUseLatest(false);
      await DataManager().configurePackRoot();
      expect(ConfigurationSettings.packRoot, base.path);
      expect(snapshot(base, skip: (r) => r == 'latest' || r.startsWith('latest/')), tested);
      await LatestData.remove();
      expect(Directory(p.join(base.path, 'latest', 'data')).existsSync(), isFalse);
      expect(snapshot(base, skip: (r) => r == 'latest' || r.startsWith('latest/')), tested);
      expect(await LatestData.installedCommit(), isNull);
    });
  });

  group('the screen', () {
    late GitHubStandIn gh;
    setUp(() async {
      gh = GitHubStandIn(latestFiles);
      await gh.start();
      GitHubSource.forTest = gh.source;
      serve(v1.zips);
      ConfigurationSettings.setDataBaseUrl(served.path);
      settings.setProperty(ConfigurationSettings.licenceAccepted, '');
      ConfigurationSettings.setUseLatest(false);
      DataPacksScreen.bundleForTest = _Bundle.list(v1.list);
    });
    tearDown(() => gh.server.close(force: true));

    Future<void> pump(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: DataPacksScreen()));
      await settle(tester, () => find.byType(CircularProgressIndicator).evaluate().isEmpty);
    }

    testWidgets('choose two sets; the licence before each first download; Cancel skips', (tester) async {
      await pump(tester);
      expect(find.textContaining('data/gm/s'), findsOneWidget, reason: 'the source');
      expect(find.textContaining('OGL 1.0a'), findsNWidgets(2), reason: 'the licence');
      await tester.tap(find.byKey(const Key('choose_s')));
      await tester.tap(find.byKey(const Key('choose_t')));
      await tester.pump();
      expect(find.text('Download selected (2)'), findsOneWidget);
      await tester.tap(find.byKey(const Key('download_selected')));
      await settle(tester, () => find.byKey(const ValueKey('licenseDialog')).evaluate().isNotEmpty);
      expect(find.textContaining('OPEN GAME LICENSE Version 1.0a'), findsOneWidget, reason: "the OGL text, before the download");
      // FP-209: the carried OGL is HTML-marked; it is rendered, no tag shows.
      for (final tag in ['<html>', '<br>', '<b>', '</b>']) {
        expect(find.textContaining(tag), findsNothing, reason: tag);
      }
      expect(find.textContaining('Set S is published under: OGL 1.0a'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('licenseAccept')));
      await settle(tester, () => find.textContaining('Set T is published').evaluate().isNotEmpty);
      await tester.tap(find.text('Cancel'));
      await settle(tester, () => find.descendant(of: find.byKey(const Key('pack_set_s')), matching: find.byKey(const Key('remove_s'))).evaluate().isNotEmpty);
      expect(File(p.join(base.path, 'data/gm/s/s.pcc')).existsSync(), isTrue);
      expect(File(p.join(base.path, 'data/gm/t/t.pcc')).existsSync(), isFalse, reason: 'its licence was not accepted');
      expect(ConfigurationSettings.licencesAccepted(), {'s'});
      // Accepted once: not asked again.
      await tester.tap(find.byKey(const Key('choose_t')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('download_selected')));
      await settle(tester, () => find.byKey(const ValueKey('licenseDialog')).evaluate().isNotEmpty);
      await tester.tap(find.byKey(const ValueKey('licenseAccept')));
      await settle(tester, () => File(p.join(base.path, 'data/gm/t/t.pcc')).existsSync() && find.byKey(const Key('remove_t')).evaluate().isNotEmpty);
      expect(ConfigurationSettings.licencesAccepted(), {'s', 't'});
    });

    testWidgets('192c ac-check finding 1: Install from a file is off while an install runs', (tester) async {
      await pump(tester);
      expect(tester.widget<ListTile>(find.byKey(const Key('install_from_file'))).enabled, isTrue);
      // The queue is held in real time (runAsync): a future made in the
      // test's fake time would never finish from real time.
      final release = Completer<void>();
      late Future<void> holding;
      await tester.runAsync(() async {
        holding = DataDownloads.exclusive(() => release.future); // not returned: that would wait for it
      });
      Future<void> free() async => tester.runAsync(() async {
            if (!release.isCompleted) release.complete();
            await holding;
          });
      // Released in the test body even when an expect fails (runAsync in a
      // tear-down after a failure does not run).
      bool? enabled;
      try {
        expect(DataDownloads.busy, isTrue);
        await tester.pumpWidget(const MaterialApp(home: DataPacksScreen(key: ValueKey('again'))));
        await settle(tester, () => find.byType(CircularProgressIndicator).evaluate().isEmpty);
        enabled = tester.widget<ListTile>(find.byKey(const Key('install_from_file'))).enabled;
      } finally {
        await free();
      }
      expect(enabled, isFalse);
      expect(DataDownloads.busy, isFalse);
    });

    testWidgets('Update when the app carries a newer tested pin; Remove asks first', (tester) async {
      await tester.runAsync(() => install(v1, 's'));
      serve(v2.zips);
      DataPacksScreen.bundleForTest = _Bundle.list(v2.list);
      await pump(tester);
      expect(find.byKey(const Key('update_s')), findsOneWidget);
      expect(find.textContaining('commit 2222222222; installed: 1111111111'), findsOneWidget);
      await tester.tap(find.byKey(const Key('update_s')));
      await settle(tester, () => find.byKey(const Key('update_s')).evaluate().isEmpty && find.byKey(const Key('remove_s')).evaluate().isNotEmpty);
      expect(File(p.join(base.path, 'data/gm/s/new.lst')).existsSync(), isTrue);
      await tester.tap(find.byKey(const Key('remove_s')));
      await tester.pumpAndSettle();
      expect(find.textContaining('with any changes you made to them'), findsOneWidget);
      expect(find.textContaining('Files you added yourself stay'), findsOneWidget);
      await tester.tap(find.byKey(const Key('remove_confirm')));
      await settle(tester, () => find.byKey(const Key('choose_s')).evaluate().isNotEmpty);
      expect(File(p.join(base.path, 'data/gm/s/s.pcc')).existsSync(), isFalse);
    });

    testWidgets('Advanced: the warning names the commit, its date and the tested pin; use it; back', (tester) async {
      await tester.runAsync(() => install(v1, 's'));
      await pump(tester);
      await tester.tap(find.byKey(const Key('advanced')));
      await tester.pumpAndSettle();
      expect(find.text('In use: the tested data (commit 1111111111)'), findsOneWidget);
      await tester.tap(find.byKey(const Key('latest_download')));
      await settle(tester, () => find.byKey(const Key('latest_warning')).evaluate().isNotEmpty);
      expect(find.textContaining('branch main, commit ffffffffff, 2026-11-30'), findsOneWidget);
      expect(find.textContaining('tested only with commit 1111111111'), findsOneWidget);
      expect(find.textContaining('fixes to the data are not applied'), findsOneWidget);
      await tester.tap(find.byKey(const Key('latest_confirm')));
      await settle(tester, () => find.byKey(const Key('latest_use')).evaluate().isNotEmpty);
      await tester.tap(find.byKey(const Key('latest_use')));
      await settle(tester, () => find.byKey(const Key('latest_back')).evaluate().isNotEmpty);
      expect(find.text('In use: PCGen\'s latest data (commit ffffffffff), not tested'), findsOneWidget);
      expect(ConfigurationSettings.usesLatest(), isTrue);
      await tester.tap(find.byKey(const Key('latest_back')));
      await settle(tester, () => find.byKey(const Key('latest_use')).evaluate().isNotEmpty);
      expect(ConfigurationSettings.usesLatest(), isFalse);
      expect(find.text('In use: the tested data (commit 1111111111)'), findsOneWidget);
    });
  });
}

/// Lets real file and network work run until [done], pumping frames.
Future<void> settle(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 300 && !done(); i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
  }
  await tester.pump();
}

/// A record installed from a file (no pin).
class InstalledPackFor {
  static InstalledPack file(String id) => InstalledPack.fromJson({
        'metadata': {'id': id, 'name': id, 'version': '1'},
        'installedAt': '2026-01-01T00:00:00.000',
      });
}

class _Bundle extends CachingAssetBundle {
  _Bundle(this.files);
  _Bundle.list(PackList list)
      : files = {
          DataDownloads.listAsset: utf8.encode(list.encode()),
          DataPacksScreen.oglAsset: File(DataPacksScreen.oglAsset).readAsBytesSync(),
        };
  final Map<String, List<int>> files;

  @override
  Future<ByteData> load(String key) async {
    final f = files[key];
    if (f == null) throw FlutterError('Unable to load asset: $key');
    return ByteData.sublistView(Uint8List.fromList(f));
  }
}
