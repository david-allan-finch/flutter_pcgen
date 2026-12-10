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

// FP-215: tests read PCGen's own data from FP_PCGEN_ROOT's checkout when it
// is set, else from the repo (test/support/data_root.dart), so the suite
// passes with the repo's data/ and system/ removed (David's D6).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'support/data_root.dart';

void main() {
  late Directory tmp;
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp215_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test('FP_PCGEN_ROOT naming a data root (system/gameModes) is where tests read', () {
    final root = Directory(p.join(tmp.path, 'pcgen'));
    Directory(p.join(root.path, 'system', 'gameModes')).createSync(recursive: true);
    expect(testDataRoot(environment: {'FP_PCGEN_ROOT': ' ${root.path} '}), root.path);
  });

  test('unset, empty, or not a data root: the working folder (the repo)', () {
    final notData = Directory(p.join(tmp.path, 'empty'))..createSync();
    for (final env in [<String, String>{}, {'FP_PCGEN_ROOT': ''}, {'FP_PCGEN_ROOT': notData.path}]) {
      expect(testDataRoot(environment: env), Directory.current.path, reason: '$env');
    }
  });

  test('testDataPath joins a slash path under the root', () {
    expect(testDataPath('data/35e/x.pcc'), p.join(testDataRoot(), 'data', '35e', 'x.pcc'));
  });
}
