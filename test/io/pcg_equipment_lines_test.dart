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

// FP-109: Save As dropped the CUSTOMIZATION part of every customised item's
// EQUIPNAME line (a .pcg's magic armour, shield and stat items then had no
// base item after a reload: AC 26 -> 13, CHA 16 -> 14), renumbered
// OUTPUTORDER, wrote COST "250" as "250.0" and NOTE empty; and the CLASS
// line got SPELLBASE:None on a caster. Lines are compared with the form
// Java's PCGVer2Creator writes (appendEquipmentLines, appendClassLines,
// appendTempBonuses). TEMPBONUS wrote the bonus type after a plain |.
// Everything here is in memory: no file is read or written.

import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_test/flutter_test.dart';

List<String> linesFor(String text, String tag) => text
    .split('\n')
    .map((l) => l.endsWith('\r') ? l.substring(0, l.length - 1) : l)
    .where((l) => l.startsWith('$tag:'))
    .toList();

String roundTrip(String pcg) => PCGCharacterIO.write(PCGCharacterIO.read(pcg));

const header = 'PCGVERSION:2.0\n\n# System Information\nGAMEMODE:35e\n';

// Java's form, as a 6.09 save writes them: a customised item (BASEITEM,
// DATA with NAME, EQMOD with arguments, SIZE), one with a note, a plain one.
const equipLines = [
  'EQUIPNAME:Chain Shirt (Mithral) +2|OUTPUTORDER:3|COST:5100|WT:12.5|QUANTITY:1.0|NOTE:'
      '|CUSTOMIZATION:[BASEITEM:Chain Shirt|DATA:NAME=Chain Shirt (Mithral) +2\$SIZE=M\$EQMOD=MITHRAL.PLUS2A\$ALTEQMOD=\$ALTSIZE=M]',
  'EQUIPNAME:Cloak of Charisma +2|OUTPUTORDER:7|COST:4000|WT:1.0|QUANTITY:1.0|NOTE:'
      '|CUSTOMIZATION:[BASEITEM:Cloak|DATA:NAME=Cloak of Charisma +2\$SIZE=M\$EQMOD=BONUS_CHA&pipe;2]',
  'EQUIPNAME:Rope (Hemp/50 ft.)|OUTPUTORDER:12|COST:1|WT:10.0|QUANTITY:2.0|NOTE:by the door',
  'EQUIPNAME:Longsword|OUTPUTORDER:1|COST:15|WT:4.0|QUANTITY:1.0|NOTE:',
];

void main() {
  test('EQUIPNAME lines are written back as Java writes them', () {
    final out = roundTrip('$header\n# Character Equipment\nMONEY:12.00\n${equipLines.join('\n')}\n');
    expect(linesFor(out, 'EQUIPNAME'), equipLines);
  });

  test("MONEY as read (Java's BigDecimal), rounded only when the amount changed", () {
    const money = 'MONEY:77.2699999999999960209606797434389591217041015625';
    expect(linesFor(roundTrip('$header\n$money\n'), 'MONEY'), [money]);
    final c = PCGCharacterIO.read('$header\n$money\n');
    c.toJson()['funds'] = 80.5;
    expect(linesFor(PCGCharacterIO.write(c), 'MONEY'), ['MONEY:80.50']);
  });

  test('a customised item keeps its base item, name and EQMODs after save and reload', () {
    final pcg = '$header\n# Character Equipment\n${equipLines.join('\n')}\n';
    final again = PCGCharacterIO.read(roundTrip(pcg));
    final first = PCGCharacterIO.read(pcg);
    Map item(dynamic c, String name) =>
        ((c.toJson()['gear'] as List).cast<Map>()).firstWhere((g) => g['name'] == name);
    for (final name in ['Chain Shirt (Mithral) +2', 'Cloak of Charisma +2']) {
      final a = item(first, name), b = item(again, name);
      for (final k in ['baseItem', 'customName', 'customSize', 'eqmods', 'eqmodArgs', 'outputOrder']) {
        expect(b[k], a[k], reason: '$name $k');
      }
      expect(b['baseItem'], isNotNull, reason: name);
    }
  });

  test("a changed quantity is written as Java's double, the rest as read", () {
    final c = PCGCharacterIO.read('$header\n# Character Equipment\n${equipLines[3]}\n');
    ((c.toJson()['gear'] as List).first as Map)['qty'] = 2;
    expect(linesFor(PCGCharacterIO.write(c), 'EQUIPNAME'),
        ['EQUIPNAME:Longsword|OUTPUTORDER:1|COST:15|WT:4.0|QUANTITY:2.0|NOTE:']);
  });

  test('TEMPBONUS lines keep the bonus type inside the bonus (&pipe;TYPE=)', () {
    // Written "...&pipe;4|TYPE=ARMOR", a reload lost the type: Mage Armor
    // then counted in touch AC (DD's Fria, touch 17 -> 21).
    const lines = [
      'TEMPBONUS:SPELL=Mage Armor|TBTARGET:PC|TBBONUS:COMBAT&pipe;AC&pipe;4&pipe;TYPE=ARMOR',
      'TEMPBONUS:SPELL=Shield of Faith|TBTARGET:PC|TBACTIVE:N|TBBONUS:COMBAT&pipe;AC&pipe;2&pipe;TYPE=Deflection.REPLACE',
    ];
    final once = roundTrip('$header\n${lines.join('\n')}\n');
    expect(linesFor(once, 'TEMPBONUS'), lines);
    expect(linesFor(roundTrip(once), 'TEMPBONUS'), lines);
    // A bonus made in the app (no text read) has its type in the bonus too.
    final c = PCGCharacterIO.read(header);
    c.toJson()['tempBonuses'] = [
      {
        'name': 'Barkskin', 'active': true,
        'bonuses': [
          {'category': 'COMBAT', 'targets': ['AC'], 'formula': '2', 'bonusType': 'NaturalArmor'},
        ],
      },
    ];
    expect(linesFor(PCGCharacterIO.write(c), 'TEMPBONUS'),
        ['TEMPBONUS:SPELL=Barkskin|TBTARGET:PC|TBBONUS:COMBAT&pipe;AC&pipe;2&pipe;TYPE=NaturalArmor']);
  });

  test('CLASS lines: SPELLBASE and CANCASTPERDAY as read (Java writes none for a caster)', () {
    const classes = [
      'CLASS:Fighter|LEVEL:1|SKILLPOOL:0|SPELLBASE:None|CANCASTPERDAY:',
      'CLASS:Cleric|LEVEL:1|SKILLPOOL:0',
    ];
    const levels = [
      'CLASSABILITIESLEVEL:Fighter=1|HITPOINTS:10|SKILLSGAINED:8|SKILLSREMAINING:0',
      'CLASSABILITIESLEVEL:Cleric=1|HITPOINTS:8|SKILLSGAINED:2|SKILLSREMAINING:0',
    ];
    final out = roundTrip('$header\n${classes.join('\n')}\n${levels.join('\n')}\n');
    expect(linesFor(out, 'CLASS'), classes);
  });
}
