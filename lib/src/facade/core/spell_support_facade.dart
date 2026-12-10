// Copyright 2011 Connor Petty <cpmeister@users.sourceforge.net>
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
// Translation of pcgen.facade.core.SpellSupportFacade

abstract interface class SpellSupportFacade {
  List<dynamic> getAvailableSpellNodes();
  List<dynamic> getAllKnownSpellNodes();
  List<dynamic> getKnownSpellNodes();
  List<dynamic> getPreparedSpellNodes();
  List<dynamic> getBookSpellNodes();
  void addKnownSpell(dynamic spell);
  void removeKnownSpell(dynamic spell);
  void addPreparedSpell(dynamic spell, String spellList, bool useMetamagic);
  void removePreparedSpell(dynamic spell, String spellList);
  void addSpellList(String spellList);
  void removeSpellList(String spellList);
  void addToSpellBook(dynamic node, String spellBook);
  void removeFromSpellBook(dynamic node, String spellBook);
  String getClassInfo(dynamic spellcaster);
  void refreshAvailableKnownSpells();
  bool isAutoSpells();
  void setAutoSpells(bool autoSpells);
  bool isUseHigherKnownSlots();
  void setUseHigherKnownSlots(bool useHigher);
}
