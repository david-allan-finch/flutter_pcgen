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

// FP-211: demo polish 2, from the alpha rehearsal (FP-193a issues 4-9).
// a. EXPORT.VERSION is the app's name and version; d. the data sets screen
// in plain words; e. every tab in view at Java's default 1060x725 frame;
// f. no "(Unknown)" sources group; g. the text slips. (b and c: see the
// report; the Data Packs button of e is in data_packs_screen_test.)
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/app_identity.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/gui2/character_file_groups.dart';
import 'package:flutter_pcgen/src/gui2/pc_gen_frame.dart';
import 'package:flutter_pcgen/src/gui2/sources/advanced_source_selection_panel.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_packs_screen.dart';
import 'package:flutter_pcgen/src/gui2/tabs/info_tabbed_pane.dart';
import 'package:flutter_pcgen/src/gui2/ui_text.dart';
import 'package:flutter_pcgen/src/gui2/util/wrap_tab_bar.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/version.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/tabs/race_info_tab.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_test/flutter_test.dart';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  test('a, R1: EXPORT.VERSION is the PCGen release followed, then the app name and version, from their one source', () {
    expect(exportVersion(), '$pcgenFollowedVersion ($appDisplayName $kVersionString)');
    expect(pcgenFollowedVersion, '6.09.08');
    expect(RegExp(r'^6\.09\.08 \(PCGenApp 0\.1\.\d+(-\w+)?\)$').hasMatch(exportVersion()), isTrue,
        reason: 'the footer reads "Created using PCGen 6.09.08 (PCGenApp 0.1.171-alpha)"');
    final lib = [
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')))
        f.readAsStringSync(),
    ].join('\n');
    expect(lib.contains("'7.0.0-alpha'"), isFalse, reason: 'no fixed PCGen release in the code');
    expect(File('lib/src/io/freemarker/pcgen_token_api.dart').readAsStringSync().contains(RegExp(r'''['"]6\.09\.08''')), isFalse,
        reason: 'the release followed is the app_identity constant, not a literal in the token code');
  });

  test('a, R3: the EXPORT.VERSION token itself gives it (the token path, not only the function)', () {
    final pc = CharacterFacadeImpl({'name': 'Token Test'});
    final ctx = PcgenTokenContext(pc, DataSet());
    expect(ctx.pcstring('EXPORT.VERSION'), '$pcgenFollowedVersion ($appDisplayName $kVersionString)');
    expect(ctx.pcstring('EXPORT.VERSION'), isNotEmpty);
  });

  testWidgets('c, R3: the race info shows the automatic languages and no raw LANGBONUS line', (tester) async {
    final tmp = Directory.systemTemp.createTempSync('fp211c_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    late DataSet ds;
    await tester.runAsync(() async {
      final f = File('${tmp.path}/races.lst')
        ..writeAsStringSync('Elfkin\tAUTO:LANG|Elvish\tLANGBONUS:TYPE=Spoken\tSIZE:M');
      final c = Campaign()..setName('FP211c')..setKeyName('FP211c');
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_RACE'), CampaignSourceEntry(c, f.uri.toString()));
      final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP211c');
      await loader.run();
      ds = loader.getDataSetFacade()!;
    });
    final race = ds.races.firstWhere((r) => r.getDisplayName() == 'Elfkin');
    expect(race.getSafeListFor(ListKey.getConstant<String>('LANG_BONUS')), isNotEmpty,
        reason: 'the data does have a LANGBONUS, so the check bites');
    final pc = CharacterFacadeImpl({'name': 'Lang Test', 'gameMode': 'FP211c'})..restoreFromDataset(ds);
    currentCharacter.value = pc;
    loadedDataSet.value = ds;
    addTearDown(() {
      currentCharacter.value = null;
      loadedDataSet.value = null;
    });
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: RaceInfoTab())));
    await tester.pump();
    await tester.tap(find.text('Elfkin').first);
    await tester.pump();
    expect(find.textContaining('Elvish', findRichText: true), findsWidgets, reason: 'the automatic language');
    expect(find.textContaining('TYPE=', findRichText: true), findsNothing);
    expect(find.textContaining('Bonus:', findRichText: true), findsNothing);
  });

  group('d: the data sets screen in plain words', () {
    test("each listed set's licence is its name, not the pack tool's record", () {
      final list = jsonDecode(File('assets/data_packs/packs.json').readAsStringSync()) as Map;
      final shown = {for (final s in list['sets'] as List) (s as Map)['id']: plainLicence(s['licence'] as String)};
      expect(shown.values.toSet(), {'OGL 1.0a'}, reason: '$shown');
      expect(plainLicence('not declared in its .pcc files'), 'licence not stated');
      expect(plainLicence('LICENSE text in .pcc'), 'LICENSE text in .pcc');
    });

    test('the install folder is not named twice', () {
      expect(sameFolder(r'C:\Users\x\AppData\Local\PCGenApp\data', 'c:/users/x/appdata/local/pcgenapp/data/'), isTrue);
      expect(sameFolder(r'C:\a\data', r'C:\b\data'), isFalse);
      expect(sameFolder(null, 'x'), isFalse);
    });
  });

  testWidgets("e: at Java's default 1060x725 frame every tab of the pane is in view", (tester) async {
    tester.view.physicalSize = const Size(1060, 725);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: InfoTabbedPane())));
    final bar = tester.widget<WrapTabBar>(find.byType(WrapTabBar));
    expect(bar.tabs, hasLength(15));
    for (var i = 0; i < bar.tabs.length; i++) {
      final r = tester.getRect(find.byKey(ValueKey('wrap_tab_$i')));
      expect(r.right <= 1060 && r.bottom <= 725, isTrue, reason: '${bar.tabs[i].text}: $r');
    }
    await tester.tap(find.text(bar.tabs.last.text!));
    await tester.pumpAndSettle();
    expect(bar.controller.index, 14, reason: 'the last tab is reached with one click');
  });

  testWidgets('f: a campaign that names no game mode is in no group, as Java', (tester) async {
    final keep = Globals.getCampaignList().toList();
    addTearDown(() {
      Globals.emptyLists();
      keep.forEach(Globals.addCampaign);
    });
    Globals.emptyLists();
    Campaign camp(String name, List<String> modes) {
      final c = Campaign()
        ..setName(name)
        ..setKeyName(name);
      for (final m in modes) {
        c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), m);
      }
      return c;
    }

    Globals.addCampaign(camp('FP211 With Mode', ['35e']));
    Globals.addCampaign(camp('FP211 Two Modes', ['35e', 'Pathfinder']));
    Globals.addCampaign(camp('FP211 No Mode', [])); // its GAMEMODE commented out
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: AdvancedSourceSelectionPanel(onSelectionChanged: (_, _) {}))));
    await tester.pumpAndSettle();
    expect(find.textContaining('Unknown'), findsNothing);
    expect(find.text('FP211 No Mode'), findsNothing);
    expect(find.text('FP211 Two Modes'), findsNWidgets(2), reason: 'under each mode it names (FacadeFactory 91-112)');
  });

  group('g: text slips', () {
    test("the Open list names the app's own files by the app's name", () {
      expect(characterFileKind('a/Aldric.pcgft'), appDisplayName);
      expect(characterFileKind('a/Aldric.pcg'), 'PCGen');
    });

    test('the class count reads right for one', () {
      expect(tr('fp_class_0ClassesIn1Types', [1, 1]), 'Classes: 1  \u2022  Types: 1');
    });

    test("the window title is Java's: file or Unsaved Character, sources, app and version", () {
      expect(frameTitle(hasCharacter: false), appTitle);
      expect(frameTitle(hasCharacter: true, sourceName: '3.5 RSRD'), 'Unsaved Character - 3.5 RSRD - $appTitle');
      expect(frameTitle(hasCharacter: true, characterFile: r'C:\chars\Aldric.pcgft', sourceName: '3.5 RSRD'),
          'Aldric.pcgft - 3.5 RSRD - $appTitle');
    });
  });
}
