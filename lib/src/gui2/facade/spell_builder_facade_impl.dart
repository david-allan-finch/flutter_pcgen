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
// Translation of pcgen.gui2.facade.SpellBuilderFacadeImpl

import 'package:flutter/foundation.dart';
import 'package:flutter_pcgen/src/facade/core/spell_builder_facade.dart';
import 'package:flutter_pcgen/src/facade/util/list_facade.dart';

/// Implementation of SpellBuilderFacade — builds and adds spells to spell books/lists.
class SpellBuilderFacadeImpl extends ChangeNotifier implements SpellBuilderFacade {
  final dynamic _character;
  final List<Map<String, dynamic>> _availableSpells = [];
  Map<String, dynamic>? _selectedSpell;
  String? _selectedClass;
  String? _selectedSpellBook;
  int _selectedLevel = 0;
  final List<String> _metaMagicFeats = [];
  final List<String> _selectedMetaMagic = [];

  SpellBuilderFacadeImpl(this._character);

  @override
  ListFacade<Object> getAvailableSpells() => _SimpleListFacade(_availableSpells);

  @override
  Object? getSelectedSpell() => _selectedSpell;

  @override
  void setSelectedSpell(Object? spell) {
    _selectedSpell = spell as Map<String, dynamic>?;
    notifyListeners();
  }

  @override
  String? getSelectedClass() => _selectedClass;

  @override
  void setSelectedClass(String? charClass) {
    _selectedClass = charClass;
    notifyListeners();
  }

  @override
  String? getSelectedSpellBook() => _selectedSpellBook;

  @override
  void setSelectedSpellBook(String? spellBook) {
    _selectedSpellBook = spellBook;
    notifyListeners();
  }

  @override
  int getSelectedLevel() => _selectedLevel;

  @override
  void setSelectedLevel(int level) {
    _selectedLevel = level;
    notifyListeners();
  }

  @override
  ListFacade<Object> getMetaMagicFeats() => _SimpleListFacade(_metaMagicFeats);

  @override
  List<String> getSelectedMetaMagic() => List.unmodifiable(_selectedMetaMagic);

  @override
  void addMetaMagic(String feat) {
    if (!_selectedMetaMagic.contains(feat)) {
      _selectedMetaMagic.add(feat);
      notifyListeners();
    }
  }

  @override
  void removeMetaMagic(String feat) {
    if (_selectedMetaMagic.remove(feat)) notifyListeners();
  }

  @override
  bool canAddSpell() => _selectedSpell != null && _selectedClass != null;

  @override
  void addSpell() {
    if (!canAddSpell()) return;
    // In a real implementation, this would add the spell to the character's spell list
    notifyListeners();
  }
}

class _SimpleListFacade<T> implements ListFacade<Object> {
  final List<T> _list;
  _SimpleListFacade(this._list);

  @override
  Object getElementAt(int index) => _list[index] as Object;

  @override
  int getSize() => _list.length;
}
