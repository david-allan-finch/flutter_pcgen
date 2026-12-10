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
// Translation of pcgen.facade.core.SpellBuilderFacade

abstract interface class SpellBuilderFacade {
  void setClass(dynamic classFacade);
  dynamic getClassRef();
  List<dynamic> getClasses();
  void setSpellLevel(int? spellLevel);
  dynamic getSpellLevelRef();
  List<int> getLevels();
  void setSpell(dynamic spell);
  dynamic getSpellRef();
  List<dynamic> getSpells();
  void setVariant(String variant);
  dynamic getVariantRef();
  List<String> getVariants();
  void setCasterLevel(int? casterLevel);
  dynamic getCasterLevelRef();
  List<int> getCasterLevels();
  void setSpellType(String spellType);
  dynamic getSpellTypeRef();
  List<String> getSpellTypes();
  List<dynamic> getSelectedMetamagicFeats();
  List<dynamic> getMetamagicFeats();
}
