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

// FP-105: carried load as Java.
// - LoadInfo / LoadInfoLoader: the game mode's load.lst (LOAD, LOADMULT,
//   SIZEMULT, ENCUMBRANCE as a Float, check penalties), the load score
//   above the table (Java getLoadScoreValue).
// - EquipSets.carriedWeight: containers with a constant weight ('*') or a
//   weight reduction ("n%"), a container counted once whatever its
//   quantity, the first worn clothing free (Java TotalWeightFacet).
import 'package:flutter_pcgen/src/core/system/load_info.dart';
import 'package:flutter_pcgen/src/io/equip_sets.dart';
import 'package:flutter_pcgen/src/persistence/lst/load_info_loader.dart';
import 'package:flutter_test/flutter_test.dart';

/// The 3.5e load.lst's lines (system/gameModes/35e/load.lst), shortened.
const _load35e = [
  'SIZEMULT:S|0.75',
  'SIZEMULT:L|2',
  'LOAD:0|0',
  'LOAD:10|100',
  'LOAD:11|115',
  'LOAD:20|400',
  'LOAD:29|1400',
  'LOADMULT:4',
  'ENCUMBRANCE:Light|1/3||0',
  'ENCUMBRANCE:Medium|2/3||-3',
  'ENCUMBRANCE:Heavy|1||-6',
  'ENCUMBRANCE:OverHead|1||-6',
  'ENCUMBRANCE:PushDrag|5||-6',
];

LoadInfo _info() {
  final l = LoadInfoLoader();
  for (final line in _load35e) {
    l.parseLine(null, line, Uri.parse('file:///load.lst'));
  }
  return l.info;
}

