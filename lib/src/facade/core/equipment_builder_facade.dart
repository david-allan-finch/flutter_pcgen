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
// Translation of pcgen.facade.core.EquipmentBuilderFacade

enum EquipmentHead { primary, secondary }

abstract interface class EquipmentBuilderFacade {
  bool addModToEquipment(dynamic modifier, EquipmentHead head);
  bool removeModFromEquipment(dynamic modifier, EquipmentHead head);
  bool setName(String name);
  bool setSProp(String sprop);
  bool setCost(String newCost);
  bool setWeight(String newWeight);
  bool setDamage(String newValue);
  List<dynamic> getAvailList(EquipmentHead head);
  List<dynamic> getSelectedList(EquipmentHead head);
  dynamic getEquipment();
  bool isResizable();
  void setSize(dynamic newSize);
  dynamic getSizeRef();
  Set<EquipmentHead> getEquipmentHeads();
  String getBaseItemName();
  bool isWeapon();
  String getDamage();
}
