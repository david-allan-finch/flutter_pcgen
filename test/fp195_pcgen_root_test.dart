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

// FP-195: a development run can use a PCGen checkout's own system/, data/,
// outputsheets/, preview/ and docs/ (FP_PCGEN_ROOT), before the working
// folder; unset, nothing changes; a release build never reads it.
// Temp folders only.
import 'dart:io';

import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/system/p_c_gen_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

late Directory tmp;

/// A PCGen checkout's top folders; [docs] false leaves docs/ out.
String checkout(String name, {bool docs = true}) {
  final root = p.join(tmp.path, name);
  for (final d in ['system/gameModes/35e', 'data/35e', 'outputsheets/d20', 'preview/d20', if (docs) 'docs']) {
    Directory(p.join(root, d)).createSync(recursive: true);
  }
  return root;
}

void main() {
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp195_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));
  setUp(() {
    ConfigurationSettings.reset();
    ConfigurationSettings.setPackRoot(null);
    ConfigurationSettings.setDataRoot(null);
    ConfigurationSettings.devLookup = true;
  });
  tearDown(() {
    ConfigurationSettings.environmentForTest = null;
    ConfigurationSettings.devLookup = true;
    ConfigurationSettings.cwdForTest = null;
  });

  String cwd() => Directory.current.path;

  test('unset: the folders resolve as before (the working folder)', () {
    ConfigurationSettings.environmentForTest = const {};
    expect(ConfigurationSettings.pcgenRoot, isNull);
    expect(p.equals(ConfigurationSettings.getSystemsDir(), p.join(cwd(), 'system')), isTrue);
    expect(p.equals(ConfigurationSettings.getPccFilesDir(), p.join(cwd(), 'data')), isTrue);
    ConfigurationSettings.environmentForTest = const {'FP_PCGEN_ROOT': '  '};
    expect(ConfigurationSettings.pcgenRoot, isNull, reason: 'blank is unset');
  });

  test('set: system, data, outputsheets, preview and docs come from the root first', () {
    final root = checkout('full');
    ConfigurationSettings.environmentForTest = {'FP_PCGEN_ROOT': root};
    expect(ConfigurationSettings.pcgenRoot, root);
    expect(ConfigurationSettings.getSystemsDir(), p.join(root, 'system'));
    expect(ConfigurationSettings.getPccFilesDir(), p.join(root, 'data'));
    expect(ConfigurationSettings.getOutputSheetsDir(), p.join(root, 'outputsheets'), reason: 'export reads its sheets');
    expect(ConfigurationSettings.getPreviewDir(), p.join(root, 'preview'));
    expect(ConfigurationSettings.getDocsDir(), p.join(root, 'docs'));
    expect(ConfigurationSettings.hasData(), isTrue);
  });

  test('a folder the root lacks falls back to the order as before', () {
    final root = checkout('nodocs', docs: false);
    final work = Directory(p.join(tmp.path, 'work', 'docs'))..createSync(recursive: true);
    ConfigurationSettings.cwdForTest = work.parent.path;
    ConfigurationSettings.environmentForTest = {'FP_PCGEN_ROOT': root};
    expect(ConfigurationSettings.getDocsDir(), work.path);
    expect(ConfigurationSettings.getSystemsDir(), p.join(root, 'system'));
  });

  test('the root comes before the app data folder too', () {
    final root = checkout('before_pack');
    final pack = checkout('pack');
    ConfigurationSettings.setPackRoot(pack);
    ConfigurationSettings.environmentForTest = {'FP_PCGEN_ROOT': root};
    expect(ConfigurationSettings.getPccFilesDir(), p.join(root, 'data'));
  });

  test('not a data root (no system/gameModes): reported and not used', () {
    final bad = Directory(p.join(tmp.path, 'bad', 'data'))..createSync(recursive: true);
    ConfigurationSettings.environmentForTest = {'FP_PCGEN_ROOT': bad.parent.path};
    expect(ConfigurationSettings.pcgenRoot, isNull);
    expect(p.equals(ConfigurationSettings.getPccFilesDir(), p.join(cwd(), 'data')), isTrue);
  });

  test('R1: the checkout is read-only: a write under it is refused, customsources goes to the app data folder', () {
    final root = checkout('readonly');
    Directory(p.join(root, 'data', 'customsources')).createSync(); // as a PCGen checkout has
    final pack = checkout('readonly_pack');
    ConfigurationSettings.setPackRoot(pack);
    expect(ConfigurationSettings.isReadOnlyPath(p.join(root, 'data', 'customsources')), isFalse, reason: 'unset');
    ConfigurationSettings.environmentForTest = {'FP_PCGEN_ROOT': root};
    for (final w in [root, p.join(root, 'data', 'customsources', 'x.lst'), p.join(root, 'settings')]) {
      expect(() => ConfigurationSettings.checkWritable(w), throwsA(isA<ReadOnlyInstallException>()), reason: w);
    }
    expect(() => ConfigurationSettings.checkWritable(p.join(pack, 'customsources')), returnsNormally);
    expect(PCGenSettings.getCustomDir(), p.join(pack, 'customsources'));
  });

  test('a release build never reads FP_PCGEN_ROOT', () {
    final root = checkout('release');
    final pack = checkout('release_pack');
    ConfigurationSettings.devLookup = false; // as kReleaseMode
    ConfigurationSettings.setPackRoot(pack);
    ConfigurationSettings.environmentForTest = {'FP_PCGEN_ROOT': root};
    expect(ConfigurationSettings.pcgenRoot, isNull);
    expect(ConfigurationSettings.lookupRoots().map((r) => r.$1), isNot(contains(root)));
    expect(ConfigurationSettings.getPccFilesDir(), p.join(pack, 'data'));
  });
}
