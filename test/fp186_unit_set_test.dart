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

// FP-186: the unit set chosen per game mode, as Java.
//
// Java SettingsHandler.setGame picks the set named in the settings
// (pcgen.options.gameMode.<mode>.unitSetName, else the 5.8 key
// pcgen.options.unitSetName.<mode>, else the mode's default); if the mode has
// no such set, its default, else Imperial. The settings are Java's
// legacy.ini (LegacySettings), which the port keeps in its own settings
// folder. Preferences > Language chooses the set ("Unit set for <mode>").

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/gui2/dialog/preferences_dialog.dart';
import 'package:flutter_pcgen/src/core/settings_handler.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/gui2/prefs/language_panel.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/system/language_bundle.dart';
import 'package:flutter_pcgen/src/system/legacy_settings.dart';
import 'package:flutter_test/flutter_test.dart';

const metric = UnitSet(name: 'Metric', distanceUnit: 'm', distanceFactor: 0.3, weightUnit: 'kg', weightFactor: 0.5);
const other = UnitSet(name: 'Other', distanceUnit: 'squares', distanceFactor: 0.2);

/// A game mode named [name] with Imperial (as the loader adds it), Metric
/// and Other, whose default set is [defaultSet]; the only mode registered.
GameMode mode(String name, {String defaultSet = 'Imperial', bool imperial = true}) {
  final gm = GameMode(name);
  gm.addUnitSet(metric);
  gm.addUnitSet(other);
  if (imperial) GameModeFileLoader.addDefaultUnitSet(gm);
  gm.setDefaultUnitSet(defaultSet);
  SystemCollections.clearGameModeList();
  SystemCollections.addToGameModeList(gm);
  return gm;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    LegacySettings.reset();
    ConfigurationSettings.reset();
  });

  group('SettingsHandler.setGame picks the unit set as Java', () {
    test('the gameMode key first', () {
      final gm = mode('Fp186');
      LegacySettings.getInstance()
        ..setProperty('pcgen.options.gameMode.Fp186.unitSetName', 'Metric')
        ..setProperty('pcgen.options.unitSetName.Fp186', 'Other');
      SettingsHandler.setGame('Fp186');
      expect(SettingsHandler.getGameAsProperty(), same(gm));
      expect(gm.getUnitSet()!.name, 'Metric');
    });

    test('else the 5.8 key', () {
      final gm = mode('Fp186');
      LegacySettings.getInstance().setProperty('pcgen.options.unitSetName.Fp186', 'Other');
      SettingsHandler.setGame('Fp186');
      expect(gm.getUnitSet()!.name, 'Other');
    });

    test("else the mode's default", () {
      final gm = mode('Fp186', defaultSet: 'Metric');
      SettingsHandler.setGame('Fp186');
      expect(gm.getUnitSet()!.name, 'Metric');
    });

    test("a name the mode lacks gives the mode's default", () {
      final gm = mode('Fp186', defaultSet: 'Other');
      LegacySettings.getInstance().setProperty('pcgen.options.gameMode.Fp186.unitSetName', 'Furlongs');
      SettingsHandler.setGame('Fp186');
      expect(gm.getUnitSet()!.name, 'Other');
    });

    test('and a default the mode lacks gives Imperial', () {
      final gm = mode('Fp186', defaultSet: 'Missing');
      LegacySettings.getInstance().setProperty('pcgen.options.gameMode.Fp186.unitSetName', 'Furlongs');
      SettingsHandler.setGame('Fp186');
      expect(gm.getUnitSet()!.name, 'Imperial');
      expect(gm.getSelectedUnitSet()!.name, 'Imperial');
    });

    test("another mode's key is not read", () {
      final gm = mode('Fp186');
      LegacySettings.getInstance().setProperty('pcgen.options.gameMode.Other186.unitSetName', 'Metric');
      SettingsHandler.setGame('Fp186');
      expect(gm.getUnitSet()!.name, 'Imperial');
    });
  });

  group('the Imperial set (Java GameModeFileLoader.addDefaultUnitSet)', () {
    test('is added to a mode without one', () {
      final gm = mode('Fp186');
      expect(gm.getAllUnitSets().keys, ['Metric', 'Other', 'Imperial']);
      expect(gm.getAllUnitSets()['Imperial'], same(GameMode.standardUnitSet));
    });

    test("does not replace the mode's own Imperial", () {
      const own = UnitSet(name: 'Imperial', distanceUnit: 'yd');
      final gm = GameMode('Fp186')..addUnitSet(own);
      GameModeFileLoader.addDefaultUnitSet(gm);
      expect(gm.getAllUnitSets()['Imperial'], same(own));
    });

    test('a mode with no set selected keeps its old fallback', () {
      final gm = mode('Fp186', defaultSet: 'Metric');
      expect(gm.getSelectedUnitSet(), isNull);
      expect(gm.getUnitSet()!.name, 'Metric');
    });
  });

  group('legacy.ini', () {
    test("is saved in the port's settings folder with Java's key, other keys kept", () async {
      final gm = mode('Fp186');
      final f = await LegacySettings.file();
      expect(f.path, endsWith('legacy.ini'));
      expect(f.parent.path, (await ConfigurationSettings.configFile()).parent.path, reason: 'next to config.ini');
      f.writeAsStringSync('#old\npcgen.options.allStatsValue=10\n');
      await LegacySettings.load();
      SettingsHandler.setGame('Fp186');
      expect(gm.selectUnitSet('Metric'), isTrue);
      await LegacySettings.save();
      final text = f.readAsStringSync();
      expect(text, contains('pcgen.options.gameMode.Fp186.unitSetName=Metric\n'));
      expect(text, contains('pcgen.options.allStatsValue=10\n'), reason: 'a key the port does not use is kept');

      // Read back at the next start.
      LegacySettings.reset();
      final again = mode('Fp186');
      await LegacySettings.load();
      SettingsHandler.setGame('Fp186');
      expect(again.getUnitSet()!.name, 'Metric');
      f.deleteSync();
    });

    test('a mode with no set selected writes no key', () async {
      mode('Fp186');
      await LegacySettings.save();
      final f = await LegacySettings.file();
      expect(f.readAsStringSync(), isNot(contains('unitSetName')));
      f.deleteSync();
    });
  });

  group('at start', () {
    test('legacy.ini is read with config.ini (LanguageBundle.start, Java Main.loadProperties)', () async {
      final gm = mode('Fp186');
      final f = await LegacySettings.file();
      f.writeAsStringSync('pcgen.options.gameMode.Fp186.unitSetName=Other\n');
      addTearDown(() {
        f.deleteSync();
        LanguageBundle.initEnglishFromFiles('assets/lang');
      });
      await LanguageBundle.start();
      SettingsHandler.setGame('Fp186');
      expect(gm.getUnitSet()!.name, 'Other');
    });
  });

  testWidgets('Preferences: choosing Metric and OK selects it, saves legacy.ini and asks for a restart', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final gm = mode('Fp186');
    SettingsHandler.setGame('Fp186');
    ConfigurationSettings.setLanguage('en');
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (ctx) => TextButton(onPressed: () => PreferencesDialog.show(ctx), child: const Text('open'))),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const ValueKey('prefs_in_Prefs_language')), 60,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const ValueKey('prefs_in_Prefs_language')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const ValueKey('unitSet')), 60, scrollable: find.byType(Scrollable).last);
    expect(find.text('Unit set for Fp186'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('unitSet')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Metric').last);
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('OK'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(find.text('Please note that some changes you have made will not take effect until PCGen is restarted.'),
        findsOneWidget);
    expect(gm.getUnitSet()!.name, 'Metric');
    final f = (await tester.runAsync(LegacySettings.file))!;
    expect(f.readAsStringSync(), contains('pcgen.options.gameMode.Fp186.unitSetName=Metric'));
    f.deleteSync();
    (await tester.runAsync(ConfigurationSettings.configFile))!.deleteSync();
  });

  group('Preferences > Language: Unit set for <mode>', () {
    test('lists the sets, shows the selected one, and names the mode (JB-26)', () {
      final gm = mode('Fp186');
      SettingsHandler.setGame('Fp186');
      final prefs = LanguagePrefs();
      expect(prefs.game, same(gm));
      expect(prefs.unitSetNames, ['Metric', 'Other', 'Imperial']);
      expect(prefs.unitSet, 'Imperial');
      expect(prefs.unitSetLabel, 'Unit set for Fp186', reason: "Java shows 'Unit set for {0}'");
    });

    test('a new choice is selected at once and asks for a restart', () {
      final gm = mode('Fp186');
      SettingsHandler.setGame('Fp186');
      final prefs = LanguagePrefs()..unitSet = 'Metric';
      expect(prefs.apply(), isTrue);
      expect(gm.getUnitSet()!.name, 'Metric');
      final same = LanguagePrefs();
      expect(same.unitSet, 'Metric');
      expect(same.apply(), isFalse, reason: 'unchanged: no restart');
    });
  });
}
