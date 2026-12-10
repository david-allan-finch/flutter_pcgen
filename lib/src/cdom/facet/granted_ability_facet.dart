// Copyright (c) Thomas Parker, 2010.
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
// Translation of pcgen.cdom.facet.GrantedAbilityFacet

import 'package:flutter_pcgen/src/cdom/base/category.dart';
import 'package:flutter_pcgen/src/cdom/content/cn_ability.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/nature.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/helper/cn_ability_selection.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/util/enumeration/view.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_cnas_enforcing_facet.dart';

/// Tracks all granted [CNAbilitySelection] objects for a Player Character.
class GrantedAbilityFacet extends AbstractCNASEnforcingFacet {
  // init() would register with OutputDB — omitted (output layer not yet translated).

  bool hasAbilityVisibleTo(CharID id, Category<Ability> cat, View view) {
    final list = getList(id);
    if (list == null) return false;
    for (final array in list) {
      final cna = array[0].cnas.getCNAbility();
      if (cna.getAbilityCategory() == cat &&
          (cna.getAbility().getSafeObject(CDOMObjectKey.getConstant<dynamic>('VISIBILITY'))
                  as dynamic)
              .isVisibleTo(view)) {
        return true;
      }
    }
    return false;
  }

  List<CNAbility> getPoolAbilities(CharID id, Category<Ability> cat,
      [Nature? n]) {
    final list = getList(id);
    if (list == null) return const [];
    return [
      for (final array in list)
        if (array[0].cnas.getCNAbility().getAbilityCategory() == cat &&
            (n == null || array[0].cnas.getCNAbility().getNature() == n))
          array[0].cnas.getCNAbility()
    ];
  }

  List<CNAbility> getCNAbilitiesByCategory(CharID id, Category<Ability> cat,
      [Nature? n]) {
    final list = getList(id);
    if (list == null) return const [];
    return [
      for (final array in list)
        if (array[0].cnas.getCNAbility().getAbilityCategory().getParentCategory() == cat &&
            (n == null || array[0].cnas.getCNAbility().getNature() == n))
          array[0].cnas.getCNAbility()
    ];
  }

  List<CNAbility> getCNAbilities(CharID id) {
    final list = getList(id);
    if (list == null) return const [];
    return [for (final array in list) array[0].cnas.getCNAbility()];
  }

  List<CNAbility> getCNAbilitiesForAbility(CharID id, Ability ability) {
    final list = getList(id);
    if (list == null) return const [];
    final cat = ability.getCDOMCategory();
    final result = <CNAbility>{};
    for (final array in list) {
      final cna = array[0].cnas.getCNAbility();
      if (cna.getAbilityCategory().getParentCategory() == cat &&
          cna.getAbilityKey() == ability.getKeyName()) {
        result.add(cna);
      }
    }
    return result.toList();
  }

  bool hasAbilityKeyed(CharID id, Category<Ability> cat, String aKey) {
    final list = getList(id);
    if (list == null) return false;
    for (final array in list) {
      final cna = array[0].cnas.getCNAbility();
      if (cna.getAbilityCategory().getParentCategory() == cat &&
          cna.getAbilityKey() == aKey) {
        return true;
      }
    }
    return false;
  }

  bool hasAbilityInPool(CharID id, AbilityCategory cat) {
    final list = getList(id);
    if (list == null) return false;
    return list
        .any((array) => array[0].cnas.getCNAbility().getAbilityCategory() == cat);
  }
}
