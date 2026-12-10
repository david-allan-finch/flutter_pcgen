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

// FP-68 point 9: `RACE:<key>|APPLIEDTO:<choice>` (the race's CHOOSE choice,
// as Java's PCGVer2Creator writes it) loads the race by its key and is
// written back as read. Before, the whole line was the key, so no race was
// found and the character had no speed, size or racial traits (35e_Alice,
// 35e_Bob, 35e_Charlie). Strings only: nothing is saved to disk.
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('RACE key before the first bar; the APPLIEDTO part round-trips', () {
    final c = PCGCharacterIO.read(
        'PCGVERSION:2.0\nCHARACTERNAME:Race Test\nRACE:Alice Race|APPLIEDTO:Alice Class\n');
    expect(c.toJson()['raceKey'], 'Alice Race');
    expect(PCGCharacterIO.write(c).split(RegExp(r'\r?\n')),
        contains('RACE:Alice Race|APPLIEDTO:Alice Class'));
  });
  test('a plain RACE line is unchanged', () {
    final c = PCGCharacterIO.read('PCGVERSION:2.0\nCHARACTERNAME:Race Test\nRACE:Elf\n');
    expect(c.toJson()['raceKey'], 'Elf');
    expect(PCGCharacterIO.write(c).split(RegExp(r'\r?\n')), contains('RACE:Elf'));
  });
}
