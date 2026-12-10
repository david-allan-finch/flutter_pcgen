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

// FP-203 (FP-192a ac-check follow-up; FP-192 D7: the app "only reads those
// folders and never writes to them"):
//  F1. the whole Java install is read only, not only the folders the app
//      reads (<install>/characters, <install>/settings too);
//  F2. "Choose a data folder" on a Java install (its program is there) uses
//      it as a Java install, read only;
//  (the start-up wiring, B5 and B6, is in fp203_startup_*_test.dart: the
//  app can be started once per test file, see there);
//  the guard on the migrate writer (B15) and the LST converter (B16);
//  and a scratch read-only install tree unchanged after every write path.
// Temp folders only; nothing under the documents folder is written.
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter_pcgen/src/gui2/converter/conversion_decider.dart';
import 'package:flutter_pcgen/src/gui2/converter/lst_converter.dart';
import 'package:flutter_pcgen/src/gui2/prefs/location_panel.dart';
import 'package:flutter_pcgen/src/gui2/startup/character_archive_manager.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_manager.dart';
import 'package:flutter_pcgen/src/gui2/startup/first_run_screen.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/io/character_saver.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/system/p_c_gen_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

late Directory tmp;

/// Every file and folder under [dir] with its length and last change.
Map<String, String> snapshot(String dir) => {
      for (final e in Directory(dir).listSync(recursive: true))
        p.relative(e.path, from: dir): e is File ? '${e.lengthSync()}:${e.lastModifiedSync().millisecondsSinceEpoch}' : 'dir',
    };

/// A small Java install: system/gameModes, data, a characters and a settings
/// folder (Java's), and, with [program], Java PCGen's pcgen.jar.
String install(String name, {bool program = true}) {
  final root = p.join(tmp.path, name);
  for (final d in ['system/gameModes/35e', 'data/35e', 'characters', 'settings', 'outputsheets']) {
    Directory(p.join(root, d)).createSync(recursive: true);
  }
  File(p.join(root, 'characters', 'Old.pcg')).writeAsStringSync('VERSION:6.09.08\n');
  File(p.join(root, 'settings', 'options.ini')).writeAsStringSync('a=b\n');
  if (program) File(p.join(root, 'pcgen.jar')).writeAsStringSync('jar');
  return root;
}

class _Ui implements SaveUi {
  @override
  dynamic noSuchMethod(Invocation i) => i.memberName == #confirmOverwrite ? Future.value(true) : null;
  @override
  Future<String?> chooseSaveFile({required String initialDirectory, required String suggestedName, required String extension}) async =>
      null;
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

class _Decider implements ConversionDecider {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

/// The converter's context: nothing is looked up for a .pcc copy.
class _Ctx {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

/// A campaign whose own .pcc is the one file the converter copies
/// (SelfCopyLoader); no other file lists.
class _Camp {
  _Camp(this.uri);
  final Uri uri;
  List<dynamic> getSafeListFor(dynamic key) => const [];
  Uri getSourceUri() => uri;
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp203_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));
  setUp(() {
    ConfigurationSettings.reset();
    PCGenSettings.reset();
    ConfigurationSettings.setPackRoot(null);
    ConfigurationSettings.setDataRoot(null);
    ConfigurationSettings.devLookup = true;
    // FP-195 R1: a PCGen checkout in FP_PCGEN_ROOT is read-only too; these
    // tests count the install's read-only folders, so the variable is pinned.
    ConfigurationSettings.environmentForTest = const {};
  });
  tearDown(() {
    ConfigurationSettings.environmentForTest = null;
    ConfigurationSettings.devLookup = true;
    ConfigurationSettings.cwdForTest = null;
    ConfigurationSettings.exeDirForTest = null;
    ConfigurationSettings.setPackRoot(null);
    ConfigurationSettings.setDataRoot(null);
    DataManager.baseDirForTest = null;
  });

  group('F1: the whole install is read only', () {
    test('its characters and settings folders, the root itself; not a folder beside it', () async {
      final dir = install('f1');
      expect(await FirstRunScreen.useJavaInstall(dir), isTrue);
      for (final x in [dir, p.join(dir, 'characters', 'a.pcgft'), p.join(dir, 'settings', 'options.ini'), p.join(dir, 'new', 'x')]) {
        expect(ConfigurationSettings.isReadOnlyPath(x), isTrue, reason: x);
        expect(() => ConfigurationSettings.checkWritable(x), throwsA(isA<FileSystemException>()), reason: x);
      }
      expect(ConfigurationSettings.isReadOnlyPath(p.join(tmp.path, 'f1_beside', 'a.pcgft')), isFalse);
      expect(ConfigurationSettings.isReadOnlyPath('${dir}x${p.separator}a.pcgft'), isFalse, reason: 'a name that only starts the same');
    });

    test('Location refuses a character folder anywhere in the install', () async {
      final dir = install('f1_location');
      final prefs = LocationPrefs();
      addTearDown(prefs.dispose);
      await prefs.reset();
      expect(prefs.useJavaInstall(dir), isTrue);
      prefs.controllers['characters']!.text = p.join(dir, 'characters');
      prefs.controllers['backups']!.text = p.join(dir, 'settings', 'backups');
      expect(prefs.refusedFields(), hasLength(2));
      prefs.controllers['characters']!.text = p.join(tmp.path, 'mine');
      prefs.controllers['backups']!.text = '';
      expect(prefs.refusedFields(), isEmpty);
    });
  });

