// Copyright 2008-18 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.cdom.list.CompanionList

import 'package:flutter_pcgen/src/cdom/base/category.dart';
import 'package:flutter_pcgen/src/cdom/base/cdom_list_object.dart';
import 'package:flutter_pcgen/src/core/character/companion_mod.dart';
import 'package:flutter_pcgen/src/core/race.dart';

/// A companion list (Familiar, Animal Companion, Special Mount, ...): Java's
/// CDOMListObject<Race> that is also the Category of its CompanionMods.
/// FP-63: finished (it did not compile; nothing used it). Equal by key, case
/// ignored, as Java's reference lookup.
class CompanionList extends CDOMListObject<Race> implements Category<CompanionMod> {
  @override
  Type getListClass() => Race;

  @override
  bool isType(String type) => false;

  @override
  Category<CompanionMod>? getParentCategory() => null;

  @override
  String getName() => getKeyName();

  @override
  Type getReferenceClass() => CompanionMod;

  @override
  CompanionMod newInstance() => CompanionMod()..setCDOMCategory(this);

  @override
  bool isMember(CompanionMod item) {
    // Java: this.equals(item.getCDOMCategory()). The port's loader keeps
    // the list name on the mod (CompanionMod.modCategoryKey), so that too.
    final cat = item.getCDOMCategory();
    if (cat != null) return this == cat;
    return (item.getCompanionList() ?? '').toLowerCase() == getKeyName().toLowerCase();
  }

  @override
  String getPersistentFormat() => 'COMPANIONLIST=${getKeyName()}';

  @override
  String getReferenceDescription() => 'CompanionMod of TYPE ${getKeyName()}';

  @override
  int get hashCode => getKeyName().toLowerCase().hashCode;

  @override
  bool operator ==(Object o) =>
      o is CompanionList && getKeyName().toLowerCase() == o.getKeyName().toLowerCase();
}
