// FP-20: bonus stacking as Java's BonusManager does it.
import 'package:flutter_pcgen/src/rules/bonus_accumulator.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late BonusAccumulator acc;
  setUp(() {
    acc = BonusAccumulator()
      ..setStackingTypes('Defense.Dodge.Circumstance.NotRanged.NotFlatFooted');
  });
  void add(String bonus, double value) => acc.add(ParsedBonus.parse(bonus)!, value);

  test('+2 and -1 of one type give +1 (a negative always stacks)', () {
    add('COMBAT|AC|x|TYPE=Luck', 2);
    add('COMBAT|AC|x|TYPE=Luck', -1);
    expect(acc.total('COMBAT', 'AC'), 1);
  });

  test('two +2 of one type give +2; +3 and +2 give +3', () {
    add('COMBAT|AC|x|TYPE=Luck', 2);
    add('COMBAT|AC|x|TYPE=Luck', 2);
    expect(acc.total('COMBAT', 'AC'), 2);
    add('COMBAT|AC|x|TYPE=Luck', 3);
    expect(acc.total('COMBAT', 'AC'), 3);
  });

  test('different types and untyped bonuses add', () {
    add('COMBAT|AC|x|TYPE=Luck', 2);
    add('COMBAT|AC|x|TYPE=Deflection', 1);
    add('COMBAT|AC|x', 1);
    add('COMBAT|AC|x', 1);
    expect(acc.total('COMBAT', 'AC'), 5);
  });

  test('a .STACK bonus adds, even with the same type', () {
    add('COMBAT|AC|x|TYPE=Luck', 2);
    add('COMBAT|AC|x|TYPE=Luck.STACK', 1);
    add('COMBAT|AC|x|TYPE=Luck.STACK', 1);
    expect(acc.total('COMBAT', 'AC'), 4);
  });

  test('.REPLACE bonuses add up together, then the larger of them and the '
      'plain type counts (Java :160-195)', () {
    add('COMBAT|BASEAB|x|TYPE=Base.REPLACE', 5); // Fighter 5
    add('COMBAT|BASEAB|x|TYPE=Base.REPLACE', 3); // Rogue 5
    expect(acc.total('COMBAT', 'BASEAB'), 8);
    add('COMBAT|BASEAB|x|TYPE=Base', 6);
    expect(acc.total('COMBAT', 'BASEAB'), 8, reason: 'max(6, 8)');
    add('COMBAT|BASEAB|x|TYPE=Base', 10);
    expect(acc.total('COMBAT', 'BASEAB'), 10, reason: 'max(10, 8)');
  });

  test('a Fighter 5 / Rogue 5 has Java\'s BAB 8; each class bonus is cut to '
      'an integer first, so Rogue 2 / Cleric 2 has 2, not 3', () {
    add('COMBAT|BASEAB|classlevel()|TYPE=Base.REPLACE', 5); // Fighter 5
    add('COMBAT|BASEAB|classlevel()*3/4|TYPE=Base.REPLACE', 3.75); // Rogue 5
    expect(acc.totalInt('COMBAT', 'BASEAB'), 8);
    acc.clear();
    add('COMBAT|BASEAB|classlevel()*3/4|TYPE=Base.REPLACE', 1.5); // Rogue 2
    add('COMBAT|BASEAB|classlevel()*3/4|TYPE=Base.REPLACE', 1.5); // Cleric 2
    expect(acc.totalInt('COMBAT', 'BASEAB'), 2);
  });

  test('base saves of two classes add (untyped, as Java data writes them)', () {
    add('SAVE|BASE.Fortitude|x', 4); // Fighter 5
    add('SAVE|BASE.Fortitude|x', 1); // Rogue 5
    expect(acc.total('SAVE', 'BASE.FORTITUDE'), 5);
  });

  test('weight and cost bonuses keep fractions', () {
    add('ITEMWEIGHT|x|x', 0.5);
    add('ITEMWEIGHT|x|x', 0.25);
    expect(acc.total('ITEMWEIGHT', 'X'), 0.75);
  });

  test('BONUSSTACKS types (Dodge) stack, and stay their own type', () {
    add('COMBAT|AC|x|TYPE=Dodge', 1);
    add('COMBAT|AC|x|TYPE=Dodge', 1);
    add('COMBAT|AC|x|TYPE=Armor', 4);
    expect(acc.total('COMBAT', 'AC'), 6);
    expect(acc.totalOfType('COMBAT', 'AC', 'Dodge'), 2);
    expect(acc.totalExcluding('COMBAT', 'AC', {'Dodge'}), 4,
        reason: 'flat-footed AC drops Dodge');
  });

  test('without BONUSSTACKS a Dodge bonus does not stack', () {
    final plain = BonusAccumulator();
    plain.add(ParsedBonus.parse('COMBAT|AC|x|TYPE=Dodge')!, 1);
    plain.add(ParsedBonus.parse('COMBAT|AC|x|TYPE=Dodge')!, 1);
    expect(plain.total('COMBAT', 'AC'), 1);
  });

  group('interim until FP-40: level-line .REPLACE bonuses of one class', () {
    ({ParsedBonus bonus, double value, bool levelLine}) item(String b, double v, bool line) =>
        (bonus: ParsedBonus.parse(b)!, value: v, levelLine: line);

    test('take the highest of the class, as the old per-class bucket did '
        '(Bull Lord: five +1 lines give +1, not +5)', () {
      acc.addClassBonuses([
        for (var i = 0; i < 5; i++) item('COMBAT|BASEAB|1|TYPE=Base.REPLACE', 1, true),
      ]);
      expect(acc.totalInt('COMBAT', 'BASEAB'), 1);
      // A second class's own BAB still adds (FP-20's rule across classes).
      acc.addClassBonuses([item('COMBAT|BASEAB|classlevel()|TYPE=Base.REPLACE', 5, false)]);
      expect(acc.totalInt('COMBAT', 'BASEAB'), 6);
    });

    test('class-line .REPLACE bonuses and other types keep the FP-20 rule', () {
      acc.addClassBonuses([
        item('COMBAT|BASEAB|x|TYPE=Base.REPLACE', 2, false),
        item('COMBAT|BASEAB|x|TYPE=Base.REPLACE', 3, false),
        item('COMBAT|AC|1|TYPE=Dodge', 1, true),
        item('COMBAT|AC|1|TYPE=Dodge', 1, true),
      ]);
      expect(acc.totalInt('COMBAT', 'BASEAB'), 5);
      expect(acc.totalInt('COMBAT', 'AC'), 2);
    });

    test('class-line .REPLACE bonuses add even beside level-line ones; only '
        'the level lines take their highest (Ruffian/Vigilante class line)', () {
      acc.addClassBonuses([
        item('COMBAT|BASEAB|x|TYPE=Base.REPLACE', 2, false),
        item('COMBAT|BASEAB|y|TYPE=Base.REPLACE', 1, false),
        item('COMBAT|BASEAB|1|TYPE=Base.REPLACE', 1, true),
        item('COMBAT|BASEAB|1|TYPE=Base.REPLACE', 1, true),
      ]);
      expect(acc.totalInt('COMBAT', 'BASEAB'), 4, reason: '2 + 1 + max(1, 1)');
    });
  });
}
