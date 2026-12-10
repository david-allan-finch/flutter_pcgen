// Copyright (c) Thomas Parker, 2012.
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
// Translation of pcgen.cdom.facet.ConditionallyGrantedKnownSpellFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/facet/conditionally_known_spell_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/known_spell_facet.dart';

/// Promotes qualified known spells from the conditional facet into the active
/// [KnownSpellFacet].
class ConditionallyGrantedKnownSpellFacet {
  late ConditionallyKnownSpellFacet conditionallyKnownSpellFacet;
  late KnownSpellFacet knownSpellFacet;

  void update(CharID id) {
    for (final as_ in conditionallyKnownSpellFacet.getQualifiedSet(id)) {
      final sources = conditionallyKnownSpellFacet.getSources(id, as_);
      for (final source in sources) {
        knownSpellFacet.add(
            id, as_.getSpelllist(), as_.getLevel(), as_.getSpell(), source);
      }
    }
  }
}
