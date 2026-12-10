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

// FP-65 C part 2: the pieces that let the VAR gate judge a PREVAR whose
// operand is a formula, as Java's PreVariableTester (getVariableValue on
// each side, pcgen-java 798dca368e):
// - FormulaEvaluator.tryEvaluate: a value, or null when the formula holds
//   anything the evaluator does not know (then the PREVAR still passes);
// - CharacterFacadeImpl.countEqTypeTerm: Java's COUNT[EQTYPE...] term
//   (PCCountEqTypeTermEvaluator);
// - a number on the left of a PREVAR pair is that number (was read as a
//   variable name, so 0).
// In memory only: nothing is read or saved.

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/rules/formula_evaluator.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_test/flutter_test.dart';

Equipment item(String name, List<String> types) {
  final e = Equipment()..setName(name);
  for (final t in types) {
    e.addToListFor(ListKey.getConstant<String>('TYPE'), t);
  }
  return e;
}

class _Ctx implements PrereqContext {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
  @override
  double getVariable(String name) => name.toUpperCase() == 'X' ? 4 : 0;
}

void main() {
  final ctx = FormulaContext(
    variables: const {'X': 4},
    classLevels: const {'Barbarian': 3},
    termFn: (t) => t == 'COUNT[EQTYPE.ARMOR]' ? 2 : null,
    countArgs: (args) => 1,
  );

  test('tryEvaluate: known formulas give their value', () {
    expect(FormulaEvaluator.tryEvaluate('X+1', ctx), 5);
    expect(FormulaEvaluator.tryEvaluate('max(X,7)', ctx), 7);
    expect(FormulaEvaluator.tryEvaluate('classlevel("Barbarian")', ctx), 3);
    expect(FormulaEvaluator.tryEvaluate('count("ABILITIES","CATEGORY=FEAT")', ctx), 1);
    expect(FormulaEvaluator.tryEvaluate('var("COUNT[EQTYPE.ARMOR]")', ctx), 2);
    expect(FormulaEvaluator.tryEvaluate('COUNT[EQTYPE.ARMOR]+1', ctx), 3);
    expect(FormulaEvaluator.tryEvaluate('Unset+2', ctx), 2, reason: 'a variable not set is 0, as everywhere');
  });

  test('tryEvaluate: null for anything it does not know', () {
    expect(FormulaEvaluator.tryEvaluate('nosuchfn(X)', ctx), isNull);
    expect(FormulaEvaluator.tryEvaluate('var("COUNT[EQTYPE.SHIELD]")', ctx), isNull);
    expect(FormulaEvaluator.tryEvaluate('COUNT[FEATS]', ctx), isNull);
    expect(FormulaEvaluator.tryEvaluate('mastervar("Y")', ctx), isNull);
    expect(FormulaEvaluator.tryEvaluate('charbonusto("PCLEVEL","Bard")', ctx), isNull,
        reason: 'no charbonusto callback in this context');
    expect(FormulaEvaluator.tryEvaluate('Shaman Manifestation', ctx), isNull, reason: 'text left over');
    expect(FormulaEvaluator.evaluate('nosuchfn(X)', ctx), 0, reason: 'evaluate itself is unchanged');
  });

  test("countEqTypeTerm as Java's PCCountEqTypeTermEvaluator", () {
    final plate = item('Plate', ['Armor', 'Heavy']);
    final chain = item('Chain', ['Armor', 'Medium']);
    final buckler = item('Buckler', ['Shield']);
    final sword = item('Sword', ['Weapon', 'Melee']);
    final gear = [
      (item: plate, equipped: true),
      (item: chain, equipped: false),
      (item: buckler, equipped: true),
      (item: sword, equipped: true),
    ];
    double? n(String t) => CharacterFacadeImpl.countEqTypeTerm(t, gear);
    expect(n('COUNT[EQTYPE.ARMOR]'), 2);
    expect(n('COUNT[EQTYPE.ARMOR.EQUIPPED]'), 1);
    expect(n('COUNT[EQTYPE.ARMOR.EQUIPPED.IS.HEAVY]'), 1);
    expect(n('COUNT[EQTYPE.ARMOR.IS.HEAVY.EQUIPPED]'), 1);
    expect(n('COUNT[EQTYPE.ARMOR.EQUIPPED.IS.MEDIUM]'), 0);
    expect(n('COUNT[EQTYPE.ARMOR.NOT.HEAVY]'), 1);
    expect(n('COUNT[EQTYPE.ARMOR.ADD.SHIELD]'), 3);
    expect(n('COUNT[EQTYPE.ARMOR.NOTEQUIPPED]'), 1);
    expect(n('COUNT[EQTYPE.WEAPON]'), 1);
    expect(n('COUNT[EQTYPE.MERGENONE.SHIELD.EQUIPPED]'), 1);
    expect(n('COUNT[EQTYPE.ACITEM]'), isNull, reason: 'not done: AC-changing items');
    expect(n('COUNT[FEATS]'), isNull);
    expect(CharacterFacadeImpl.countEqTypeTerm('COUNT[EQTYPE.ARMOR]', [...gear, (item: null, equipped: true)]),
        isNull, reason: 'an item with no data set item: its types are not known');
  });

  test('a number on the left of a PREVAR pair is that number', () {
    expect(ParsedPrereq.parse('PREVARGTEQ:3,2')!.evaluate(_Ctx()), isTrue);
    expect(ParsedPrereq.parse('PREVARLT:3,X')!.evaluate(_Ctx()), isTrue);
    expect(ParsedPrereq.parse('PREVARGT:3,X')!.evaluate(_Ctx()), isFalse);
  });
}
