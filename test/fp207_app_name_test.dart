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
    final old = RegExp(r'flutter_pcgen|flutterPcgen|Flutter Pcgen|com\.example', caseSensitive: false);
    final hits = <String>[];
    for (final dir in ['windows', 'linux', 'macos', 'ios', 'android', 'web']) {
      for (final f in Directory(dir).listSync(recursive: true).whereType<File>()) {
        final path = f.path.replaceAll('\\', '/');
        // Flutter's generated files (git-ignored) and binary assets.
        if (path.contains('/ephemeral/') || path.contains('/.gradle/') || path.contains('/build/') ||
            path.contains('GeneratedPlugin') || RegExp(r'\.(png|ico|jar|icns)$').hasMatch(path)) {
          continue;
        }
        String text;
        try {
          text = f.readAsStringSync();
        } on FileSystemException {
          continue; // not text
        }
        if (old.hasMatch(text)) hits.add(path);
      }
    }
    expect(hits, isEmpty);
  });

  // R1 (review F1): the port's own texts. "PCGen" stays only where it means
  // Java PCGen, its files, folders, data or GitHub; this app is {n} from
  // applicationName.
  const javaPcgen = {
    'fp_aboutPort': 'the Java PCGen application this is a port of',
    'fp_aboutOriginal': "the original PCGen's web site",
    'fp_exportPcg': "Java PCGen's .pcg file format",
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
  };
  const appKeys = [
    'fp_aboutTitle', 'fp_aboutHeading', 'fp_welcome', 'fp_sum_pcgen',
    'fp_firstRunIntro', 'fp_dataFolderError', 'fp_readOnlyInstall',
  ];

  test('R1: an fp_ text says "PCGen" only where it means Java PCGen (the list above)', () {
    final texts = (jsonDecode(read('assets/lang/port/en.json')) as Map).cast<String, String>();
    final saying = {for (final e in texts.entries) if (RegExp(r'\bPCGen\b').hasMatch(e.value)) e.key};
    expect(saying, javaPcgen.keys.toSet(), reason: 'a new one needs a reason here, or {n} from applicationName');
    expect(texts.containsKey('fp_tip2'), isFalse, reason: 'unused (review N1)');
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
    expect(RegExp(r'\?\? appTitle\)').hasMatch(frame), isTrue);
  });

  test('part 6: version 0.1, and pubspec.yaml agrees with version.dart (one version)', () {
    expect((kVersionMajor, kVersionMinor), (0, 1), reason: 'David: "Can we start at 0.1"');
    final q = kVersionQualifier.isEmpty ? '' : '-$kVersionQualifier';
    expect(first(r'^version: (\S+)', 'pubspec.yaml'), '$kVersionMajor.$kVersionMinor.$kBuildNumber$q+$kBuildNumber',
        reason: 'bump both; the +build is the Windows file version build and the Android versionCode');
    expect(appTitle, '$appDisplayName v$kVersionMajor.$kVersionMinor.$kBuildNumber$q');
  });

  test('R1: the README says the app is PCGenApp', () {
    expect(read('README.md'), contains('The app is called **$appDisplayName**'));
  });

  test('the Dart package name stays flutter_pcgen (not shown to the user)', () {
    expect(first(r'^name: (\S+)', 'pubspec.yaml'), 'flutter_pcgen');
  });
}
