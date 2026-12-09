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
