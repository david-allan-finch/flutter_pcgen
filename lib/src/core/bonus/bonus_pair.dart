// Copyright 2009 (c) Tom Parker <thpr@users.sourceforge.net>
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
//
// Translation of pcgen.core.bonus.BonusPair

// BonusManager
import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/core/player_character.dart';

// Represents a resolved bonus key → formula pair, used during bonus calculation.
class BonusPair {
  final String fullyQualifiedBonusType;
  final String formula; // formula string
  final Object? creatorObj;

  BonusPair(this.fullyQualifiedBonusType, this.formula, this.creatorObj);

  num resolve(PlayerCharacter aPC) {
    String source = '';
    if (creatorObj is CDOMObject) {
      source = (creatorObj as CDOMObject).getQualifiedKey() ?? '';
    }
    return aPC.getVariableValue(formula, source);
  }
}
