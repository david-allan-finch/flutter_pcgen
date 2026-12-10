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
// Translation of pcgen.cdom.facet.PlayerCharacterTrackingFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_storage_facet.dart';

/// This is a transition class, designed to allow things to be taken out of
/// PlayerCharacter while a transition is made to the new facet system.
class PlayerCharacterTrackingFacet extends AbstractStorageFacet<CharID> {
  /// Associates the given [pc] (PlayerCharacter, typed dynamic) with [id].
  void associatePlayerCharacter(CharID id, dynamic pc) {
    setCache(id, pc);
  }

  /// Returns the PlayerCharacter associated with [id], or null if none.
  dynamic getPC(CharID id) {
    return getCache(id);
  }

  @override
  void copyContents(CharID source, CharID copy) {
    // We explicitly ignore this, since the CharID identifies the PlayerCharacter.
  }
}
