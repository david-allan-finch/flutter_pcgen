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

// FP-150: lines a save lost, so the export after a reload differed (the
// pf_Paladin sample: 3 lines, 2 of them since FP-116 made a weapon copy for
// an item a temporary bonus is on). Read and written as text only, no data
// set, nothing saved to disk.
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_test/flutter_test.dart';

const _pcg = [
  'PCGVERSION:2.0',
  'CHARACTERNAME:Reload Test',
  'SKILL:Linguistics|OUTPUTORDER:18|CLASSBOUGHT:[CLASS:Paladin|RANKS:1.0|COST:1|CLASSSKILL:N]|ASSOCIATEDDATA:Varisian',
  'SKILL:Speak Language|OUTPUTORDER:19|ASSOCIATEDDATA:Elven|ASSOCIATEDDATA:Dwarven',
  'TEMPBONUS:FEAT=Power Attack (Two-Handed)|TBTARGET:Flail +1 (Heavy)'
      '|TBBONUS:WEAPON&pipe;TOHIT&pipe;-POWERATTACKMODIFIER&pipe;TYPE=TEMPORARY'
      '|TBBONUS:WEAPON&pipe;DAMAGE&pipe;3*POWERATTACKMODIFIER&pipe;TYPE=TEMPORARY',
  'TEMPBONUS:SPELL=Shield of Faith|TBTARGET:PC|TBBONUS:COMBAT&pipe;AC&pipe;2&pipe;TYPE=Deflection',
];

List<String> _written(List<String> lines) =>
    PCGCharacterIO.write(PCGCharacterIO.read(lines.join('\n'))).split(RegExp(r'\r?\n'));

void main() {
  // Java's PCGVer2Creator writes the item's name (TBTARGET:<item>); the port
  // wrote PC, so after a reload the bonus was the character's and the item's
  // temporary copy (*Flail +1 (Heavy)) and its weapon block were gone.
  test('a temporary bonus on an item keeps its TBTARGET when written', () {
    final out = _written(_pcg);
    final tb = out.where((l) => l.startsWith('TEMPBONUS:')).toList();
    expect(tb.where((l) => l.startsWith('TEMPBONUS:FEAT=Power Attack')).single,
        startsWith('TEMPBONUS:FEAT=Power Attack (Two-Handed)|TBTARGET:Flail +1 (Heavy)|TBBONUS:'));
    expect(tb.where((l) => l.startsWith('TEMPBONUS:SPELL=Shield of Faith')).single,
        startsWith('TEMPBONUS:SPELL=Shield of Faith|TBTARGET:PC|'));
    // And again after a second read and write.
    expect(_written(out).where((l) => l.contains('TBTARGET:Flail +1 (Heavy)')), hasLength(1));
  });

  // Java writes the full list (10 per line), then a template's chosen bonus
  // weapons again with |SOURCE: (35e_Bob). The reader put those in the full
  // list too, so the save wrote Template Weapon Test twice and lost the
  // SOURCE line.
  test('a WEAPONPROF line with SOURCE is kept apart and written back after the list', () {
    const src = 'WEAPONPROF:[WEAPON:Template Weapon Test]|SOURCE:[TYPE:PCTEMPLATE|NAME:Template Test]';
    final out = _written(const [
      'PCGVERSION:2.0',
      'CHARACTERNAME:Prof Test',
      'WEAPONPROF:[WEAPON:Dagger|WEAPON:Template Weapon Test]',
      src,
      'WEAPONPROF:[WEAPON:Bob Blade]|SOURCE:[TYPE:PCCLASS|NAME:Fighter]',
    ]);
    expect(out.where((l) => l.startsWith('WEAPONPROF:')).toList(), [
      'WEAPONPROF:[WEAPON:Dagger|WEAPON:Template Weapon Test|WEAPON:Bob Blade]',
      src,
      'WEAPONPROF:[WEAPON:Bob Blade]|SOURCE:[TYPE:PCCLASS|NAME:Fighter]',
    ]);
  });

  // Java's appendSkillLines writes one |ASSOCIATEDDATA:x per choice; the port
  // read them but did not write them (Linguistics(Varisian) became Linguistics).
  test("a skill's ASSOCIATEDDATA choices are written back, as Java", () {
    final out = _written(_pcg);
    expect(out.where((l) => l.startsWith('SKILL:Linguistics|')).single, endsWith('|ASSOCIATEDDATA:Varisian'));
    expect(out.where((l) => l.startsWith('SKILL:Speak Language|')).single,
        endsWith('|ASSOCIATEDDATA:Elven|ASSOCIATEDDATA:Dwarven'));
  });

  // FP-150 fix round (ac-check N6): Java's PCGVer2Parser decodes each
  // ASSOCIATEDDATA (EntityEncoder): a choice holding '|' or ':' is read as
  // the text, and written encoded again.
  test("a skill's ASSOCIATEDDATA is decoded when read", () {
    final c = PCGCharacterIO.read(const [
      'PCGVERSION:2.0',
      'CHARACTERNAME:Assoc Test',
      'SKILL:Profession|OUTPUTORDER:1|ASSOCIATEDDATA:Sailor&colon; Deck&pipe;Rigging',
    ].join('\n'));
    expect((c.toJson()['skillAssociations'] as Map)['Profession'], ['Sailor: Deck|Rigging']);
    expect(PCGCharacterIO.write(c).split(RegExp(r'\r?\n')).where((l) => l.startsWith('SKILL:Profession|')).single,
        endsWith('|ASSOCIATEDDATA:Sailor&colon; Deck&pipe;Rigging'));
  });

  // FP-150 fix round (ac-check N9): the same bonus on two targets is two
  // bonuses (Java keeps a TempBonusInfo per target), each written back.
  test('the same temporary bonus on two targets stays two', () {
    const bonus = '|TBBONUS:WEAPON&pipe;TOHIT&pipe;1&pipe;TYPE=TEMPORARY';
    final out = _written(const [
      'PCGVERSION:2.0',
      'CHARACTERNAME:Two Targets',
      'TEMPBONUS:SPELL=Magic Weapon|TBTARGET:Longsword$bonus',
      'TEMPBONUS:SPELL=Magic Weapon|TBTARGET:Dagger$bonus',
    ]);
    expect(out.where((l) => l.startsWith('TEMPBONUS:')).toList(), [
      'TEMPBONUS:SPELL=Magic Weapon|TBTARGET:Longsword$bonus',
      'TEMPBONUS:SPELL=Magic Weapon|TBTARGET:Dagger$bonus',
    ]);
  });
}