  group('F2: "Choose a data folder" on a Java install', () {
    test("with Java PCGen's program there: used as a Java install, read only", () async {
      for (final marker in [...ConfigurationSettings.javaProgramFiles, ...ConfigurationSettings.javaProgramFolders]) {
        ConfigurationSettings.reset();
        PCGenSettings.reset();
        final dir = install('f2_${marker.replaceAll('.', '_')}', program: false);
        if (marker.contains('.')) {
          File(p.join(dir, marker)).writeAsStringSync('x');
        } else {
          Directory(p.join(dir, marker)).createSync();
        }
        expect(ConfigurationSettings.isJavaProgramFolder(dir), isTrue, reason: marker);
        expect(await FirstRunScreen.useDataFolder(dir), isTrue, reason: marker);
        expect(ConfigurationSettings.getJavaInstall(), dir, reason: marker);
        expect(ConfigurationSettings.isReadOnlyPath(p.join(dir, 'data', 'x.lst')), isTrue, reason: marker);
        expect(PCGenSettings.getVendorDataDir(), p.join(dir, 'vendordata'), reason: 'as the Java install button sets it');
      }
    });

    test('a data folder without the program stays a writable data folder', () async {
      final dir = install('f2_plain', program: false);
      expect(ConfigurationSettings.isJavaProgramFolder(dir), isFalse);
      expect(await FirstRunScreen.useDataFolder(dir), isTrue);
      expect(ConfigurationSettings.getJavaInstall(), isNull);
      expect(ConfigurationSettings.getPccFilesDir(), p.join(dir, 'data'));
      expect(ConfigurationSettings.isReadOnlyPath(p.join(dir, 'data', 'x.lst')), isFalse);
    });
  });

  test('B15: the migrate writer refuses a file in the install', () async {
    final dir = install('b15');
    await FirstRunScreen.useJavaInstall(dir);
    expect(() => CharacterFileIO.migrationTarget(p.join(dir, 'characters', 'Old.pcg')), throwsA(isA<FileSystemException>()));
    final mine = p.join(tmp.path, 'b15_mine', 'Old.pcg');
    expect(CharacterFileIO.migrationTarget(mine).path, p.join(tmp.path, 'b15_mine', 'Old.pcgft'));
  });

  group('B16: the LST converter writes nothing into the install', () {
    late String dir;
    late Uri pcc;
    setUp(() async {
      dir = install('b16_${DateTime.now().microsecondsSinceEpoch}');
      final src = Directory(p.join(tmp.path, 'b16_src_${DateTime.now().microsecondsSinceEpoch}'))..createSync();
      pcc = (File(p.join(src.path, 'probe.pcc'))..writeAsStringSync('CAMPAIGN:Probe\n')).uri;
      await FirstRunScreen.useJavaInstall(dir);
    });

    LSTConverter converter(String out) => LSTConverter(
          context: _Ctx(),
          rootDir: File.fromUri(pcc).parent,
          outDir: out,
          decider: _Decider(),
          changeLogWriter: StringBuffer(),
        );

    test('an output folder to make there is refused', () {
      final before = snapshot(dir);
      expect(() => converter(p.join(dir, 'converted')).processCampaign(_Camp(pcc)), throwsA(isA<FileSystemException>()));
      expect(snapshot(dir), before);
    });

    test('an output folder there already: the file is not written', () {
      final before = snapshot(dir);
      converter(p.join(dir, 'characters')).processCampaign(_Camp(pcc));
      expect(snapshot(dir), before);
    });

    test('outside the install it writes (the test reaches the write)', () {
      final out = p.join(tmp.path, 'b16_out_${DateTime.now().microsecondsSinceEpoch}');
      converter(out).processCampaign(_Camp(pcc));
      expect(File(p.join(out, 'probe.pcc')).existsSync(), isTrue);
    });
  });

  test('a read-only scratch install is unchanged after every write path', () async {
    final dir = install('ro_tree');
    await FirstRunScreen.useJavaInstall(dir);
    if (Platform.isWindows) Process.runSync('attrib', ['+R', p.join(dir, '*'), '/S', '/D']);
    addTearDown(() {
      if (Platform.isWindows) Process.runSync('attrib', ['-R', p.join(dir, '*'), '/S', '/D']);
    });
    final before = snapshot(dir);
    for (final target in [p.join(dir, 'characters'), p.join(dir, 'settings'), dir]) {
      // Character save (and its backup).
      expect(await CharacterSaver(ui: _Ui(), defaultDirectory: () async => tmp.path).save(_Char(p.join(target, 'probe.pcgft'))), isNull);
      // Install Data (a pack extracted there).
      final zip = File(p.join(tmp.path, 'pack.zip'))
        ..writeAsBytesSync(ZipEncoder().encode(Archive()..addFile(ArchiveFile('data/x/a.lst', 1, utf8.encode('A')))));
      await expectLater(DataManager.extractPack(zip, Directory(target)), throwsA(isA<FileSystemException>()));
      // Character archive import.
      final chars = File(p.join(tmp.path, 'chars.zip'))
        ..writeAsBytesSync(ZipEncoder().encode(Archive()..addFile(ArchiveFile('Probe.pcgft', 3, utf8.encode('PCG')))));
      await expectLater(CharacterArchiveManager().import(chars.path, destination: target), throwsA(isA<FileSystemException>()));
      // Migrate.
      expect(() => CharacterFileIO.migrationTarget(p.join(target, 'Old.pcg')), throwsA(isA<FileSystemException>()));
    }
    expect(snapshot(dir), before);
  });
}
