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

// FP-209: demo polish. (1) A text shown without arguments is shown as it is
// (Java LanguageBundle.getFormattedString: MessageFormat only when there
// are arguments), so it must not hold MessageFormat's '' escape; a text
// with {n} goes through MessageFormat, where '' is one '. Every bundle, all
// languages. (2) The licence HTML: see fp192d_data_screen_test.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_pcgen/src/gui2/ui_text.dart';
import 'package:flutter_pcgen/src/system/language_bundle.dart';
import 'package:flutter_test/flutter_test.dart';

/// Java's own texts that hold '' with no {n}: all are in Java's
/// testResources/pcgen/lang/unused.properties (never shown), and the port
/// does not use them either (checked below).
const javaUnused = {
  'SettingsHandler.filepaths.write',
  'SettingsHandler.can.not.close.options.file',
  'SettingsHandler.can.not.close.filepaths.ini.write',
  'SettingsHandler.can.not.write.options.ini',
  'SettingsHandler.can.not.close.options.ini.write',
  'SettingsHandler.can.not.close.filepaths.ini',
  'SettingsHandler.can.not.close.filter.ini',
  'SettingsHandler.can.not.write.filter.ini',
  'SettingsHandler.can.not.close.filter.ini.write',
};

final hasArg = RegExp(r'\{\d');

Map<String, String> bundle(String path) => (jsonDecode(File(path).readAsStringSync()) as Map).cast<String, String>();

List<String> bundles() => [
      for (final dir in ['assets/lang', 'assets/lang/port'])
        for (final f in Directory(dir).listSync().whereType<File>().where((f) => f.path.endsWith('.json'))) f.path,
    ]..sort();

void main() {
  test("every bundle, all languages: a text with no {n} has no doubled apostrophe ''", () {
    expect(bundles().length, greaterThanOrEqualTo(8), reason: 'the 7 Java languages and the port');
    final bad = <String>[];
    final seen = <String>{};
    for (final f in bundles()) {
      for (final e in bundle(f).entries) {
        if (e.value.contains("''") && !hasArg.hasMatch(e.value)) {
          seen.add(e.key);
          if (!javaUnused.contains(e.key)) bad.add('$f ${e.key}: ${e.value}');
        }
      }
    }
    expect(bad, isEmpty, reason: "shown without arguments, '' shows as two: write one '");
    expect(seen, javaUnused, reason: 'the list is exact');
  });

  test("the unused Java texts with '' are not used by the port", () {
    final src = [
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')))
        f.readAsStringSync(),
    ].join('\n');
    expect([for (final k in javaUnused) if (src.contains(k)) k], isEmpty);
  });

  test("Java's rule: no arguments, the text as it is; with arguments, MessageFormat ('' is one ')", () {
    LanguageBundle.setBundles(const {}, {
      ...bundle('assets/lang/en.json'),
      ...bundle('assets/lang/port/en.json'),
    });
    expect(tr('fp_firstRunDownloadDetail'), contains("this app's own data folder"));
    expect(tr('fp_latestDownload'), "Download PCGen's latest data (not tested with this app)");
    expect(tr('fp_latestDownloadDetail'), startsWith("From PCGen's own GitHub."));
    expect(tr('fp_notDataPack'), contains("(Java's .zip"));
    expect(tr('fp_packsReadFrom', ['X']), "Sources are read from there and from the app's data folder (X).");
    // Every port text with {n} and '': formatted, no '' is left.
    final port = bundle('assets/lang/port/en.json');
    final formatted = [for (final e in port.entries) if (hasArg.hasMatch(e.value) && e.value.contains("''")) e.key];
    expect(formatted, isNotEmpty);
    for (final k in formatted) {
      expect(tr(k, List.filled(10, 'x')), isNot(contains("''")), reason: k);
    }
  });
}
