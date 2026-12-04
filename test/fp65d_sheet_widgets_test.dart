// FP-65 D1 review N5: the sheet widgets show the facade's numbers, not rules
// of their own.
// - CharacterSheetPanel's max HP was HP + CON x levels (no HP|CURRENTMAX, no
//   stat lines' HP|BONUS, no minimum of 1 a level); its saves were the class
//   progression + the stat modifier. Both now read the facade.
// - CharacterSheetWidget's CMB and CMD were worked out in the widget; they
//   are the facade's (its CMB / CMD variables).
// A tiny data set made from LST text in a temp folder; nothing is saved.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/csheet/character_sheet_panel.dart';
import 'package:flutter_pcgen/src/gui2/csheet/character_sheet_widget.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _mode = 'FP65DW';

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp65dw_');
    final c = Campaign()
      ..setName('FP65DW')
      ..setKeyName('FP65DW');
    c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), _mode);
    void file(String key, String text) {
      final f = File(p.join(tmp.path, '$key.lst'))..writeAsStringSync(text);
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(key), CampaignSourceEntry(c, f.uri.toString()));
    }

    file('FILE_STAT', 'Strength\tSORTKEY:1\tABB:STR\tKEY:STR\tSTATMOD:floor(SCORE/2)-5\n'
        'Constitution\tSORTKEY:3\tABB:CON\tKEY:CON\tSTATMOD:floor(SCORE/2)-5');
    // As Toughness: a bonus to the maximum the panel's own rule left out.
    file('FILE_RACE', 'Plainfolk\tSIZE:M\tMOVE:Walk,30\tBONUS:HP|CURRENTMAX|3');
    file('FILE_CLASS', 'CLASS:Fighter\tHD:10\tTYPE:Base.PC');
    final l = SourceFileLoader(_QuietDelegate(), [c], _mode);
    await l.run();
    ds = l.getDataSetFacade() as DataSet;
  });
  tearDownAll(() {
    currentCharacter.value = null;
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  CharacterFacadeImpl make() => CharacterFacadeImpl({
        'name': 'T',
        'gameMode': _mode,
        'raceKey': 'Plainfolk',
        'statScores': {'STR': 14, 'CON': 12},
        'classLevels': [
          {'classKey': 'Fighter', 'className': 'Fighter', 'hp': 10},
          {'classKey': 'Fighter', 'className': 'Fighter', 'hp': 6},
        ],
      })
        ..restoreFromDataset(ds)
        ..rebuildBonuses(ds);

  Future<void> show(WidgetTester tester, Widget w) async {
    tester.view.physicalSize = const Size(1600, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: w)));
    await tester.pump();
  }

  String signed(int v) => v >= 0 ? '+$v' : '$v';

  testWidgets("the panel's max HP and saves are the facade's", (tester) async {
    final c = make();
    expect(c.getMaxHP(), 16 + 3, reason: '10 + 6 (CON 12: no CON line here), + CURRENTMAX 3');
    registerLoadedSources(_mode, ds, const ['FP65DW']);
    currentCharacter.value = c;
    await show(tester, CharacterSheetPanel(character: c));
    expect(find.text('Max HP: ${c.getMaxHP()}'), findsOneWidget,
        reason: "the panel's own rule gave 10 + 6 + CON 1 x 2 = 18");
    for (final (label, v) in [('Fort', c.getFortSave()), ('Ref', c.getRefSave()), ('Will', c.getWillSave())]) {
      final row = find.ancestor(of: find.text(label), matching: find.byType(Row)).first;
      expect(find.descendant(of: row, matching: find.text(signed(v))), findsOneWidget, reason: label);
    }
  });

  testWidgets("the sheet widget's CMB and CMD are the facade's", (tester) async {
    final c = make();
    expect(c.getCMB(), 2, reason: 'BAB 0 (no BAB line here), STR 14');
    await show(tester, CharacterSheetWidget(pc: c, dataset: ds));
    expect(find.text('${signed(c.getCMB())} / ${c.getCMD()}'), findsOneWidget);
  });
}
