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

// FP-192c ac-check (leader, for 192d): the app's start-up rolls back an
// install a crash left half done, before it reads the data folder. Without
// the DataDownloads.recoverAtStart() call in app.dart _checkData this fails.
// The app is started once per test file (see fp203_startup_first_run_test).
// Temp folders only.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_pcgen/src/app.dart';
import 'package:flutter_pcgen/src/data_pack/pack_downloader.dart';
import 'package:flutter_pcgen/src/data_pack/pack_list.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_manager.dart';
import 'package:flutter_pcgen/src/gui2/startup/first_run_screen.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

Uint8List zipOf(Map<String, String> files) {
  final a = Archive();
  for (final e in files.entries) {
    final b = utf8.encode(e.value);
    a.addFile(ArchiveFile(e.key, b.length, b));
  }
  return Uint8List.fromList(ZipEncoder().encode(a));
}

PackList listOf(String pin, Uint8List zip) => PackList(
      pin: pin,
      portCommit: 'c' * 40,
      zips: [PackZip(name: 's.zip', size: zip.length, sha256: sha256.convert(zip).toString(), files: 2)],
      sets: [
        const PackSet(id: 's', name: 'Set S', gameMode: 'gm', source: 'data/gm/s', licence: 'OGL 1.0a', size: 0,
            needs: ['s.zip'], folders: []),
      ],
    );

/// Every file under [dir] with its SHA-256, the download cache aside (a
/// verified zip stays cached whatever happens to its install).
Map<String, String> snapshot(Directory dir) => {
      for (final e in dir.listSync(recursive: true))
        if (e is File && !p.relative(e.path, from: dir.path).startsWith('downloads')) p.relative(e.path, from: dir.path).replaceAll(r'\', '/'): sha256.convert(e.readAsBytesSync()).toString(),
    };

void main() {
  late Directory tmp;
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp192d_start_'));
  tearDown(() {
    ConfigurationSettings.devLookup = true;
    ConfigurationSettings.exeDirForTest = null;
    ConfigurationSettings.setPackRoot(null);
    DataManager.baseDirForTest = null;
    PackInstaller.failAfterStepsForTest = null;
    PackInstaller.rollbackForTest = true;
  });

  testWidgets('a crash journal is rolled back at start-up, before the data is read', (tester) async {
    HttpOverrides.global = null;
    final base = Directory(p.join(tmp.path, 'appdata'))..createSync();
    final served = Directory(p.join(tmp.path, 'served'))..createSync();
    DataManager.baseDirForTest = base.path;
    ConfigurationSettings.devLookup = false;
    ConfigurationSettings.exeDirForTest = (Directory(p.join(tmp.path, 'exe'))..createSync()).path;

    late Map<String, String> before;
    await tester.runAsync(() async {
      final v1 = zipOf({'data/gm/s/s.pcc': 'CAMPAIGN:S\n', 'data/gm/s/a.lst': 'version 1\n'});
      File(p.join(served.path, 's.zip')).writeAsBytesSync(v1);
      await DataDownloads.installSet(DataManager(), listOf('1' * 40, v1), 's', FolderPackSource(served.path));
      before = snapshot(base);
      // Version 2 "crashes" part way: the files half moved, the journal left.
      final v2 = zipOf({'data/gm/s/s.pcc': 'CAMPAIGN:S\n', 'data/gm/s/a.lst': 'version 2\n', 'data/gm/s/b.lst': 'new\n'});
      File(p.join(served.path, 's.zip')).writeAsBytesSync(v2);
      PackInstaller.failAfterStepsForTest = 3;
      PackInstaller.rollbackForTest = false; // as a crash: nothing rolls back now
      try {
        await DataDownloads.installSet(DataManager(), listOf('2' * 40, v2), 's', FolderPackSource(served.path));
        fail('the install should stop');
      } on StateError {/* the crash */}
      PackInstaller.failAfterStepsForTest = null;
      PackInstaller.rollbackForTest = true;
    });
    expect(Directory(p.join(base.path, 'staging')).existsSync(), isTrue, reason: 'the crash left its journal');
    expect(snapshot(base), isNot(before), reason: 'and a half-done folder');

    await tester.pumpWidget(const PCGenApp());
    for (var i = 0; i < 40 && find.byType(FirstRunScreen).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(find.byType(FirstRunScreen), findsOneWidget, reason: 'no system data here: the start-up got that far');
    expect(Directory(p.join(base.path, 'staging')).existsSync(), isFalse);
    expect(snapshot(base), before, reason: 'rolled back to version 1');
    expect(File(p.join(base.path, 'data/gm/s/a.lst')).readAsStringSync(), 'version 1\n');
  });
}
