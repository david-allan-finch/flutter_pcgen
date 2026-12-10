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

// The user's documents folder: the one place the app resolves it (FP-69
// review F1). Under `flutter test` it is never the real one: a test folder
// must be set (test/flutter_test_config.dart sets one for every test file),
// or resolving it fails the test.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_pcgen/src/app_identity.dart';
import 'package:path_provider/path_provider.dart';

class UserFolders {
  UserFolders._();

  /// The documents folder tests use in place of the user's.
  @visibleForTesting
  static String? documentsForTest;

  /// True when running under `flutter test`.
  static bool get runningTests => Platform.environment['FLUTTER_TEST'] == 'true';

  /// The documents folder (on Windows `Documents`, holding Java PCGen's
  /// `PCGen` folder with the user's characters). FP-192a: the app no longer
  /// keeps data here; an older build's packs folder `pcgen` is left alone.
  static Future<Directory> documents() async {
    final forTest = documentsForTest;
    if (forTest != null) return Directory(forTest);
    if (runningTests) {
      throw StateError('A test resolved the real documents folder. Set '
          'UserFolders.documentsForTest (test/flutter_test_config.dart does).');
    }
    return getApplicationDocumentsDirectory();
  }

  /// The settings folder tests use in place of the app's.
  @visibleForTesting
  static String? settingsForTest;

  /// FP-175a: the folder of the port's own settings file (config.ini): the
  /// app support folder, away from the documents folder and from any Java
  /// PCGen settings. Under `flutter test` a test folder must be set.
  static Future<Directory> settings() async {
    final forTest = settingsForTest;
    if (forTest != null) return Directory(forTest);
    if (runningTests) {
      throw StateError('A test resolved the real settings folder. Set '
          'UserFolders.settingsForTest (test/flutter_test_config.dart does).');
    }
    return getApplicationSupportDirectory();
  }

  /// The app data folder tests use in place of the app's.
  @visibleForTesting
  static String? appDataForTest;

  /// FP-192a (FP-192 D4): the app's own data folder, holding the data it
  /// installs (system/, data/, the packs list): on Windows
  /// `%LOCALAPPDATA%\<appFolderName>`, elsewhere the platform's app support
  /// folder. Never the documents folder (on Windows that is Java PCGen's
  /// Documents\PCGen, with the user's characters). The name comes from
  /// [appFolderName]. Under `flutter test` a test folder must be set.
  static Future<Directory> appData() async {
    final forTest = appDataForTest;
    if (forTest != null) return Directory(forTest);
    if (runningTests) {
      throw StateError('A test resolved the real app data folder. Set '
          'UserFolders.appDataForTest (test/flutter_test_config.dart does).');
    }
    final local = Platform.isWindows ? Platform.environment['LOCALAPPDATA'] : null;
    if (local != null && local.isNotEmpty) {
      return Directory('$local${Platform.pathSeparator}$appFolderName');
    }
    return getApplicationSupportDirectory();
  }
}
