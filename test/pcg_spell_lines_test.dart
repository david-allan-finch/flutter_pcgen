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

// FP-68 point 3: a PCG's spellbooks and prepared spells are read and
// written as Java's PCGVer2Creator (appendSpellBookLines, appendSpellLines)
// writes them: SPELLBOOK lines as read (the default "Known Spells" book has
// none), each SPELLNAME line with its TIMES, BOOK, SPELLLEVEL, pages,
// metamagic and SOURCE. Before, the prepared spells and every SPELLBOOK
// line were dropped on save. Strings only: nothing is saved to disk.
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_test/flutter_test.dart';

const _lines = [
  'SPELLBOOK:Travel Book|TYPE:3',
  'SPELLBOOK:Prepared|TYPE:2',
  'SPELLNAME:Aid|TIMES:1|CLASS:Cleric|BOOK:Prepared|SPELLLEVEL:2|SOURCE:[TYPE:DOMAIN|NAME:Luck]',
  'SPELLNAME:Bless|TIMES:2|CLASS:Cleric|BOOK:Prepared|SPELLLEVEL:1|SOURCE:[TYPE:CLASS|NAME:Cleric]',
  'SPELLNAME:Fireball|TIMES:1|CLASS:Wizard|BOOK:Known Spells|SPELLLEVEL:3|SOURCE:[TYPE:CLASS|NAME:Wizard]',
  'SPELLNAME:Fireball|TIMES:1|CLASS:Wizard|BOOK:Travel Book|SPELLLEVEL:3|SPELLNUMPAGES:3|SOURCE:[TYPE:CLASS|NAME:Wizard]',
  'SPELLNAME:Magic Missile|TIMES:1|CLASS:Wizard|BOOK:Travel Book|SPELLLEVEL:2|FEATLIST:[FEAT:Empower Spell]|SOURCE:[TYPE:CLASS|NAME:Wizard]',
];

void main() {
  test('spell books and prepared spells round-trip as Java writes them', () {
    final c = PCGCharacterIO.read([
      'PCGVERSION:2.0',
      'CHARACTERNAME:Spell Test',
      'CLASS:Cleric|LEVEL:3',
      'CLASS:Wizard|LEVEL:5',
      // Out of Java's order: the writer sorts by class, then name.
      _lines[6], _lines[0], _lines[4], _lines[2], _lines[5], _lines[1], _lines[3],
    ].join('\n'));
    final j = c.toJson();
    expect((j['knownSpells'] as List).length, 1);
    expect((j['preparedSpells'] as List).length, 2, reason: 'review F1: the TYPE:3 Travel Book is no prepared list');
    expect((j['bookSpells'] as List).length, 2);
    final out = PCGCharacterIO.write(c).split(RegExp(r'\r?\n'));
    final spellBlock = out.where((l) => l.startsWith('SPELLBOOK:') || l.startsWith('SPELLNAME:')).toList();
    expect(spellBlock, _lines);
  });

  test('a prepared book with no SPELLBOOK line gets one (TYPE:2); no line for Known Spells', () {
    final c = PCGCharacterIO.read([
      'PCGVERSION:2.0',
      'CHARACTERNAME:Spell Test',
      'CLASS:Cleric|LEVEL:3',
      'SPELLNAME:Bless|TIMES:1|CLASS:Cleric|BOOK:Prepared|SPELLLEVEL:1|SOURCE:[TYPE:CLASS|NAME:Cleric]',
    ].join('\n'));
    final out = PCGCharacterIO.write(c).split(RegExp(r'\r?\n'));
    expect(out.where((l) => l.startsWith('SPELLBOOK:')), ['SPELLBOOK:Prepared|TYPE:2']);
  });

  test('review F1: a spell book (TYPE:3) and an innate list (TYPE:4) are not '
      'prepared lists; their lines are written back unchanged', () {
    const lines = [
      'SPELLBOOK:PDA (Satellite Datalink Gadget)|TYPE:3',
      'SPELLBOOK:Class|TYPE:4',
      'SPELLNAME:Fireball|TIMES:1|CLASS:Wizard|BOOK:Class|SPELLLEVEL:3|SOURCE:[TYPE:CLASS|NAME:Wizard]',
      'SPELLNAME:Light|TIMES:1|CLASS:Wizard|BOOK:PDA (Satellite Datalink Gadget)|SPELLLEVEL:0|SOURCE:[TYPE:CLASS|NAME:Wizard]',
    ];
    final c = PCGCharacterIO.read([
      'PCGVERSION:2.0',
      'CHARACTERNAME:Book Test',
      'CLASS:Wizard|LEVEL:5',
      ...lines,
    ].join('\n'));
    expect(c.getPreparedTree(), isEmpty);
    expect((c.toJson()['knownSpells'] as List), isEmpty);
    final out = PCGCharacterIO.write(c).split(RegExp(r'\r?\n'));
    expect(out.where((l) => l.startsWith('SPELLBOOK:') || l.startsWith('SPELLNAME:')), lines);
  });
}
