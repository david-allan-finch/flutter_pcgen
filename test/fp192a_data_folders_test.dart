// FP-192a: data folders and safety (FP-192 D4, D4b, D7; criteria 1-6).
//  1. the app's own data folder, not the documents folder; the name from
//     one constant that matches the build files;
//  2. Java's location keys in config.ini / options.ini; the property factory
//     loads and saves (its in-memory TODO gone);
//  3. Preferences > Location as Java's panel;
//  4. an existing Java PCGen install, read only (every writer guarded);
//  5. the lookup order, one test per step (never Flutter's <exe>/data);
//  6. the first-run screen on a desktop with no data.
// Nothing under the documents folder is written or removed (the leader,
// 2026-12-08).

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/app_identity.dart';
import 'package:flutter_pcgen/src/gui2/dialog/preferences_dialog.dart';
import 'package:flutter_pcgen/src/gui2/prefs/location_panel.dart';
import 'package:flutter_pcgen/src/gui2/startup/character_archive_manager.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_manager.dart';
import 'package:flutter_pcgen/src/gui2/startup/first_run_screen.dart';
import 'package:flutter_pcgen/src/io/character_saver.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/system/java_properties.dart';
import 'package:flutter_pcgen/src/system/p_c_gen_settings.dart';
import 'package:flutter_pcgen/src/system/property_context.dart';
import 'package:flutter_pcgen/src/system/property_context_factory.dart';
import 'package:flutter_pcgen/src/system/user_folders.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

late Directory tmp;

/// Every file under [dir] with its length and last change, to show a folder
/// was not touched.
Map<String, String> snapshot(String dir) {
  final d = Directory(dir);
  if (!d.existsSync()) return {};
  return {
    for (final e in d.listSync(recursive: true))
      p.relative(e.path, from: dir): e is File ? '${e.lengthSync()}:${e.lastModifiedSync().millisecondsSinceEpoch}' : 'dir',
  };
}

/// A small Java-install-like folder: the repo's real system/ folder (copied)
/// and the 3.5e RSRD basics .pcc, under [root].
String scratchInstall(String name) {
  final root = p.join(tmp.path, name);
  void copyDir(String from, String to) {
    for (final e in Directory(from).listSync(recursive: true)) {
      final target = p.join(to, p.relative(e.path, from: from));
      if (e is Directory) {
        Directory(target).createSync(recursive: true);
      } else if (e is File) {
        File(target).parent.createSync(recursive: true);
        e.copySync(target);
      }
    }
  }

  copyDir('system', p.join(root, 'system'));
  final pcc = File(p.join(root, 'data', '35e', 'rsrd', '_revised_system_reference_document.pcc'))
    ..parent.createSync(recursive: true);
  File('data/35e/wizards_of_the_coast/rsrd/_revised_system_reference_document.pcc').copySync(pcc.path);
  for (final f in ['outputsheets', 'preview', 'docs', 'vendordata', 'homebrewdata']) {
    Directory(p.join(root, f)).createSync();
  }
  return root;
}

class _Ui implements SaveUi {
  final errors = <String>[];
  @override
  Future<String?> chooseSaveFile({required String initialDirectory, required String suggestedName, required String extension}) async =>
      null;
  @override
  Future<bool> confirmOverwrite(String path) async => true;
  @override
  void showError(String message) => errors.add(message);
  @override
  void showInfo(String message) {}
}

