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

// FP-151 G6: comparisons and logic in formulas at JEP's precedence
// (org.nfunk.jep: || < && < == != < relational < + - < * /). Before, a
// comparison was read only right after a bare variable, so Spycraft's
// Faceman base save
//   (((classlevel("APPLIEDAS=NONEPIC")+3)*2)/5)
//     -(classlevel("APPLIEDAS=NONEPIC")==15)-(classlevel("APPLIEDAS=NONEPIC")==17)
// stopped at the first `==` (spycraft_classes.lst, CLASS:Faceman).
import 'package:flutter_pcgen/src/rules/formula_evaluator.dart';
import 'package:flutter_test/flutter_test.dart';

const _faceman = '(((classlevel("APPLIEDAS=NONEPIC")+3)*2)/5)'
    '-(classlevel("APPLIEDAS=NONEPIC")==15)-(classlevel("APPLIEDAS=NONEPIC")==17)';

double _eval(String f, {int cl = 0, Map<String, double> vars = const {}}) => FormulaEvaluator.evaluate(
    f, FormulaContext(currentClassLevel: cl, nonEpicClassLevel: cl, totalLevel: cl, variables: vars));

void main() {
  g7();
  n2();
  test("Spycraft Faceman's Fortitude/Will base: the == terms count", () {
    // Java: the value is a double, the bonus takes its int part.
    expect(_eval(_faceman, cl: 4).truncate(), 2, reason: '(7*2)/5 = 2.8');
    expect(_eval(_faceman, cl: 5), closeTo(3.2, 1e-9));
    expect(_eval(_faceman, cl: 15), closeTo(7.2 - 1, 1e-9), reason: 'the ==15 term takes 1');
    expect(_eval(_faceman, cl: 17), closeTo(8.0 - 1, 1e-9), reason: 'the ==17 term takes 1');
    expect(_eval(_faceman, cl: 16), closeTo(7.6, 1e-9));
  });

  test('a comparison after a function call or a bracket', () {
    expect(_eval('max(2,3)==3'), 1);
    expect(_eval('(1+2)>=3'), 1);
    expect(_eval('(1+2)>3'), 0);
    expect(_eval('min(1,5)<2'), 1);
    expect(_eval('(4)<=3'), 0);
    expect(_eval('(2)<2'), 0, reason: '< is strict');
    expect(_eval('(2)>2'), 0, reason: '> is strict');
    expect(_eval('(2)<=2'), 1);
    expect(_eval('(4)!=3'), 1);
  });

  test("JEP's precedence: + - bind tighter than a comparison", () {
    expect(_eval('X>=Y+1', vars: {'X': 3, 'Y': 3}), 0, reason: 'X >= (Y+1); was (X>=Y)+1 = 2');
    expect(_eval('2*X>5', vars: {'X': 3}), 1, reason: '(2*X) > 5; was 2*(X>5) = 0');
    expect(_eval('X<Y==1', vars: {'X': 1, 'Y': 2}), 1, reason: '(X<Y) == 1');
    expect(_eval('CL-(CL>=4)-(CL>=8)', cl: 9), 7, reason: 'the Spycraft initiative line still works');
  });

  test('&& and || give 1 or 0, below the comparisons', () {
    expect(_eval('X>1&&X<5', vars: {'X': 3}), 1);
    expect(_eval('X>1&&X<5', vars: {'X': 6}), 0);
    expect(_eval('X<1||X>5', vars: {'X': 6}), 1);
    expect(_eval('X<1||X>5', vars: {'X': 3}), 0);
    expect(_eval('X==0||X==3&&X>2', vars: {'X': 3}), 1, reason: '&& before ||');
  });

  test('tryEvaluate reads the whole formula now (no text left over)', () {
    expect(FormulaEvaluator.tryEvaluate('max(2,3)==3', const FormulaContext()), 1);
  });
}

