// Copyright (c) Thomas Parker, 2013.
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
// Translation of pcgen.cdom.facet.AutoLanguageGrantedFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/core/language.dart';
import 'package:flutter_pcgen/src/cdom/facet/auto_language_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_sourced_list_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/language_facet.dart';

/// Tracks Languages that have passed their AUTO:LANG prerequisites and are
/// actively granted to the Player Character.
class AutoLanguageGrantedFacet
    extends AbstractSourcedListFacet<CharID, Language> {
  late AutoLanguageFacet autoLanguageFacet;
  late LanguageFacet languageFacet;

  /// Syncs this facet with the currently qualified AUTO:LANG languages.
  /// Returns true if any additions or removals occurred.
  bool update(CharID id) {
    final current = getSet(id);
    final qualified = autoLanguageFacet.getAutoLanguage(id);
    final toRemove = current.toList()
      ..removeWhere(qualified.contains);
    final toAdd = qualified.toList()
      ..removeWhere(current.contains);
    for (final lang in toRemove) {
      remove(id, lang, autoLanguageFacet);
    }
    for (final lang in toAdd) {
      add(id, lang, autoLanguageFacet);
    }
    return toRemove.isNotEmpty || toAdd.isNotEmpty;
  }

  void init() {
    addDataFacetChangeListener(languageFacet);
  }
}
