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

// FP-175b1: the app's screens read their text from the LanguageBundle.
//
// The literal test scans every screen file the app reaches from
// lib/main.dart (gui2, gui3, app.dart) and fails on display text written
// into a widget, unless the text is a listed exception, which gives its
// reason. The key tests check that every key the code
// names exists, and that the port's own texts (fp_ keys) are sound.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_pcgen/src/gui2/character_tabs.dart' show noSourcesHint;
import 'package:flutter_pcgen/src/gui2/dialog/preferences_dialog.dart';
import 'package:flutter_pcgen/src/gui2/pc_gen_action_map.dart';
import 'package:flutter_pcgen/src/gui2/pc_gen_menu_bar.dart';
import 'package:flutter_pcgen/src/gui2/tools/common_menu_text.dart';
import 'package:flutter_pcgen/src/gui2/ui_context.dart';
import 'package:flutter_pcgen/src/gui2/ui_text.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/system/language_bundle.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/size_adjustment.dart';

import 'support/ui_literal_scanner.dart';

/// The only display text allowed as a literal in a reachable screen file,
/// keyed `file|text`, each with its reason. Everything else is read from the
/// LanguageBundle (FP-175b3: the pending list of b1/b2 is gone, every file is
/// converted).
const exceptions = <String, String>{
};

/// Keys the code names that no bundle file has, with the reason.
const missingKeysAllowed = <String, String>{
  'in_mnuOpenRecent': "Java's PCGenActionMap names it (OpenRecentAction) and Java's bundle has no such key; "
      'the port lists no recent files in its menu, so it is never shown.',
};

/// Port keys used through a built name (`tr('fp_tip$i')`): the prefix.
const portKeyFamilies = {'fp_tip'};

bool isScreenFile(String f) => f.startsWith('lib/src/gui2/') || f.startsWith('lib/src/gui3/') || f == 'lib/src/app.dart';

Map<String, String> readJson(String path) =>
    {for (final e in (jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>).entries) e.key: e.value as String};

List<UiLiteral> scanFile(String f) => scanUiLiterals(f, File(f).readAsStringSync());

