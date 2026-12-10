// Copyright James Dempsey, 2012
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
// Translation of pcgen.facade.core.ChooserFacade

enum ChooserTreeViewType { typeName, nameOnly, prerequisiteTree }

abstract interface class ChooserFacade {
  List<dynamic> getAvailableList();
  List<dynamic> getSelectedList();
  void addSelected(dynamic item);
  void removeSelected(dynamic item);
  void commit();
  void rollback();
  String getName();
  String getAvailableTableTypeNameTitle();
  String getAvailableTableTitle();
  String getSelectedTableTitle();
  String getAddButtonName();
  String getRemoveButtonName();
  String getSelectionCountName();
  List<String> getBranchNames(dynamic item);
  bool isRequireCompleteSelection();
  bool isPreferRadioSelection();
  bool isUserInput();
  bool isInfoAvailable();
  dynamic getRemainingSelections();
  ChooserTreeViewType getDefaultView();
  dynamic getInfoFactory();
}
