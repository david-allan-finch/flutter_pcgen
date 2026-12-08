// FP-171: an ABILITY line's APPLIEDTO goes through EntityEncoder, as Java's
// PCGVer2Creator.writeAbilityToBuffer (each choice encoded, joined by ",")
// and PCGVer2Parser.parseAbilityLine (EntityEncoder.decode, then split at
// ","). Before, it was written raw, so a choice with "|" or ":" broke the
// line on reload. The comma is not encoded, in Java too: a choice with a
// comma reads back as two choices. Read then written, in memory.
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_test/flutter_test.dart';

const _head = ['PCGVERSION:2.0', 'CHARACTERNAME:Applied', 'STAT:STR|SCORE:10', 'RACE:Human'];

Map<String, dynamic> _read(List<String> lines) => PCGCharacterIO.read([..._head, ...lines].join('\n')).toJson();

List<String> _abilityLines(String pcg) =>
    [for (final l in pcg.split(RegExp(r'\r?\n'))) if (l.startsWith('ABILITY:')) l];

void main() {
  const line = 'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Skill Focus'
      '|APPLIEDTO:Knowledge &colon; Arcana &pipe; Elves &lbracket;x&rbracket; &amp; more,Swim|TYPE:General|DESC:';

  test('read: the choice is decoded (| : [ ] &), the comma kept between choices', () {
    final feats = (_read([line])['selectedAbilities'] as Map)['FEAT'] as List;
    expect(feats, ['Skill Focus|Knowledge : Arcana | Elves [x] & more,Swim']);
  });

  test('written back as read: encoded again, the same line', () {
    final c = PCGCharacterIO.read([..._head, line].join('\n'));
    expect(_abilityLines(PCGCharacterIO.write(c)), [line]);
  });

  test('a choice made in the app with | : and , is encoded on save and the same after reload', () {
    final c = PCGCharacterIO.read(_head.join('\n'));
    ((c.toJson()['selectedAbilities'] as Map)['FEAT'] ??= <String>[]).add('Weapon Focus|Bow: Long|Short, Composite');
    final pcg = PCGCharacterIO.write(c);
    expect(_abilityLines(pcg), [
      'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Weapon Focus'
          '|APPLIEDTO:Bow&colon; Long&pipe;Short, Composite|TYPE:|DESC:',
    ]);
    final back = PCGCharacterIO.read(pcg).toJson();
    expect((back['selectedAbilities'] as Map)['FEAT'], ['Weapon Focus|Bow: Long|Short, Composite'],
        reason: 'the comma is not encoded: as in Java, it then reads as two choices (Bow: Long|Short and Composite)');
    expect(_abilityLines(PCGCharacterIO.write(PCGCharacterIO.read(pcg))), _abilityLines(pcg));
  });
}
