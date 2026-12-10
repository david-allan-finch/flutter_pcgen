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

  // FP-40: the FP-20 interim (a class's level-line .REPLACE bonuses took
  // their highest) is gone with addClassBonuses; level lines now count from
  // their level, so every .REPLACE bonus a character has adds, as in Java.
  test('.REPLACE bonuses of one type add, class line or level line (FP-40)', () {
    for (var i = 0; i < 2; i++) {
      acc.add(ParsedBonus.parse('COMBAT|BASEAB|1|TYPE=Base.REPLACE')!, 1);
    }
    acc.add(ParsedBonus.parse('COMBAT|BASEAB|x|TYPE=Base.REPLACE')!, 2);
    expect(acc.totalInt('COMBAT', 'BASEAB'), 4);
  });

  test('FP-87 R2: SAVE|ALL is a bonus to each check, so it stacks with the check own', () {
    acc.saveChecks = const ['Fortitude', 'Reflex', 'Will'];
    add('SAVE|ALL|x|TYPE=Resistance', 2);
    add('SAVE|Fortitude|x|TYPE=Resistance', 3);
    add('SAVE|BASE.ALL|x', 1);
    expect(acc.totalWithAll('SAVE', 'Fortitude'), 3, reason: 'Resistance +2 ALL and +3: +3, not +5');
    expect(acc.totalWithAll('SAVE', 'Reflex'), 2);
    expect(acc.total('SAVE', 'BASE.WILL'), 1);
    expect(acc.total('SAVE', 'ALL'), 0);
  });
}
