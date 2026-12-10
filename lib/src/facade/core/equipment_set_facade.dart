// Copyright 2008 Connor Petty <cpmeister@users.sourceforge.net>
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
// Translation of pcgen.facade.core.EquipmentSetFacade

abstract interface class EquipmentSetFacade {
  bool isContainer(dynamic equipment);
  dynamic getEquippedItems();
  dynamic addEquipment(dynamic node, dynamic equipment, int quantity,
      [dynamic beforeNode]);
  dynamic removeEquipment(dynamic node, int quantity);
  void removeAllEquipment();
  List<dynamic> getNodes();
  int getQuantity(dynamic node);
  String getLocation(dynamic node);
  bool canEquip(dynamic node, dynamic equipment);
  dynamic getNameRef();
  void setName(String name);
  void addEquipmentTreeListener(dynamic listener);
  void removeEquipmentTreeListener(dynamic listener);
  String getPreferredLoc(dynamic equipment);
  String getLocationForEquip(dynamic equip);
}
