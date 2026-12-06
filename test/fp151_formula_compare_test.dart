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
