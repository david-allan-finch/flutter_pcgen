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

// FP-7: saving and importing never write where the user did not choose.
// No network. Every file lives in a temp folder; the real characters folder
// of the PC running the tests is only listed (before and after) to prove it
// was not touched.

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_pcgen/src/gui2/startup/archive_paths.dart';
import 'package:flutter_pcgen/src/gui2/startup/character_archive_manager.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_manager.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/io/character_saver.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class FakeUi implements SaveUi {
  final choices = <String?>[]; // answers of the chooser, in order
  final confirms = <bool>[]; // answers to "replace?", in order
  final chooserDirs = <String>[];
  final suggested = <String>[];
  final asked = <String>[];
  final errors = <String>[];

  @override
  Future<String?> chooseSaveFile({
    required String initialDirectory,
    required String suggestedName,
    required String extension,
  }) async {
    chooserDirs.add(initialDirectory);
    suggested.add(suggestedName);
    return choices.isEmpty ? null : choices.removeAt(0);
  }

  @override
  Future<bool> confirmOverwrite(String path) async {
    asked.add(path);
    return confirms.isEmpty ? false : confirms.removeAt(0);
  }

  @override
  void showError(String message) => errors.add(message);

  final infos = <String>[];
  @override
  void showInfo(String message) => infos.add(message);
}

class FakeChar implements SaveTarget {
  FakeChar(this.name, this.text, {this.filePath});
  @override
  String? filePath;
  @override
  final String name;
  String text;
  bool fail = false;
  @override
  String content() => fail ? throw StateError('writer failed') : text;
}

/// The characters folders this PC's app and Java PCGen would use.
List<String> realCharacterFolders() {
  final out = <String>{};
  final profile = Platform.environment['USERPROFILE'] ??
      Platform.environment['HOME'];
  if (profile != null) {
    out.add(p.join(profile, 'Documents', 'PCGen', 'characters'));
  }
  if (Platform.isWindows) {
    final r = Process.runSync('powershell', [
      '-NoProfile',
      '-Command',
      "[Environment]::GetFolderPath('MyDocuments')"
    ]);
    final docs = (r.stdout as String).trim();
    if (docs.isNotEmpty) out.add(p.join(docs, 'PCGen', 'characters'));
  }
  return out.toList();
}

bool underRealFolder(String path) => realCharacterFolders().any((r) =>
    p.equals(r, path) || p.isWithin(r, p.normalize(p.absolute(path))));

String snapshot(String dir) {
  final d = Directory(dir);
  if (!d.existsSync()) return '(none)';
  final rows = [
    for (final f in d.listSync(recursive: true).whereType<File>())
      '${f.path}|${f.lengthSync()}|${f.lastModifiedSync().toIso8601String()}'
  ]..sort();
  return rows.join('\n');
}

