// Copyright 2006 Andrew Wilson <nuance@sourceforge.net>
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
// Translation of pcgen.core.chooser.ChoiceManagerList

import 'package:flutter_pcgen/src/core/chooser/choose_controller.dart';

/// Manages the choices available, selected, and application logic for a
/// CHOOSE token on a CDOMObject.
abstract interface class ChoiceManagerList<T> {
  void getChoices(dynamic pc, List<T> availableList, List<T> selectedList);

  List<T> doChooser(dynamic pc, List<T> availableList, List<T> selectedList,
      List<String> reservedList);

  List<T> doChooserRemove(dynamic pc, List<T> availableList,
      List<T> selectedList, List<String> reservedList);

  bool applyChoices(dynamic pc, List<T> selected);

  int getNumEffectiveChoices(
      List<T> selectedList, List<String> reservedList, dynamic pc);

  bool conditionallyApply(dynamic pc, T item);

  void restoreChoice(dynamic pc, dynamic owner, String choice);

  void setController(ChooseController<T> cc);

  int getPreChooserChoices();

  int getChoicesPerUnitCost();

  void removeChoice(dynamic pc, dynamic owner, T selection);

  void applyChoice(dynamic pc, dynamic owner, T selection);

  T decodeChoice(String choice);

  String encodeChoice(T obj);
}
