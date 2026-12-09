// FP-199 follow-up (review N1): PlayerCharacter.getTotalBonusTo is not
// made in the port. Nothing makes a PlayerCharacter (the live character is
// CharacterFacadeImpl), so it throws rather than give every bonus as 0 to
// whatever might later wire in the cluster built on it.

import 'package:flutter_pcgen/src/core/player_character.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('getTotalBonusTo, and what is built on it, throw: no silent 0 bonus', () {
    final pc = PlayerCharacter();
    expect(() => pc.getTotalBonusTo('COMBAT', 'BAB'), throwsUnimplementedError);
    expect(() => pc.baseAttackBonus(), throwsUnimplementedError);
    expect(() => pc.getSR(), throwsUnimplementedError);
  });
}
