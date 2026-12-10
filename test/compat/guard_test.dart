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
  });

  test('the profile rule, with a made-up profile and temp folder', () {
    // Review N5: the team's runs set USERPROFILE to a scratch folder under
    // temp, which the guard always allows, so the rule is checked here with
    // made-up folders (only path strings; nothing is touched).
    const profile = 'C:/Users/madeup', temp = 'C:/Users/madeup/AppData/Local/Temp';
    expect(isForbiddenPathWith('C:/Users/madeup/notes.txt', profile: profile, temp: temp), isTrue);
    expect(isForbiddenPathWith(r'C:\Users\MadeUp\Desktop\a.pcg', profile: profile, temp: temp), isTrue,
        reason: 'either slash, any case');
    expect(isForbiddenPathWith('C:/Users/madeup', profile: profile, temp: temp), isTrue);
    expect(isForbiddenPathWith('C:/Users/madeup/AppData/Local/Temp/x/a.pcg', profile: profile, temp: temp), isFalse,
        reason: 'temp inside the profile is allowed');
    expect(isForbiddenPathWith('C:/Users/madeupother/a.pcg', profile: profile, temp: temp), isFalse,
        reason: 'only the profile folder itself, not a name that starts the same');
    expect(isForbiddenPathWith('P:/projects/a.pcg', profile: profile, temp: temp), isFalse);
    expect(isForbiddenPathWith('P:/projects/a.pcg', profile: null, temp: temp), isFalse);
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