void main() {
  late Directory tmp;
  late String charDir;
  late FakeUi ui;
  late CharacterSaver saver;
  final written = <String>[];
  final realBefore = <String, String>{};

  setUpAll(() {
    for (final r in realCharacterFolders()) {
      realBefore[r] = snapshot(r);
    }
  });

  tearDownAll(() {
    for (final r in realBefore.keys) {
      expect(snapshot(r), realBefore[r],
          reason: 'the real characters folder $r changed during the tests');
    }
    expect(written.where(underRealFolder), isEmpty);
  });

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('fp7_');
    charDir = p.join(tmp.path, 'Documents', 'PCGen', 'characters');
    Directory(charDir).createSync(recursive: true);
    ui = FakeUi();
    saver = CharacterSaver(ui: ui, defaultDirectory: () async => charDir);
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  Future<String?> track(Future<String?> f) async {
    final r = await f;
    if (r != null) written.add(r);
    return r;
  }

  File file(String rel, [String? text]) {
    final f = File(p.join(tmp.path, rel));
    if (text != null) {
      f.parent.createSync(recursive: true);
      f.writeAsStringSync(text);
    }
    return f;
  }

  group('Save', () {
    test('writes back to the file the character was opened from', () async {
      final own = file('elsewhere/Tordek.pcgft', 'old');
      final c = FakeChar('Tordek', 'new', filePath: own.path);
      expect(await track(saver.save(c)), own.path);
      expect(own.readAsStringSync(), 'new');
      expect(ui.chooserDirs, isEmpty, reason: 'no chooser for a known file');
      expect(File(p.join(charDir, 'Tordek.pcgft')).existsSync(), isFalse);
    });

    test('keeps the old file as <file>.bak beside it, as Java does', () async {
      final own = file('a/Tordek.pcgft', 'v1');
      final c = FakeChar('Tordek', 'v2', filePath: own.path);
      await track(saver.save(c));
      expect(File('${own.path}.bak').readAsStringSync(), 'v1');
      c.text = 'v3';
      await track(saver.save(c));
      expect(File('${own.path}.bak').readAsStringSync(), 'v2',
          reason: 'an older .bak is replaced');
      expect(own.readAsStringSync(), 'v3');
    });

    test('no .bak for an empty or new file, or with backups off', () async {
      final empty = file('a/Empty.pcgft', '');
      await track(saver.save(FakeChar('E', 'x', filePath: empty.path)));
      expect(File('${empty.path}.bak').existsSync(), isFalse);
      final off = CharacterSaver(
          ui: ui, defaultDirectory: () async => charDir, createBackup: false);
      final f = file('a/Off.pcgft', 'old');
      await track(off.save(FakeChar('O', 'new', filePath: f.path)));
      expect(File('${f.path}.bak').existsSync(), isFalse);
    });

    test('a new character goes through the chooser, at the default folder',
        () async {
      final target = p.join(tmp.path, 'picked', 'Mialee.pcgft');
      ui.choices.add(target);
      final c = FakeChar('Mialee', 'pcg');
      expect(await track(saver.save(c)), target);
      expect(ui.chooserDirs.single, charDir);
      expect(ui.suggested.single, 'Mialee.pcgft');
      expect(c.filePath, target);
      expect(File(target).readAsStringSync(), 'pcg');
    });

    test('cancelling the chooser writes nothing', () async {
      final c = FakeChar('Mialee', 'pcg');
      expect(await saver.save(c), isNull);
      expect(c.filePath, isNull);
      expect(Directory(charDir).listSync(), isEmpty);
    });

    test('a failing writer leaves the file and makes no .bak', () async {
      final own = file('a/T.pcgft', 'safe');
      final c = FakeChar('T', 'x', filePath: own.path)..fail = true;
      expect(await saver.save(c), isNull);
      expect(own.readAsStringSync(), 'safe');
      expect(File('${own.path}.bak').existsSync(), isFalse);
      expect(ui.errors, isNotEmpty);
      expect(ui.chooserDirs, isEmpty,
          reason: 'a content failure does not open the chooser (N2)');
    });

    test('a failing writer in Save As asks once, not again and again (N2)',
        () async {
      final c = FakeChar('T', 'x')..fail = true;
      ui.choices.addAll([p.join(tmp.path, 'a', 'T.pcgft'), p.join(tmp.path, 'b', 'T.pcgft')]);
      expect(await saver.saveAs(c), isNull);
      expect(ui.chooserDirs, hasLength(1));
      expect(ui.errors, hasLength(1));
      expect(c.filePath, isNull);
    });

    test('a failed Save As keeps the character on its old file (N1)',
        () async {
      final own = file('a/Tordek.pcgft', 'v1');
      file('blocker', 'a file, so no folder can be made under it');
      final c = FakeChar('Tordek', 'v2', filePath: own.path);
      ui.choices.addAll([p.join(tmp.path, 'blocker', 'Tordek.pcgft'), null]);
      expect(await saver.saveAs(c), isNull);
      expect(ui.errors.single, startsWith('Could not save to'));
      expect(c.filePath, own.path);
      expect(own.readAsStringSync(), 'v1');
    });
  });

  group('Save As', () {
    test('always asks for a file, even with a known one', () async {
      final own = file('a/Tordek.pcgft', 'old');
      ui.choices.add(p.join(tmp.path, 'b', 'Copy'));
      final c = FakeChar('Tordek', 'new', filePath: own.path);
      final path = await track(saver.saveAs(c));
      expect(path, p.join(tmp.path, 'b', 'Copy.pcgft'), reason: '.pcgft added');
      expect(ui.chooserDirs.single, p.dirname(own.path));
      expect(own.readAsStringSync(), 'old');
      expect(c.filePath, path);
    });

    test('overwriting another existing file needs a yes', () async {
      final other = file('b/Other.pcgft', 'theirs');
      final c = FakeChar('Tordek', 'mine');
      ui.choices.addAll([other.path, null]); // "no", then cancel
      ui.confirms.add(false);
      expect(await saver.saveAs(c), isNull);
      expect(ui.asked, [other.path]);
      expect(other.readAsStringSync(), 'theirs');

      ui.choices.add(other.path);
      ui.confirms.add(true);
      expect(await track(saver.saveAs(c)), other.path);
      expect(other.readAsStringSync(), 'mine');
      expect(File('${other.path}.bak').readAsStringSync(), 'theirs');
    });

    test('a same-named file in another folder still asks (Java would not)',
        () async {
      final own = file('a/Tordek.pcgft', 'own');
      final twin = file('b/Tordek.pcgft', 'twin');
      ui.choices.add(twin.path);
      ui.confirms.add(false);
      await saver.saveAs(FakeChar('Tordek', 'x', filePath: own.path));
      expect(ui.asked, [twin.path]);
      expect(twin.readAsStringSync(), 'twin');
    });

    test('choosing a folder is refused and asks again', () async {
      final dir = Directory(p.join(tmp.path, 'folder.pcgft'))..createSync();
      ui.choices.addAll([dir.path, null]);
      expect(await saver.saveAs(FakeChar('T', 'x')), isNull);
      expect(ui.errors.single, contains('is a folder'));
      expect(ui.chooserDirs, hasLength(2));
    });
  });

  group('Save New Version', () {
    test('a new file beside the own file, never over one', () async {
      final own = file('a/Tordek.pcgft', 'v1');
      file('a/Tordek_L2.pcgft', 'existing');
      final c = FakeChar('Tordek', 'v2', filePath: own.path);
      final path = await track(saver.saveNewVersion(c, 'Tordek_L2'));
      expect(path, p.join(tmp.path, 'a', 'Tordek_L2_2.pcgft'));
      expect(File(p.join(tmp.path, 'a', 'Tordek_L2.pcgft')).readAsStringSync(),
          'existing');
      expect(own.readAsStringSync(), 'v1');
      expect(c.filePath, path);
    });

    test('a character with no file goes through the chooser', () async {
      ui.choices.add(p.join(tmp.path, 'x', 'New.pcgft'));
      await track(saver.saveNewVersion(FakeChar('New', 'v'), 'New_L1'));
      expect(ui.chooserDirs.single, charDir);
    });
  });

  group('FP-30: the port saves .pcgft and never writes a Java .pcg', () {
    test('one constant sets the save extension; both kinds open', () {
      expect(CharacterSaver.saveExtension, 'pcgft');
      expect(CharacterSaver.isCharacterFile('a/Tordek.pcg'), isTrue);
      expect(CharacterSaver.isCharacterFile('a/Tordek.PCGFT'), isTrue);
      expect(CharacterSaver.isCharacterFile('a/Tordek.pcg.bak'), isFalse);
      expect(CharacterSaver.savePathFor(p.join('a', 'Tordek.pcg')),
          p.join('a', 'Tordek.pcgft'));
    });

    test('Save of a character opened from foo.pcg writes foo.pcgft beside it',
        () async {
      final java = file('a/Tordek.pcg', 'java text');
      final time = java.lastModifiedSync();
      final c = FakeChar('Tordek', 'port text', filePath: java.path);
      final ft = p.setExtension(java.path, '.pcgft');
      expect(await track(saver.save(c)), ft);
      expect(File(ft).readAsStringSync(), 'port text');
      expect(c.filePath, ft, reason: 'later saves go to the .pcgft');
      expect(ui.chooserDirs, isEmpty);
      c.text = 'port text 2';
      await track(saver.save(c));
      expect(File('$ft.bak').readAsStringSync(), 'port text',
          reason: 'FP-7 .bak rules apply to .pcgft');
      // The Java file: same bytes, same time, no .bak made from it.
      expect(java.readAsStringSync(), 'java text');
      expect(java.lastModifiedSync(), time);
      expect(File('${java.path}.bak').existsSync(), isFalse);
    });

    test('an existing foo.pcgft is not replaced without a yes', () async {
      final java = file('a/Tordek.pcg', 'java text');
      final ft = file('a/Tordek.pcgft', 'older port save');
      final c = FakeChar('Tordek', 'new', filePath: java.path);
      ui.confirms.add(false); // "no" -> Save As, then cancel
      expect(await saver.save(c), isNull);
      expect(ui.asked, [ft.path]);
      expect(ui.chooserDirs, hasLength(1));
      expect(ft.readAsStringSync(), 'older port save');
      expect(c.filePath, java.path);
      ui.confirms.add(true);
      expect(await track(saver.save(c)), ft.path);
      expect(ft.readAsStringSync(), 'new');
      expect(java.readAsStringSync(), 'java text');
    });

    test('Save As offers .pcgft and turns a chosen .pcg into .pcgft', () async {
      final java = file('a/Tordek.pcg', 'java text');
      final other = file('b/Other.pcg', 'other java text');
      final c = FakeChar('Tordek', 'port', filePath: java.path);
      ui.choices.add(other.path);
      final path = await track(saver.saveAs(c));
      expect(ui.suggested.single, 'Tordek.pcgft');
      expect(path, p.setExtension(other.path, '.pcgft'));
      expect(other.readAsStringSync(), 'other java text');
      expect(ui.asked, isEmpty, reason: 'Other.pcgft did not exist');
      expect(java.readAsStringSync(), 'java text');
      // R2: the user is told where the save went and that the .pcg is untouched.
      expect(ui.infos.single,
          'Saved as Other.pcgft. The PCGen file Other.pcg was not changed.');
    });

    test('Save As to a new .pcg name says the port saves .pcgft (R2)', () async {
      final c = FakeChar('Tordek', 'port');
      ui.choices.add(p.join(tmp.path, 'c', 'New.pcg'));
      final path = await track(saver.saveAs(c));
      expect(path, p.join(tmp.path, 'c', 'New.pcgft'));
      expect(File(p.join(tmp.path, 'c', 'New.pcg')).existsSync(), isFalse);
      expect(ui.infos.single, contains('Saved as New.pcgft'));
    });

    test('Save As to a .pcgft name shows no extra message (R2)', () async {
      final c = FakeChar('Tordek', 'port');
      ui.choices.add(p.join(tmp.path, 'c', 'Plain.pcgft'));
      await track(saver.saveAs(c));
      expect(ui.infos, isEmpty);
    });

    test('Save New Version from a .pcg writes a .pcgft beside it', () async {
      final java = file('a/Tordek.pcg', 'java text');
      final c = FakeChar('Tordek', 'v2', filePath: java.path);
      expect(await track(saver.saveNewVersion(c, 'Tordek_L2')),
          p.join(tmp.path, 'a', 'Tordek_L2.pcgft'));
      expect(java.readAsStringSync(), 'java text');
    });

    test('JSON export is unchanged and never a .pcg', () async {
      ui.choices.add(p.join(tmp.path, 'j', 'T.pcg'));
      final path = await track(saver.saveAs(FakeChar('T', '{}'), extension: 'json'));
      expect(path, p.join(tmp.path, 'j', 'T.json'));
    });

    test('the last guard refuses a .pcg path the chooser returns (review N2)',
        () async {
      // extension: 'pcg' keeps the chosen .pcg as it is, so the path reaches
      // _write unchanged; every real caller would already have made it .pcgft.
      final java = file('a/Tordek.pcg', 'java text');
      final time = java.lastModifiedSync();
      final fresh = p.join(tmp.path, 'b', 'New.pcg');
      ui.choices.addAll([java.path, fresh]);
      ui.confirms.add(true); // "replace Tordek.pcg?" -> yes; the guard still refuses
      final c = FakeChar('Tordek', 'port text');
      expect(await saver.saveAs(c, extension: 'pcg'), isNull);
      expect(ui.errors.single, contains('never writes .pcg'));
      expect(ui.chooserDirs, hasLength(1), reason: 'a refusal does not ask again');
      expect(c.filePath, isNull);
      expect(java.readAsStringSync(), 'java text');
      expect(java.lastModifiedSync(), time);
      expect(File('${java.path}.bak').existsSync(), isFalse);

      ui.errors.clear();
      ui.choices.add(fresh);
      expect(await saver.saveAs(c, extension: 'pcg'), isNull);
      expect(ui.errors.single, contains('never writes .pcg'));
      expect(File(fresh).existsSync(), isFalse);
      expect(Directory(p.dirname(fresh)).existsSync(), isFalse);
    });

    test('backupFor never renames a .pcg (review N1)', () {
      final java = file('a/Tordek.pcg', 'java text');
      final time = java.lastModifiedSync();
      expect(() => CharacterSaver.backupFor(java), throwsStateError);
      expect(java.readAsStringSync(), 'java text');
      expect(java.lastModifiedSync(), time);
      expect(File('${java.path}.bak').existsSync(), isFalse);
      final ft = file('a/Tordek.pcgft', 'port text');
      expect(CharacterSaver.backupFor(ft), '${ft.path}.bak');
    });

    test('a real character: open .pcg, save, reopen the .pcgft', () async {
      final javaDir = Platform.environment['FP_PCGEN_JAVA'] ??
          'P:/projects/personal/teamPersonal/wt/pcgen-java';
      final src = File(p.join(javaDir, 'code', 'testsuite', 'PCGfiles', '35e_Bard.pcg'));
      if (!src.existsSync()) {
        markTestSkipped('pcgen-java test characters not found at $javaDir');
        return;
      }
      final java = File(p.join(tmp.path, 'chars', '35e_Bard.pcg'))
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(src.readAsBytesSync());
      final bytes = java.readAsBytesSync();
      final time = java.lastModifiedSync();

      final opened = await CharacterFileIO.load(java.path);
      expect(opened, isNotNull);
      final saved = await track(CharacterFileIO.save(saver, opened!));
      expect(saved, p.join(tmp.path, 'chars', '35e_Bard.pcgft'));
      expect(java.readAsBytesSync(), bytes);
      expect(java.lastModifiedSync(), time);

      final reopened = await CharacterFileIO.load(saved!);
      expect(reopened, isNotNull);
      expect(reopened!.getName(), opened.getName());
      // The writer's save counter and save time change on every save, by
      // design; every other line must come back the same.
      List<String> stable(String t) => t
          .split(RegExp(r'\r?\n'))
          .where((l) => !l.startsWith('FLUTTERPCG_SAVEVERSION:') &&
              !l.startsWith('FLUTTERPCG_SAVED:'))
          .toList();
      int counter(String t) => int.parse(RegExp(r'FLUTTERPCG_SAVEVERSION:(\d+)')
          .firstMatch(t)!.group(1)!);
      final onDisk = File(saved).readAsStringSync();
      final again = CharacterFileIO.saveText(reopened);
      expect(stable(again), stable(onDisk),
          reason: 'reopening the .pcgft gives the same character');
      expect(counter(again), counter(onDisk) + 1);
    });
  });

  test('"Update Character Files" is switched off', () async {
    expect(CharacterFileIO.migrationEnabled, isFalse);
    await expectLater(
        CharacterFileIO.migrateAllCharacters(), throwsA(isA<StateError>()));
  });

  group('archives', () {
    List<int> zip(Map<String, String> entries) {
      final a = Archive();
      entries.forEach((name, text) {
        final b = utf8.encode(text);
        a.addFile(ArchiveFile(name, b.length, b));
      });
      return ZipEncoder().encode(a);
    }

    test('safeEntryPath refuses every way out of the target', () {
      final t = p.join(tmp.path, 'target');
      expect(safeEntryPath(t, 'a/b.pcg'), p.join(t, 'a', 'b.pcg'));
      for (final bad in [
        '../x.pcg', '..\\..\\x.pcg', 'a/../../x.pcg', '/x.pcg', '\\x.pcg',
        'C:\\x.pcg', 'c:x.pcg', '', '.', 'a/..',
      ]) {
        expect(safeEntryPath(t, bad), isNull, reason: bad);
      }
    });

    test('character import goes into the chosen folder only', () async {
      final dest = p.join(tmp.path, 'chosen');
      final pcgch = file('in.pcgch')
        ..writeAsBytesSync(zip({'characters.json': '{}', 'A.pcg': 'a'}));
      final names = await CharacterArchiveManager()
          .import(pcgch.path, destination: dest);
      expect(names, ['A']);
      expect(File(p.join(dest, 'A.pcgft')).readAsStringSync(), 'a',
          reason: 'FP-30: imported as .pcgft, bytes unchanged');
      expect(File(p.join(dest, 'A.pcg')).existsSync(), isFalse);
      written.add(p.join(dest, 'A.pcgft'));
    });

    test('character import with a zip-slip entry writes nothing', () async {
      // Nested, so that even a broken check lands inside the temp folder.
      final dest = p.join(tmp.path, 'x', 'y', 'chosen');
      final pcgch = file('evil.pcgch')
        ..writeAsBytesSync(zip({'A.pcg': 'a', '../../evil.pcg': 'x'}));
      await expectLater(
          CharacterArchiveManager().import(pcgch.path, destination: dest),
          throwsA(isA<UnsafeArchiveEntryException>()));
      expect(Directory(dest).existsSync(), isFalse);
      expect(File(p.join(tmp.path, 'x', 'evil.pcg')).existsSync(), isFalse);
    });

    test('import never replaces a file without being asked to', () async {
      final dest = p.join(tmp.path, 'chosen');
      final java = file('chosen/A.pcg', 'java file');
      final javaTime = java.lastModifiedSync();
      file('chosen/A.pcgft', 'mine');
      file('chosen/A_imported.pcgft', 'earlier import');
      final pcgch = file('in.pcgch')..writeAsBytesSync(zip({'A.pcg': 'new'}));
      await CharacterArchiveManager().import(pcgch.path, destination: dest);
      expect(File(p.join(dest, 'A.pcgft')).readAsStringSync(), 'mine');
      expect(File(p.join(dest, 'A_imported.pcgft')).readAsStringSync(),
          'earlier import');
      expect(File(p.join(dest, 'A_imported_2.pcgft')).readAsStringSync(), 'new');

      await CharacterArchiveManager()
          .import(pcgch.path, destination: dest, overwrite: true);
      expect(File(p.join(dest, 'A.pcgft')).readAsStringSync(), 'new');
      expect(File(p.join(dest, 'A.pcgft.bak')).readAsStringSync(), 'mine');
      // FP-30: the Java file beside them is never written, even with overwrite.
      expect(java.readAsStringSync(), 'java file');
      expect(java.lastModifiedSync(), javaTime);
      expect(File(p.join(dest, 'A.pcg.bak')).existsSync(), isFalse);
    });

    test('a data pack extracts inside its folder', () async {
      final dest = Directory(p.join(tmp.path, 'pcgen'))..createSync();
      final pack = file('p.pcglst')
        ..writeAsBytesSync(zip({
          'pack.json': '{"id":"x"}',
          'data/x/x.pcc': 'CAMPAIGN:X',
        }));
      await DataManager.extractPack(pack, dest);
      expect(File(p.join(dest.path, 'data', 'x', 'x.pcc')).existsSync(), isTrue);
      expect(File(p.join(dest.path, 'pack.json')).existsSync(), isFalse);
    });

    test('a data pack with a zip-slip or characters entry writes nothing',
        () async {
      final dest = Directory(p.join(tmp.path, 'pcgen'))..createSync();
      for (final bad in ['../evil.lst', 'characters/Tordek.pcg',
          'Characters/x.pcg']) {
        final pack = file('bad.pcglst')
          ..writeAsBytesSync(zip({'data/ok.lst': 'ok', bad: 'x'}));
        await expectLater(DataManager.extractPack(pack, dest),
            throwsA(isA<UnsafeArchiveEntryException>()), reason: bad);
        expect(dest.listSync(), isEmpty, reason: bad);
        expect(File(p.join(tmp.path, 'evil.lst')).existsSync(), isFalse);
      }
    });
  });

  test('the guard knows this PC\'s real characters folder', () {
    final real = realCharacterFolders();
    expect(real, isNotEmpty);
    expect(underRealFolder(p.join(real.first, 'Tordek.pcg')), isTrue);
    expect(underRealFolder(p.join(tmp.path, 'Tordek.pcg')), isFalse);
  });
}
