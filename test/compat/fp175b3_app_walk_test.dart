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

// FP-175b3: the app check in English and German, as a walk through the real
// screens. With 3.5 RSRD loaded and Java's test character 35e_Quasvin.pcg
// open, every tab and sub-tab of the character pane and the Preferences
// dialog are shown in each language, and every text on screen is read.
//
// It fails on a text Java would show as "<key> not defined." and on a raw
// key (in_..., fp_...). For German it also lists the texts that stay English,
// split into the port's own texts (assets/lang/port has English only) and
// Java keys that Java's German file lacks (Java shows English there too).
// The lists are written to build/app_check/<language>.txt for the report.
//
// Run:  flutter test --tags compat --run-skipped test/compat/fp175b3_app_walk_test.dart
@Tags(['compat'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/gui2/util/wrap_tab_bar.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/dialog/preferences_dialog.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/tabs/info_tabbed_pane.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/system/language_bundle.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';

Map<String, String> _json(String path) => {
      for (final e in (jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>).entries)
        e.key: e.value as String,
    };

Future<void> _choose(String language) async {
  ConfigurationSettings.reset();
  ConfigurationSettings.setLanguage(language);
  await LanguageBundle.init();
}

/// Every text on screen: each RichText's plain text and each tooltip.
Set<String> _shown(WidgetTester tester) => {
      for (final r in tester.widgetList<RichText>(find.byType(RichText))) r.text.toPlainText().trim(),
      for (final t in tester.widgetList<Tooltip>(find.byType(Tooltip)))
        if (t.message != null) t.message!.trim(),
    }..remove('');

final _rawKey = RegExp(r'\b(in|fp)_[A-Za-z]');

void main() {
  late DataSet ds;
  late CharacterFacadeImpl c;

  setUpAll(() async {
    final pcg = File('${pcgenJavaDir()}/code/testsuite/PCGfiles/35e_Quasvin.pcg');
    expect(pcg.existsSync(), isTrue, reason: 'pcgen-java not found (set FP_PCGEN_JAVA)');
    final printed = <String>[], refused = <String>[];
    await guardedZone(() async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();
      final camp = Globals.getCampaignKeyed('3.5 RSRD') ??
          Globals.getCampaignList().firstWhere((c) => c.getDisplayName() == '3.5 RSRD');
      final loader = SourceFileLoader(NullDelegate(), <Campaign>[camp], '35e');
      await loader.run();
      ds = loader.getDataSetFacade() as DataSet;
      c = PCGCharacterIO.read(pcg.readAsStringSync(), dataset: ds);
    }, printed: printed, refused: refused);
    expect(refused, isEmpty, reason: 'the check touched a real user folder');
  });
  tearDownAll(() async {
    currentCharacter.value = null;
    loadedDataSet.value = null;
    ConfigurationSettings.reset();
    LanguageBundle.initEnglishFromFiles('assets/lang');
  });

  final en = {..._json('assets/lang/en.json'), ..._json('assets/lang/port/en.json')};
  final port = _json('assets/lang/port/en.json');
  final de = _json('assets/lang/de.json');

  for (final language in ['en', 'ger']) {
    testWidgets('$language: every tab, sub-tab and Preferences shows no undefined text and no raw key',
        (tester) async {
      tester.view.physicalSize = const Size(2400, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.runAsync(() => _choose(language));
      loadedDataSet.value = ds;
      currentCharacter.value = c;

      final byScreen = <String, Set<String>>{};
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: InfoTabbedPane())));
      await tester.pump();
      final pane = tester.widget<WrapTabBar>(find.byType(WrapTabBar)); // FP-211e
      final titles = [for (final t in pane.tabs) t.text!];
      expect(titles, hasLength(15));
      for (var i = 0; i < titles.length; i++) {
        pane.controller.animateTo(i);
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump(const Duration(milliseconds: 600));
        byScreen[titles[i]] = _shown(tester);
        // The tab's own sub-tabs (Inventory, Spells): every TabBar but the pane's.
        final inner = tester.widgetList<TabBar>(find.byType(TabBar)).toList();
        for (final bar in inner) {
          for (var j = 0; j < bar.tabs.length; j++) {
            bar.controller?.animateTo(j);
            await tester.pump(const Duration(milliseconds: 600));
            await tester.pump(const Duration(milliseconds: 600));
            byScreen['${titles[i]} / ${(bar.tabs[j] as Tab).text ?? j}'] = _shown(tester);
          }
        }
      }

      await tester.pumpWidget(MaterialApp(
        home: Builder(builder: (ctx) => TextButton(onPressed: () => PreferencesDialog.show(ctx), child: const Text('open'))),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.byKey(const ValueKey('prefs_in_Prefs_language')), 60,
          scrollable: find.byType(Scrollable).first);
      await tester.tap(find.byKey(const ValueKey('prefs_in_Prefs_language')));
      await tester.pumpAndSettle();
      byScreen['Preferences / Language'] = _shown(tester)..remove('open');

      final bad = <String>[
        for (final e in byScreen.entries)
          for (final t in e.value)
            if (t.contains('not defined') || _rawKey.hasMatch(t)) '${e.key}: $t',
      ];

      // Texts that stay English in German: the port's own, or a Java key the
      // German file lacks.
      final out = StringBuffer('FP-175b3 app walk, language $language, character 35e_Quasvin (3.5 RSRD)\n');
      final englishPort = <String>{}, englishJava = <String>{};
      final enValues = <String, String>{for (final e in en.entries) e.value.trim(): e.key};
      final deValues = {for (final v in de.values) v.trim()};
      for (final e in byScreen.entries) {
        out.writeln('\n## ${e.key} (${e.value.length} texts)');
        for (final t in e.value.toList()..sort()) {
          var mark = '';
          final key = enValues[t];
          if (language != 'en' && key != null && !deValues.contains(t)) {
            if (port.containsKey(key)) {
              englishPort.add(t);
              mark = '   [English: port text $key]';
            } else {
              englishJava.add(t);
              mark = '   [English: $key not in German file]';
            }
          }
          out.writeln('$t$mark');
        }
      }
      out.writeln('\nscreens: ${byScreen.length}, texts: ${byScreen.values.fold<int>(0, (a, s) => a + s.length)}');
      if (language != 'en') {
        out.writeln('English texts in German: ${englishPort.length} port texts, ${englishJava.length} Java keys German lacks');
      }
      out.writeln('undefined or raw keys: ${bad.length}');
      final dir = Directory('build/app_check')..createSync(recursive: true);
      File('${dir.path}/$language.txt').writeAsStringSync(out.toString());

      expect(bad, isEmpty, reason: 'shown as Java\'s "not defined" or as a raw key');
      if (language == 'ger') {
        expect(byScreen.values.expand((s) => s), contains('Übersicht'), reason: 'German tab titles');
      }
    });
  }
}
