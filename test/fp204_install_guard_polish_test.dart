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

// FP-204 (FP-203 review and ac-check follow-ups):
//  1. M1: a refused write names the folder and where to choose another;
//     Save offers the chooser after saying so.
//  2. N1: a jpackage image (its app folder) is a Java install.
//  3. N2: links and junctions are resolved before the read-only check.
//  4. The app starts twice in one process (UIPropertyContext by .value).
//  5. L1: the settings writer refuses a Java install.
//  6. L2: a Data folder typed as <install>/data marks the install read only.
// Temp folders only; nothing under the documents folder is written.
import 'dart:io';

import 'package:archive/archive.dart';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/app.dart';
import 'package:flutter_pcgen/src/gui2/prefs/location_panel.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_manager.dart';
import 'package:flutter_pcgen/src/gui2/startup/first_run_screen.dart';
import 'package:flutter_pcgen/src/io/character_saver.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/system/p_c_gen_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

late Directory tmp;

/// A Java install with its program ([program]) beside system and data.
String install(String root, {bool program = true}) {
  for (final d in ['system/gameModes/35e', 'data/35e', 'characters']) {
    Directory(p.join(root, d)).createSync(recursive: true);
  }
  if (program) File(p.join(root, 'pcgen.jar')).writeAsStringSync('jar');
  return root;
}

/// The three jpackage image layouts (build.gradle 394-420, imageName PcGen):
/// the app folder holds PCGen's data; no pcgen.jar anywhere.
Map<String, String> jpackageImages() {
  final win = p.join(tmp.path, 'jp_win', 'PcGen');
  File(p.join(win, 'PcGen.exe'))
    ..parent.createSync(recursive: true)
    ..writeAsStringSync('exe');
  Directory(p.join(win, 'runtime', 'bin')).createSync(recursive: true);
  install(p.join(win, 'app'), program: false);

  final linux = p.join(tmp.path, 'jp_linux', 'pcgen');
  File(p.join(linux, 'bin', 'PcGen'))
    ..parent.createSync(recursive: true)
    ..writeAsStringSync('launcher');
  Directory(p.join(linux, 'lib', 'runtime', 'lib')).createSync(recursive: true);
  install(p.join(linux, 'lib', 'app'), program: false);

  final mac = p.join(tmp.path, 'jp_mac', 'PcGen.app');
  File(p.join(mac, 'Contents', 'MacOS', 'PcGen'))
    ..parent.createSync(recursive: true)
    ..writeAsStringSync('launcher');
  Directory(p.join(mac, 'Contents', 'runtime', 'Contents', 'Home')).createSync(recursive: true);
  install(p.join(mac, 'Contents', 'app'), program: false);
  return {win: p.join(win, 'app'), linux: p.join(linux, 'lib', 'app'), mac: p.join(mac, 'Contents', 'app')};
}

