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

// FP-175a: Java's LanguageBundle*.properties as assets/lang JSON files, the
// bundle's fallback (chosen language, then English, then Java's
// "<key> not defined."), MessageFormat, the language setting (Java's keys,
// stored and read back), Preferences > Language, and game-mode `in_` values
// read from the bundle. Settings go to the test settings folder only.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_pcgen/src/app_identity.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_pcgen/src/cdom/content/tab_info.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/paper_info.dart';
import 'package:flutter_pcgen/src/gui2/dialog/preferences_dialog.dart';
import 'package:flutter_pcgen/src/gui2/prefs/language_panel.dart';
import 'package:flutter_pcgen/src/persistence/lst/ability_category_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/game_mode_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/simple_prefix_loader.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/system/java_properties.dart';
import 'package:flutter_pcgen/src/system/language_bundle.dart';
import 'package:flutter_pcgen/src/system/user_folders.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tool/lang_convert.dart';
import 'compat/compat_support.dart' show pcgenJavaDir;

Map<String, String> _asset(String code) => {
      for (final e in (jsonDecode(File('assets/lang/$code.json').readAsStringSync()) as Map<String, dynamic>).entries)
        e.key: e.value as String,
    };

Future<void> _choose(String language) async {
  ConfigurationSettings.reset();
  ConfigurationSettings.setLanguage(language);
  await LanguageBundle.init();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() {
    LanguageBundle.clear();
    ConfigurationSettings.reset();
  });

  group('properties text as java.util.Properties.load reads it', () {
    test('separators, comments, blanks and repeats', () {
      final m = parseJavaProperties('# comment\n! also\n\n  a=1\nb : 2\nc 3\nd\ne=\nb=again\n  f = spaced value  \ng:7=8\n');
      expect(m, {'a': '1', 'b': 'again', 'c': '3', 'd': '', 'e': '', 'f': 'spaced value  ', 'g': '7=8'});
      expect(m.keys.toList(), ['a', 'b', 'c', 'd', 'e', 'f', 'g'], reason: 'a repeated key keeps its first place');
    });

    test('escapes, \\uXXXX and line continuations', () {
      final m = parseJavaProperties(r'k\=ey=v\:1\ttab\nnl\\back' '\n'
          r'u=caf\u00e9 \u00dcber' '\n'
          'long=one \\\n    two \\\r\n\tthree\n'
          r'odd=ends\\' '\n'
          'next=x\r\n');
      expect(m['k=ey'], 'v:1\ttab\nnl\\back');
      expect(m['u'], 'café Über');
      expect(m['long'], 'one two three', reason: 'leading blanks of a continued line are dropped');
      expect(m['odd'], r'ends\', reason: 'an even run of backslashes does not continue the line');
      expect(m['next'], 'x');
      expect(() => parseJavaProperties(r'bad=\u12'), throwsFormatException);
    });

    test('bytes: UTF-8, else ISO-8859-1 (Java PropertyResourceBundle)', () {
      expect(decodePropertiesBytes(utf8.encode('a=é')), 'a=é');
      expect(decodePropertiesBytes([0x61, 0x3d, 0xe9]), 'a=é');
    });
  });

  group('the converter and the committed JSON files', () {
    test('file names give the language codes', () {
      expect(languageCodeOf('LanguageBundle.properties'), 'en');
      expect(languageCodeOf('LanguageBundle_de.properties'), 'de');
      expect(languageCodeOf('Other.properties'), isNull);
    });

    final javaLang = Directory('${pcgenJavaDir()}/code/src/resources/pcgen/lang');
    test('the tool re-makes every committed file from Java 798dca368e, text for text', () {
      final out = Directory.systemTemp.createTempSync('fp175_lang_');
      // A checkout may give the committed files CRLF line ends.
      String text(String path) => File(path).readAsStringSync().replaceAll('\r\n', '\n');
      try {
        final counts = convertBundles(javaLang, out);
        expect(counts, {'en': 1684, 'de': 616, 'es': 1618, 'fr': 1569, 'it': 1402, 'ja': 29, 'pt': 916});
        for (final code in counts.keys) {
          expect(text('${out.path}/$code.json'), text('assets/lang/$code.json'), reason: '$code.json');
        }
      } finally {
        out.deleteSync(recursive: true);
      }
    }, skip: javaLang.existsSync() ? false : 'Java checkout not found');

    test('keys, placeholders and decoded escapes are kept', () {
      final en = _asset('en'), de = _asset('de'), fr = _asset('fr');
      expect(en['in_Prefs_title'], '{0} Preferences');
      expect(en['in_ok'], '_OK');
      expect(en['in_abt_easter_egg'], 'Can you find the Easter Egg? It isn\'t easy!', reason: r'\! is !');
      expect(de['in_summary'], 'Übersicht', reason: r'Ü decoded');
      expect(fr.keys, everyElement(isA<String>()));
      expect(en.values.where((v) => v.contains(r'\u')), isEmpty);
    });
  });

  group('the bundle', () {
    test('the chosen language, then English, then Java\'s missing text', () {
      LanguageBundle.setBundles({'a': 'A (de)'}, {'a': 'A', 'b': 'B'}, code: 'de');
      expect(LanguageBundle.getString('a'), 'A (de)');
      expect(LanguageBundle.getString('b'), 'B');
      expect(LanguageBundle.getString('c'), 'c not defined.');
      LanguageBundle.clear();
      expect(LanguageBundle.getString('in_summary'), 'in_summary not defined.');
    });

    test('settings language to file: fre and ger (JB-23), system, unknown', () {
      expect(LanguageBundle.fileCodeFor('fre'), 'fr');
      expect(LanguageBundle.fileCodeFor('ger'), 'de');
      expect(LanguageBundle.fileCodeFor('it'), 'it');
      expect(LanguageBundle.fileCodeFor('ja'), 'ja');
      expect(LanguageBundle.fileCodeFor('system', systemLanguage: 'pt'), 'pt');
      expect(LanguageBundle.fileCodeFor('', systemLanguage: 'es'), 'es');
      expect(LanguageBundle.fileCodeFor('system', systemLanguage: 'nl'), 'en');
      expect(LanguageBundle.fileCodeFor('xx'), 'en');
    });

    test('init loads the chosen file from the assets, with English behind it', () async {
      await _choose('ger');
      expect(LanguageBundle.languageCode, 'de');
      expect(LanguageBundle.getString('in_summary'), 'Übersicht');
      final en = _asset('en'), de = _asset('de');
      final onlyEnglish = en.keys.firstWhere((k) => !de.containsKey(k));
      expect(LanguageBundle.getString(onlyEnglish), en[onlyEnglish]);
      await _choose('en');
      expect(LanguageBundle.getString('in_summary'), 'Summary');
      await _choose('fre');
      expect(LanguageBundle.getString('in_summary'), _asset('fr')['in_summary']);
    });

    test('a choice saved now applies at the next start (start: settings file, then bundle)', () async {
      ConfigurationSettings.reset();
      ConfigurationSettings.setLanguage('ger');
      ConfigurationSettings.setCountry('GER');
      await ConfigurationSettings.save();
      ConfigurationSettings.reset();
      LanguageBundle.clear();
      await LanguageBundle.start();
      expect(LanguageBundle.languageCode, 'de');
      expect(LanguageBundle.getString('in_summary'), 'Übersicht');
      (await ConfigurationSettings.configFile()).deleteSync();
      ConfigurationSettings.reset();
      await LanguageBundle.start();
      expect(LanguageBundle.getString('in_Prefs_language'), isNot('Sprache'),
          reason: 'no settings file: the system language (the test machine is not German)');
    });

    test('init with a file that cannot be read keeps English', () async {
      ConfigurationSettings.reset();
      ConfigurationSettings.setLanguage('it');
      await LanguageBundle.init(assets: _OnlyEnglish());
      expect(LanguageBundle.getString('in_summary'), 'Summary');
    });

    test('MessageFormat: placeholders, quotes and numbers as Java', () {
      String f(String p, List<Object?> a, [String c = 'en']) => LanguageBundle.messageFormat(p, a, languageCode: c);
      expect(f('{0} Preferences', ['PCGen']), 'PCGen Preferences');
      expect(f("Don''t {0}", ['go']), "Don't go");
      expect(f("Don't {0}", ['go']), 'Dont {0}', reason: 'a single quote starts quoted text');
      expect(f('{1}-{0}-{2}', ['a', 'b']), 'b-a-{2}');
      expect(f('{0}', [1234567]), '1,234,567');
      expect(f('{0}', [1234.5]), '1,234.5');
      expect(f('{0}', [2.0]), '2');
      expect(f('{0}', [1234.5], 'de'), '1.234,5');
      expect(f('{0}', [null]), 'null');
      expect(() => f('{x}', ['a']), throwsArgumentError);
      LanguageBundle.setBundles(const {}, {'k': "It''s {0}", 'plain': "It's"});
      expect(LanguageBundle.getFormattedString('k', ['x']), "It's x");
      expect(LanguageBundle.getString('plain'), "It's", reason: 'no arguments: the text as it is');
      expect(LanguageBundle.getString('k', ['y']), "It's y");
    });
  });

  group('the language setting', () {
    test("Java's keys; stored in config.ini and read back", () async {
      ConfigurationSettings.reset();
      final prefs = LanguagePrefs()..selected = LanguageChoice.german;
      expect(prefs.apply(), isTrue, reason: 'changed: restart');
      expect(ConfigurationSettings.getLanguage(), 'ger');
      expect(ConfigurationSettings.getCountry(), 'GER');
      await ConfigurationSettings.save();
      final text = (await ConfigurationSettings.configFile()).readAsStringSync();
      expect(text, contains('language=ger\n'));
      expect(text, contains('country=GER\n'));
      ConfigurationSettings.reset();
      expect(ConfigurationSettings.getLanguage(), isNot('ger'), reason: 'defaults before the load');
      await ConfigurationSettings.load();
      expect(ConfigurationSettings.getLanguage(), 'ger');
      expect(LanguagePrefs().selected, LanguageChoice.german);
      final same = LanguagePrefs()..selected = LanguageChoice.german;
      expect(same.apply(), isFalse, reason: 'unchanged: no restart');
      (await ConfigurationSettings.configFile()).deleteSync();
    });

    test('values are escaped as Properties.store writes them', () {
      expect(ConfigurationSettings.escapeProperty(r'a=b:c#d!e\f'), r'a\=b\:c\#d\!e\\f');
      expect(ConfigurationSettings.escapeProperty(' lead x'), r'\ lead x');
      expect(ConfigurationSettings.escapeProperty('k y', key: true), r'k\ y');
      expect(ConfigurationSettings.escapeProperty('é\t'), r'\u00E9\t');
      expect(parseJavaProperties('k=${ConfigurationSettings.escapeProperty(' é=x\\y')}\n')['k'], ' é=x\\y');
    });

    test('Java offers 7 choices, labelled from the bundle; no Japanese', () async {
      await _choose('en');
      expect([for (final c in LanguageChoice.values) c.shortName], ['system', 'en', 'fre', 'ger', 'it', 'es', 'pt']);
      expect(LanguageChoice.french.longName, 'French');
      expect(LanguageChoice.system.longName, 'Use default operating system language');
    });
  });

  testWidgets('Preferences > Language: choose German, OK stores it and shows the restart message', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => _choose('en'));
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (ctx) => TextButton(onPressed: () => PreferencesDialog.show(ctx), child: const Text('open'))),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('$appDisplayName Preferences'), findsOneWidget);
    expect(find.text('House Rules'), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const ValueKey('prefs_in_Prefs_language')), 60,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const ValueKey('prefs_in_Prefs_language')));
    await tester.pumpAndSettle();
    expect(find.text('English'), findsOneWidget);
    // FP-186: the unit set choice sits above the note; the panel scrolls.
    const note = 'Note: Changes to these settings will not take effect until PCGen is restarted.';
    await tester.scrollUntilVisible(find.text(note), 60, scrollable: find.byType(Scrollable).last);
    expect(find.text(note), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const ValueKey('lang_ger')), -60, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.byKey(const ValueKey('lang_ger')));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('OK'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(find.text('Please note that some changes you have made will not take effect until PCGen is restarted.'),
        findsOneWidget);
    expect(ConfigurationSettings.getLanguage(), 'ger');
    final f = await tester.runAsync(ConfigurationSettings.configFile);
    expect(f!.readAsStringSync(), contains('language=ger'));
    f.deleteSync();
  });

  testWidgets('Preferences: when config.ini cannot be saved, the user is told so, with no restart message', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => _choose('en'));
    // The settings folder is a file: config.ini cannot be written.
    final saved = UserFolders.settingsForTest;
    final blocker = await tester.runAsync(() async {
      final d = Directory.systemTemp.createTempSync('fp175a_f1_');
      return File('${d.path}${Platform.pathSeparator}not_a_folder')..writeAsStringSync('x');
    });
    UserFolders.settingsForTest = blocker!.path;
    addTearDown(() => UserFolders.settingsForTest = saved);
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (ctx) => TextButton(onPressed: () => PreferencesDialog.show(ctx), child: const Text('open'))),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const ValueKey('prefs_in_Prefs_language')), 60,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const ValueKey('prefs_in_Prefs_language')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('lang_ger')));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('OK'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    final path = '${blocker.path}${Platform.pathSeparator}config.ini';
    expect(find.text('Could not save $path'), findsOneWidget);
    expect(find.text('Please note that some changes you have made will not take effect until PCGen is restarted.'),
        findsNothing);
  });

  group('game-mode in_ values are read from the bundle (Java)', () {
    test('a TAB line NAME (TabInfo.getResolvedName), English and German', () async {
      await _choose('en');
      final gm = GameMode('FP175');
      GameModeLoader.parseMiscGameInfoLine(gm, 'TAB:SUMMARY\tNAME:in_summary\tCONTEXT:tabpages\\tabsummary.html', Uri(), 1);
      expect(gm.getTabResolvedName('SUMMARY'), 'Summary');
      expect(gm.getTabResolvedName('SKILLS'), isNull);
      await _choose('ger');
      expect(gm.getTabResolvedName('summary'), 'Übersicht');
      expect((TabInfo()..setTabName('in_summary')).getResolvedName(), 'Übersicht');
      expect((TabInfo()..setTabName('Plain')).getResolvedName(), 'Plain');
    });

    test('ability category DISPLAYNAME, PLURAL and DISPLAYLOCATION', () async {
      await _choose('en');
      final loader = AbilityCategoryLoader();
      loader.parseLine(null, 'ABILITYCATEGORY:FP175 Cat\tDISPLAYNAME:in_feats\tPLURAL:in_summary\tDISPLAYLOCATION:in_skills', Uri());
      final cat = AbilityCategory.get('FP175 Cat')!;
      expect(cat.getDisplayName(), _asset('en')['in_feats']);
      expect(cat.getPluralName(), 'Summary');
      expect(cat.getDisplayLocation(), _asset('en')['in_skills'], reason: 'DisplayLocationToken reads it as it loads');
    });

    test('paper NAME and a prefixed first token', () async {
      await _choose('en');
      final paper = PaperInfo()..setPaperInfo(PaperInfo.name, 'in_PaperLetter');
      expect(paper.getPaperInfo(PaperInfo.name), _asset('en')['in_PaperLetter']);
      expect((PaperInfo()..setPaperInfo(PaperInfo.name, 'A4')).getPaperInfo(PaperInfo.name), 'A4');
      final pl = SimplePrefixLoader<Object>(Object, 'NAME');
      expect(pl.processFirstToken(null, 'NAME:in_summary'), 'Summary');
      expect(pl.processFirstToken(null, 'NAME:Plain'), 'Plain');
    });
  });
}

/// An asset bundle with only the English file.
class _OnlyEnglish extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    if (key != 'assets/lang/en.json') throw FlutterError('no $key');
    final bytes = File(key).readAsBytesSync();
    return ByteData.sublistView(bytes);
  }
}
