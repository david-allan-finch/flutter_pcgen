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

// FP-90: a loaded character's size as Java's SizeFacet (pcgen-java
// 798dca368e): the race's SIZE, then the last applied template's SIZE (a
// size letter or a formula giving the size order), then BONUS:SIZEMOD|NUMBER
// and one step for each racial HITDICEADVANCEMENT entry the monster levels
// are past, kept within Fine to Colossal. The size is what PRESIZE judges and
// what gives the AC and attack size bonus; PREBASESIZE judges the race and
// templates only (Java racialSizeInt). Before, the race's SIZE only.
// In memory and a temp folder only: nothing is saved.

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/pc_template.dart';
import 'package:flutter_pcgen/src/core/race.dart';
import 'package:flutter_pcgen/src/core/size_adjustment.dart';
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

Future<CharacterFacadeImpl> character({
  List<String> templates = const [],
  int beastLevels = 0,
  String race = 'Wyrmling',
}) async {
  final ds = DataSet()..gameModeStr = 'FP90Size';
  final ctx = RuntimeLoadContext();
  final loader = PCClassLoader();
  await loader.loadLstFiles(ctx, [
    entry('CLASS:Beast\tHD:8\tTYPE:Monster\nCLASS:Fighter\tHD:10\n'),
  ]);
  loader.loadSubLines(ctx);
  for (final c in ctx.getReferenceContext().getAllConstructed<PCClass>(PCClass)) {
    ds.addClass(c);
  }
  ds.addAbility(AbilityCategory('Special Ability'), Ability()..setName('Big Thing'));
  ds.addAbility(AbilityCategory('Special Ability'), Ability()..setName('Born Big'));
  ds.addRace(withTokens(Race()..setName('Wyrmling'), [
    'SIZE:S',
    'HITDICEADVANCEMENT:2,4,*',
    'DEFINE:SizeVar|6',
    // PRESIZE judges the current size, PREBASESIZE the race and templates.
    'ABILITY:Special Ability|AUTOMATIC|Big Thing|PRESIZEGTEQ:L',
    'ABILITY:Special Ability|AUTOMATIC|Born Big|PREBASESIZEGTEQ:L',
  ]));
  // Review F1: a template the race grants (TEMPLATE:), not in the PCG's
  // TEMPLATESAPPLIED, as for a character made in the app.
  ds.addRace(withTokens(Race()..setName('Ogreling'), ['SIZE:M', 'TEMPLATE:Big Kin']));
  ds.addTemplate(withTokens(PCTemplate()..setName('Big Kin'), ['SIZE:L']));
  ds.addTemplate(withTokens(PCTemplate()..setName('Giant'), ['SIZE:L']));
  ds.addTemplate(withTokens(PCTemplate()..setName('Tiny One'), ['SIZE:T']));
  ds.addTemplate(withTokens(PCTemplate()..setName('By Formula'), ['SIZE:SizeVar']));
  ds.addTemplate(withTokens(PCTemplate()..setName('Shrink'), ['BONUS:SIZEMOD|NUMBER|-1']));
  ds.addTemplate(withTokens(PCTemplate()..setName('Grow Lots'), ['BONUS:SIZEMOD|NUMBER|9']));
  // FP-105: the size lines' AC (3.5e rsrd__size.lst), where the AC size
  // bonus comes from; before, a table in the code.
  for (final (k, ac) in [('F', 8), ('D', 4), ('T', 2), ('S', 1), ('L', -1), ('H', -2), ('G', -4), ('C', -8)]) {
    ds.sizeAdjustments.add(withTokens(SizeAdjustment()..setName(k), ['BONUS:COMBAT|AC|$ac|TYPE=Size']));
  }
  final c = PCGCharacterIO.read([
    'PCGVERSION:2.0',
    'CHARACTERNAME:Size Test',
    'RACE:$race',
    if (beastLevels > 0) 'CLASS:Beast|LEVEL:$beastLevels' else 'CLASS:Fighter|LEVEL:1',
    for (var i = 1; i <= (beastLevels > 0 ? beastLevels : 1); i++)
      'CLASSABILITIESLEVEL:${beastLevels > 0 ? 'Beast' : 'Fighter'}=$i|HITPOINTS:8',
    for (final t in templates) 'TEMPLATESAPPLIED:[NAME:$t]',
  ].join('\n'), dataset: ds)
    ..restoreFromDataset(ds)
    ..rebuildBonuses(ds);
  return c;
}

List<String> granted(CharacterFacadeImpl c) =>
    c.bonusGrantedAbilitiesForTest.map((a) => a.getKeyName()).toList();

void main() {
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp90_size_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test("the race's SIZE when nothing changes it", () async {
    final c = await character();
    expect(c.getRaceSize(), 'S');
    expect(c.getSizeACModifier(), 1);
  });

  test("a template's SIZE replaces the race's; the last template's wins", () async {
    expect((await character(templates: ['Giant'])).getRaceSize(), 'L');
    expect((await character(templates: ['Giant', 'Tiny One'])).getRaceSize(), 'T');
    expect((await character(templates: ['Tiny One', 'Giant'])).getRaceSize(), 'L');
  });

  test("a template's SIZE formula gives the size order (SIZE:DragonSizeTracker)", () async {
    final c = await character(templates: ['By Formula']);
    expect(c.getRaceSize(), 'H', reason: 'SizeVar 6 = Huge (Fine 0 .. Colossal 8)');
    expect(c.getSizeACModifier(), -2);
  });

  test("review F1: a template the race grants counts, though it is not in the applied list", () async {
    final c = await character(race: 'Ogreling');
    expect(c.getAppliedTemplateKeys(), isEmpty);
    expect(c.getRaceSize(), 'L', reason: 'Java templateFacet holds TEMPLATE:Big Kin (SIZE:L)');
  });

  test('BONUS:SIZEMOD|NUMBER adds steps, kept within Fine to Colossal', () async {
    expect((await character(templates: ['Shrink'])).getRaceSize(), 'T');
    expect((await character(templates: ['Giant', 'Shrink'])).getRaceSize(), 'M');
    expect((await character(templates: ['Grow Lots'])).getRaceSize(), 'C');
  });

  test('racial hit dice advancement: one step per HITDICEADVANCEMENT entry passed', () async {
    // HITDICEADVANCEMENT:2,4,* with Small: up to 2 HD Small, 3-4 Medium, 5+ Large.
    expect((await character(beastLevels: 2)).getRaceSize(), 'S');
    expect((await character(beastLevels: 3)).getRaceSize(), 'M');
    expect((await character(beastLevels: 5)).getRaceSize(), 'L');
    expect((await character(beastLevels: 9)).getRaceSize(), 'L', reason: 'the * entry adds no step');
    final race = withTokens(Race()..setName('R'), ['HITDICEADVANCEMENT:1,3,5']);
    expect(CharacterFacadeImpl.sizesToAdvance(race, 6), 2, reason: 'Java: no step for the last entry');
  });

  test('PRESIZE judges the current size; PREBASESIZE the race and templates', () async {
    final plain = await character();
    expect(granted(plain), isNot(contains('Big Thing')));
    expect(granted(plain), isNot(contains('Born Big')));
    final giant = await character(templates: ['Giant']);
    expect(granted(giant), containsAll(['Big Thing', 'Born Big']));
    final advanced = await character(beastLevels: 5);
    expect(advanced.getRaceSize(), 'L');
    expect(granted(advanced), contains('Big Thing'), reason: 'the advanced size is Large');
    expect(granted(advanced), isNot(contains('Born Big')), reason: 'the base size is still Small');
  });
}
