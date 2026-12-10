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

// FP-74 point 6: natural weapons named as Java (pcgen-java 798dca368e).
// Java NaturalattacksLst names the item "Claw" with the modified name
// "Natural/Primary": its output name is "Claw", its name (Equipment.getName,
// LONGNAME) "Claw (Natural/Primary)". WeaponToken writes NAME, OUTPUTNAME and
// LONGNAME after a '*' when the item is equipped (NAME.NOSTAR: none).
// Before, the port gave "Claw (Natural/Primary)" for all, without the '*'.
// In memory and a temp folder only: nothing is saved.

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_test/flutter_test.dart';

late Directory tmp;

Equipment eq(String name, String type) {
  final e = Equipment()..setName(name);
  final f = File('${tmp.path}/${name.replaceAll(' ', '_')}.lst')..writeAsStringSync('');
  GenericLoader<CDOMObject>(() => e).processToken(
      RuntimeLoadContext(), e, CampaignSourceEntry(Campaign(), Uri.file(f.path).toString()), 'TYPE:$type');
  return e;
}

PcgenTokenContext sheet() {
  final ds = DataSet()..addEquipment(eq('Longsword', 'Weapon.Melee'));
  final c = PCGCharacterIO.read([
    'PCGVERSION:2.0',
    'CHARACTERNAME:Claws',
    'EQUIPNAME:Longsword|OUTPUTORDER:1|COST:0|WT:0.0|QUANTITY:1.0',
    'EQUIPNAME:Claw (Natural/Primary)|OUTPUTORDER:2|COST:0|WT:0.0|QUANTITY:1.0|CUSTOMIZATION:[BASEITEM:Claw|DATA:KEY=Claw]',
    'EQUIPSET:Default Set|ID:0.1|USETEMPMODS:Y',
    'EQUIPSET:Primary Hand|ID:0.1.1|VALUE:Longsword|QUANTITY:1.0|USETEMPMODS:Y',
    'EQUIPSET:Natural-Primary|ID:0.1.2|VALUE:Claw (Natural/Primary)|QUANTITY:1.0|USETEMPMODS:Y',
    'CALCEQUIPSET:0.1',
  ].join('\n'), dataset: ds)
    ..restoreFromDataset(ds);
  return PcgenTokenContext(c, ds);
}

void main() {
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp74_nat_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test('WEAPON NAME / OUTPUTNAME / LONGNAME: output name and long name, starred when equipped', () {
    final t = sheet();
    final rows = {
      for (var i = 0; i < 2; i++)
        t.pcstring('WEAPON.$i.LONGNAME'): (
          t.pcstring('WEAPON.$i.NAME'),
          t.pcstring('WEAPON.$i.NAME.NOSTAR'),
          t.pcstring('WEAPON.$i.OUTPUTNAME'),
        ),
    };
    expect(rows, {
      '*Claw (Natural/Primary)': ('*Claw', 'Claw', '*Claw'),
      '*Longsword': ('*Longsword', 'Longsword', '*Longsword'),
    });
  });

  test('EQ NAME: the natural weapon by its output name; LONGNAME keeps the suffix', () {
    final t = sheet();
    expect([t.pcstring('EQ.0.NAME'), t.pcstring('EQ.1.NAME')], ['Longsword', 'Claw']);
    expect(t.pcstring('EQ.1.LONGNAME'), 'Claw (Natural/Primary)');
  });
}