void main() {
  group('FP-105: the game mode load table, as Java LoadInfo', () {
    test('LOAD values, and the nearest lower score between them', () {
      final i = _info();
      expect(i.getLoadScoreValue(10), 100);
      expect(i.getLoadScoreValue(15), 115); // 11 is the nearest lower
      expect(i.getLoadScoreValue(-1), 0);
    });

    test('above the table: LOADMULT times the value LOADMULTSTEP (10) lower', () {
      final i = _info();
      expect(i.getLoadScoreValue(30), 4 * 400); // STR 20
      expect(i.getLoadScoreValue(39), 4 * 1400); // STR 29
      expect(i.getLoadScoreValue(40), 4 * 4 * 400); // STR 30
    });

    test('ENCUMBRANCE: by upper-case name, the fraction kept as a Float, the check penalty', () {
      final i = _info();
      // Java (float) 1/3 = 0.33333334: a max load of 300 gives a light load of 100.
      expect(i.getLoadMultiplier('LIGHT'), greaterThan(1 / 3));
      expect((300 * i.getLoadMultiplier('Light')!).toInt(), 100);
      expect(i.getLoadMultiplier('MEDIUM'), closeTo(2 / 3, 1e-6));
      expect(i.getLoadMultiplier('OVERLOAD'), isNull);
      expect(i.getCheckPenalty('MEDIUM'), -3);
      expect(i.getCheckPenalty('HEAVY'), -6);
      expect(i.getCheckPenalty('LIGHT'), 0);
      expect(i.getCheckPenalty('NONE'), 0);
    });

    test('SIZEMULT by size letter, 1 for a size the file does not name', () {
      final i = _info();
      expect(i.sizeMultFor('S'), 0.75);
      expect(i.sizeMultFor('l'), 2);
      expect(i.sizeMultFor('M'), 1);
    });
  });

  group('FP-105: the weight carried, as Java TotalWeightFacet', () {
    // One set: worn clothes and a second outfit, a Bag of Holding (constant
    // weight) and a quiver (half weight) with things in them, two belt pouches
    // with a coin bag, a cloak carried.
    Map data() {
      final d = <String, dynamic>{
        'gear': [
          {'name': 'Outfit', 'weight': 2},
          {'name': 'Spare Outfit', 'weight': 3},
          {'name': 'Bag of Holding', 'weight': 15},
          {'name': 'Rope', 'weight': 5},
          {'name': 'Quiver', 'weight': 1},
          {'name': 'Arrows', 'weight': 0.15},
          {'name': 'Pouch', 'weight': 0.5},
          {'name': 'Coin Bag', 'weight': 0.25},
          {'name': 'Coin', 'weight': 0.02},
          {'name': 'Cloak', 'weight': 1},
        ],
        'equipSets': [
          {'id': '0.1', 'slot': 'Main'},
          {'id': '0.1.1', 'slot': 'Equipped', 'value': 'Outfit', 'qty': '1'},
          {'id': '0.1.2', 'slot': 'Equipped', 'value': 'Spare Outfit', 'qty': '1'},
          {'id': '0.1.3', 'slot': 'Equipped', 'value': 'Bag of Holding', 'qty': '1'},
          {'id': '0.1.3.1', 'slot': 'Bag of Holding', 'value': 'Rope', 'qty': '2'},
          {'id': '0.1.4', 'slot': 'Equipped', 'value': 'Quiver', 'qty': '1'},
          {'id': '0.1.4.1', 'slot': 'Quiver', 'value': 'Arrows', 'qty': '20'},
          {'id': '0.1.5', 'slot': 'Equipped', 'value': 'Pouch', 'qty': '2'},
          {'id': '0.1.5.1', 'slot': 'Pouch', 'value': 'Coin Bag', 'qty': '1'},
          {'id': '0.1.5.1.1', 'slot': 'Coin Bag', 'value': 'Coin', 'qty': '10'},
          {'id': '0.1.6', 'slot': 'Carried', 'value': 'Cloak', 'qty': '1'},
        ],
        'calcEquipSet': '0.1',
      };
      EquipSets.markBaseline(d);
      return d;
    }

    ({bool constant, int reduce, bool clothing})? info(String v) => switch (v) {
          'Outfit' || 'Spare Outfit' => (constant: false, reduce: 0, clothing: true),
          'Bag of Holding' => (constant: true, reduce: 0, clothing: false),
          'Quiver' => (constant: false, reduce: 50, clothing: false),
          _ => (constant: false, reduce: 0, clothing: false),
        };

    test('without the data (no item info): every line at its quantity, as before', () {
      // 2 + 3 + 15 + 10 + 1 + 3 + 1 + 0.25 + 0.2 + 1
      expect(EquipSets.carriedWeight(data()), closeTo(36.45, 1e-9));
    });

    test("a Bag of Holding's contents weigh nothing; a 50% quiver's half", () {
      // 2 + 3 + 15 + (1 + 3 / 2) + 0.5 + 0.25 + 0.2 + 1
      expect(EquipSets.carriedWeight(data(), info: info), closeTo(24.45, 1e-9));
    });

    test('a container that holds something counts its own weight once, whatever its quantity', () {
      final d = data();
      // Two pouches, but one weight: Java getWeightAsDouble + getContainedWeight.
      final once = EquipSets.carriedWeight(d, info: info)!;
      (d['equipSets'] as List).removeWhere((e) => (e['id'] as String).startsWith('0.1.5.'));
      EquipSets.markBaseline(d);
      // Empty, the pouches count at their quantity again: 2 x 0.5, less 0.5 + 0.45 held.
      expect(EquipSets.carriedWeight(d, info: info), closeTo(once + 0.5 - 0.45, 1e-9));
    });

    test('the first equipped clothing is free when the game mode leaves CLOTHINGENCUMBRANCE off', () {
      final all = EquipSets.carriedWeight(data(), info: info)!;
      // Only the first outfit: the spare one still weighs 3.
      expect(EquipSets.carriedWeight(data(), info: info, firstClothingFree: true), closeTo(all - 2, 1e-9));
      // Carried, not equipped: no outfit is free.
      final d = data();
      for (final e in (d['equipSets'] as List)) {
        if ((e['value'] as String?)?.contains('Outfit') ?? false) e['slot'] = 'Carried';
      }
      EquipSets.markBaseline(d);
      expect(EquipSets.carriedWeight(d, info: info, firstClothingFree: true), closeTo(all, 1e-9));
    });
  });
}
