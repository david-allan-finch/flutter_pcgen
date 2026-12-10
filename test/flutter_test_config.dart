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

// Shared set-up for every test file under test/ (FP-69 review F1): the
// documents folder is a temp folder, so no test (the app smoke test
// included) reads, creates or scans David's real Documents\PCGen or
// Documents\pcgen. UserFolders refuses the real one under `flutter test`.

import 'dart:async';
import 'dart:io';

import 'package:flutter_pcgen/src/system/language_bundle.dart';
import 'package:flutter_pcgen/src/system/user_folders.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final docs = Directory.systemTemp.createTempSync('fp_test_documents_');
  UserFolders.documentsForTest = docs.path;
  UserFolders.settingsForTest = Directory.systemTemp.createTempSync('fp_test_settings_').path;
  UserFolders.appDataForTest = Directory.systemTemp.createTempSync('fp_test_appdata_').path; // FP-192a
  // FP-175b: the texts in English, as the app has them after start-up
  // (FP-175a review N3: tests and harnesses read TAB names and widget text).
  LanguageBundle.initEnglishFromFiles('assets/lang');
  await testMain();
}
