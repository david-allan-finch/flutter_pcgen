// PrereqObject.java Copyright 2006 Aaron Divinsky <boomer70@yahoo.com>
//   Copyright 2008 Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.cdom.base.QualifyingObject

import 'package:flutter_pcgen/src/core/player_character.dart';

// Functional interface: an object that can be qualified against a PC.
abstract interface class QualifyingObject {
  bool qualifies(PlayerCharacter pc, Object? owner);
}
