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

// FP-74 (ac-check, pf_Rogue leadership): as Java's PlayerCharacter.getVariable
// (pcgen-java 798dca368e), a BONUS:VAR adds to a variable only when something
// the character has DEFINEs it; a name nothing defines gets no bonus. Before,
// the port added it to any name, so pf_Rogue's migrated "Trait ~ Natural-Born
// Leader" (BONUS:VAR|LeadershipScore|1, while only the Leadership feat DEFINEs
// LeadershipScore) gave a leadership block Java does not have.
// The defined names include what the classes grant (3e's Barbarian grants
// "Rage", which DEFINEs RageTimes), so such a bonus is kept.
// FP-79 (from the FP-74 delta review): a class's own BONUS:VAR to an
// undefined name adds nothing either; a skill with ranks DEFINEs too (D1,
// Java SkillFacet); initiative reads INITCOMP as a variable, so its bonus
// counts only when defined (D3).
// FP-79 ac-check (the 3.5e Monk's AC): a BONUS:VAR whose formula names
// another variable sees that variable's full value, so a chain settles
// (MonkACLVL = MonkLVL, MonkACBonus = MonkStatBonus + MonkACLVL/5).
// In memory and a temp folder only: nothing is saved.

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/race.dart';
import 'package:flutter_pcgen/src/core/skill.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/p_c_class_loader.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_pcgen/src/rules/formula_evaluator.dart';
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

Future<CharacterFacadeImpl> character({int swimRanks = 0, bool quick = false}) async {
  final ds = DataSet()..gameModeStr = 'FP74Var';
  final ctx = RuntimeLoadContext();
  final loader = PCClassLoader();
  await loader.loadLstFiles(ctx, [
    entry('CLASS:Barb\tHD:12\tBONUS:VAR|RageTimes|3\tBONUS:VAR|ClassOnly|4\tBONUS:VAR|ChainA|CL\n'
        '1\tABILITY:Special Ability|AUTOMATIC|Rage Thing\n'),
  ]);
  loader.loadSubLines(ctx);
  for (final c in ctx.getReferenceContext().getAllConstructed<PCClass>(PCClass)) {
    ds.addClass(c);
  }
  ds.addAbility(AbilityCategory('Special Ability'),
      withTokens(Ability()..setName('Rage Thing'), ['DEFINE:RageTimes|0']));
  ds.addAbility(AbilityCategory.feat,
      withTokens(Ability()..setName('Born Leader'), ['BONUS:VAR|LeadershipScore|1']));
  ds.addAbility(AbilityCategory.feat, withTokens(Ability()..setName('Quick'), ['DEFINE:INITCOMP|0']));
  // Review N2: a key that differs from the name; the PCG's ranks are by name.
  // FP-84: USEUNTRAINED:NO, so only ranks put it in Java's SkillFacet (a
  // skill usable untrained, and not exclusive, is there with no ranks).
  ds.addSkill(withTokens(Skill()..setName('Swim'), ['KEY:SKILL_Swim', 'USEUNTRAINED:NO', 'DEFINE:SwimBonus|0']));
  ds.addRace(withTokens(Race()..setName('Kin'), [
    'DEFINE:Defined|0',
    'DEFINE:ChainA|0',
    'DEFINE:ChainB|0',
    'DEFINE:ChainC|0',
    'BONUS:VAR|ChainB|ChainA*2',
    'BONUS:VAR|ChainC|ChainB+1',
    // Review R1: a bonus naming its own target is worked out once (Java).
    'DEFINE:SelfX|10',
    'BONUS:VAR|SelfX|SelfX',
    'DEFINE:Clamp|60',
    'BONUS:VAR|Clamp|min(120,max(120-Clamp,0))',
    // A loop of two (as Swim / Swim_TOTAL), the plain number listed last.
    'DEFINE:LoopA|0',
    'DEFINE:LoopB|0',
    'BONUS:VAR|LoopB|LoopA',
    'BONUS:VAR|LoopA|LoopB',
    'BONUS:VAR|LoopA|5',
    // FP-65 C: VAR bonuses stack by type as Java.
    'DEFINE:Sight|0',
    'BONUS:VAR|Sight|60|TYPE=Base',
    'BONUS:VAR|Sight|120|TYPE=Base',
    'BONUS:VAR|Sight|10',
    'BONUS:VAR|Sight|5',
    'BONUS:VAR|Sight|-30|TYPE=Base',
    'DEFINE:Half|0',
    // FP-65 C part 2: PREVAR operands that are formulas (Sight is 105).
    'DEFINE:GateOn|0',
    'BONUS:VAR|GateOn|5|PREVARGTEQ:Sight+0,100',
    'BONUS:VAR|GateOn|7|PREVARLT:Sight*1,100',
    'BONUS:VAR|GateOn|11|PREVARGT:200,max(Sight,50)',
    'DEFINE:GateUnknown|0',
    'BONUS:VAR|GateUnknown|3|PREVARGT:nosuchfn(Sight),500',
    'BONUS:VAR|Half|7/2',
    'BONUS:VAR|Defined|2',
    'BONUS:VAR|Undefined|5',
    'BONUS:VAR|SwimBonus|2',
    'BONUS:VAR|INITCOMP|3',
  ]));
  final c = PCGCharacterIO.read([
    'PCGVERSION:2.0',
    'CHARACTERNAME:Var Test',
    'RACE:Kin',
    'CLASS:Barb|LEVEL:1',
    'CLASSABILITIESLEVEL:Barb=1|HITPOINTS:12',
    'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Born Leader|TYPE:x',
    if (quick) 'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Quick|TYPE:x',
    if (swimRanks > 0) 'SKILL:Swim|OUTPUTORDER:1|CLASSBOUGHT:[CLASS:Barb|RANKS:$swimRanks.0|COST:1|CLASSSKILL:Y]',
  ].join('\n'), dataset: ds)
    ..restoreFromDataset(ds)
    ..rebuildBonuses(ds);
  return c;
}

