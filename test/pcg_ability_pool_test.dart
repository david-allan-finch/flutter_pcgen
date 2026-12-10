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

// FP-50 point 3: a PCG ability line's pool category round-trips, as Java's
// PCGVer2Parser / PCGVer2Creator.appendAbilityLines write it
// (pcgen-java 798dca368e): `ABILITY:<pool>|TYPE:NORMAL|CATEGORY:<own
// category>|KEY:...`, one group per pool sorted by key, each followed by
// its USERPOOL line. Before FP-50 `ABILITY:Combat Feat|...|CATEGORY:FEAT`
// came back as `ABILITY:FEAT|...|CATEGORY:FEAT` (138 such lines in Java's
// test PCG files). Strings only: nothing is saved to disk.

import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_test/flutter_test.dart';

const lines = [
  'ABILITY:Android Upgrade Slot|TYPE:NORMAL|CATEGORY:Racial Trait|KEY:Upgrade ~ Armor|TYPE:Racial|DESC:',
  'ABILITY:Combat Feat|TYPE:NORMAL|CATEGORY:FEAT|KEY:Barricade|TYPE:Combat|DESC:Quick cover.',
  'ABILITY:Combat Feat|TYPE:NORMAL|CATEGORY:FEAT|KEY:Deadly Aim|TYPE:Combat|DESC:Weak points.',
  'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Fleet|TYPE:Combat|DESC:Faster.',
  'ABILITY:Faction|TYPE:NORMAL|CATEGORY:Internal|KEY:Abolitionist Front|TYPE:Faction|DESC:',
];

void main() {
  test('pool categories come back as written, grouped by pool in key order with USERPOOL lines', () {
    final source = [
      'PCGVERSION:2.0',
      'CHARACTERNAME:Pool Test',
      // Deliberately out of Java's order: the writer sorts the pools.
      lines[4], lines[1], lines[3], lines[0], lines[2],
    ].join('\n');
    final c = PCGCharacterIO.read(source);
    final out = PCGCharacterIO.write(c).split(RegExp(r'\r?\n'));
    final abilityBlock = out.where((l) => l.startsWith('ABILITY:') || l.startsWith('USERPOOL:')).toList();
    expect(abilityBlock, [
      lines[0],
      'USERPOOL:Android Upgrade Slot|POOLPOINTS:0.0',
      lines[1],
      lines[2],
      'USERPOOL:Combat Feat|POOLPOINTS:0.0',
      lines[3],
      'USERPOOL:FEAT|POOLPOINTS:0.0',
      lines[4],
      'USERPOOL:Faction|POOLPOINTS:0.0',
    ]);
  });

  test('inside a pool, abilities are written in Java order: own category, then key ignoring case (review N1)', () {
    final source = [
      'PCGVERSION:2.0',
      'CHARACTERNAME:Order Test',
      'ABILITY:Combat Feat|TYPE:NORMAL|CATEGORY:FEAT|KEY:power Attack|TYPE:Combat|DESC:',
      'ABILITY:Combat Feat|TYPE:NORMAL|CATEGORY:FEAT|KEY:Cleave|TYPE:Combat|DESC:',
      'ABILITY:Combat Feat|TYPE:NORMAL|CATEGORY:FEAT|KEY:Weapon Focus|APPLIEDTO:Longsword|TYPE:Combat|DESC:',
      'ABILITY:Combat Feat|TYPE:NORMAL|CATEGORY:FEAT|KEY:Dodge|TYPE:Combat|DESC:',
      'ABILITY:Combat Feat|TYPE:NORMAL|CATEGORY:FEAT|KEY:Weapon Focus|APPLIEDTO:Dagger|TYPE:Combat|DESC:',
    ].join('\n');
    final out = PCGCharacterIO.write(PCGCharacterIO.read(source)).split(RegExp(r'\r?\n'));
    final keys = [
      for (final l in out)
        if (l.startsWith('ABILITY:')) l.split('|').where((p) => p.startsWith('KEY:') || p.startsWith('APPLIEDTO:')).join('|'),
    ];
    expect(keys, [
      'KEY:Cleave',
      'KEY:Dodge',
      'KEY:power Attack',
      'KEY:Weapon Focus|APPLIEDTO:Longsword',
      'KEY:Weapon Focus|APPLIEDTO:Dagger',
    ]);
  });

  test('the sort compares the own category first, case-sensitively', () {
    expect(PCGCharacterIO.sortedPoolAbilities([('Internal', 'b'), ('FEAT', 'z'), ('FEAT', 'A|x')]),
        [('FEAT', 'A|x'), ('FEAT', 'z'), ('Internal', 'b')]);
  });
}
