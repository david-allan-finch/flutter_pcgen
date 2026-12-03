// FP-6: the compatibility check's safety guard refuses David's real
// characters folder. Fast, no data needed, so it is not tagged `compat`.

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
    expect(isForbiddenPath('$profile${Platform.pathSeparator}notes.txt'), isTrue);
  });

  test('temp folder and the worktree are allowed', () {
    expect(isForbiddenPath('${Directory.systemTemp.path}${Platform.pathSeparator}fp6_x${Platform.pathSeparator}a.pcg'),
        isFalse);
    expect(isForbiddenPath('data${Platform.pathSeparator}x.lst'), isFalse);
  });

  test('inside the guard, making a File under the real folder throws and is recorded', () async {
    final printed = <String>[], refused = <String>[];
    Object? error;
    await guardedZone(() async {
      try {
        File(real).writeAsStringSync('must never be written');
      } catch (e) {
        error = e;
      }
    }, printed: printed, refused: refused);
    expect(error, isA<ForbiddenPathError>());
    expect(refused, [real]);
    expect(File(real).existsSync() && File(real).readAsStringSync() == 'must never be written', isFalse);
  });
}
