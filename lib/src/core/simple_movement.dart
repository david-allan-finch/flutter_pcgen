// Copyright 2019 (C) Tom Parker <thpr@sourceforge.net>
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
// Translation of pcgen.core.SimpleMovement

// A movement type and rate pair from the MOVE: token (e.g. Walk 30, Fly 60).
class SimpleMovement {
  final String movementType; // e.g. 'Walk', 'Fly', 'Swim'
  final int movement; // movement rate in feet

  SimpleMovement(this.movementType, this.movement) {
    if (movement < 0) throw ArgumentError('Movement must be >= 0: $movement');
  }

  @override
  String toString() => '$movementType $movement';
}
