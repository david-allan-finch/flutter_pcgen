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
