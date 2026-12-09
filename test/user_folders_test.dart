// FP-69 review F1: no test resolves the user's real documents folder. The
// shared test set-up (flutter_test_config.dart) gives every test file a temp
// one; without it, resolving the folder fails the test.

import 'package:flutter_pcgen/src/gui2/startup/data_manager.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/system/user_folders.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  test('every test file gets a temp documents folder, not the real one', () async {
    final docs = UserFolders.documentsForTest;
    expect(docs, isNotNull, reason: 'set by test/flutter_test_config.dart');
    expect(p.basename(docs!), startsWith('fp_test_documents_'));
    expect((await UserFolders.documents()).path, docs);
    // FP-192a: the packs folder is the app data folder, a temp one in tests,
    // no longer <documents>/pcgen.
    expect(p.basename(UserFolders.appDataForTest!), startsWith('fp_test_appdata_'));
    expect(p.equals((await DataManager.baseDir).path, UserFolders.appDataForTest!), isTrue,
        reason: 'the packs folder is the temp app data folder');
    expect(p.isWithin(docs, await CharacterFileIO.charDirPathForTest()), isTrue,
        reason: 'and so is the characters folder');
  });

  test('a test that resolves the documents folder without a temp one fails', () async {
    final before = UserFolders.documentsForTest;
    final beforeApp = UserFolders.appDataForTest;
    UserFolders.documentsForTest = null;
    UserFolders.appDataForTest = null;
    addTearDown(() {
      UserFolders.documentsForTest = before;
      UserFolders.appDataForTest = beforeApp;
    });
    expect(UserFolders.runningTests, isTrue);
    await expectLater(UserFolders.documents(), throwsA(isA<StateError>()));
    await expectLater(UserFolders.appData(), throwsA(isA<StateError>()));
    await expectLater(DataManager.baseDir, throwsA(isA<StateError>()));
  });
}
