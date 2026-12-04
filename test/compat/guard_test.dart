// FP-6: the compatibility check's safety guard refuses David's real
// characters folder. Fast, no data needed, so it is not tagged `compat`.
//
// Only path checks use the real folder's name; no test here ever tries to
// write it. The write test uses a made-up path under the system temp folder
// that the same "Documents/PCGen" rule covers, so a broken guard could only
// write inside temp.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';

void main() {
  final profile = Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'] ?? '/home/x';
  final real = '$profile${Platform.pathSeparator}orac${Platform.pathSeparator}Home'
      '${Platform.pathSeparator}Documents${Platform.pathSeparator}PCGen'
      '${Platform.pathSeparator}characters${Platform.pathSeparator}Alice.pcg';

  test('real character folder and profile paths are forbidden', () {
    expect(isForbiddenPath(real), isTrue);
    expect(isForbiddenPath('C:/Users/someone/Documents/PCGen/characters/x.pcg'), isTrue);
    expect(isForbiddenPath(Uri.file(real).toString()), isTrue);
    // A file in the profile is forbidden, unless the profile lies inside the
    // temp folder, which the guard always allows (on Windows temp is inside
    // the real profile). That is the case when the tests run with USERPROFILE
    // set to a scratch folder under temp, as the team's test runs do.
    String norm(String s) => s.replaceAll(r'\', '/').toLowerCase();
    final profileInTemp = norm(profile).startsWith('${norm(Directory.systemTemp.path)}/');
    expect(isForbiddenPath('$profile${Platform.pathSeparator}notes.txt'), !profileInTemp,
        reason: profileInTemp ? 'profile under temp: temp is allowed' : 'a file in the real profile');
  });

  test('temp folder and the worktree are allowed', () {
    expect(isForbiddenPath('${Directory.systemTemp.path}${Platform.pathSeparator}fp6_x${Platform.pathSeparator}a.pcg'),
        isFalse);
    expect(isForbiddenPath('data${Platform.pathSeparator}x.lst'), isFalse);
  });

  test('inside the guard, making a File under a Documents/PCGen folder throws and is recorded', () async {
    final sep = Platform.pathSeparator;
    final fake = '${Directory.systemTemp.path}${sep}fp6_guard_test${sep}Documents${sep}PCGen'
        '${sep}characters${sep}Made_up.pcg';
    expect(isForbiddenPath(fake), isTrue, reason: 'the same rule as the real folder must cover it');
    final printed = <String>[], refused = <String>[];
    Object? error;
    await guardedZone(() async {
      try {
        File(fake).writeAsStringSync('must never be written');
      } catch (e) {
        error = e;
      }
    }, printed: printed, refused: refused);
    expect(error, isA<ForbiddenPathError>());
    expect(refused, [fake]);
    expect(File(fake).existsSync(), isFalse);
  });
}
