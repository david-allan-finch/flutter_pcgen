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

// FP-70: the sheet's equipment rows, as Java's EqToken (pcgen-java
// 798dca368e) over pc.getEquipmentListInOutputOrder(merge):
// - the active equipment set's items, one per set line
//   (PlayerCharacter.setCalcEquipmentList); a line's VALUE is the
//   character's item of that name, else a copy of the data item with that key;
// - sorted by output index (unset or 0 last), then name, then location;
// - MERGELOC joins the same item in the same place only (CoreUtility);
// - NAME is the output name (OUTPUTNAME, [NAME]); a customized item's own
//   name; LOCATION is "Equipped", "Carried", "" or the container;
// - COUNT[EQUIPMENT.MERGELOC] counts the same rows.
// Before FP-70 the rows were the PCG's EQUIPNAME lines, once each, by key.
// In memory only: nothing is saved.

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_test/flutter_test.dart';

Equipment item(String name, {String? key, String? outputName, double wt = 1, String cost = '1', List<String> types = const []}) {
  final e = Equipment()..setName(name);
  if (key != null) e.setKeyName(key);
  if (outputName != null) e.putString(StringKey.outputName, outputName);
  e.putObject(CDOMObjectKey.getConstant<double>('WEIGHT'), wt);
  e.putString(StringKey.cost, cost);
  for (final t in types) {
    e.addToListFor(ListKey.getConstant<String>('TYPE'), t);
  }
  return e;
}

DataSet dataset() => DataSet()
  ..addEquipment(item('Lantern, Bullseye', key: 'Lantern (Bullseye)', outputName: 'Bullseye Lantern', wt: 3, cost: '12'))
  ..addEquipment(item('Backpack', wt: 2))
  ..addEquipment(item('Oil', key: 'Oil (1 Pint Flask)', wt: 1))
  ..addEquipment(item('Clothing Outfit (Formal)', key: 'Outfit (Formal)', outputName: '[NAME] Outfit', wt: 4))
  ..addEquipment(item('Stake, Wood', key: 'Stake (Wood)', outputName: 'Wooden Stake'))
  ..addEquipment(item('Dagger', types: ['Weapon', 'Melee']));

PcgenTokenContext sheet(List<String> lines) {
  final ds = dataset();
  final c = PCGCharacterIO.read(['PCGVERSION:2.0', 'CHARACTERNAME:Gear Test', ...lines].join('\n'), dataset: ds)
    ..restoreFromDataset(ds);
  return PcgenTokenContext(c, ds);
}

const gear = [
  'EQUIPNAME:Lantern (Bullseye)|OUTPUTORDER:3|COST:12|WT:3.0|QUANTITY:1.0',
  'EQUIPNAME:Backpack|OUTPUTORDER:1|COST:2|WT:2.0|QUANTITY:1.0',
  'EQUIPNAME:Oil (1 Pint Flask)|OUTPUTORDER:2|COST:0.1|WT:1.0|QUANTITY:3.0',
  'EQUIPNAME:Outfit (Formal)|OUTPUTORDER:4|COST:75|WT:4.0|QUANTITY:1.0',
  'EQUIPNAME:Dagger|OUTPUTORDER:5|COST:2|WT:1.0|QUANTITY:1.0',
  'EQUIPSET:Default Set|ID:0.1|USETEMPMODS:Y',
  'EQUIPSET:Equipped|ID:0.1.01|VALUE:Backpack|QUANTITY:1.0',
  'EQUIPSET:Backpack|ID:0.1.01.01|VALUE:Lantern (Bullseye)|QUANTITY:1.0',
  'EQUIPSET:Backpack|ID:0.1.01.02|VALUE:Oil (1 Pint Flask)|QUANTITY:1.0',
  'EQUIPSET:Carried|ID:0.1.02|VALUE:Oil (1 Pint Flask)|QUANTITY:2.0',
  'EQUIPSET:Torso|ID:0.1.03|VALUE:Outfit (Formal)|QUANTITY:1.0',
  'EQUIPSET:Carried|ID:0.1.04|VALUE:Stake (Wood)|QUANTITY:2.0',
  'EQUIPSET:Primary Hand|ID:0.1.05|VALUE:Dagger|QUANTITY:1.0',
];

