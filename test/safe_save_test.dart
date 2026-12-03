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
      final own = file('elsewhere/Tordek.pcg', 'old');
      final c = FakeChar('Tordek', 'new', filePath: own.path);
      expect(await track(saver.save(c)), own.path);
      expect(own.readAsStringSync(), 'new');
      expect(ui.chooserDirs, isEmpty, reason: 'no chooser for a known file');
      expect(File(p.join(charDir, 'Tordek.pcg')).existsSync(), isFalse);
    });

    test('keeps the old file as <file>.bak beside it, as Java does', () async {
      final own = file('a/Tordek.pcg', 'v1');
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
      final empty = file('a/Empty.pcg', '');
      await track(saver.save(FakeChar('E', 'x', filePath: empty.path)));
      expect(File('${empty.path}.bak').existsSync(), isFalse);
      final off = CharacterSaver(
          ui: ui, defaultDirectory: () async => charDir, createBackup: false);
      final f = file('a/Off.pcg', 'old');
      await track(off.save(FakeChar('O', 'new', filePath: f.path)));
      expect(File('${f.path}.bak').existsSync(), isFalse);
    });

    test('a new character goes through the chooser, at the default folder',
        () async {
      final target = p.join(tmp.path, 'picked', 'Mialee.pcg');
      ui.choices.add(target);
      final c = FakeChar('Mialee', 'pcg');
      expect(await track(saver.save(c)), target);
      expect(ui.chooserDirs.single, charDir);
      expect(ui.suggested.single, 'Mialee.pcg');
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
      final own = file('a/T.pcg', 'safe');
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
      ui.choices.addAll([p.join(tmp.path, 'a', 'T.pcg'), p.join(tmp.path, 'b', 'T.pcg')]);
      expect(await saver.saveAs(c), isNull);
      expect(ui.chooserDirs, hasLength(1));
      expect(ui.errors, hasLength(1));
      expect(c.filePath, isNull);
    });

    test('a failed Save As keeps the character on its old file (N1)',
        () async {
      final own = file('a/Tordek.pcg', 'v1');
      file('blocker', 'a file, so no folder can be made under it');
      final c = FakeChar('Tordek', 'v2', filePath: own.path);
      ui.choices.addAll([p.join(tmp.path, 'blocker', 'Tordek.pcg'), null]);
      expect(await saver.saveAs(c), isNull);
      expect(ui.errors.single, startsWith('Could not save to'));
      expect(c.filePath, own.path);
      expect(own.readAsStringSync(), 'v1');
    });
  });

  group('Save As', () {
    test('always asks for a file, even with a known one', () async {
      final own = file('a/Tordek.pcg', 'old');
      ui.choices.add(p.join(tmp.path, 'b', 'Copy'));
      final c = FakeChar('Tordek', 'new', filePath: own.path);
      final path = await track(saver.saveAs(c));
      expect(path, p.join(tmp.path, 'b', 'Copy.pcg'), reason: '.pcg added');
      expect(ui.chooserDirs.single, p.dirname(own.path));
      expect(own.readAsStringSync(), 'old');
      expect(c.filePath, path);
    });

    test('overwriting another existing file needs a yes', () async {
      final other = file('b/Other.pcg', 'theirs');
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
      final own = file('a/Tordek.pcg', 'own');
      final twin = file('b/Tordek.pcg', 'twin');
      ui.choices.add(twin.path);
      ui.confirms.add(false);
      await saver.saveAs(FakeChar('Tordek', 'x', filePath: own.path));
      expect(ui.asked, [twin.path]);
      expect(twin.readAsStringSync(), 'twin');
    });

    test('choosing a folder is refused and asks again', () async {
      final dir = Directory(p.join(tmp.path, 'folder.pcg'))..createSync();
      ui.choices.addAll([dir.path, null]);
      expect(await saver.saveAs(FakeChar('T', 'x')), isNull);
      expect(ui.errors.single, contains('is a folder'));
      expect(ui.chooserDirs, hasLength(2));
    });
  });

  group('Save New Version', () {
    test('a new file beside the own file, never over one', () async {
      final own = file('a/Tordek.pcg', 'v1');
      file('a/Tordek_L2.pcg', 'existing');
      final c = FakeChar('Tordek', 'v2', filePath: own.path);
      final path = await track(saver.saveNewVersion(c, 'Tordek_L2'));
      expect(path, p.join(tmp.path, 'a', 'Tordek_L2_2.pcg'));
      expect(File(p.join(tmp.path, 'a', 'Tordek_L2.pcg')).readAsStringSync(),
          'existing');
      expect(own.readAsStringSync(), 'v1');
      expect(c.filePath, path);
    });

    test('a character with no file goes through the chooser', () async {
      ui.choices.add(p.join(tmp.path, 'x', 'New.pcg'));
      await track(saver.saveNewVersion(FakeChar('New', 'v'), 'New_L1'));
      expect(ui.chooserDirs.single, charDir);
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
      return ZipEncoder().encode(a)!;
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
      expect(File(p.join(dest, 'A.pcg')).readAsStringSync(), 'a');
      written.add(p.join(dest, 'A.pcg'));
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
      file('chosen/A.pcg', 'mine');
      file('chosen/A_imported.pcg', 'earlier import');
      final pcgch = file('in.pcgch')..writeAsBytesSync(zip({'A.pcg': 'new'}));
      await CharacterArchiveManager().import(pcgch.path, destination: dest);
      expect(File(p.join(dest, 'A.pcg')).readAsStringSync(), 'mine');
      expect(File(p.join(dest, 'A_imported.pcg')).readAsStringSync(),
          'earlier import');
      expect(File(p.join(dest, 'A_imported_2.pcg')).readAsStringSync(), 'new');

      await CharacterArchiveManager()
          .import(pcgch.path, destination: dest, overwrite: true);
      expect(File(p.join(dest, 'A.pcg')).readAsStringSync(), 'new');
      expect(File(p.join(dest, 'A.pcg.bak')).readAsStringSync(), 'mine');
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
