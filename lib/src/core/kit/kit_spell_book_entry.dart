// Copyright 2005 (C) Aaron Divinsky <boomer70@yahoo.com>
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
// Translation of pcgen.core.kit.KitSpellBookEntry

/// A single spell entry within a kit spell book, including its book name,
/// spell, optional feat modifiers, and copy count.
class KitSpellBookEntry {
  final String? bookName;
  final dynamic spell;
  final int copies;
  final List<dynamic> modifiers;

  dynamic _pcClass;

  KitSpellBookEntry(this.bookName, this.spell, List<dynamic>? mods, this.copies)
      : modifiers = List.unmodifiable(mods ?? const []);

  String? getBookName() => bookName;
  dynamic getSpell() => spell;
  int getCopies() => copies;
  List<dynamic> getModifiers() => modifiers;

  void setPCClass(dynamic cls) => _pcClass = cls;
  dynamic getPCClass() => _pcClass;

  @override
  String toString() => spell.getDisplayName();
}
