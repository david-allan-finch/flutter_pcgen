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

// FP-69, from the FP-58 app run (auditor points 6 to 8): the Data Packs page
// shows a pack whose data is already here as installed, says where packs are
// written, and installs a data set from a file: the port's .pcglst, or
// Java's .zip / .pcz with an install.lst (Java's Install Data takes those).
//
// The packs folder is a temp folder (DataManager.baseDirForTest), and the
// file dialog is replaced (DataPacksScreen.pickFileForTest).

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_manager.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_packs_screen.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// A Java data set: install.lst, data/ files, and an output sheet.
File buildJavaDataSet(Directory dir, String name, String key, {String mode = 'FP69'}) {
  final archive = Archive();
  void add(String n, String text) {
    final b = utf8.encode(text);
    archive.addFile(ArchiveFile(n, b.length, b));
  }

  add('install.lst', 'CAMPAIGN:$key\nDEST:VENDORDATA\n');
  add('data/$name/$name.pcc', 'CAMPAIGN:$key\nKEY:$key\nGAMEMODE:$mode\nCLASS:${name}_classes.lst\n');
  add('data/$name/${name}_classes.lst', 'CLASS:Javan\tHD:6\tTYPE:Base.PC\n');
  add('outputsheets/$name.htm', '<html></html>');
  return File(p.join(dir.path, '$name.zip'))..writeAsBytesSync(ZipEncoder().encode(archive));
}

void main() {
  late Directory tmp, docs;
  final settings = ConfigurationSettings.getInstance();
  late String? pccBefore;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('fp69s_');
    docs = Directory(p.join(tmp.path, 'documents', 'pcgen'));
    DataManager.baseDirForTest = docs.path;
    pccBefore = settings.getProperty(ConfigurationSettings.pccFilesDir);
    settings.setProperty(ConfigurationSettings.pccFilesDir,
        (Directory(p.join(tmp.path, 'app', 'data'))..createSync(recursive: true)).path);
    ConfigurationSettings.setPackRoot(null);
  });
  tearDown(() {
    DataPacksScreen.pickFileForTest = null;
    DataManager.baseDirForTest = null;
    ConfigurationSettings.setPackRoot(null);
    settings.setProperty(ConfigurationSettings.pccFilesDir, pccBefore ?? '@data');
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* released when the test process ends */}
  });

  Future<void> pumpScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: DataPacksScreen()));
    await pumpUntil(tester, () => find.byType(CircularProgressIndicator).evaluate().isEmpty);
  }

  testWidgets('the page says where packs are written (point 7)', (tester) async {
    await pumpScreen(tester);
    final note = find.byKey(const Key('packs_folder_note'));
    expect(note, findsOneWidget);
    expect(find.descendant(of: note, matching: find.textContaining(p.join(docs.path, 'data'))),
        findsOneWidget);
    expect(find.descendant(of: note, matching: find.textContaining(p.join(tmp.path, 'app', 'data'))),
        findsOneWidget, reason: "and that the app's data folder is read too");
  });

  testWidgets("FP-211e: at Java's default 1060x725 frame, Download selected is in view", (tester) async {
    tester.view.physicalSize = const Size(1060, 725);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: DataPacksScreen()));
    await pumpUntil(tester, () => find.byType(CircularProgressIndicator).evaluate().isEmpty);
    final r = tester.getRect(find.byKey(const Key('download_selected')));
    expect(r.bottom <= 725 && r.top >= 0, isTrue, reason: '$r');
  });

  testWidgets('FP-211d: the install folder is named once when the app reads data from it', (tester) async {
    settings.setProperty(ConfigurationSettings.pccFilesDir, p.join(docs.path, 'data'));
    await pumpScreen(tester);
    final note = find.byKey(const Key('packs_folder_note'));
    expect(find.descendant(of: note, matching: find.textContaining(p.join(docs.path, 'data'))), findsOneWidget);
    expect(find.descendant(of: note, matching: find.textContaining('read from there')), findsNothing);
  });

  testWidgets("a data set whose game mode's data is here is shown as installed; "
      'one whose is not can be chosen for download (point 6)', (tester) async {
    final c = Campaign()
      ..setName('FP69 Present 35e')
      ..setKeyName('FP69 Present 35e');
    c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), '35e');
    Globals.addCampaign(c);
    await pumpScreen(tester);

    // FP-192c: the data sets of the list the app carries.
    final srd = find.byKey(const Key('pack_set_35e_rsrd'));
    expect(srd, findsOneWidget);
    expect(find.descendant(of: srd, matching: find.text('Installed')), findsOneWidget);
    // FP-192d: a set is chosen with its box (then "Download selected").
    expect(find.byKey(const Key('choose_35e_rsrd')), findsNothing);
    expect(find.byKey(const Key('choose_pf1_core')), findsOneWidget, reason: 'no Pathfinder data here');
  });

  testWidgets("Install from a file: a Java data set's data/ files are installed "
      'into the packs folder, and found by the scan (point 8)', (tester) async {
    final zip = buildJavaDataSet(tmp, 'fp69java', 'FP69 Java Book');
    DataPacksScreen.pickFileForTest = () async => zip.path;
    await pumpScreen(tester);

    await tester.tap(find.byKey(const Key('install_from_file')));
    await pumpUntil(tester, () => find.textContaining('Installed FP69 Java Book').evaluate().isNotEmpty);
    expect(find.textContaining('Installed FP69 Java Book'), findsOneWidget);
    expect(find.textContaining('1 file(s) outside data/ are not'), findsOneWidget);
    expect(File(p.join(docs.path, 'data', 'fp69java', 'fp69java.pcc')).existsSync(), isTrue);
    expect(File(p.join(docs.path, 'outputsheets', 'fp69java.htm')).existsSync(), isFalse);
    expect(File(p.join(docs.path, 'install.lst')).existsSync(), isFalse);
    expect(find.text('FP69 Java Book'), findsWidgets, reason: 'listed as installed');
  });
}

/// Lets real file work run until [done], pumping frames.
Future<void> pumpUntil(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 40 && !done(); i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pump(const Duration(milliseconds: 500));
}
