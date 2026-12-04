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