void main() {
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp74_var_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test('a BONUS:VAR to a variable nothing DEFINEs adds nothing', () async {
    final c = await character();
    expect(c.getVariable('Defined'), 2);
    expect(c.getVariable('Undefined'), 0);
    expect(c.hasVariable('Undefined'), isFalse);
    expect(c.getVariable('LeadershipScore'), 0, reason: 'the pf_Rogue case: only a feat she lacks DEFINEs it');
  });

  test('a variable DEFINEd by an ability a class grants keeps its bonus', () async {
    final c = await character();
    expect(c.getVariable('RageTimes'), 3);
  });

  test("a class's own BONUS:VAR to a variable nothing DEFINEs adds nothing", () async {
    final c = await character();
    expect(c.getVariable('ClassOnly'), 0);
    expect(c.hasVariable('ClassOnly'), isFalse);
  });

  test('review D1: a skill with ranks DEFINEs its variables, one without does not', () async {
    expect((await character()).getVariable('SwimBonus'), 0);
    expect((await character(swimRanks: 1)).getVariable('SwimBonus'), 2);
  });

  test('review D3: initiative counts a BONUS:VAR to INITCOMP only when INITCOMP is defined', () async {
    final plain = await character();
    final quick = await character(quick: true);
    expect(quick.getInitiative() - plain.getInitiative(), 3);
  });

  test('a chain of variables settles: a formula sees the full value of the variables it names', () async {
    final c = await character();
    expect(c.getVariable('ChainA'), 1, reason: "the class's BONUS:VAR|ChainA|CL");
    expect(c.getVariable('ChainB'), 2, reason: 'ChainA*2');
    expect(c.getVariable('ChainC'), 3, reason: 'ChainB+1');
  });

  test('review R1: each VAR bonus is worked out once, as Java BonusManager.processBonus', () async {
    final c = await character();
    expect(c.getVariable('SelfX'), 20, reason: 'DEFINE 10, BONUS:VAR|SelfX|SelfX reads 10 once');
    expect(c.getVariable('Clamp'), 120, reason: 'DEFINE 60, min(120,max(120-60,0)) = 60 once');
    // Java: the plain 5 first (LoopA 5); LoopB|LoopA needs LoopA|LoopB first,
    // which skips LoopB|LoopA (on the stack) and reads LoopB 0; then LoopB = 5.
    expect(c.getVariable('LoopA'), 5);
    expect(c.getVariable('LoopB'), 5);
  });

  test('FP-65 C: VAR bonuses stack as Java: highest of a type, untyped and negative add, whole numbers', () async {
    final c = await character();
    // 120 (highest Base) + 10 + 5 (untyped) - 30 (negative, always added).
    expect(c.getVariable('Sight'), 105);
    expect(c.getVariable('Half'), 3, reason: 'Java truncates a VAR bonus: 7/2 = 3');
  });

  test('FP-65 C part 2: a PREVAR operand that is a formula is worked out, as Java PreVariableTester', () async {
    CharacterFacadeImpl.varGateUnjudged.clear();
    final c = await character();
    expect(c.getVariable('GateOn'), 16, reason: 'Sight+0 >= 100 passes (5); Sight*1 < 100 fails (7); 200 > max(Sight,50) passes (11)');
    expect(c.getVariable('GateUnknown'), 3, reason: 'an operand the evaluator does not know still passes');
    expect(CharacterFacadeImpl.varGateUnjudged, contains('nosuchfn(Sight)'));
  });

  test('count("ABILITIES", filters) as Java JepCountType: filters ANDed, [or] inside one, each ability once', () {
    Ability ab(String name, String cat, String types) {
      final a = withTokens(Ability()..setName(name), ['TYPE:$types']);
      a.setCDOMCategory(AbilityCategory(cat));
      return a;
    }
    final dodge = ab('Dodge Thing', 'Special Ability', 'Uncanny Dodge.SpecialQuality');
    final pool = [
      (ability: dodge, nature: 'NORMAL'),
      (ability: dodge, nature: 'AUTOMATIC'), // chosen and granted: once
      (ability: ab('Rage Thing', 'Special Ability', 'SpecialAttack'), nature: 'AUTOMATIC'),
      (ability: ab('Power Attack', 'FEAT', 'General'), nature: 'NORMAL'),
    ];
    int count(List<String> f) => CharacterFacadeImpl.countAbilities(pool, f);
    expect(count([]), 3);
    expect(count(['CATEGORY=Special Ability', 'TYPE=Uncanny Dodge']), 1);
    expect(count(['CATEGORY=Special Ability', 'TYPE=Uncanny Dodge[or]TYPE=SpecialAttack']), 2);
    expect(count(['CATEGORY=Special Ability', 'EXCLUDETYPE=SpecialAttack']), 1);
    expect(count(['NATURE=NORMAL']), 2);
    expect(count(['NATURE=AUTOMATIC', 'CATEGORY=FEAT']), 0);
  });

  test("a bare CL in a class's formula is that class's level, not the total", () {
    // A Sorcerer 19 / Rogue 4: the Rogue's BONUS:VAR|RogueLVL|CL is 4.
    expect(FormulaEvaluator.evaluate('CL', const FormulaContext(totalLevel: 23, currentClassLevel: 4)), 4);
    expect(FormulaEvaluator.evaluate('(1+CL)/2', const FormulaContext(totalLevel: 23, currentClassLevel: 4)), 2.5);
    expect(FormulaEvaluator.evaluate('TL', const FormulaContext(totalLevel: 23, currentClassLevel: 4)), 23);
  });
}
