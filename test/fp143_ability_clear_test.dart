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

// FP-143: ABILITY .CLEAR and .CLEAR.<item>, as Java AbilityLst: they take
// back what earlier ABILITY tokens of that category and nature put on the
// object, AUTOMATIC grants included. In memory and a temp folder only.

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/persistence/lst/p_c_class_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_test/flutter_test.dart';

late Directory tmp;

Ability feat(List<String> toks) {
  final f = File('${tmp.path}/f.lst')..writeAsStringSync('');
  final src = CampaignSourceEntry(Campaign(), Uri.file(f.path).toString());
  final obj = Ability()..setName('Host');
  for (final t in toks) {
    GenericLoader<CDOMObject>(() => obj).processToken(RuntimeLoadContext(), obj, src, t);
  }
  return obj;
}

List<String> list(CDOMObject o, String key) => [...o.getSafeListFor(ListKey.getConstant<String>(key))];

void main() {
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp143ab_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test('.CLEAR.x takes back one AUTOMATIC grant, .CLEAR all of that category', () {
    final a = feat([
      'ABILITY:FEAT|AUTOMATIC|Alertness|Dodge|PRELEVEL:MIN=2',
      'ABILITY:Special Ability|AUTOMATIC|Darkvision',
      'ABILITY:FEAT|AUTOMATIC|.CLEAR.Dodge',
    ]);
    expect(list(a, 'AUTO_ABILITY_REFS'), ['FEAT|Alertness', 'Special Ability|Darkvision']);
    expect(list(a, 'AUTO_ABILITY_REF_PRES'), ['FEAT|Alertness\tPRELEVEL:MIN=2', 'Special Ability|Darkvision']);
    expect(list(a, 'AUTO_ABILITIES'), ['Alertness', 'Darkvision']);

    final b = feat([
      'ABILITY:FEAT|AUTOMATIC|Alertness|Dodge',
      'ABILITY:FEAT|VIRTUAL|Toughness',
      'ABILITY:Special Ability|AUTOMATIC|Darkvision',
      'ABILITY:FEAT|AUTOMATIC|.CLEAR|Endurance',
    ]);
    expect(list(b, 'AUTO_ABILITY_REFS'), ['Special Ability|Darkvision', 'FEAT|Endurance']);
    expect(list(b, 'AUTO_ABILITIES'), ['Darkvision', 'Endurance']);
    expect(list(b, 'ABILITY_TOKEN_ENTRIES'),
        ['FEAT|VIRTUAL|Toughness', 'Special Ability|AUTOMATIC|Darkvision', 'FEAT|AUTOMATIC|Endurance']);
  });

  // FP-143 part 2 review N1: Java's .CLEAR empties the object's list of
  // that nature, VIRTUAL included (the data's
  // ABILITY:Special Ability|VIRTUAL|.CLEAR.Stunning Attack on a .MOD line).
  test('a VIRTUAL .CLEAR.x and .CLEAR take back the VIRTUAL grants', () {
    final a = feat([
      'ABILITY:Special Ability|VIRTUAL|Stunning Attack|Turn Undead|PRELEVEL:MIN=2',
      'ABILITY:Special Ability|AUTOMATIC|Stunning Attack',
      'ABILITY:Special Ability|VIRTUAL|.CLEAR.Stunning Attack',
    ]);
    expect(list(a, 'VIRTUAL_ABILITY_REFS'), ['Special Ability|Turn Undead']);
    expect(list(a, 'VIRTUAL_ABILITY_REF_PRES'), ['Special Ability|Turn Undead\tPRELEVEL:MIN=2']);
    expect(list(a, 'AUTO_ABILITY_REFS'), ['Special Ability|Stunning Attack'], reason: 'the AUTOMATIC one stays');
    final b = feat([
      'ABILITY:Special Ability|VIRTUAL|Stunning Attack|Turn Undead',
      'ABILITY:FEAT|VIRTUAL|Toughness',
      'ABILITY:Special Ability|VIRTUAL|.CLEAR|Basic Turning',
    ]);
    expect(list(b, 'VIRTUAL_ABILITY_REFS'), ['FEAT|Toughness', 'Special Ability|Basic Turning']);
    expect(list(b, 'VIRTUAL_ABILITY_REF_PRES'), ['FEAT|Toughness', 'Special Ability|Basic Turning']);
  });

  // FP-143 part 2 review N2: on a class level line, as Java's AbilityLst on
  // that level's object (PCClassLevel): a .MOD of the class clears what the
  // same level had; another level's grant stays (Java too).
  test('a class level .CLEAR.x and .CLEAR act on that level, a .MOD included', () async {
    final f1 = File('${tmp.path}/c1.lst')..writeAsStringSync([
      'CLASS:Ranger\tHD:8',
      '1\tABILITY:FEAT|AUTOMATIC|Track|Endurance\tABILITY:Special Ability|VIRTUAL|Stunning Attack\tABILITY:FEAT|VIRTUAL|Track',
      '2\tABILITY:FEAT|AUTOMATIC|Dodge|Alertness',
      '3\tABILITY:Special Ability|AUTOMATIC|Spy ~ 1st',
    ].join('\n'));
    final f2 = File('${tmp.path}/c2.lst')..writeAsStringSync([
      'CLASS:Ranger.MOD',
      '1\tABILITY:FEAT|AUTOMATIC|.CLEAR.Track\tABILITY:Special Ability|VIRTUAL|.CLEAR.Stunning Attack',
      '2\tABILITY:FEAT|AUTOMATIC|.CLEAR|Run',
      '5\tABILITY:Special Ability|AUTOMATIC|.CLEAR.Spy ~ 1st|Spy ~ 2nd',
      '2\tABILITY:FEAT|AUTOMATIC|Dodge|.CLEAR',
    ].join('\n'));
    final ctx = RuntimeLoadContext();
    final loader = PCClassLoader();
    await loader.loadLstFiles(ctx, [
      for (final f in [f1, f2]) CampaignSourceEntry(Campaign(), Uri.file(f.path).toString()),
    ]);
    loader.loadSubLines(ctx);
    final ranger = ctx.getReferenceContext().getAllConstructed<PCClass>(PCClass).single;
    expect(list(ranger, 'LEVEL_ABILITY_TOKEN_ENTRIES'), [
      '1|FEAT|AUTOMATIC|Endurance',
      '1|FEAT|VIRTUAL|Track',
      '3|Special Ability|AUTOMATIC|Spy ~ 1st',
      '2|FEAT|AUTOMATIC|Run',
      '5|Special Ability|AUTOMATIC|Spy ~ 2nd',
    ]);
  });

  test('refused as Java: .CLEAR not first, or a clear with PRExxx', () {
    final a = feat([
      'ABILITY:FEAT|AUTOMATIC|Alertness',
      'ABILITY:FEAT|AUTOMATIC|Dodge|.CLEAR',
      'ABILITY:FEAT|AUTOMATIC|.CLEAR.Alertness|PRELEVEL:MIN=2',
    ]);
    expect(list(a, 'AUTO_ABILITY_REFS'), ['FEAT|Alertness']);
    expect(list(a, 'ABILITY_TOKEN_ENTRIES'), ['FEAT|AUTOMATIC|Alertness']);
  });
}
