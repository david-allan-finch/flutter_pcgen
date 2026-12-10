// Missing License Header, Copyright 2016 (C) Andrew Maitland <amaitland@users.sourceforge.net>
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
// Translation of pcgen.core.chooser.UserInputManager

import 'package:flutter_pcgen/src/core/chooser/cdom_choice_manager.dart';

/// A [CDOMChoiceManager] that prompts the user for free-text input rather
/// than selecting from a pre-defined list.
class UserInputManager extends CDOMChoiceManager<String> {
  UserInputManager(dynamic owner, dynamic chooseType, int cost)
      : super(owner, chooseType, null, cost);

  @override
  List<String> doChooser(dynamic pc, List<String> availableList,
      List<String> selectedList, List<String> reservedList) {
    // TODO: show a text-input chooser dialog
    return List<String>.from(selectedList);
  }
}
