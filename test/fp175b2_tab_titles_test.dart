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

// FP-175b2: the character tabs take their titles from the game mode's TAB
// lines, as Java's InfoTabbedPane.updateTabsForCharacter does with
// GameMode.getTabName(tab).

import 'dart:io';

import 'package:flutter/material.dart' hide Tab;
import 'package:flutter_pcgen/src/gui2/util/wrap_tab_bar.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/tabs/info_tabbed_pane.dart';
import 'package:flutter_pcgen/src/persistence/lst/game_mode_loader.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/system/language_bundle.dart';
import 'package:flutter_pcgen/src/util/enumeration/tab.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat/compat_support.dart' show pcgenJavaDir;

Future<void> _choose(String language) async {
  ConfigurationSettings.reset();
  ConfigurationSettings.setLanguage(language);
  await LanguageBundle.init();
}

/// A game mode with 35e's TAB lines for the tabs named here.
GameMode _gameMode(String name, List<String> tabLines) {
  final gm = GameMode(name);
  for (final (i, l) in tabLines.indexed) {
    GameModeLoader.parseMiscGameInfoLine(gm, l, Uri(), i + 1);
  }
  return gm;
}

const _tabs35e = [
  'TAB:CLASS\tNAME:in_class\tCONTEXT:tabpages\\tabclasses.html',
  'TAB:FEATS\tNAME:in_feats\tCONTEXT:tabpages\\tabfeatsandabilities.html',
  'TAB:SUMMARY\tNAME:in_summary\tCONTEXT:tabpages\\tabsummary.html',
  'TAB:TEMPMOD\tNAME:in_InfoTempMod\tCONTEXT:tabpages\\tabtemporarybonuses.html',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() {
    ConfigurationSettings.reset();
    LanguageBundle.initEnglishFromFiles('assets/lang');
    SystemCollections.clearGameModeList();
    loadedDataSet.value = null;
  });

  test("Tab.javaName is the name of Java's Tab constant, in Java's order", () {
    final java = File('${pcgenJavaDir()}/code/src/java/pcgen/util/enumeration/Tab.java').readAsStringSync();
    final names = RegExp(r'^\s*([A-Z_]+)\(', multiLine: true).allMatches(java).map((m) => m[1]).toList();
    expect(names, hasLength(18));
    expect(Tab.values.map((t) => t.javaName).toList(), names);
  });

  test("getTabTitle: the TAB line's NAME, else the tab's own label", () async {
    await _choose('en');
    final gm = _gameMode('FP175B2', [..._tabs35e, 'TAB:RACE\tNAME:Ancestry']);
    expect(gm.getTabTitle(Tab.classes), 'Class', reason: 'in_class, not the label in_clClass (Classes)');
    expect(gm.getTabTitle(Tab.abilities), 'Feats & Abilities');
    expect(gm.getTabTitle(Tab.tempBonus), 'Temporary Bonuses');
    expect(gm.getTabTitle(Tab.race), 'Ancestry', reason: 'a NAME that is not a key is the title');
    expect(gm.getTabTitle(Tab.templates), 'Templates', reason: 'no TAB line: in_Templates');
    expect(gm.getTabTitle(Tab.characterSheet), 'Character Sheet');
    expect(_gameMode('FP175B2b', []).getTabTitle(Tab.classes), 'Classes',
        reason: "no TAB line: the label's text (in_clClass), not the Tab's text (Class)");
    await _choose('ger');
    expect(gm.getTabTitle(Tab.summary), 'Übersicht');
    expect(gm.getTabTitle(Tab.classes), 'Klasse');
    await _choose('es');
    expect(gm.getTabTitle(Tab.summary), 'Sumario', reason: 'app check F2: the titles were English in Spanish');
    expect(gm.getTabTitle(Tab.classes), 'Clase');
    expect(gm.getTabTitle(Tab.templates), 'Plantillas');
    await _choose('fre');
    expect(gm.getTabTitle(Tab.summary), 'Résumé');
    expect(gm.getTabTitle(Tab.abilities), 'Dons & capacités');
  });

  testWidgets("the pane's titles follow the loaded data set's game mode", (tester) async {
    tester.view.physicalSize = const Size(2400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // FP-211e: the pane's tabs are a WrapTabBar's.
    List<String> titles() => tester.widget<WrapTabBar>(find.byType(WrapTabBar)).tabs.map((t) => t.text!).toList();
    const noGameMode = ['Summary', 'Race', 'Templates', 'Classes', 'Skills', 'Feats and Abilities', 'Domains',
      'Spells', 'Inventory', 'Equipment', 'Description', 'Temporary Bonuses', 'Companions', 'Character Sheet',
      'History'];

    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: InfoTabbedPane())));
    expect(titles().take(15), noGameMode, reason: "no data set: each tab's own label");

    SystemCollections.addToGameModeList(_gameMode('FP175B2', [..._tabs35e, 'TAB:RACE\tNAME:Ancestry']));
    loadedDataSet.value = DataSet()..gameModeStr = 'FP175B2';
    await tester.pump();
    expect(titles().take(15), [
      'Summary', 'Ancestry', 'Templates', 'Class', 'Skills', 'Feats & Abilities', 'Domains', 'Spells',
      'Inventory', 'Equipment', 'Description', 'Temporary Bonuses', 'Companions', 'Character Sheet', 'History',
    ]);
  });

  testWidgets('a todo goes to the tab named by its Java constant', (tester) async {
    tester.view.physicalSize = const Size(2400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey<InfoTabbedPaneState>();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: InfoTabbedPane(key: key))));
    TabController controller() => tester.widget<WrapTabBar>(find.byType(WrapTabBar)).controller; // FP-211e

    key.currentState!.switchTabsAndAdviseTodo(['TEMPBONUS', 'Bonus']);
    await tester.pump();
    expect(controller().index, 11);
    expect(find.text('Action required in field: Bonus'), findsOneWidget);

    key.currentState!.switchTabsAndAdviseTodo(['Summary', 'Name']);
    await tester.pump();
    expect(controller().index, 11, reason: "Java's Tab.valueOf takes the constant's name only");
    expect(find.text('Action required in field: Name'), findsNothing);
  });
}