// FP-151 G7: var("SKILL.Balance.MISC") (a dotted name with no space) is a
// Java term when no variable has that name, as var("SKILL.Craft (X).MISC").
void g7() {
  test('var() of a dotted name that is no variable asks the term function', () {
    double termFn(String t) => t == 'SKILL.Balance.MISC' ? -1 : 0;
    final ctx = FormulaContext(
        termFn: (t) => t.startsWith('SKILL.') ? termFn(t) : (t == 'A.B' ? 99 : null), variables: const {'A.B': 5});
    expect(FormulaEvaluator.evaluate('var("SKILL.Balance.MISC")', ctx), -1);
    expect(FormulaEvaluator.evaluate('var("SKILL.Craft (X).MISC")', ctx), 0);
    expect(FormulaEvaluator.evaluate('var("A.B")', ctx), 5, reason: 'a variable with that name wins');
    expect(FormulaEvaluator.evaluate('var("C.D")', ctx), 0, reason: 'no term, no variable: 0');
  });
}

// FP-151 N2: XCrawl's Fame STATMOD (xcrawl__stats.lst) has a comma outside
// any call: `(max(floor((SCORE-91)/10)),0)`. Java's JEP fails on it, and
// VariableProcessor.processBrokenParser gives 0 for every score (FLOOR's own
// brackets are replaced, leaving names worth 0). Before, the port kept the
// part before the comma: 10.
const fame = '((floor((SCORE+9)/10))-(max(floor((SCORE-91)/10)),0)+((max(floor((SCORE-96)/5)),0)*2))';

void n2() {
  test("a comma outside a call: Java's legacy parser (XCrawl Fame is 0)", () {
    for (final s in [0, 1, 10, 50, 91, 100, 101]) {
      expect(FormulaEvaluator.evaluate(fame.replaceAll('SCORE', '$s'), const FormulaContext()), 0, reason: 'score $s');
    }
    // The legacy parser itself: left to right, no precedence, brackets first.
    // A term with a comma is no number: 0 (`(0,0)` here).
    expect(FormulaEvaluator.evaluate('(1+2)*3+(4,0)', const FormulaContext()), 9, reason: 'was 13');
    expect(FormulaEvaluator.evaluate('1+2*3+(0,0)', const FormulaContext()), 9, reason: '(1+2)*3: no precedence');
    expect(FormulaEvaluator.evaluate('X-(1)+(0,0)', const FormulaContext(variables: {'X': 5})), 4);
    expect(FormulaEvaluator.evaluate('5--2+(0,0)', const FormulaContext()), 7, reason: 'a sign after an operator');
    // A formula with no stray comma is not changed.
    expect(FormulaEvaluator.evaluate('max(floor(5.5),0)', const FormulaContext()), 5);
    // Review F1: names in the legacy parser as Java lookupVariable: a
    // variable in any case, then the internal and export terms.
    expect(FormulaEvaluator.evaluate('Foo_LVL+max(1),0', const FormulaContext(variables: {'Foo_LVL': 5})), 5);
    expect(FormulaEvaluator.evaluate('(Foo_LVL)+max(1),0', const FormulaContext(variables: {'Foo_LVL': 5})), 5,
        reason: 'in a bracket too (the part goes through the parser)');
    expect(FormulaEvaluator.evaluate('(Foo_LVL*2)+(0,0)', const FormulaContext(variables: {'Foo_LVL': 5})), 10);
    expect(FormulaEvaluator.evaluate('foo_lvl', const FormulaContext(variables: {'Foo_LVL': 5})), 0,
        reason: 'not the legacy path: lookups elsewhere unchanged');
    expect(FormulaEvaluator.evaluate('STR+TL+(0,0)', const FormulaContext(statMods: {'STR': 2}, totalLevel: 3)), 5);
    expect(
        FormulaEvaluator.evaluate('SKILLX+(0,0)', FormulaContext(termFn: (t) => t == 'SKILLX' ? 4.0 : null)), 4,
        reason: 'an export term');
  });
}
