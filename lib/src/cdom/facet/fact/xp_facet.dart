// Copyright (c) Thomas Parker, 2009.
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
// Translation of pcgen.cdom.facet.fact.XPFacet

// Translated from PCGen Java source to Dart.
// Source: pcgen/cdom/facet/fact/XPFacet.java

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_item_facet.dart';

/// XPFacet is a facet that tracks the Experience Points of a Player Character.
///
/// Earned Experience Points are Experience Points that the Player Character has
/// earned through play.
///
/// Level-Adjusted Experience Points are Experience Points that the Player
/// Character has received through level adjustments, and are independent of
/// earned Experience Points.
///
/// Total Experience Points are a combination of Earned Experience Points and
/// Level-Adjusted Experience Points.
class XPFacet extends AbstractItemFacet<CharID, int> {}
