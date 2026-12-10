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

// FP-192f: development keeps data/ and system/; release builds carry no
// PCGen data; the Android "bundled" flavor (off by default) carries the
// packs and installs them on the first start (FP-192 D6, D8).

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_pcgen/src/data_pack/bundled_packs.dart';
import 'package:flutter_pcgen/src/data_pack/pack_downloader.dart';
import 'package:flutter_pcgen/src/data_pack/pack_list.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_manager.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../tool/check_release_files.dart' show listBuild;
import '../tool/pack/stable_zip.dart';
import '../tool/release/release_files.dart';
import 'support/data_root.dart';

/// An asset bundle holding [files] (keys as in the app).
class _Bundle extends CachingAssetBundle {
  _Bundle(this.files);
  final Map<String, Uint8List> files;
  final loaded = <String>[];

  @override
  Future<ByteData> load(String key) async {
    final f = files[key];
    if (f == null) throw FlutterError('Unable to load asset: "$key".');
    loaded.add(key);
    return ByteData.sublistView(f);
  }
}

Uint8List zipOf(Map<String, String> files) {
  final z = StableZip(DateTime.utc(2025));
  files.forEach((k, v) => z.add(k, Uint8List.fromList(utf8.encode(v))));
  return z.encode();
}

PackZip entry(String name, Uint8List bytes, int files) =>
    PackZip(name: name, size: bytes.length, sha256: sha256.convert(bytes).toString(), files: files);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('1. development and tests find the data as now', () {
    // FP-215: by design, this pins the repository's own data/ and system/
    // (FP-192f's rule). David's D6 removes them, which ends the rule; the
    // test is then skipped, not failed. The lookup itself (a working folder
    // with the data is what development finds) is pinned on temp folders by
    // fp192a_data_folders_test.dart, group 5.
    final repoHasData = Directory('data').existsSync() && Directory('system/gameModes').existsSync();
    test('data/ and system/ stay in the repository and are what the lookup finds', () {
      // FP-195: without FP_PCGEN_ROOT (a run may set it).
      ConfigurationSettings.environmentForTest = const {};
      addTearDown(() => ConfigurationSettings.environmentForTest = null);
      expect(repoHasData, isTrue);
      expect(p.equals(ConfigurationSettings.getPccFilesDir(), p.join(Directory.current.path, 'data')), isTrue);
    }, skip: repoHasData ? false : 'by design: the repository no longer carries data/ and system/ (D6)');
  });

  group('2. release builds carry no PCGen data', () {
    const windows = [
      'flutter_pcgen.exe', 'flutter_windows.dll', 'data/icudtl.dat', 'data/app.so',
      'data/flutter_assets/AssetManifest.bin', 'data/flutter_assets/assets/lang/en.json',
      'data/flutter_assets/assets/images/pcgen_logo.png',
    ];
    const apk = ['classes.dex', 'lib/arm64-v8a/libapp.so', 'assets/flutter_assets/assets/lang/en.json', 'AndroidManifest.xml'];
    const mac = ['Contents/MacOS/flutter_pcgen', 'Contents/Frameworks/App.framework/Resources/flutter_assets/assets/lang/en.json'];

    test("Flutter's own files pass on every platform", () {
      expect(pcgenDataIn(windows), isEmpty);
      // Not PCGen folders: deeper than an asset root, or a file named so.
      expect(pcgenDataIn(['data/flutter_assets/assets/images/system/icon.png', 'data/flutter_assets/system', 'lib/system.so']), isEmpty);
      expect(pcgenDataIn(apk), isEmpty);
      expect(pcgenDataIn(mac), isEmpty);
    });

    test('any PCGen data is caught', () {
      const bad = [
        'data/35e/wizards_of_the_coast/rsrd/rsrd_races.lst', // a desktop data folder
        r'data\35e\readme.txt', // Windows separators, a non-lst file under data/
        'data/flutter_assets/system/gameModes/35e/miscinfo.lst', // data as Flutter assets
        'assets/flutter_assets/data/x.pcc',
        'Contents/Resources/outputsheets/d20/base.xml', // output sheets
        'preview/35e_info.html.ftl',
        // FP-192f review F1: PCGen folders, whatever the file type
        'assets/flutter_assets/preview/d20/fantasy/preview.htm',
        'data/flutter_assets/system/opengaminglicense.10a.txt',
        'data/flutter_assets/outputsheets/d20/fantasy/htmlxml/csheet.css',
        'assets/flutter_assets/data/35e/logo.png',
        'system/bio/names/human.nam', // desktop top
        'Contents/Resources/preview/style.css', // macOS app resources
        'Contents/Frameworks/App.framework/Resources/flutter_assets/system/x.properties',
        'data/flutter_assets/assets/bundled_packs/packs.json', // the bundled flavor's folder
        'assets/flutter_assets/assets/bundled_packs/35e_rsrd.zip',
      ];
      expect(pcgenDataIn([...windows, ...bad]), (bad.map((b) => b.replaceAll(r'\', '/')).toList()..sort()));
    });

    test('FP-192f check item 2: the extension net alone catches a PCGen file outside any PCGen folder', () {
      // None of these is in a PCGen folder: only the extension net sees them.
      const only = ['assets/flutter_assets/assets/misc/rsrd_races.lst', 'lib/arm64-v8a/srd.pcc', 'Contents/Resources/x.pcg'];
      expect(pcgenDataIn(only), only.toList()..sort());
    });

    test('FP-192f check item 1: the name net (the OGL file, a game mode folder) anywhere; the app\'s own OGL copy allowed', () {
      expect(pcgenDataIn(['assets/flutter_assets/assets/misc/opengaminglicense.10a.txt', 'data/flutter_assets/assets/x/gameModes/35e/a.json']),
          ['assets/flutter_assets/assets/misc/opengaminglicense.10a.txt', 'data/flutter_assets/assets/x/gameModes/35e/a.json']);
      expect(pcgenDataIn(['data/flutter_assets/assets/licences/ogl_1.0a.txt', 'assets/flutter_assets/assets/licences/ogl_1.0a.txt']), isEmpty);
    });

    test("FP-192f check item 1: the content net finds PCGen's files by their bytes, renamed and moved, LF or CRLF", () {
      final pin = (jsonDecode(File('assets/data_packs/packs.json').readAsStringSync()) as Map<String, Object?>)['pin']! as String;
      final pcgen = p.join('..', 'pcgen-java');
      final blobs = pcgenBlobs(pcgen, pin, Directory.current.path);
      expect(blobs.length, greaterThan(8000));
      List<int> at(String f) => Process.runSync('git', ['-C', pcgen, 'show', '$pin:$f'], stdoutEncoding: null).stdout as List<int>;
      final tips = at('system/gameModes/35e/tips.txt');
      final ogl = at('system/opengaminglicense.10a.txt');
      List<int> crlf(List<int> b) => [for (final c in b) ...(c == 10 ? [13, 10] : [c])];
      final portFile = Directory(testDataPath('data')).listSync(recursive: true).whereType<File>().firstWhere((f) => f.lengthSync() > 100);
      final build = <String, List<int> Function()>{
        'data/flutter_assets/assets/misc/notes.txt': () => tips, // a system .txt, renamed and moved
        'data/flutter_assets/assets/misc/notes_win.txt': () => crlf(tips), // with Windows line ends
        'data/flutter_assets/assets/licences/ogl_1.0a.txt': () => ogl, // the app's own copy: allowed
        'data/flutter_assets/assets/misc/licence.txt': () => ogl, // the same bytes elsewhere: not
        'data/flutter_assets/assets/misc/port.bin': portFile.readAsBytesSync, // the port's own data file
        'data/flutter_assets/assets/lang/en.json': () => File('assets/lang/port/en.json').readAsBytesSync(),
        'data/flutter_assets/assets/misc/short.txt': () => utf8.encode('x\n'),
        // 192d review N2: the allowed path with other bytes is not allowed.
        'assets/flutter_assets/assets/licences/ogl_1.0a.txt': () => tips,
      };
      expect(pcgenContentIn(build, blobs, oglBlob: pinOglBlob(pcgen, pin)), [
        'assets/flutter_assets/assets/licences/ogl_1.0a.txt',
        'data/flutter_assets/assets/misc/licence.txt',
        'data/flutter_assets/assets/misc/notes.txt',
        'data/flutter_assets/assets/misc/notes_win.txt',
        'data/flutter_assets/assets/misc/port.bin',
      ]);
    });

    test('--bundled allows the packs folder and nothing else', () {
      expect(pcgenDataIn(['assets/flutter_assets/assets/bundled_packs/packs.json'], bundled: true), isEmpty);
      expect(pcgenDataIn(['assets/flutter_assets/system/gameModes/35e/x.lst'], bundled: true), isNotEmpty);
    });

    test('a build folder and an archive are listed', () {
      final tmp = Directory.systemTemp.createTempSync('fp192f_list_');
      addTearDown(() => tmp.deleteSync(recursive: true));
      File(p.join(tmp.path, 'data', 'icudtl.dat'))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('x');
      expect(listBuild(tmp.path), ['data/icudtl.dat']);
      final apkFile = File(p.join(tmp.path, 'app.apk'))..writeAsBytesSync(zipOf({'assets/flutter_assets/a.json': '{}', 'data/x.lst': 'x'}));
      expect(listBuild(apkFile.path), ['assets/flutter_assets/a.json', 'data/x.lst']);
    });

    test('pubspec: no asset names data/, system/, preview/ or outputsheets/; the packs folder only in the bundled flavor', () {
      final lines = const LineSplitter().convert(File('pubspec.yaml').readAsStringSync());
      final start = lines.indexWhere((l) => l.trimRight() == '  assets:');
      final assets = <String>[];
      for (var i = start + 1; i < lines.length && (lines[i].startsWith('    ') || lines[i].trim().isEmpty); i++) {
        assets.add(lines[i]);
      }
      final text = assets.join('\n');
      for (final f in ['data/', 'system/', 'preview/', 'outputsheets/']) {
        expect(RegExp('[ /]$f').hasMatch(text.replaceAll('bundled_packs/', '')), isFalse, reason: f);
      }
      expect(text, contains('    - path: assets/bundled_packs/\n      flavors:\n        - bundled'));
      expect(RegExp(r'^\s*- assets/bundled_packs', multiLine: true).hasMatch(text), isFalse, reason: 'never unflavored');
      expect(lines.where((l) => l.trimLeft().startsWith('default-flavor')), isEmpty,
          reason: 'a default flavor moves the desktop build folders');
      final gradle = File('android/app/build.gradle.kts').readAsStringSync();
      expect(gradle, contains('create("standard")'));
      expect(gradle, contains('create("bundled")'));
    });

    test('the packs folder is gitignored apart from its README', () {
      bool ignored(String path) => Process.runSync('git', ['check-ignore', '-q', '--no-index', path]).exitCode == 0;
      expect(ignored('assets/bundled_packs/35e_rsrd.zip'), isTrue);
      expect(ignored('assets/bundled_packs/packs.json'), isTrue);
      expect(ignored('assets/bundled_packs/README.md'), isFalse);
      expect(File('assets/bundled_packs/README.md').existsSync(), isTrue);
    });
  });

  group('3. the bundled flavor (off by default)', () {
    late Directory base;
    late Map<String, Uint8List> files;
    late PackList list;

    setUp(() {
      base = Directory.systemTemp.createTempSync('fp192f_packs_');
      DataManager.baseDirForTest = base.path;
      final setZip = zipOf({'data/gm/set/a.lst': 'set A', 'data/gm/set/old.lst': 'to remove'});
      final sys = zipOf({'system/gameModes/gm/miscinfo.lst': 'GM'});
      final add = zipOf({'data/gm/set/a.lst': 'port A', 'data/gm/set/new.lst': 'new'});
      list = PackList(
        pin: '0123456789abcdef',
        portCommit: 'feed',
        zips: [entry('s.zip', setZip, 2), entry('system.zip', sys, 1), entry('port-additions.zip', add, 2)],
        sets: const [
          PackSet(id: 's', name: 'Set', gameMode: 'gm', source: 'data/gm/set', licence: 'OGL 1.0a', size: 0,
              needs: ['s.zip', 'system.zip', 'port-additions.zip'], folders: []),
        ],
        removes: const ['data/gm/set/old.lst'],
      );
      files = {
        '${BundledPacks.folder}/packs.json': Uint8List.fromList(utf8.encode(list.encode())),
        '${BundledPacks.folder}/s.zip': setZip,
        '${BundledPacks.folder}/system.zip': sys,
        '${BundledPacks.folder}/port-additions.zip': add,
      };
    });
    tearDown(() {
      DataManager.baseDirForTest = null;
      BundledPacks.enabledForTest = null;
      base.deleteSync(recursive: true);
    });

    test('off by default: a test (or standard) build is not the bundled flavor', () {
      expect(BundledPacks.enabled, isFalse);
      expect(appFlavor, isNot('bundled'));
    });

    test('installs: sets, then system, then the port additions over them; removes; records the sets', () async {
      final bundle = _Bundle(files);
      final dm = DataManager();
      expect(await dm.isDataReady(), isFalse);
      expect(await BundledPacks.install(dm, bundle), ['Set']);
      String read(String f) => File(p.join(base.path, f)).readAsStringSync();
      expect(read('data/gm/set/a.lst'), 'port A', reason: 'the additions come last');
      expect(read('data/gm/set/new.lst'), 'new');
      expect(read('system/gameModes/gm/miscinfo.lst'), 'GM');
      expect(File(p.join(base.path, 'data/gm/set/old.lst')).existsSync(), isFalse, reason: 'removes');
      expect(base.listSync().where((e) => p.basename(e.path).startsWith('_bundled_')), isEmpty, reason: 'temp files gone');
      expect(Directory(p.join(base.path, 'downloads')).listSync().whereType<File>(), isEmpty,
          reason: 'FP-192c: no cache copy of zips the app carries');
      expect(Directory(p.join(base.path, 'staging')).existsSync(), isFalse);
      expect(bundle.loaded.where((k) => k.endsWith('.zip')).toList(),
          ['${BundledPacks.folder}/s.zip', '${BundledPacks.folder}/system.zip', '${BundledPacks.folder}/port-additions.zip']);
      expect(await dm.isPackInstalled('s'), isTrue);
      expect(await dm.isDataReady(), isTrue);
    });

    test('a zip that does not match packs.json stops the install before it is unpacked', () async {
      files['${BundledPacks.folder}/system.zip'] = zipOf({'system/gameModes/gm/miscinfo.lst': 'TAMPERED'});
      // FP-192c: the downloader's check (PackDownloadException), all or nothing.
      await expectLater(BundledPacks.install(DataManager(), _Bundle(files)), throwsA(isA<PackDownloadException>()));
      expect(File(p.join(base.path, 'system/gameModes/gm/miscinfo.lst')).existsSync(), isFalse);
      expect(File(p.join(base.path, 'data/gm/set/new.lst')).existsSync(), isFalse, reason: 'nothing after it');
      expect(await DataManager().isPackInstalled('s'), isFalse);
    });

    test('the start-up step installs only in the bundled flavor, and only with no data', () async {
      final bundle = _Bundle(files);
      expect(await BundledPacks.installIfNeeded(DataManager(), bundle), isFalse, reason: 'standard flavor: the download screen');
      expect(bundle.loaded, isEmpty);
      BundledPacks.enabledForTest = true;
      expect(await BundledPacks.installIfNeeded(DataManager(), bundle), isTrue);
      final n = bundle.loaded.length;
      expect(n, greaterThan(0));
      expect(await BundledPacks.installIfNeeded(DataManager(), bundle), isTrue);
      expect(bundle.loaded.length, n, reason: 'data ready: nothing installed again');
    });

    test('review N1: a bad bundled zip at start-up gives the download screen, not a hang', () async {
      BundledPacks.enabledForTest = true;
      files['${BundledPacks.folder}/system.zip'] = zipOf({'system/gameModes/gm/miscinfo.lst': 'TAMPERED'});
      expect(await BundledPacks.installIfNeeded(DataManager(), _Bundle(files)), isFalse);
      expect(BundledPacks.lastError, contains('system.zip'));
      expect(await DataManager().isDataReady(), isFalse);
    });

    test('a build without the folder has no bundled list', () async {
      expect(await BundledPacks.list(_Bundle({})), isNull);
      await expectLater(BundledPacks.install(DataManager(), _Bundle({})), throwsStateError);
    });

    test('order: every set zip, then each shared zip once', () {
      final two = const PackList(pin: 'x', portCommit: 'y', zips: [], sets: [
        PackSet(id: 'a', name: 'A', gameMode: 'g', source: '', licence: '', size: 0, needs: ['a.zip', 'system.zip', 'port-additions.zip'], folders: []),
        PackSet(id: 'b', name: 'B', gameMode: 'g', source: '', licence: '', size: 0, needs: ['b.zip', 'system.zip', 'port-additions.zip'], folders: []),
      ]);
      expect(BundledPacks.order(two), ['a.zip', 'b.zip', 'system.zip', 'port-additions.zip']);
    });
  });
}