class _Char implements SaveTarget {
  _Char(this.filePath);
  @override
  String? filePath;
  @override
  String get name => 'Probe';
  @override
  String content() => 'PCG text';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Map<String, String> docsBefore;

  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('fp192a_');
    docsBefore = snapshot(UserFolders.documentsForTest!);
  });
  tearDownAll(() {
    // Nothing under the documents folder was written or removed.
    expect(snapshot(UserFolders.documentsForTest!), docsBefore);
    tmp.deleteSync(recursive: true);
  });
  setUp(() {
    ConfigurationSettings.reset();
    PCGenSettings.reset();
    ConfigurationSettings.setPackRoot(null);
    ConfigurationSettings.setDataRoot(null);
    ConfigurationSettings.devLookup = true;
    ConfigurationSettings.cwdForTest = null;
    ConfigurationSettings.exeDirForTest = null;
    // FP-195: the lookup order without FP_PCGEN_ROOT, whatever the run sets.
    ConfigurationSettings.environmentForTest = const {};
  });
  tearDown(() {
    ConfigurationSettings.environmentForTest = null;
    ConfigurationSettings.devLookup = true;
    ConfigurationSettings.cwdForTest = null;
    ConfigurationSettings.exeDirForTest = null;
    ConfigurationSettings.setPackRoot(null);
    ConfigurationSettings.setDataRoot(null);
  });

  group('1. the app data folder and its name', () {
    test('the name lives in app_identity.dart and matches the build files', () {
      String read(String f) => File(f).readAsStringSync();
      expect(RegExp(r'^name: (\S+)', multiLine: true).firstMatch(read('pubspec.yaml'))!.group(1), appFolderName);
      for (final f in ['windows/CMakeLists.txt', 'linux/CMakeLists.txt']) {
        expect(RegExp(r'set\(BINARY_NAME "([^"]+)"\)').firstMatch(read(f))!.group(1), appFolderName, reason: f);
      }
      expect(RegExp(r'set\(APPLICATION_ID "([^"]+)"\)').firstMatch(read('linux/CMakeLists.txt'))!.group(1), appId);
      final gradle = read(File('android/app/build.gradle.kts').existsSync() ? 'android/app/build.gradle.kts' : 'android/app/build.gradle');
      expect(gradle, contains('namespace = "$appId"'));
      expect(gradle, contains('applicationId = "$appId"'));
      expect(read('windows/runner/Runner.rc'), contains('VALUE "ProductName", "$appFolderName"'));
      expect(read('windows/runner/Runner.rc'), contains('VALUE "CompanyName", "$appCompany"'), reason: 'the settings folder name');
      expect(RegExp(r'^PRODUCT_BUNDLE_IDENTIFIER = (\S+)', multiLine: true).firstMatch(read('macos/Runner/Configs/AppInfo.xcconfig'))!.group(1),
          macBundleId);
    });

    test('packs go to the app data folder, not <documents>/pcgen; an older pcgen folder is only noted', () async {
      final appData = UserFolders.appDataForTest!;
      expect(p.equals((await DataManager.baseDir).path, appData), isTrue);
      expect(p.isWithin(UserFolders.documentsForTest!, appData), isFalse);
      expect(await DataManager.olderPacksFolder(), isNull);
      // An older build's folder (made here in a separate documents folder,
      // so the real temp documents folder stays untouched).
      final before = UserFolders.documentsForTest;
      final docs2 = Directory(p.join(tmp.path, 'docs2'))..createSync();
      UserFolders.documentsForTest = docs2.path;
      addTearDown(() => UserFolders.documentsForTest = before);
      File(p.join(docs2.path, 'pcgen', 'installed_packs.json'))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('{"installedPacks":[]}');
      final snap = snapshot(docs2.path);
      expect(await DataManager.olderPacksFolder(), p.join(docs2.path, 'pcgen'));
      expect(snapshot(docs2.path), snap, reason: 'looked at, never changed');
    });
  });

  group("2. Java's location keys", () {
    test('config.ini: systemsPath, pccFilesPath, osPath, previewPath, docsPath (ConfigurationSettings.java:36-45)', () async {
      expect(ConfigurationSettings.systemsDir, 'systemsPath');
      final s = ConfigurationSettings.getInstance();
      expect(s.getProperty('systemsPath'), '@system');
      expect(s.getProperty('pccFilesPath'), '@data');
      expect(s.getProperty('osPath'), '@outputsheets');
      expect(s.getProperty('previewPath'), '@preview');
      expect(s.getProperty('docsPath'), '@docs');
      s.setProperty(ConfigurationSettings.pccFilesDir, r'D:\Games\data');
      await ConfigurationSettings.save();
      final ini = parseJavaProperties((await ConfigurationSettings.configFile()).readAsStringSync());
      expect(ini['pccFilesPath'], r'D:\Games\data');
      ConfigurationSettings.reset();
      await ConfigurationSettings.load();
      expect(ConfigurationSettings.getPccFilesDir(), r'D:\Games\data');
    });

    test('options.ini: pcgen.files.* with Java defaults (PCGenSettings.java:77-80, 90-92, 104-113)', () async {
      final s = PCGenSettings.getInstance();
      expect(s.getProperty('pcgen.files.vendordataPath'), '@vendordata');
      expect(s.getProperty('pcgen.files.homebrewdataPath'), '@homebrewdata');
      expect(s.getProperty('pcgen.files.customPath'), p.join('@data', 'customsources'));
      expect(await PCGenSettings.getPcgDir(), p.join(UserFolders.documentsForTest!, 'PCGen', 'characters'),
          reason: 'Java defaultCharactersDir');
      s.setProperty(PCGenSettings.pcgSavePath, p.join(tmp.path, 'chars'));
      await PCGenSettings.save();
      expect(parseJavaProperties((await PCGenSettings.file()).readAsStringSync())['pcgen.files.characters'],
          p.join(tmp.path, 'chars'));
      PCGenSettings.reset();
      await PCGenSettings.load();
      expect(await PCGenSettings.getPcgDir(), p.join(tmp.path, 'chars'));
    });

    test('PropertyContextFactory loads and saves its contexts (Java registerAndLoadPropertyContext)', () {
      final dir = Directory(p.join(tmp.path, 'factory'))..createSync();
      File(p.join(dir.path, 'test.ini')).writeAsStringSync('#x\na=1\nb=two\n');
      final f = PropertyContextFactory(dir.path);
      final c = PropertyContext('test.ini');
      f.registerAndLoadPropertyContext(c);
      expect(c.getProperty('a'), '1');
      expect(c.getProperty('b'), 'two');
      c.setProperty('a', '3');
      f.savePropertyContexts();
      expect(parseJavaProperties(File(p.join(dir.path, 'test.ini')).readAsStringSync()), {'a': '3', 'b': 'two'});
    });
  });

  group('5. where @ folders are found', () {
    Directory root(String name, {bool gameModes = true, List<String> folders = const ['data']}) {
      final d = Directory(p.join(tmp.path, 'roots', name))..createSync(recursive: true);
      if (gameModes) Directory(p.join(d.path, 'system', 'gameModes')).createSync(recursive: true);
      for (final f in folders) {
        Directory(p.join(d.path, f)).createSync(recursive: true);
      }
      return d;
    }

    test('0: a mobile data root is the only root', () {
      final r = root('mobile');
      ConfigurationSettings.setDataRoot(r.path);
      expect(ConfigurationSettings.getPccFilesDir(), p.join(r.path, 'data'));
      expect(ConfigurationSettings.lookupRoots().length, 1);
    });

    test('1: the app data folder comes first when it holds game modes', () {
      final app = root('app');
      final cwd = root('cwd1');
      ConfigurationSettings.setPackRoot(app.path);
      ConfigurationSettings.cwdForTest = cwd.path;
      expect(ConfigurationSettings.getPccFilesDir(), p.join(app.path, 'data'));
      final empty = root('appEmpty', gameModes: false);
      ConfigurationSettings.setPackRoot(empty.path);
      expect(ConfigurationSettings.getPccFilesDir(), p.join(cwd.path, 'data'), reason: 'an app folder with no game modes is skipped');
    });

    test('2: the working folder, in development only', () {
      final cwd = root('cwd2');
      ConfigurationSettings.cwdForTest = cwd.path;
      ConfigurationSettings.exeDirForTest = root('exe2', gameModes: false, folders: const []).path;
      expect(ConfigurationSettings.getPccFilesDir(), p.join(cwd.path, 'data'));
      ConfigurationSettings.devLookup = false;
      ConfigurationSettings.setPackRoot(root('app2', gameModes: false, folders: const []).path); // set at start in a release
      expect(ConfigurationSettings.getPccFilesDir(), isNot(p.join(cwd.path, 'data')), reason: 'a release build never looks there');
    });

    test('3: the sibling ../pcgen, in development only', () {
      final base = Directory(p.join(tmp.path, 'roots', 'sib'))..createSync(recursive: true);
      final cwd = Directory(p.join(base.path, 'work'))..createSync();
      Directory(p.join(base.path, 'pcgen', 'outputsheets')).createSync(recursive: true);
      ConfigurationSettings.cwdForTest = cwd.path;
      ConfigurationSettings.exeDirForTest = cwd.path;
      expect(p.equals(ConfigurationSettings.getOutputSheetsDir(), p.join(base.path, 'pcgen', 'outputsheets')), isTrue);
    });

    test("4: next to the exe only when it holds game modes: never Flutter's <exe>/data", () {
      // Flutter's Windows bundle: <exe>/data holds flutter_assets and icudtl.dat.
      final flutterBundle = root('bundle', gameModes: false, folders: const ['data/flutter_assets']);
      File(p.join(flutterBundle.path, 'data', 'icudtl.dat')).writeAsStringSync('x');
      ConfigurationSettings.devLookup = false;
      ConfigurationSettings.exeDirForTest = flutterBundle.path;
      final app = root('appNoData', gameModes: false, folders: const []);
      ConfigurationSettings.setPackRoot(app.path); // set at start in a release
      expect(ConfigurationSettings.getPccFilesDir(), isNot(p.join(flutterBundle.path, 'data')));
      expect(ConfigurationSettings.hasData(), isFalse);
      expect(ConfigurationSettings.getPccFilesDir(), p.join(app.path, 'data'), reason: 'not found: under the app folder');
      final install = root('installed');
      ConfigurationSettings.exeDirForTest = install.path;
      expect(ConfigurationSettings.getPccFilesDir(), p.join(install.path, 'data'));
      expect(ConfigurationSettings.hasData(), isTrue);
    });

    test('a set folder (a Java install, a chosen folder) is used as it is', () {
      ConfigurationSettings.getInstance().setProperty(ConfigurationSettings.pccFilesDir, r'X:\pcgen\data');
      expect(ConfigurationSettings.getPccFilesDir(), r'X:\pcgen\data');
    });

    test('development and tests find the repo data as before (the harness rule)', () {
      expect(p.equals(ConfigurationSettings.getPccFilesDir(), p.join(Directory.current.path, 'data')), isTrue);
      expect(p.equals(ConfigurationSettings.getSystemsDir(), p.join(Directory.current.path, 'system')), isTrue);
    });
  });

  group('4. an existing Java PCGen install, read only', () {
    test('its folders are read: game modes load from a read-only scratch install, and nothing there changes', () async {
      final install = scratchInstall('java_ro');
      if (Platform.isWindows) Process.runSync('attrib', ['+R', p.join(install, '*'), '/S', '/D']);
      final before = snapshot(install);
      expect(await FirstRunScreen.useJavaInstall(install), isTrue);
      expect(ConfigurationSettings.getSystemsDir(), p.join(install, 'system'));
      expect(ConfigurationSettings.getPccFilesDir(), p.join(install, 'data'));
      expect(PCGenSettings.getVendorDataDir(), p.join(install, 'vendordata'));
      final ini = parseJavaProperties((await ConfigurationSettings.configFile()).readAsStringSync());
      expect(ini['fpJavaInstallPath'], install);
      expect(ini['systemsPath'], p.join(install, 'system'));
      await GameModeFileLoader().run();
      expect(SystemCollections.getUnmodifiableGameModeList().map((g) => g.getName()), contains('35e'));
      expect(snapshot(install), before, reason: 'read only');
      if (Platform.isWindows) Process.runSync('attrib', ['-R', p.join(install, '*'), '/S', '/D']);
    });

    test('every writer refuses its folders; the character and custom folders never default there', () async {
      final install = scratchInstall('java_guard');
      await FirstRunScreen.useJavaInstall(install);
      final before = snapshot(install);
      for (final f in ConfigurationSettings.installFolders) {
        expect(ConfigurationSettings.isReadOnlyPath(p.join(install, f, 'x.txt')), isTrue, reason: f);
      }
      // FP-203 F1: the whole install, not only what the app reads (FP-192 D7).
      expect(ConfigurationSettings.isReadOnlyPath(p.join(install, 'characters', 'a.pcgft')), isTrue,
          reason: 'a folder the user picks in the install is refused too');
      expect(() => ConfigurationSettings.checkWritable(p.join(install, 'data', 'x.lst')), throwsA(isA<FileSystemException>()));
      // Install Data: a pack is never extracted into the install.
      final zip = File(p.join(tmp.path, 'pack.zip'));
      final a = Archive()..addFile(ArchiveFile('data/x/a.lst', 1, utf8.encode('A')));
      zip.writeAsBytesSync(ZipEncoder().encode(a));
      await expectLater(DataManager.extractPack(zip, Directory(p.join(install, 'data'))), throwsA(isA<FileSystemException>()));
      // Saving a character into the install's data folder is refused.
      final ui = _Ui();
      final saver = CharacterSaver(ui: ui, defaultDirectory: () async => tmp.path);
      expect(await saver.save(_Char(p.join(install, 'data', 'probe.pcgft'))), isNull);
      // The defaults stay out of the install.
      expect(p.isWithin(install, await PCGenSettings.getPcgDir()), isFalse);
      expect(await PCGenSettings.getPcgDir(), p.join(UserFolders.documentsForTest!, 'PCGen', 'characters'));
      ConfigurationSettings.setPackRoot(UserFolders.appDataForTest);
      expect(p.isWithin(install, PCGenSettings.getCustomDir()), isFalse,
          reason: "Java's @data/customsources is under the app's data root, not the install's data");
      PCGenSettings.getInstance().setProperty(PCGenSettings.customDataDir, p.join(install, 'data', 'customsources'));
      expect(PCGenSettings.getCustomDir(), p.join(UserFolders.appDataForTest!, 'customsources'),
          reason: 'a custom folder set inside the install is replaced by the app folder');
      expect(snapshot(install), before);
    });
  });

  group('R1', () {
    test('N3: a character archive is never imported into a Java install', () async {
      final install = scratchInstall('java_archive');
      await FirstRunScreen.useJavaInstall(install);
      final zip = File(p.join(tmp.path, 'chars.zip'));
      final a = Archive()..addFile(ArchiveFile('Probe.pcgft', 3, utf8.encode('PCG')));
      zip.writeAsBytesSync(ZipEncoder().encode(a));
      final before = snapshot(install);
      await expectLater(CharacterArchiveManager().import(zip.path, destination: p.join(install, 'data')),
          throwsA(isA<FileSystemException>()));
      expect(snapshot(install), before);
      final ok = Directory(p.join(tmp.path, 'imported'))..createSync();
      expect(await CharacterArchiveManager().import(zip.path, destination: ok.path), ['Probe']);
    });

    testWidgets('N4: without the app data folder a release build stops and says so; development goes on', (tester) async {
      ConfigurationSettings.devLookup = false;
      ConfigurationSettings.exeDirForTest = (Directory(p.join(tmp.path, 'exe_n4'))..createSync()).path;
      expect(() => ConfigurationSettings.getPccFilesDir(), throwsStateError, reason: 'never the working (exe) folder');
      expect(DataFolderErrorScreen.blocks(Exception('x')), isTrue);
      await tester.pumpWidget(const MaterialApp(home: DataFolderErrorScreen(message: 'LOCALAPPDATA missing')));
      expect(find.byKey(const ValueKey('dataFolderError')), findsOneWidget);
      expect(find.textContaining('LOCALAPPDATA missing'), findsOneWidget);
      ConfigurationSettings.devLookup = true;
      expect(DataFolderErrorScreen.blocks(Exception('x')), isFalse);
      ConfigurationSettings.cwdForTest = p.join(tmp.path, 'cwd_n4');
      expect(ConfigurationSettings.getPccFilesDir(), p.join(tmp.path, 'cwd_n4', 'data'));
    });

    test('N5: Defaults forgets the stored Java install on apply', () async {
      final install = scratchInstall('java_n5');
      final prefs = LocationPrefs();
      addTearDown(prefs.dispose);
      await prefs.reset();
      expect(prefs.useJavaInstall(install), isTrue);
      prefs.apply();
      expect(ConfigurationSettings.getJavaInstall(), install);
      expect(ConfigurationSettings.isReadOnlyPath(p.join(install, 'data', 'x')), isTrue);
      await prefs.defaults();
      expect(prefs.refusedFields(), isEmpty);
      prefs.apply();
      expect(ConfigurationSettings.getJavaInstall(), isNull);
      expect(ConfigurationSettings.isReadOnlyPath(p.join(install, 'data', 'x')), isFalse);
    });
  });

  group('6. the first-run screen', () {
    test('a folder is a Java install only with system/gameModes and data; anything else is refused and nothing set', () async {
      final empty = Directory(p.join(tmp.path, 'not_install'))..createSync();
      final noData = Directory(p.join(tmp.path, 'no_data', 'system', 'gameModes'))..createSync(recursive: true);
      final noModes = Directory(p.join(tmp.path, 'no_modes', 'data'))..createSync(recursive: true);
      for (final d in [empty.path, noData.parent.parent.path, noModes.parent.path]) {
        expect(ConfigurationSettings.isJavaInstall(d), isFalse, reason: d);
        expect(await FirstRunScreen.useJavaInstall(d), isFalse, reason: d);
        expect(ConfigurationSettings.getJavaInstall(), isNull, reason: d);
      }
      expect(ConfigurationSettings.isJavaInstall(scratchInstall('java_yes')), isTrue);
    });

    testWidgets('four ways (FP-192c added the download); a Java install completes it', (tester) async {
      final install = scratchInstall('java_first');
      var done = 0;
      FirstRunScreen.pickFolderForTest = () async => install;
      addTearDown(() => FirstRunScreen.pickFolderForTest = null);
      await tester.pumpWidget(MaterialApp(home: FirstRunScreen(onComplete: () => done++)));
      await tester.pump();
      expect(find.byKey(const ValueKey('firstRunFile')), findsOneWidget);
      expect(find.byKey(const ValueKey('firstRunJava')), findsOneWidget);
      expect(find.byKey(const ValueKey('firstRunFolder')), findsOneWidget);
      expect(find.byKey(const ValueKey('firstRunDownload')), findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('firstRunJava')));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pump();
      expect(done, 1);
      expect(ConfigurationSettings.getJavaInstall(), install);
    });

    testWidgets('a folder without game modes is refused with a message', (tester) async {
      final bad = Directory(p.join(tmp.path, 'not_pcgen'))..createSync();
      var done = 0;
      FirstRunScreen.pickFolderForTest = () async => bad.path;
      addTearDown(() => FirstRunScreen.pickFolderForTest = null);
      await tester.pumpWidget(MaterialApp(home: FirstRunScreen(onComplete: () => done++)));
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('firstRunFolder')));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();
      expect(done, 0);
      expect(find.byKey(const ValueKey('firstRunError')), findsOneWidget);
      expect(ConfigurationSettings.getJavaInstall(), isNull);
    });
  });

  group('3. Preferences > Location', () {
    /// The panel reads the folders (file system) before it shows them.
    Future<void> loaded(WidgetTester tester) async {
      for (var i = 0; i < 50 && find.byKey(const ValueKey('location_data')).evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
    }

    testWidgets("Java's groups and keys; a changed folder is stored on OK; Use a Java install fills the read folders", (tester) async {
      final install = scratchInstall('java_prefs');
      final newData = Directory(p.join(tmp.path, 'mydata'))..createSync();
      LocationPanel.pickFolderForTest = (title) async =>
          title == 'Find the new PCGen data directory' ? newData.path : install;
      addTearDown(() => LocationPanel.pickFolderForTest = null);
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: PreferencesDialog())));
      await tester.scrollUntilVisible(find.byKey(const ValueKey('prefs_in_Prefs_location')), 60,
          scrollable: find.byType(Scrollable).first);
      await tester.tap(find.byKey(const ValueKey('prefs_in_Prefs_location')));
      await loaded(tester);
      for (final t in ['Character files', 'Data sources', 'Application files', 'Settings', 'Data:', 'System:', 'Output sheets:', 'Preview sheets:']) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      final shown = tester.widget<TextField>(find.byKey(const ValueKey('location_data'))).controller!.text;
      expect(p.equals(shown, p.join(Directory.current.path, 'data')), isTrue, reason: 'the folder in use, as Java shows it');
      await tester.ensureVisible(find.byKey(const ValueKey('location_data_choose')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('location_data_choose')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      await tester.tap(find.text('OK'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump();
      final ini = parseJavaProperties((await tester.runAsync(() => ConfigurationSettings.configFile()))!.readAsStringSync());
      expect(ini['pccFilesPath'], newData.path);
      expect(ini.containsKey('systemsPath'), isTrue);
      expect(ini['systemsPath'], '@system', reason: 'an unchanged folder keeps its token');

      // Again: Use a Java install fills data, system, output sheets, preview, docs, vendor, homebrew.
      await tester.pumpWidget(MaterialApp(key: UniqueKey(), home: const Scaffold(body: PreferencesDialog())));
      await tester.scrollUntilVisible(find.byKey(const ValueKey('prefs_in_Prefs_location')), 60,
          scrollable: find.byType(Scrollable).first);
      await tester.tap(find.byKey(const ValueKey('prefs_in_Prefs_location')));
      await loaded(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('location_javaInstall')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('location_javaInstall')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      String field(String id) => tester.widget<TextField>(find.byKey(ValueKey('location_$id'))).controller!.text;
      expect(field('system'), p.join(install, 'system'));
      expect(field('outputsheets'), p.join(install, 'outputsheets'));
      expect(field('characters'), p.join(UserFolders.documentsForTest!, 'PCGen', 'characters'), reason: 'not moved into the install');
      // A written folder put into the install is refused, nothing stored.
      await tester.ensureVisible(find.byKey(const ValueKey('location_custom')));
      await tester.enterText(find.byKey(const ValueKey('location_custom')), p.join(install, 'data', 'customsources'));
      await tester.tap(find.text('OK'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump();
      expect(find.textContaining('which this app only reads'), findsOneWidget);
    });
  });
}
