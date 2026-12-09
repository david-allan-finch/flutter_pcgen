// FP-207: the app is "PCGenApp" (David, 2026-12-09: "Use PCGenApp for now").
// Every build file carries the constants of lib/src/app_identity.dart; no
// file the user sees still says flutter_pcgen or com.example; the Dart
// package name stays.
import 'dart:io';

import 'package:flutter_pcgen/src/app_identity.dart';
import 'package:flutter_pcgen/src/gui2/ui_text.dart';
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

  test('the Dart package name stays flutter_pcgen (not shown to the user)', () {
    expect(first(r'^name: (\S+)', 'pubspec.yaml'), 'flutter_pcgen');
  });
}