void main() {
  group('the scanner', () {
    test('finds text in widgets and display arguments, with interpolations dropped', () {
      const src = r'''
import 'package:x/Text.dart';
// Text('in a comment')
/* Text('in a block comment') */
Widget a() => Column(children: [
  Text('Plain'),
  const Text("Double"),
  Text('Level $n of ${m.max}'),
  Text('A' 'djacent'),
  Text(r'Raw ${not} $interp'),
  Text('${x ? r'\' : 'y'}tail'),
  TextField(decoration: InputDecoration(labelText: 'Label', hintText: 'Hint', counter: 'NotShown')),
  Tooltip(message: 'Tip', child: Text(tr('fp_key'))),
  Text(tr('fp_other', ['Arg'])),
  Text('---'),
  _showInfo('Helper'),
  Text(
    """Triple
line"""),
  foo('not display'),
]);
''';
      final found = scanUiLiterals('f.dart', src);
      expect(found.map((l) => l.text).toList(), [
        'Plain', 'Double', 'Level  of ', 'A', 'djacent', r'Raw ${not} $interp', 'tail', 'y', 'Label', 'Hint', 'Tip',
        'Helper', 'Triple\nline',
      ]);
      expect(found.map((l) => l.where).toSet(), {'Text(', 'labelText:', 'hintText:', 'message:', '_showInfo('});
      expect(found.first.line, 5);
      expect(found.last.line, 17);
    });

    test('reads escapes, and finds text inside an interpolation but not call or index arguments', () {
      const src = r'''
Widget a() => Column(children: [
  Text('One\nTwo\tThree\'s'),
  Text('Mode: ${m ?? 'none'} ${map['key']} ${tr('fp_k')} ${n > 1 ? 'many' : '1'}'),
  Text(tr('fp_x', ['${y ?? 'arg'}'])),
]);
''';
      final found = scanUiLiterals('f.dart', src);
      expect(found.map((l) => l.text).toList(), ["One\nTwo\tThree's", 'Mode:    ', 'none', 'many']);
      expect(found.map((l) => l.line).toList(), [2, 3, 3, 3]);
    });

    // FP-175b2 review F1: text passed to the file's own helpers.
    test("finds text passed to the file's own helpers at a shown String parameter", () {
      const src = r'''
class _Chip extends StatelessWidget {
  const _Chip(this.label, {this.tooltipText, super.key});
  final String label;
  final String? tooltipText;
}
Widget _row(String label, String value) => Text('$label: $value');
Widget _sectionLabel(BuildContext context, String label) => Text(label);
Future<String?> _ask(String title, String initial) async => null;
void add(String tab, String field, int order, String message) {}
int _mod(String abb) => 0;
Widget _box({String? hint, String? id}) => TextField();
Widget a() => Column(children: [
  _row('Size', size),
  _row(tr('in_size'), cond ? 'Good' : 'Poor'),
  _sectionLabel(context, 'Senses'),
  const _Chip('Chip', tooltipText: 'Chip tip'),
  _box(hint: 'Hint here', id: 'not shown'),
  Text('${_mod('STR')}'),
  Text(cond ? a : 'Fallback'),
]);
void b() {
  _ask('New set', 'not shown either');
  add('Summary', 'Name', 1, 'Enter a name.');
  other('Size');
}
''';
      expect(localDisplayParams(src).keys, unorderedEquals(['_Chip', '_row', '_sectionLabel', '_ask', 'add', '_box']));
      final found = scanUiLiterals('f.dart', src);
      expect(found.map((l) => l.text).toList(),
          ['Size', 'Good', 'Poor', 'Senses', 'Chip', 'Chip tip', 'Hint here', 'Fallback', 'New set', 'Enter a name.']);
      expect(found.map((l) => l.where).toSet(),
          {'_row(', '_sectionLabel(', '_Chip(', '_Chip(tooltipText:', 'hint:', 'Text(', '_ask(', 'add('});
    });

    test('finds the files reachable from main.dart, and only those', () {
      final root = Directory.systemTemp.createTempSync('fp175b_reach_').path;
      void write(String f, String s) => (File('$root/$f')..createSync(recursive: true)).writeAsStringSync(s);
      write('lib/main.dart', "import 'package:flutter_pcgen/src/a.dart';\nimport 'dart:io';\n");
      write('lib/src/a.dart', "export 'sub/b.dart';\npart 'a_part.dart';\n");
      write('lib/src/a_part.dart', '');
      write('lib/src/sub/b.dart', "import '../c.dart';\nimport 'package:other/x.dart';\n");
      write('lib/src/c.dart', "import 'package:flutter_pcgen/src/a.dart';\n");
      write('lib/src/dead.dart', "import 'package:flutter_pcgen/src/a.dart';\n");
      expect(reachableLibFiles(root: root),
          {'lib/main.dart', 'lib/src/a.dart', 'lib/src/a_part.dart', 'lib/src/sub/b.dart', 'lib/src/c.dart'});
    });
  });

  group('the screens', () {
    final reachable = reachableLibFiles();
    final screens = reachable.where(isScreenFile).toList()..sort();

    test('the app reaches its frame, menus, start screens and preferences', () {
      for (final f in [
        'lib/src/app.dart',
        'lib/src/gui2/pc_gen_frame.dart',
        'lib/src/gui2/pc_gen_menu_bar.dart',
        'lib/src/gui2/startup/data_packs_screen.dart',
        'lib/src/gui2/dialog/preferences_dialog.dart',
        'lib/src/gui3/preloader/pc_gen_preloader.dart',
      ]) {
        expect(reachable, contains(f));
      }
    });

    test('no screen writes its text into a widget (the listed exceptions aside)', () {
      final bad = <String>[];
      for (final f in screens) {
        for (final l in scanFile(f)) {
          if (!exceptions.containsKey('${l.file}|${l.text}')) bad.add('$l');
        }
      }
      expect(bad, isEmpty, reason: 'read these from the LanguageBundle (Java key, or an fp_ key in assets/lang/port/en.json)');
    });

    test('each exception still matches a literal and gives a reason', () {
      for (final e in exceptions.keys) {
        expect(exceptions[e]!.trim(), isNotEmpty, reason: '$e has no reason');
        final f = e.substring(0, e.indexOf('|'));
        expect(scanFile(f).map((l) => '${l.file}|${l.text}'), contains(e));
      }
    });
  });

  group('the keys', () {
    final java = readJson('assets/lang/en.json');
    final port = readJson('assets/lang/port/en.json');
    final libFiles = Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));
    final used = <String, String>{}; // key -> a file naming it
    for (final f in libFiles) {
      for (final k in bundleKeysIn(f.readAsStringSync())) {
        used.putIfAbsent(k, () => f.path);
      }
    }
    // The menu actions' props (Java's PCGenAction prop: the key is in_ + prop).
    for (final f in ['lib/src/gui2/pc_gen_action_map.dart', 'lib/src/gui2/pc_gen_menu_bar.dart']) {
      for (final m in RegExp(r"'(mnu[A-Za-z]+)'").allMatches(File(f).readAsStringSync())) {
        used.putIfAbsent(CommonMenuText.keyFor(m.group(1)!), () => f);
      }
    }

    test('every key the code names is in a bundle file', () {
      final missing = [
        for (final e in used.entries)
          if (!java.containsKey(e.key) && !port.containsKey(e.key) && !missingKeysAllowed.containsKey(e.key)) '${e.key} (${e.value})',
      ];
      expect(missing, isEmpty);
      expect(used.keys, containsAll(missingKeysAllowed.keys), reason: 'an allowed missing key is no longer used');
      for (final k in missingKeysAllowed.keys) {
        expect(java.containsKey(k) || port.containsKey(k), isFalse, reason: '$k now exists: take it off the list');
      }
    });

    test("the app bundles the port's folder (pubspec lists each folder on its own)", () {
      expect(File('pubspec.yaml').readAsLinesSync().map((l) => l.trim()), contains('- assets/lang/port/'));
    });

    test("the port's texts: fp_ keys only, none of Java's, each used", () {
      final javaKeys = <String>{
        for (final c in LanguageBundle.languageFiles) ...readJson('assets/lang/$c.json').keys,
      };
      for (final k in port.keys) {
        expect(k, startsWith(LanguageBundle.portKeyPrefix));
        expect(javaKeys, isNot(contains(k)));
        final base = k.endsWith('Tip') ? k.substring(0, k.length - 3) : k; // a menu tip (CommonMenuText)
        expect(used.containsKey(k) || used.containsKey(base) || portKeyFamilies.any(k.startsWith), isTrue,
            reason: '$k is not used');
      }
      expect(port.length, greaterThan(100));
    });

    test("the port's texts read as Java's MessageFormat reads them", () {
      for (final e in port.entries) {
        final v = e.value;
        final args = RegExp(r'\{(\d+)\}').allMatches(v).map((m) => int.parse(m.group(1)!)).toList();
        if (args.isEmpty) {
          // Shown as written (getFormattedString formats only with arguments).
          expect(v.contains('{'), isFalse, reason: e.key);
          continue;
        }
        // With arguments a single quote starts quoted text: write it as ''.
        expect(v.replaceAll("''", '').contains("'"), isFalse, reason: '${e.key}: a lone quote');
        final sample = [for (var i = 0; i <= args.reduce((a, b) => a > b ? a : b); i++) 'A$i'];
        final out = LanguageBundle.messageFormat(v, sample);
        for (final i in args) {
          expect(out, contains('A$i'), reason: e.key);
        }
        expect(out.contains('{'), isFalse, reason: e.key);
      }
    });
  });

  group('text helpers', () {
    tearDown(() => LanguageBundle.initEnglishFromFiles('assets/lang'));

    test('tr formats only with arguments; buttonText drops the mnemonic mark', () {
      LanguageBundle.setBundles(const {}, {'k': "it's {0}", 'q': "it''s {0}", 'b': '_OK', 'u': 'a_b_c'});
      expect(tr('k'), "it's {0}");
      expect(tr('k', ['x']), 'its {0}'); // as Java: the quote starts quoted text
      expect(tr('q', ['x']), "it's x");
      expect(buttonText('b'), 'OK');
      expect(buttonText('u'), 'ab_c');
      expect(tr('nope'), 'nope not defined.');
    });

    test("CommonMenuText: Java's in_ + prop, a port prop as its key, the tip or none", () {
      LanguageBundle.setBundles(const {}, {
        'in_mnuX': 'X', 'in_mnuXTip': 'X tip', 'in_mnuY': 'Y {0}', 'in_mnuYTip': '', 'fp_mnuZ': 'Z', 'fp_mnuZTip': 'Z tip',
      });
      expect(CommonMenuText.keyFor('mnuX'), 'in_mnuX');
      expect(CommonMenuText.keyFor('fp_mnuZ'), 'fp_mnuZ');
      expect(CommonMenuText.getName('mnuX'), 'X');
      expect(CommonMenuText.getShortDesc('mnuX'), 'X tip');
      expect(CommonMenuText.getName('mnuY', ['1']), 'Y 1');
      expect(CommonMenuText.getShortDesc('mnuY'), isNull);
      expect(CommonMenuText.getName('fp_mnuZ'), 'Z');
      expect(CommonMenuText.getShortDesc('fp_mnuZ'), 'Z tip');
      // No tip key: no tooltip (Java shows "in_mnuWTip not defined.", JB-25).
      LanguageBundle.setBundles(const {}, {'in_mnuW': 'W'});
      expect(CommonMenuText.getName('mnuW'), 'W');
      expect(CommonMenuText.getShortDesc('mnuW'), isNull);
    });

    test("init reads the port's files behind Java's, for the chosen language and English", () async {
      ConfigurationSettings.setLanguage('fr');
      addTearDown(() => ConfigurationSettings.setLanguage('en'));
      await LanguageBundle.init(assets: _Assets({
        'assets/lang/en.json': {'in_a': 'A', 'in_b': 'B'},
        'assets/lang/port/en.json': {'fp_c': 'C', 'fp_d': 'D'},
        'assets/lang/fr.json': {'in_a': 'A-fr'},
        'assets/lang/port/fr.json': {'fp_c': 'C-fr'},
      }));
      expect(LanguageBundle.languageCode, 'fr');
      expect([tr('in_a'), tr('in_b'), tr('fp_c'), tr('fp_d')], ['A-fr', 'B', 'C-fr', 'D']);
    });

    test('initEnglishFromFiles reads the project files (as every test starts)', () {
      LanguageBundle.clear();
      LanguageBundle.initEnglishFromFiles('assets/lang');
      expect(tr('in_mnuFileNew'), 'New');
      expect(tr('fp_startNewCharacter'), 'New Character…');
      expect(LanguageBundle.languageCode, 'en');
    });
  });

  group('the menus', () {
    tearDown(() => LanguageBundle.initEnglishFromFiles('assets/lang'));

    Future<void> pumpMenus(WidgetTester tester) async {
      final frame = _Frame();
      frame.actionMap = PCGenActionMap(frame, UIContext());
      await tester.pumpWidget(MaterialApp(home: Scaffold(appBar: AppBar(actions: [
        PCGenMenuBar(frame: frame, uiContext: UIContext()),
      ]))));
    }

    testWidgets("show Java's menu texts and tips", (tester) async {
      await pumpMenus(tester);
      for (final m in ['File', 'Edit', 'Sources', 'Tools', 'Help']) {
        expect(find.text(m), findsOneWidget);
      }
      await tester.tap(find.byKey(const Key('menu_mnuFile')));
      await tester.pumpAndSettle();
      for (final t in ['New', 'Open...', 'Close', 'Close All', 'Save', 'Save As...', 'Save New Version…', 'Save All',
          'Revert to Saved', 'Export', 'Exit']) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      expect(find.text('Print...'), findsNothing, reason: 'FP-210: Print Preview (FOP/PDF) is not ported, not offered');
      final tip = tester.widget<Tooltip>(find.ancestor(of: find.text('New'), matching: find.byType(Tooltip)));
      expect(tip.message, 'Create a new character');
      await tester.tapAt(const Offset(5, 500));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu_mnuSources')));
      await tester.pumpAndSettle();
      for (final t in ['Select Sources', 'Reload Sources', 'Unload Sources', 'Install Data']) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      await tester.tapAt(const Offset(5, 500));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu_mnuTools')));
      await tester.pumpAndSettle();
      for (final t in ['Preferences', 'Character Archive (.pcgch)…', 'Log & Memory Use', 'Expression Calculator',
          'View Character Hierarchy', 'View Solver Process']) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      // Java's file has no in_mnuToolsCoreViewTip: no tooltip (JB-25).
      expect(find.ancestor(of: find.text('View Character Hierarchy'), matching: find.byType(Tooltip)), findsNothing);
      expect(find.ancestor(of: find.text('Expression Calculator'), matching: find.byType(Tooltip)), findsOneWidget);
      await tester.tapAt(const Offset(5, 500));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu_mnuHelp')));
      await tester.pumpAndSettle();
      for (final t in ['Documentation', 'Display OGL License', 'Tip Of The Day', 'About PCGen']) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
    });

    testWidgets('show the chosen language, with English for what it lacks', (tester) async {
      LanguageBundle.setBundles(readJson('assets/lang/fr.json'),
          {...readJson('assets/lang/en.json'), ...readJson('assets/lang/port/en.json')}, code: 'fr');
      await pumpMenus(tester);
      expect(find.text('Fichier'), findsOneWidget);
      await tester.tap(find.byKey(const Key('menu_mnuFile')));
      await tester.pumpAndSettle();
      expect(find.text('Nouveau'), findsOneWidget);
      expect(find.text('Save New Version…'), findsOneWidget); // a port text, English only
    });
  });

  group('app check fixes', () {
    test('the empty window sends the user to Select Sources in the Sources menu (F5a)', () {
      expect(noSourcesHint(), 'Use Sources → Select Sources to load a game system, then create a character.');
      expect(noSourcesHint(), contains(CommonMenuText.getName('mnuSources')));
      expect(noSourcesHint(), isNot(contains('File')));
    });

    testWidgets("Preferences buttons in Java's order: OK, Cancel, Apply (F5c)", (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: Builder(builder: (ctx) => TextButton(onPressed: () => PreferencesDialog.show(ctx), child: const Text('open'))),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      double x(String t) => tester.getTopLeft(find.text(t)).dx;
      expect(x('OK'), lessThan(x('Cancel')));
      expect(x('Cancel'), lessThan(x('Apply')));
    });
  });

  group('b2 review F1', () {
    test("the summary's size name is the data's DISPLAYNAME, not a fixed English list", () {
      final ds = DataSet()
        ..addSizeAdjustment(SizeAdjustment()
          ..setName('M')
          ..setDisplayName('Mittelgroß'));
      expect(ds.sizeName('M'), 'Mittelgroß');
      expect(ds.sizeName('m'), 'Mittelgroß');
      expect(ds.sizeName('Q'), 'Q');
    });

    test("helper texts follow the language: German labels, genders and Java's to-do keys", () {
      addTearDown(() => LanguageBundle.initEnglishFromFiles('assets/lang'));
      LanguageBundle.setBundles(readJson('assets/lang/de.json'), readJson('assets/lang/en.json'), code: 'de');
      expect(tr('in_sumTodoName'), 'Gib einen Namen ein.');
      expect(tr('in_genderMale'), 'Männlich');
      // The facade's to-do list names Java's keys, so it reads them in the
      // chosen language (CharacterFacadeImpl todoManager items).
      final facade = File('lib/src/gui2/facade/character_facade_impl.dart').readAsStringSync();
      final todo = facade.substring(facade.indexOf('pendingChoices()'), facade.indexOf('out.sort(', facade.indexOf('pendingChoices()')));
      for (final k in ['in_sumTodoName', 'in_irTodoRace', 'in_clTodoLevelUp', 'in_sumTodoStats', 'in_iskTodoRemain',
          'in_featTodoRemain', 'in_domTodoDomainsLeft']) {
        expect(todo, contains("'$k'"));
      }
      expect(plainText('<html><p>Load the companion.</p></html>'), 'Load the companion.');
    });
  });
}

class _Frame {
  late PCGenActionMap actionMap;
}

/// An asset bundle serving the given JSON files.
class _Assets extends CachingAssetBundle {
  _Assets(this.files);
  final Map<String, Map<String, String>> files;

  @override
  Future<ByteData> load(String key) async {
    final f = files[key];
    if (f == null) throw FlutterError('no $key');
    return ByteData.sublistView(utf8.encode(jsonEncode(f)));
  }
}
