// Copyright 2013 (C) James Dempsey <jdempsey@users.sourceforge.net>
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
// Translation of pcgen.cdom.base.CategorizedAbilitySelectionChooseInformation

import 'package:flutter_pcgen/src/cdom/choiceset/collection_to_ability_selection.dart';
import 'package:flutter_pcgen/src/cdom/content/ability_selection.dart';
import 'package:flutter_pcgen/src/cdom/base/basic_choose_information.dart';

// CategorizedAbilitySelectionChooseInformation extends BasicChooseInformation
// to add awareness of an AbilityCategory for ability selection choices.
class CategorizedAbilitySelectionChooseInformation
    extends BasicChooseInformation<AbilitySelection> {
  final CollectionToAbilitySelection _casChoiceSet;

  CategorizedAbilitySelectionChooseInformation(
      String name, CollectionToAbilitySelection choice)
      : _casChoiceSet = choice,
        super(name, choice as dynamic, choice.getCategory().getPersistentFormat());

  dynamic getCategory() => _casChoiceSet.getCategory();
}
