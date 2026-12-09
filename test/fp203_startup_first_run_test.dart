// FP-203 (FP-192a ac-check B6): the start-up wiring in app.dart _checkData.
// With no game data the first-run screen shows (FP-192 criterion 6).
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
import 'package:flutter_pcgen/src/system/user_folders.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tmp;
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp203b6_'));
  tearDown(() {
    ConfigurationSettings.devLookup = true;
    ConfigurationSettings.exeDirForTest = null;
    ConfigurationSettings.setPackRoot(null);
    DataManager.baseDirForTest = null;
  });

  testWidgets('B6: with no game data the first-run screen shows', (tester) async {
    ConfigurationSettings.devLookup = false;
    ConfigurationSettings.exeDirForTest = (Directory(p.join(tmp.path, 'b6_exe'))..createSync()).path;
    DataManager.baseDirForTest = (Directory(p.join(tmp.path, 'b6_appdata'))..createSync()).path;
    expect(UserFolders.appDataForTest, isNotNull);
    await tester.pumpWidget(const PCGenApp());
    for (var i = 0; i < 20 && find.byType(FirstRunScreen).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(find.byType(FirstRunScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('dataFolderError')), findsNothing);
  });
}