class _Ui implements SaveUi {
  final errors = <String>[];
  final choices = <String?>[];
  final chooserDirs = <String>[];
  @override
  Future<String?> chooseSaveFile({required String initialDirectory, required String suggestedName, required String extension}) async {
    chooserDirs.add(initialDirectory);
    return choices.isEmpty ? null : choices.removeAt(0);
  }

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
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp204_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));
  setUp(() {
    ConfigurationSettings.reset();
    PCGenSettings.reset();
    // FP-195 R1: a PCGen checkout in FP_PCGEN_ROOT is read-only too; these
    // tests count the install's read-only folders, so the variable is pinned.
    ConfigurationSettings.environmentForTest = const {};
  });
  tearDown(() {
    ConfigurationSettings.environmentForTest = null;
    ConfigurationSettings.devLookup = true;
    ConfigurationSettings.exeDirForTest = null;
    ConfigurationSettings.setPackRoot(null);
    DataManager.baseDirForTest = null;
  });

  group('1. M1: a clear refusal', () {
    test('the message names the file, the install, and Tools > Preferences > Location', () {
      final dir = install(p.join(tmp.path, 'm1'));
      ConfigurationSettings.useJavaInstall(dir);
      final target = p.join(dir, 'characters', 'Hero.pcgft');
      late ReadOnlyInstallException e;
      try {
        ConfigurationSettings.checkWritable(target);
        fail('refused');
      } on ReadOnlyInstallException catch (x) {
        e = x;
      }
      expect(e, isA<FileSystemException>(), reason: 'old callers still catch it');
      expect(e.install, dir);
      expect('$e', allOf(contains(target), contains(dir), contains('Tools > Preferences > Location')));
      expect('$e', isNot(contains('FileSystemException')), reason: 'screens show the text as it is');
    });

    test('Save into the install: the message, then the chooser; another folder saves', () async {
      final dir = install(p.join(tmp.path, 'm1_save'));
      ConfigurationSettings.useJavaInstall(dir);
      final old = File(p.join(dir, 'characters', 'Hero.pcgft'))..writeAsStringSync('old');
      final ui = _Ui();
      final mine = p.join(tmp.path, 'm1_mine', 'Hero.pcgft');
      ui.choices.addAll([p.join(dir, 'characters', 'Other.pcgft'), mine]);
      final c = _Char(old.path);
      final saved = await CharacterSaver(ui: ui, defaultDirectory: () async => tmp.path).save(c);
      expect(saved, mine);
      expect(ui.errors, hasLength(2), reason: 'the own file, then the first choice in the install');
      for (final m in ui.errors) {
        expect(m, allOf(contains(dir), contains('Tools > Preferences > Location')));
        expect(m, isNot(startsWith('Could not save')));
      }
      expect(old.readAsStringSync(), 'old');
      expect(File(p.join(dir, 'characters', 'Other.pcgft')).existsSync(), isFalse);
      expect(File(mine).readAsStringSync(), 'PCG text');
    });

    test('R1 N1/N2: Save As into the install says why, asks again away from it; then saves', () async {
      final dir = install(p.join(tmp.path, 'r1_saveas'));
      ConfigurationSettings.useJavaInstall(dir);
      final ui = _Ui();
      final mine = p.join(tmp.path, 'r1_mine', 'Hero.pcgft');
      final def = p.join(tmp.path, 'r1_default');
      ui.choices.addAll([p.join(dir, 'characters', 'Hero.pcgft'), mine]);
      final c = _Char(p.join(dir, 'characters', 'Old.pcgft'));
      final saved = await CharacterSaver(ui: ui, defaultDirectory: () async => def).saveAs(c);
      expect(saved, mine);
      expect(ui.errors.single, contains('Tools > Preferences > Location'));
      expect(ui.chooserDirs, [def, def], reason: 'never the install folder');
      expect(File(p.join(dir, 'characters', 'Hero.pcgft')).existsSync(), isFalse);
    });

    test('R1 N1: after a refusal the chooser opens on the last folder saved to', () async {
      final dir = install(p.join(tmp.path, 'r1_last'));
      final mineDir = p.join(tmp.path, 'r1_last_mine');
      final ui = _Ui();
      final saver = CharacterSaver(ui: ui, defaultDirectory: () async => tmp.path);
      ui.choices.add(p.join(mineDir, 'First.pcgft'));
      expect(await saver.saveAs(_Char(null)), isNotNull);
      ConfigurationSettings.useJavaInstall(dir);
      final own = p.join(tmp.path, 'r1_last_own', 'Own.pcgft');
      ui.chooserDirs.clear();
      ui.choices.addAll([p.join(dir, 'characters', 'x.pcgft'), null]);
      expect(await saver.saveAs(_Char(own)), isNull);
      expect(ui.chooserDirs, [p.dirname(own), mineDir], reason: 'own folder first, then the last one, not the install');
    });

    test('R1 N2: Save New Version in the install says why and stops', () async {
      final dir = install(p.join(tmp.path, 'r1_version'));
      ConfigurationSettings.useJavaInstall(dir);
      final ui = _Ui();
      final c = _Char(p.join(dir, 'characters', 'Hero.pcgft'));
      expect(await CharacterSaver(ui: ui, defaultDirectory: () async => tmp.path).saveNewVersion(c, 'Hero v2'), isNull);
      expect(ui.errors.single, allOf(contains(dir), contains('Tools > Preferences > Location')));
      expect(ui.chooserDirs, isEmpty, reason: 'it stops');
      expect(c.filePath, p.join(dir, 'characters', 'Hero.pcgft'));
      expect(Directory(p.join(dir, 'characters')).listSync(), isEmpty);
    });

    test('install from a file into the install: the same clear text', () async {
      final dir = install(p.join(tmp.path, 'm1_pack'));
      ConfigurationSettings.useJavaInstall(dir);
      DataManager.baseDirForTest = p.join(dir, 'appdata');
      Directory(DataManager.baseDirForTest!).createSync();
      final a = Archive()
        ..addFile(ArchiveFile.string('pack.json', '{"id": "p", "name": "P"}'))
        ..addFile(ArchiveFile.string('data/35e/p/p.pcc', 'CAMPAIGN:P'));
      final zip = File(p.join(tmp.path, 'p.zip'))..writeAsBytesSync(ZipEncoder().encode(a));
      final before = Directory(dir).listSync(recursive: true).length;
      await expectLater(
          DataManager().installFromFile(zip.path, onProgress: (_, _) {}),
          throwsA(isA<ReadOnlyInstallException>()
              .having((e) => '$e', 'text', allOf(contains(dir), contains('Tools > Preferences > Location')))));
      expect(Directory(dir).listSync(recursive: true).length, before, reason: 'nothing written');
    });
  });

  group('2. N1: jpackage images', () {
    test('the app folder of each layout is a Java install; its top stands for it', () {
      for (final e in jpackageImages().entries) {
        expect(ConfigurationSettings.isJpackageApp(e.value), isTrue, reason: e.value);
        expect(ConfigurationSettings.isJavaProgramFolder(e.value), isTrue, reason: 'no pcgen.jar: jpackage only');
        expect(ConfigurationSettings.javaInstallRootFor(e.key), e.value, reason: e.key);
        expect(ConfigurationSettings.javaInstallRootFor(e.value), e.value);
      }
      // An ordinary data folder named app is not.
      final plain = install(p.join(tmp.path, 'plain', 'app'), program: false);
      expect(ConfigurationSettings.isJpackageApp(plain), isFalse);
      expect(ConfigurationSettings.javaInstallRootFor(p.dirname(plain)), isNull);
    });

    test('"Choose a data folder" on an image or its app folder: read only', () async {
      for (final e in jpackageImages().entries) {
        for (final chosen in [e.key, e.value]) {
          ConfigurationSettings.reset();
          expect(await FirstRunScreen.useDataFolder(chosen), isTrue, reason: chosen);
          expect(ConfigurationSettings.getJavaInstall(), e.value, reason: chosen);
          expect(ConfigurationSettings.isReadOnlyPath(p.join(e.value, 'characters', 'a.pcgft')), isTrue);
        }
      }
    });
  });

  group('3. N2: links and junctions', () {
    test('a path through a link to the install is read only', () {
      final dir = install(p.join(tmp.path, 'n2_install'));
      final link = p.join(tmp.path, 'n2_link');
      if (Platform.isWindows) {
        final r = Process.runSync('cmd', ['/c', 'mklink', '/J', link, dir]);
        expect(r.exitCode, 0, reason: '${r.stdout}${r.stderr}');
      } else {
        Link(link).createSync(dir);
      }
      ConfigurationSettings.useJavaInstall(dir);
      for (final x in [link, p.join(link, 'characters', 'a.pcgft'), p.join(link, 'new', 'deep', 'x')]) {
        expect(ConfigurationSettings.isReadOnlyPath(x), isTrue, reason: x);
      }
      // The other way round: the install chosen through the link.
      ConfigurationSettings.useJavaInstall(link);
      expect(ConfigurationSettings.isReadOnlyPath(p.join(dir, 'characters', 'a.pcgft')), isTrue);
      expect(ConfigurationSettings.isReadOnlyPath(p.join(tmp.path, 'n2_beside', 'x')), isFalse);
      if (Platform.isWindows) Directory(link).deleteSync(); // the junction only
    });
  });

  group('5. L1: the settings writer', () {
    test('storeProperties refuses a file in the install, and writes elsewhere', () {
      final dir = install(p.join(tmp.path, 'l1'));
      ConfigurationSettings.useJavaInstall(dir);
      final inside = File(p.join(dir, 'settings', 'options.ini'));
      expect(() => ConfigurationSettings.storeProperties(inside, {'a': 'b'}, 'x'), throwsA(isA<ReadOnlyInstallException>()));
      expect(inside.existsSync(), isFalse);
      expect(Directory(p.join(dir, 'settings')).existsSync(), isFalse, reason: 'not even the folder');
      final outside = File(p.join(tmp.path, 'l1_settings', 'options.ini'));
      ConfigurationSettings.storeProperties(outside, {'a': 'b'}, 'x');
      expect(outside.readAsStringSync(), contains('a=b'));
    });
  });

  group('6. L2: a Data folder typed by hand', () {
    test('<install>/data typed in marks the install read only; a plain data folder does not', () async {
      final dir = install(p.join(tmp.path, 'l2'));
      final prefs = LocationPrefs();
      addTearDown(prefs.dispose);
      await prefs.reset();
      prefs.controllers['data']!.text = p.join(dir, 'data');
      prefs.controllers['characters']!.text = p.join(dir, 'characters');
      expect(prefs.refusedFields(), hasLength(1), reason: 'the characters folder is in the install');
      prefs.controllers['characters']!.text = p.join(tmp.path, 'l2_mine');
      expect(prefs.refusedFields(), isEmpty);
      prefs.apply();
      expect(ConfigurationSettings.getJavaInstall(), dir);
      expect(ConfigurationSettings.isReadOnlyPath(p.join(dir, 'data', 'x.lst')), isTrue);

      ConfigurationSettings.reset();
      final plain = install(p.join(tmp.path, 'l2_plain'), program: false);
      final prefs2 = LocationPrefs();
      addTearDown(prefs2.dispose);
      await prefs2.reset();
      prefs2.controllers['data']!.text = p.join(plain, 'data');
      prefs2.apply();
      expect(ConfigurationSettings.getJavaInstall(), isNull);
    });

    test('R1 N4: <install>/Data counts where names ignore case; not where they do not', () async {
      final dir = install(p.join(tmp.path, 'l2_case'));
      addTearDown(() => LocationPrefs.caseFreeNames = Platform.isWindows || Platform.isMacOS);
      for (final free in [true, false]) {
        ConfigurationSettings.reset();
        LocationPrefs.caseFreeNames = free;
        final prefs = LocationPrefs();
        addTearDown(prefs.dispose);
        await prefs.reset();
        prefs.controllers['data']!.text = p.join(dir, 'DATA');
        prefs.apply();
        expect(ConfigurationSettings.getJavaInstall(), free ? dir : isNull, reason: 'case free: $free');
      }
    });
  });

  group('4. the app twice in one process', () {
    testWidgets('a second PCGenApp starts after the first is gone', (tester) async {
      var starts = 0;
      debugOnStartUp = (_) {
        starts++;
        return true; // stop there: only the providers matter
      };
      addTearDown(() => debugOnStartUp = null);
      await tester.pumpWidget(const PCGenApp());
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(const PCGenApp(key: ValueKey('second')));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'UIPropertyContext was not disposed with the first app');
      expect(starts, 2);
    });
  });
}
