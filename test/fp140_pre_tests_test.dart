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

// FP-140: two PRE tests as Java.
// - PREVAR: a name that is no variable falls back to the export token of
//   that name (VariableProcessor ~553, getExportVariable), such as
//   BONUS.COMBAT.AC.NaturalArmor (BonusToken).
// - PREWEAPONPROF: TYPE.x counts the character's proficiencies of that type
//   (PreWeaponProfTester ~100); no proficiencies is no pass.
// In memory only.
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_test/flutter_test.dart';

class _Ctx implements PrereqContext {
  _Ctx({this.profs = const [], this.types = const {}, this.vars = const {}, this.export = const {}, this.bab = 0, this.deity});
  final int bab;
  final List<String>? deity;
  @override
  List<String>? deityWeapons() => deity;
  @override
  int? baseAttackTotal() => bab;
  final List<String> profs;
  final Map<String, String> types; // prof -> type
  final Map<String, double> vars;
  final Map<String, double> export;

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
  @override
  List<String> get weaponProficiencies => profs;
  @override
  bool weaponProfIsType(String prof, String type) =>
      types[prof]?.toUpperCase() == type.toUpperCase();
  @override
  double getVariable(String name) => vars[name] ?? 0;
  @override
  double? exportVariable(String term) => export[term];
}

bool pass(String token, PrereqContext ctx) => ParsedPrereq.parse(token)!.evaluate(ctx);

void main() {
  group('PREWEAPONPROF', () {
    final psion = _Ctx(profs: ['Club', 'Dagger'], types: {'Club': 'Simple', 'Dagger': 'Simple'});
    final giant = _Ctx(profs: ['Claw', 'Bite', 'Club'], types: {'Claw': 'Natural', 'Bite': 'Natural', 'Club': 'Simple'});

    test('TYPE.x counts the proficiencies of that type (the psion has no natural weapon)', () {
      expect(pass('PREWEAPONPROF:1,TYPE.Natural', psion), isFalse);
      expect(pass('PREWEAPONPROF:1,TYPE.Natural', giant), isTrue);
      expect(pass('PREWEAPONPROF:2,TYPE.Natural', giant), isTrue);
      expect(pass('PREWEAPONPROF:3,TYPE.Natural', giant), isFalse, reason: 'one key: its count against n');
      expect(pass('PREWEAPONPROF:1,TYPE=Simple', psion), isTrue);
    });

    test('no proficiencies: no pass; a name counts when held', () {
      expect(pass('PREWEAPONPROF:1,TYPE.Natural', _Ctx()), isFalse);
      expect(pass('PREWEAPONPROF:1,Dagger', _Ctx()), isFalse);
      expect(pass('PREWEAPONPROF:1,dagger', psion), isTrue);
      expect(pass('PREWEAPONPROF:1,Longsword', psion), isFalse);
    });

    test("DEITYWEAPON: one of the deity's DEITYWEAPON proficiencies held (review F1)", () {
      expect(pass('PREWEAPONPROF:1,DEITYWEAPON', _Ctx(profs: ['Club', 'Dagger'], deity: ['Longsword', 'dagger'])), isTrue);
      expect(pass('PREWEAPONPROF:1,DEITYWEAPON', _Ctx(profs: ['Club'], deity: ['Longsword'])), isFalse);
      expect(pass('PREWEAPONPROF:1,DEITYWEAPON', _Ctx(profs: ['Club'])), isFalse, reason: 'no deity');
      expect(pass('!PREWEAPONPROF:1,DEITYWEAPON', _Ctx(profs: ['Club'], deity: ['Longsword'])), isTrue);
    });

    test('more keys: the keys met against n', () {
      expect(pass('PREWEAPONPROF:2,Dagger,TYPE.Natural', psion), isFalse);
      expect(pass('PREWEAPONPROF:1,Dagger,TYPE.Natural', psion), isTrue);
      expect(pass('PREWEAPONPROF:2,Club,TYPE.Natural', giant), isTrue);
    });
  });

  group('PRETOTALAB', () {
    test('the base attack total against n (PRETOTALAB:4 passed always before)', () {
      expect(pass('PRETOTALAB:4', _Ctx(bab: 2)), isFalse);
      expect(pass('PRETOTALAB:4', _Ctx(bab: 4)), isTrue);
      expect(pass('PRETOTALAB:1', _Ctx(bab: 0)), isFalse);
      expect(pass('!PRETOTALAB:4', _Ctx(bab: 2)), isTrue);
    });

    test("FP-158: Java's parser: a bad operand is 1, and the part after a comma is not read", () {
      expect(pass('PRETOTALAB:x', _Ctx(bab: 0)), isFalse, reason: 'bad: 1, not a pass');
      expect(pass('PRETOTALAB:x', _Ctx(bab: 1)), isTrue);
      expect(pass('PRETOTALAB:1,8', _Ctx(bab: 1)), isTrue, reason: 'Integer.parseInt("1,8") fails: 1');
      expect(pass('PRETOTALAB:1,8', _Ctx(bab: 0)), isFalse);
    });
  });

  group('PREVAR', () {
    test('a dotted name that is no variable is the export token (the giant)', () {
      final giant = _Ctx(export: {'BONUS.COMBAT.AC.NaturalArmor': 6});
      expect(pass('PREVARGTEQ:BONUS.COMBAT.AC.NaturalArmor,1', giant), isTrue);
      expect(pass('PREVARGTEQ:BONUS.COMBAT.AC.NaturalArmor,1', _Ctx(export: {'BONUS.COMBAT.AC.NaturalArmor': 0})),
          isFalse);
      expect(pass('PREVARGTEQ:BONUS.COMBAT.AC.NaturalArmor,1', _Ctx()), isFalse, reason: 'no token: 0');
    });

    test('a variable wins; plain names do not ask the token', () {
      final c = _Ctx(vars: {'A.B': 2}, export: {'A.B': 9, 'Plain': 9});
      expect(pass('PREVAREQ:A.B,2', c), isTrue);
      expect(pass('PREVAREQ:Plain,0', c), isTrue);
    });
  });
}
