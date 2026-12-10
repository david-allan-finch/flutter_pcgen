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

// FP-196: the Purchase list lists equipment only, as Java's DataSet
// (798: 207-212, getConstructedCDOMObjects(Equipment.class) visible to
// display): no equipment modifiers (the port keeps them in the data set's
// equipment list as EqModEquipment, FP-22), no VISIBLE:NO or EXPORT item.
// The modifiers stay with the customiser. Tiny data in a temp folder;
// nothing is saved.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/eq_mod_equipment.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/tabs/inventory_info_tab.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP196Mode';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _files = <String, String>{
  // As rsrd_equipmods.lst: "Charges (n)" and a spell effect, and a base
  // material with an item's name.
  'FILE_EQUIP_MOD': '''
Charges (3)\tKEY:CHARGED_ITEM_3\tCOST:((BASECOST/3)*%CHARGES)-BASECOST\tVISIBLE:NO\tCHOOSE:NOCHOICE\tCHARGES:1|3
|Spell Effect (50 Charges/Spell Trigger)\tKEY:SPL_CHRG\tNAMEOPT:SPELL\tTYPE:Armor.Wand\tCOST:0
Leather\tKEY:LEATHER\tTYPE:Armor.BaseMaterial
Own\tKEY:ZZ_OWN\tTYPE:Hat\tNAMEOPT:TEXT=Own
''',
  'FILE_EQUIP': '''
Leather\tTYPE:Armor.Light\tCOST:10\tWT:15
Wand\tTYPE:Magic.Wand\tCOST:0\tWT:0\tMODS:REQUIRED
Hat\tTYPE:Clothing.Hat\tCOST:1\tWT:0\tMODS:REQUIRED
Hidden Thing\tTYPE:Goods\tCOST:1\tVISIBLE:NO
Export Thing\tTYPE:Goods\tCOST:1\tVISIBLE:EXPORT
Shown Thing\tTYPE:Goods\tCOST:1\tVISIBLE:DISPLAY
''',
};

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp196_');
    final c = Campaign()
      ..setName('FP196 Test')
      ..setKeyName('FP196 Test');
    c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), _mode);
    var n = 0;
    for (final e in _files.entries) {
      final f = File(p.join(tmp.path, 'f${n++}.lst'))..writeAsStringSync(e.value);
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, f.uri.toString()));
    }
    final l = SourceFileLoader(_QuietDelegate(), [c], _mode);
    await l.run();
    ds = l.getDataSetFacade() as DataSet;
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  test('items only, visible to display: no modifier, no VISIBLE:NO or EXPORT item', () {
    expect(ds.equipment.whereType<EqModEquipment>().map((m) => m.getKeyName()),
        containsAll(['CHARGED_ITEM_3', 'SPL_CHRG', 'LEATHER', 'ZZ_OWN']),
        reason: "the modifiers are still in the data set's list, for the customiser");
    final listed = CharacterFacadeImpl.purchasableEquipment(ds);
    expect(listed.whereType<EqModEquipment>(), isEmpty);
    expect(listed.map((e) => e.getKeyName()).toSet(), {'Leather', 'Wand', 'Hat', 'Shown Thing'});
  });

  test('the customiser still offers the modifiers', () {
    final c = PCGCharacterIO.read(['PCGVERSION:2.0', 'CHARACTERNAME:FP196', 'GAMEMODE:$_mode', 'MONEY:100.00'].join('\n'),
        dataset: ds);
    final hat = ds.equipment.firstWhere((e) => e.getKeyName() == 'Hat' && e is! EqModEquipment);
    expect(c.customChoiceMods(hat).map((m) => m.getKeyName()), ['ZZ_OWN']);
  });

  testWidgets('the Purchase tab shows the items and no modifier', (tester) async {
    addTearDown(() => loadedDataSet.value = null);
    loadedDataSet.value = ds;
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: InventoryInfoTab())));
    await tester.pumpAndSettle();
    expect(find.text('4 items in 4 categories'), findsOneWidget);
    for (final shown in ['Leather', 'Wand', 'Hat', 'Shown Thing']) {
      expect(find.widgetWithText(ListTile, shown), findsOneWidget, reason: shown);
    }
    for (final hidden in ['Charges (3)', '|Spell Effect (50 Charges/Spell Trigger)', 'Own', 'Hidden Thing', 'Export Thing']) {
      expect(find.text(hidden), findsNothing, reason: hidden);
    }
  });
}
