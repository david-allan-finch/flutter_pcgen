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
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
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
    // FP-116: two weapons, one equipped, one carried (melee and thrown).
    file('FILE_EQUIP', 'Longsword\tTYPE:Weapon.Melee.Martial.Standard\tDAMAGE:1d8\tCRITRANGE:2\tCRITMULT:x2\n'
        'Dagger\tTYPE:Weapon.Melee.Ranged.Simple.Thrown.Standard\tDAMAGE:1d4\tCRITRANGE:2\tCRITMULT:x2\tRANGE:10');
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

  testWidgets("FP-116: the panel's weapon rows are the export's, carried ones too", (tester) async {
    final c = PCGCharacterIO.read([
      'PCGVERSION:2.0',
      'CHARACTERNAME:W',
      'GAMEMODE:$_mode',
      'RACE:Plainfolk',
      'EQUIPNAME:Longsword|OUTPUTORDER:1|COST:0|WT:0.0|QUANTITY:1.0',
      'EQUIPNAME:Dagger|OUTPUTORDER:2|COST:0|WT:0.0|QUANTITY:1.0',
      'EQUIPSET:Default Set|ID:0.1|USETEMPMODS:Y',
      'EQUIPSET:Primary Hand|ID:0.1.1|VALUE:Longsword|QUANTITY:1.0|USETEMPMODS:Y',
      'EQUIPSET:Carried|ID:0.1.2|VALUE:Dagger|QUANTITY:1.0|USETEMPMODS:Y',
      'CALCEQUIPSET:0.1',
    ].join('\n'), dataset: ds)
      ..restoreFromDataset(ds)
      ..rebuildBonuses(ds);
    registerLoadedSources(_mode, ds, const ['FP65DW']);
    currentCharacter.value = c;
    final t = PcgenTokenContext(c, ds);
    final rows = [
      for (var i = 0; i < int.parse(t.pcstring('COUNT[EQTYPE.WEAPON]')); i++)
        (t.pcstring('WEAPON.$i.NAME'), t.pcstring('WEAPON.$i.TOTALHIT')),
    ];
    expect([for (final r in rows) r.$1], ['*Longsword', 'Dagger', 'Dagger (Thrown)'],
        reason: 'the panel showed the equipped longsword only');
    await show(tester, CharacterSheetPanel(character: c));
    for (final (name, hit) in rows) {
      final row = find.ancestor(of: find.text(name), matching: find.byType(Table)).first;
      expect(find.descendant(of: row, matching: find.text(hit)), findsWidgets, reason: name);
    }
  });

  testWidgets("the sheet widget's CMB and CMD are the facade's", (tester) async {
    final c = make();
    expect(c.getCMB(), 2, reason: 'BAB 0 (no BAB line here), STR 14');
    await show(tester, CharacterSheetWidget(pc: c, dataset: ds));
    expect(find.text('${signed(c.getCMB())} / ${c.getCMD()}'), findsOneWidget);
  });
}
