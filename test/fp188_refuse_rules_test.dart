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

// FP-188: the FP-143 rules that refuse a wrong value, which no test caught
// when undone (FP-143 ac-check breakages 6, 8, 9 and 15), and the
// WEAPONBONUS references Java cannot make (FP-167 Z review N3). Each case
// loads a base line and, where given, a .MOD line, as test/token_it does.
// In memory and a temp folder only.
import 'package:flutter_pcgen/src/cdom/enumeration/integer_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_test/flutter_test.dart';

import 'token_it/token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

void main() {
  tearDownIt();

  // Java CskillLst 146 / CcskillLst 144: "Contains ANY and a specific
  // reference" fails the token, so nothing it lists is added.
  group('CSKILL and CCSKILL: ALL with a named skill is refused', () {
    for (final (token, key) in [('CSKILL', 'CLASS_SKILLS'), ('CCSKILL', 'CROSS_CLASS_SKILLS')]) {
      test('$token on a template', () async {
        Future<List<String>> read(List<String> base, [List<String>? mod]) async =>
            _list(await loadIt(ItKind.template, token, base, mod), key);
        expect(await read(['Climb'], ['ALL|Swim']), ['Climb']);
        expect(await read(['Climb'], ['Swim|ALL']), ['Climb']);
        expect(await read(['ALL|Climb']), isEmpty);
        expect(await read(['ALL']), ['ALL'], reason: 'ALL alone is fine');
        expect(await read(['Climb|Swim']), ['Climb', 'Swim']);
      });
    }

    test('CSKILL on a class line (the class loader calls the same rule)', () async {
      Future<List<String>> read(List<String> base) async =>
          _list(await loadIt(ItKind.pcClass, 'CSKILL', base), 'CLASS_SKILLS');
      expect(await read(['ALL|Climb']), isEmpty);
      expect(await read(['Climb']), ['Climb']);
    });
  });

  // Java equipmentmodifier/FumblerangeToken is an AbstractStringToken (no
  // .CLEAR: the text is the value); equipment/FumblerangeToken 52-54
  // removes it on .CLEAR.
  group('FUMBLERANGE: .CLEAR', () {
    String? read(dynamic o) => (o as dynamic).getString(StringKey.fumbleRange) as String?;

    test('on an equipment modifier it is stored as the value', () async {
      expect(read(await loadIt(ItKind.eqMod, 'FUMBLERANGE', ['1-2'], ['.CLEAR'])), '.CLEAR');
      expect(read(await loadIt(ItKind.eqMod, 'FUMBLERANGE', ['.CLEAR'])), '.CLEAR');
    });

    test('on equipment it removes the range', () async {
      expect(read(await loadIt(ItKind.equipment, 'FUMBLERANGE', ['1-2'], ['.CLEAR'])), isNull);
      expect(read(await loadIt(ItKind.equipment, 'FUMBLERANGE', ['1-2'])), '1-2');
    });
  });

  // Java pcclass/race/template WeaponbonusToken 68-99: ALL with another entry
  // fails (94); an entry getTypeOrPrimitive cannot make fails (87-89):
  // TokenUtilities.getTypeOrPrimitive 51-59 refuses !TYPE= / !TYPE., and
  // getTypeReference 67-87 refuses an empty type, a type that starts or ends
  // with '.', and an empty part between dots.
  group('WEAPONBONUS: the line fails as Java fails it', () {
    for (final (name, kind) in [('class', ItKind.pcClass), ('template', ItKind.template)]) {
      test('ALL with another entry, on a $name', () async {
        Future<List<String>> read(List<String> base, [List<String>? mod]) async =>
            _list(await loadIt(kind, 'WEAPONBONUS', base, mod), 'WEAPON_BONUS_LIST');
        expect(await read(['Longsword|ALL']), isEmpty);
        expect(await read(['ALL|Dagger']), isEmpty);
        expect(await read(['Dagger'], ['ALL|Club']), ['Dagger']);
        expect(await read(['ALL']), ['ALL']);
        expect(await read(['Dagger|Club']), ['Dagger', 'Club']);
      });
    }

    test('TYPE= with nothing after it, or a bad type, fails the line', () async {
      Future<List<String>> read(String value) async =>
          _list(await loadIt(ItKind.pcClass, 'WEAPONBONUS', [value]), 'WEAPON_BONUS_LIST');
      expect(await read('TYPE=|Dagger'), isEmpty);
      expect(await read('Dagger|TYPE.'), isEmpty);
      expect(await read('TYPE=.Simple'), isEmpty);
      expect(await read('TYPE=Simple.'), isEmpty);
      expect(await read('TYPE=Simple..Light'), isEmpty);
      expect(await read('TYPE=Simple.Light|Dagger'), ['TYPE=Simple.Light', 'Dagger']);
      expect(await read('TYPE.Martial'), ['TYPE.Martial']);
    });

    test('!TYPE= or !TYPE. fails the line', () async {
      Future<List<String>> read(String value) async =>
          _list(await loadIt(ItKind.pcClass, 'WEAPONBONUS', [value]), 'WEAPON_BONUS_LIST');
      expect(await read('!TYPE=Simple'), isEmpty);
      expect(await read('Dagger|!TYPE.Exotic'), isEmpty);
    });
  });

  // Java UmultLst 48: minValue 1; AbstractIntToken.checkValue 53-79 fails a
  // value below it, so an earlier value stays.
  group('UMULT: 0 and negative numbers are refused', () {
    int? read(dynamic o) => (o as dynamic).getInt(IntegerKey.umult) as int?;

    test('the earlier value stays', () async {
      expect(read(await loadIt(ItKind.feat, 'UMULT', ['3'], ['0'])), 3);
      expect(read(await loadIt(ItKind.feat, 'UMULT', ['3'], ['-2'])), 3);
      expect(read(await loadIt(ItKind.feat, 'UMULT', ['3', '0'])), 3);
    });

    test('with no earlier value there is none; 1 is the least taken', () async {
      expect(read(await loadIt(ItKind.feat, 'UMULT', ['0'])), isNull);
      expect(read(await loadIt(ItKind.feat, 'UMULT', ['-1'])), isNull);
      expect(read(await loadIt(ItKind.feat, 'UMULT', ['1'])), 1);
    });
  });
}
