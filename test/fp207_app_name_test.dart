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

// FP-207: the app is "PCGenApp" (David, 2026-12-09: "Use PCGenApp for now").
// Every build file carries the constants of lib/src/app_identity.dart; no
// file the user sees still says flutter_pcgen or com.example; the Dart
// package name stays.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_pcgen/src/app_identity.dart';
import 'package:flutter_pcgen/src/gui2/ui_text.dart';
import 'package:flutter_pcgen/src/version.dart';
import 'package:flutter_test/flutter_test.dart';

String read(String f) => File(f).readAsStringSync();

String? first(String pattern, String file) => RegExp(pattern, multiLine: true).firstMatch(read(file))?.group(1);

/// FP-207 R3: the tracked files (git ls-files) under the platform folders of
/// [root] that still say the old name. Untracked and gitignored files are
/// Flutter's generated ones (Generated.xcconfig holds the checkout path,
/// which may itself be named flutter_pcgen) and do not count.
List<String> oldNameHits(String root) {
  final old = RegExp(r'flutter_pcgen|flutterPcgen|Flutter Pcgen|com\.example', caseSensitive: false);
  final r = Process.runSync('git', ['-C', root, 'ls-files', '--', 'windows', 'linux', 'macos', 'ios', 'android', 'web']);
  if (r.exitCode != 0) throw StateError('git ls-files failed: ${r.stderr}');
  final hits = <String>[];
  for (final path in (r.stdout as String).split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty)) {
    if (RegExp(r'\.(png|ico|jar|icns)$').hasMatch(path)) continue; // binary assets
    String text;
    try {
      text = File('$root/$path').readAsStringSync();
    } on FileSystemException {
      continue; // not text
    }
    if (old.hasMatch(text)) hits.add(path);
  }
  return hits;
}

