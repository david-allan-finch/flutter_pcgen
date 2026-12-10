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

// FP-65 step A: variables as Java's VariableFacet and PlayerCharacter
// getVariable build them (pcgen-java 798dca368e):
// - a DEFINE is a formula, worked out (before, a formula gave 0);
// - several DEFINEs of one name: the largest wins (isMax), whatever the order
//   (before, the first one read won);
// - the name is everything before the first '|' (MAXLEVELSTAT=STR; before,
//   it was split at the '=');
// - a class level line's DEFINE counts from that level (before, from 1);
// - a granted ability's DEFINE gives its value, not only the name.
// In memory and a temp folder only: nothing is saved.

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/race.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/p_c_class_loader.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_test/flutter_test.dart';

late Directory tmp;
var fileNo = 0;

CampaignSourceEntry entry(String text) {
  final f = File('${tmp.path}/f${fileNo++}.lst')..writeAsStringSync(text);
  return CampaignSourceEntry(Campaign(), Uri.file(f.path).toString());
}

T withTokens<T extends CDOMObject>(T obj, List<String> toks) {
  for (final t in toks) {
    GenericLoader<CDOMObject>(() => obj).processToken(RuntimeLoadContext(), obj, entry(''), t);
  }
  return obj;
}

Future<CharacterFacadeImpl> character({required int level, List<String> feats = const []}) async {
  final ds = DataSet()..gameModeStr = 'FP65Vars';
  final ctx = RuntimeLoadContext();
  final loader = PCClassLoader();
  await loader.loadLstFiles(ctx, [
    entry('CLASS:Dragonkin\tHD:10\tDEFINE:ClassVar|CL*2\tBONUS:VAR|LateVar|5\n'
        '1\tABILITY:Special Ability|AUTOMATIC|Breath Gift\n'
        '3\tDEFINE:LateVar|0\n'),
  ]);
  loader.loadSubLines(ctx);
  for (final c in ctx.getReferenceContext().getAllConstructed<PCClass>(PCClass)) {
    ds.addClass(c);
  }
  ds.addAbility(AbilityCategory('Special Ability'),
      withTokens(Ability()..setName('Breath Gift'), ['DEFINE:BreathDice|2']));
  ds.addAbility(AbilityCategory.feat, withTokens(Ability()..setName('Big Dup'), ['DEFINE:Dup|7']));
  ds.addRace(withTokens(Race()..setName('Kin'), [
    'DEFINE:Calc|2*3',
    'DEFINE:Base|4',
    'DEFINE:FromBase|Base+1',
    'DEFINE:Dup|3',
    'DEFINE:MAXLEVELSTAT=STR|9',
  ]));
  return PCGCharacterIO.read([
    'PCGVERSION:2.0',
    'CHARACTERNAME:Vars Test',
    'RACE:Kin',
    'CLASS:Dragonkin|LEVEL:$level',
    for (var i = 1; i <= level; i++) 'CLASSABILITIESLEVEL:Dragonkin=$i|HITPOINTS:10',
    for (final f in feats) 'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:$f|TYPE:x',
  ].join('\n'), dataset: ds)
    ..restoreFromDataset(ds)
    ..rebuildBonuses(ds);
}

void main() {
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp65_vars_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test('a DEFINE formula is worked out, also one that reads another variable', () async {
    final c = await character(level: 1);
    expect(c.getVariable('Calc'), 6);
    expect(c.getVariable('FromBase'), 5);
    expect(c.getVariable('ClassVar'), 2, reason: 'CL in the class context: level 1 * 2');
  });

  test('two DEFINEs of one name: the largest wins', () async {
    expect((await character(level: 1)).getVariable('Dup'), 3);
    expect((await character(level: 1, feats: ['Big Dup'])).getVariable('Dup'), 7,
        reason: 'the race (3) is read first; Java takes the largest, not the first');
  });

  test("the name is everything before the first '|'", () async {
    final c = await character(level: 1);
    expect(c.getVariable('MAXLEVELSTAT=STR'), 9);
    expect(c.hasVariable('MAXLEVELSTAT'), isFalse);
  });

  test('a level-line DEFINE counts from its level', () async {
    final c2 = await character(level: 2);
    expect(c2.hasVariable('LateVar'), isFalse);
    expect(c2.getVariable('LateVar'), 0, reason: 'not defined yet, so the BONUS:VAR adds nothing');
    expect((await character(level: 3)).getVariable('LateVar'), 5);
  });

  test("a class-granted ability's DEFINE gives its value", () async {
    expect((await character(level: 1)).getVariable('BreathDice'), 2);
  });
}
