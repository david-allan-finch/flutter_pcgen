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

// FP-203 (FP-192a ac-check B5): the start-up wiring in app.dart _checkData.
// A release build whose app data folder cannot be made shows the error screen (FP-192a R1 N4), not the first-run screen.
// The app is started once per test file: PCGenApp hands the
// UIPropertyContext.instance singleton to a ChangeNotifierProvider(create:),
// which disposes it when the app goes, so a second PCGenApp in the same
// process fails ("used after being disposed"). Temp folders only.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/app.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_manager.dart';
import 'package:flutter_pcgen/src/gui2/startup/first_run_screen.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tmp;
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp203b5_'));
  tearDown(() {
    ConfigurationSettings.devLookup = true;
    ConfigurationSettings.exeDirForTest = null;
    ConfigurationSettings.setPackRoot(null);
    DataManager.baseDirForTest = null;
  });

  testWidgets('B5: a release build whose app data folder cannot be made shows the error screen', (tester) async {
    ConfigurationSettings.devLookup = false;
    ConfigurationSettings.exeDirForTest = (Directory(p.join(tmp.path, 'b5_exe'))..createSync()).path;
    // A file where the app data folder should be: it cannot be made.
    DataManager.baseDirForTest = (File(p.join(tmp.path, 'b5_appdata'))..writeAsStringSync('x')).path;
    await tester.pumpWidget(const PCGenApp());
    for (var i = 0; i < 20 && find.byKey(const ValueKey('dataFolderError')).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(find.byKey(const ValueKey('dataFolderError')), findsOneWidget);
    expect(find.byType(FirstRunScreen), findsNothing);
  });
}