List<String> col(PcgenTokenContext t, String field) => [
      for (var i = 0; i < t.pcvar('COUNT[EQUIPMENT.MERGELOC]').toInt(); i++) t.pcstring('EQ.MERGELOC.$i.$field'),
    ];

void main() {
  test('one row per set line, in output order, by output name; MERGELOC keeps places apart', () {
    final t = sheet(gear);
    expect(t.pcvar('COUNT[EQUIPMENT.MERGELOC]'), 7);
    // Oil: one row in the backpack, one carried (Java sorts them by place).
    // The stake: the set names a data key no item of the character has, so
    // its output order is 0: last.
    expect(col(t, 'NAME'), ['Backpack', 'Oil', 'Oil', 'Bullseye Lantern', 'Formal Outfit', 'Dagger', 'Wooden Stake']);
    expect(col(t, 'LOCATION'), ['Equipped', 'Backpack', 'Carried', 'Backpack', 'Equipped', 'Equipped', 'Carried']);
    expect(col(t, 'QTY'), ['1', '1', '2', '1', '1', '1', '2']);
    expect(col(t, 'EQUIPPED'), ['Y', 'N', 'N', 'N', 'Y', 'Y', 'N']);
    expect(col(t, 'LONGNAME').take(4), ['Backpack', 'Oil', 'Oil', 'Lantern, Bullseye']);
  });

  test('MERGEALL joins the same item wherever it is', () {
    final t = sheet(gear);
    expect(t.pcstring('EQ.MERGEALL.1.NAME'), 'Oil');
    expect(t.pcstring('EQ.MERGEALL.1.QTY'), '3');
    expect(t.pcvar('COUNT[EQUIPMENT.MERGEALL]'), 6);
  });

  test('a container: its contents, their weight and count', () {
    final t = sheet(gear);
    expect(t.pcstring('EQ.MERGELOC.0.CONTENTSNUM'), '2');
    expect(t.pcstring('EQ.MERGELOC.0.CONTENTWEIGHT'), '4');
    expect(t.pcstring('EQ.MERGELOC.0.CONTENTS'), '4 lbs., 1 Bullseye Lantern, 1 Oil');
    expect(t.pcstring('EQ.MERGELOC.3.CONTENTS'), '', reason: 'not a container');
    expect(t.pcstring('EQ.MERGELOC.3.WT'), '3');
  });

  test('a temporary bonus on an equipped weapon adds Java\'s temporary copy', () {
    final t = sheet([...gear, 'TEMPBONUS:FEAT=Power Attack|TBTARGET:Dagger|TBBONUS:WEAPON&pipe;TOHIT&pipe;-1']);
    expect(col(t, 'NAME').where((n) => n == 'Dagger'), hasLength(2));
    expect(t.pcstring('EQ.MERGELOC.6.WT'), '0');
  });

  test('NOT and IS filter by type', () {
    final t = sheet(gear);
    expect(t.pcstring('EQ.MERGELOC.IS.Weapon.0.NAME'), 'Dagger');
    expect(t.pcstring('EQ.MERGELOC.NOT.Weapon.5.NAME'), 'Wooden Stake');
  });

  test("a customized item's own name (DATA:NAME) is its row's name, over the data item's OUTPUTNAME", () {
    // Java Equipment.load: a customized item takes DATA:NAME as its name and
    // output name (FP-70 ac-check: no test held this).
    final t = sheet([
      'EQUIPNAME:Lantern (Bullseye) (Silver)|OUTPUTORDER:1|COST:40|WT:3.0|QUANTITY:1.0|'
          'CUSTOMIZATION:[BASEITEM:Lantern (Bullseye)|DATA:NAME=Lantern (Bullseye) (Silver)\$EQMOD=SILVER]',
      'EQUIPNAME:Lantern (Bullseye)|OUTPUTORDER:2|COST:12|WT:3.0|QUANTITY:1.0',
      'EQUIPSET:Default Set|ID:0.1',
      'EQUIPSET:Carried|ID:0.1.01|VALUE:Lantern (Bullseye) (Silver)|QUANTITY:1.0',
      'EQUIPSET:Carried|ID:0.1.02|VALUE:Lantern (Bullseye)|QUANTITY:1.0',
    ]);
    expect(col(t, 'NAME'), ['Lantern (Bullseye) (Silver)', 'Bullseye Lantern']);
    expect(t.pcstring('EQ.MERGELOC.0.LONGNAME'), 'Lantern (Bullseye) (Silver)');
  });
}
