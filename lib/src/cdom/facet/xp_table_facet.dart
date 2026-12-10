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
// Translation of pcgen.cdom.facet.XPTableFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/core/level_info.dart';
import 'package:flutter_pcgen/src/core/xp_table.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_item_facet.dart';

/// Tracks the [XPTable] assigned to a Player Character, providing level info
/// lookups.
class XPTableFacet extends AbstractItemFacet<CharID, XPTable> {
  /// Returns the [LevelInfo] for [level], or null if not available.
  LevelInfo? getLevelInfo(CharID id, int level) {
    if (level < 1) return null;
    final table = get(id);
    if (table == null) return null;
    return table.getLevelInfo(level.toString()) ?? table.getLevelInfo('LEVEL');
  }
}