void main() {
  test('the constants', () {
    expect(appDisplayName, 'PCGenApp');
    expect(appFolderName, 'PCGenApp');
    expect(appId, 'io.github.david_allan_finch.pcgenapp');
    expect(macBundleId, 'io.github.david-allan-finch.pcgenapp');
    expect(appCompany, 'io.github.david_allan_finch');
    expect(applicationName, appDisplayName, reason: 'window title, About and Preferences use it');
  });

  test('Windows: binary, window title, version resource (settings folder)', () {
    expect(first(r'set\(BINARY_NAME "([^"]+)"\)', 'windows/CMakeLists.txt'), appFolderName);
    expect(read('windows/runner/main.cpp'), contains('window.Create(L"$appDisplayName"'));
    final rc = read('windows/runner/Runner.rc');
    for (final (k, v) in [
      ('ProductName', appFolderName),
      ('CompanyName', appCompany),
      ('FileDescription', appDisplayName),
      ('InternalName', appFolderName),
      ('OriginalFilename', '$appFolderName.exe'),
    ]) {
      expect(rc, contains('VALUE "$k", "$v"'), reason: k);
    }
  });

  test('Linux: binary, id, title', () {
    expect(first(r'set\(BINARY_NAME "([^"]+)"\)', 'linux/CMakeLists.txt'), appFolderName);
    expect(first(r'set\(APPLICATION_ID "([^"]+)"\)', 'linux/CMakeLists.txt'), appId);
    final cc = read('linux/runner/my_application.cc');
    expect(cc, contains('gtk_header_bar_set_title(header_bar, "$appDisplayName")'));
    expect(cc, contains('gtk_window_set_title(window, "$appDisplayName")'));
  });

  test('Android: namespace, applicationId, label, MainActivity package', () {
    final gradle = read('android/app/build.gradle.kts');
    expect(gradle, contains('namespace = "$appId"'));
    expect(gradle, contains('applicationId = "$appId"'));
    expect(read('android/app/src/main/AndroidManifest.xml'), contains('android:label="$appDisplayName"'));
    final activity = File('android/app/src/main/kotlin/${appId.replaceAll('.', '/')}/MainActivity.kt');
    expect(activity.existsSync(), isTrue, reason: 'MainActivity sits in the namespace (".MainActivity")');
    expect(activity.readAsStringSync(), startsWith('package $appId'));
  });

  test('macOS and iOS: bundle ids and names', () {
    expect(first(r'^PRODUCT_BUNDLE_IDENTIFIER = (\S+)', 'macos/Runner/Configs/AppInfo.xcconfig'), macBundleId);
    expect(first(r'^PRODUCT_NAME = (\S+)', 'macos/Runner/Configs/AppInfo.xcconfig'), appFolderName);
    final ids = RegExp(r'PRODUCT_BUNDLE_IDENTIFIER = ([^;]+);').allMatches(read('ios/Runner.xcodeproj/project.pbxproj')).map((m) => m.group(1)).toSet();
    expect(ids, {macBundleId, '$macBundleId.RunnerTests'});
    final plist = read('ios/Runner/Info.plist');
    expect(plist, contains('<key>CFBundleDisplayName</key>\n\t<string>$appDisplayName</string>'.replaceAll('\n', Platform.isWindows && plist.contains('\r\n') ? '\r\n' : '\n')));
  });

  test('web: title and manifest names', () {
    expect(read('web/index.html'), contains('<title>$appDisplayName</title>'));
    expect(read('web/manifest.json'), allOf(contains('"name": "$appDisplayName"'), contains('"short_name": "$appDisplayName"')));
  });

  test('no build or platform file still says flutter_pcgen, flutterPcgen or com.example', () {
    expect(oldNameHits('.'), isEmpty);
  });

  test('R3: only tracked files count; a gitignored generated file with the old name does not', () {
    final repo = Directory.systemTemp.createTempSync('fp207_git_');
    addTearDown(() => repo.deleteSync(recursive: true));
    void git(List<String> a) {
      final r = Process.runSync('git', ['-C', repo.path, ...a]);
      expect(r.exitCode, 0, reason: '${r.stdout}${r.stderr}');
    }

    git(['init', '-q']);
    File('${repo.path}/.gitignore').writeAsStringSync('ios/Flutter/Generated.xcconfig\n');
    File('${repo.path}/ios/Flutter/Generated.xcconfig')
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(r'FLUTTER_APPLICATION_PATH=C:\wt\flutter_pcgen' '\n');
    File('${repo.path}/ios/Runner/Info.plist')
      ..parent.createSync(recursive: true)
      ..writeAsStringSync('<string>$appDisplayName</string>\n');
    git(['add', '-A']);
    expect(oldNameHits(repo.path), isEmpty, reason: 'the checkout path in an ignored file');
    File('${repo.path}/ios/Runner/Info.plist').writeAsStringSync('<string>flutter_pcgen</string>\n');
    expect(oldNameHits(repo.path), ['ios/Runner/Info.plist'], reason: 'a tracked file still counts');
  });

  // R1 (review F1): the port's own texts. "PCGen" stays only where it means
  // Java PCGen, its files, folders, data or GitHub; this app is {n} from
  // applicationName.
  const javaPcgen = {
    'fp_aboutPort': 'the Java PCGen application this is a port of',
    'fp_aboutOriginal': "the original PCGen's web site",
    'fp_readOnlyInstall': 'the Java PCGen install (the app is {3})',
    'fp_packsInstallFileInfo': 'a Java PCGen data set file',
    'fp_ghTooLarge': "PCGen's file list on PCGen's GitHub",
    'fp_latestDescription': "PCGen's data at a commit",
    'fp_latestDownload': "PCGen's latest data",
    'fp_latestDownloadDetail': "PCGen's own GitHub",
    'fp_latestWarning': "PCGen's newest data and GitHub",
    'fp_dataInUseLatest': "PCGen's latest data",
    'fp_firstRunFileDetail': 'a Java PCGen .zip or .pcz',
    'fp_firstRunJava': 'an existing Java PCGen install',
    'fp_firstRunJavaDetail': 'the folder Java PCGen is installed in',
    'fp_firstRunFolderDetail': "PCGen's system and data folders (the data format)",
    'fp_firstRunNotInstall': "PCGen's system/gameModes and data folders",
    'fp_locationRefused': 'the Java PCGen install',
    'fp_tip2': "Java PCGen's characters folder, Documents/PCGen/characters",
  };
  const appKeys = [
    'fp_aboutTitle', 'fp_aboutHeading', 'fp_welcome',
    'fp_firstRunIntro', 'fp_dataFolderError', 'fp_readOnlyInstall',
  ];

  test('R1: an fp_ text says "PCGen" only where it means Java PCGen (the list above)', () {
    final texts = (jsonDecode(read('assets/lang/port/en.json')) as Map).cast<String, String>();
    final saying = {for (final e in texts.entries) if (RegExp(r'\bPCGen\b').hasMatch(e.value)) e.key};
    expect(saying, javaPcgen.keys.toSet(), reason: 'a new one needs a reason here, or {n} from applicationName');
  });

  test('R1: the texts that mean this app are filled from applicationName at every call', () {
    final texts = (jsonDecode(read('assets/lang/port/en.json')) as Map).cast<String, String>();
    final calls = <String, int>{};
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final src = f.readAsStringSync();
      for (final k in appKeys) {
        for (final m in RegExp("'$k'[^)]*\\)").allMatches(src)) {
          calls.update(k, (n) => n + 1, ifAbsent: () => 1);
          expect(m.group(0), anyOf(contains('applicationName'), contains('appDisplayName')), reason: '${f.path}: ${m.group(0)}');
        }
      }
    }
    for (final k in appKeys) {
      expect(calls[k], isNotNull, reason: '$k is used');
      expect(texts[k], contains('{'), reason: '$k has a place for the name');
    }
  });

  test('R1: the frame title is the name and the app version, from one place (appTitle)', () {
    expect(appTitle, '$appDisplayName v$kVersionString');
    expect(appTitle, isNot(contains(' 7 α')));
    final frame = read('lib/src/gui2/pc_gen_frame.dart');
    expect(RegExp("'fp_frameTitle'").hasMatch(frame), isFalse, reason: 'the frame uses appTitle');
    expect(RegExp(r'\?\? appTitle[,)]').hasMatch(frame), isTrue); // FP-211 R3: Text(..., overflow:)
  });

  test('part 6: version 0.1, and pubspec.yaml agrees with version.dart (one version)', () {
    expect((kVersionMajor, kVersionMinor), (0, 1), reason: 'David: "Can we start at 0.1"');
    final q = kVersionQualifier.isEmpty ? '' : '-$kVersionQualifier';
    expect(first(r'^version: (\S+)', 'pubspec.yaml'), '$kVersionMajor.$kVersionMinor.$kBuildNumber$q+$kBuildNumber',
        reason: 'bump both; the +build is the Windows file version build and the Android versionCode');
    expect(appTitle, '$appDisplayName v$kVersionMajor.$kVersionMinor.$kBuildNumber$q');
  });

  test('R2: every tip of the day the frame asks for exists (fp_tip1..6)', () {
    final texts = (jsonDecode(read('assets/lang/port/en.json')) as Map).cast<String, String>();
    final frame = read('lib/src/gui2/pc_gen_frame.dart');
    final n = int.parse(RegExp(r"for \(var i = 1; i <= (\d+); i\+\+\) tr\('fp_tip\$i'\)").firstMatch(frame)!.group(1)!);
    expect(n, 6);
    for (var i = 1; i <= n; i++) {
      expect(texts['fp_tip$i'], isNotNull, reason: 'fp_tip$i');
    }
  });

  // R2 (ac-check B11, B13): a 'PCGen' string literal in lib only where it
  // means Java PCGen or is an internal name; this app is appDisplayName.
  const pcgenLiterals = {
    'lib/src/base/logging/pcgen_logging.dart': (1, 'the logger name (internal, never shown)'),
    'lib/src/persistence/source_file_loader.dart': (1, 'the same logger name, to filter its records'),
    'lib/src/cdom/base/constants.dart': (1, "Java's Constants.APPLICATION_NAME (kept as Java has it; unused)"),
    'lib/src/gui2/character_file_groups.dart': (1, '.pcg files are Java PCGen files'),
    'lib/src/gui2/startup/character_archive_manager.dart': (1, "Java PCGen's Documents/PCGen folder"),
    'lib/src/system/p_c_gen_settings.dart': (1, "Java PCGen's Documents/PCGen/characters folder"),
  };

  test("R2: 'PCGen' string literals in lib only on the explained list (dialog titles use the app's name)", () {
    final found = <String, int>{};
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final n = RegExp("'PCGen'|\"PCGen\"").allMatches(f.readAsStringSync()).length;
      if (n > 0) found[f.path.replaceAll(r'\', '/')] = n;
    }
    expect(found, {for (final e in pcgenLiterals.entries) e.key: e.value.$1});
  });

  test('R1: the README says the app is PCGenApp', () {
    expect(read('README.md'), contains('The app is called **$appDisplayName**'));
  });

  test('the Dart package name stays flutter_pcgen (not shown to the user)', () {
    expect(first(r'^name: (\S+)', 'pubspec.yaml'), 'flutter_pcgen');
  });
}
