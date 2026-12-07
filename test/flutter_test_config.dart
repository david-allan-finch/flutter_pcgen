// Shared set-up for every test file under test/ (FP-69 review F1): the
// documents folder is a temp folder, so no test (the app smoke test
// included) reads, creates or scans David's real Documents\PCGen or
// Documents\pcgen. UserFolders refuses the real one under `flutter test`.

import 'dart:async';
import 'dart:io';

import 'package:flutter_pcgen/src/system/user_folders.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final docs = Directory.systemTemp.createTempSync('fp_test_documents_');
  UserFolders.documentsForTest = docs.path;
  UserFolders.settingsForTest = Directory.systemTemp.createTempSync('fp_test_settings_').path;
  await testMain();
}
