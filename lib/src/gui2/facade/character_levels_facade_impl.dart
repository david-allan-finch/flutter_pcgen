// Copyright 2010 (C) James Dempsey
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
// Translation of pcgen.gui2.facade.CharacterLevelsFacadeImpl

import 'package:flutter/foundation.dart';
import 'package:flutter_pcgen/src/facade/core/character_levels_facade.dart';
import 'package:flutter_pcgen/src/facade/core/character_level_facade.dart';
import 'package:flutter_pcgen/src/facade/util/list_facade.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_level_facade_impl.dart';

/// Implementation of CharacterLevelsFacade managing the character's level progression.
class CharacterLevelsFacadeImpl extends ChangeNotifier
    implements CharacterLevelsFacade {
  final dynamic _character;
  final List<CharacterLevelFacadeImpl> _levels = [];

  CharacterLevelsFacadeImpl(this._character) {
    _loadLevels();
  }

  void _loadLevels() {
    _levels.clear();
    if (_character == null) return;
    if (_character is Map) {
      final classLevels = _character['classLevels'];
      if (classLevels is List) {
        for (final lvl in classLevels) {
          _levels.add(CharacterLevelFacadeImpl(lvl));
        }
      }
    }
    notifyListeners();
  }

  @override
  ListFacade<CharacterLevelFacade> getLevels() => _LevelListFacade(_levels);

  @override
  int getSize() => _levels.length;

  @override
  CharacterLevelFacade? getElementAt(int index) {
    if (index < 0 || index >= _levels.length) return null;
    return _levels[index];
  }

  @override
  int getTotalHitDice() {
    if (_character is Map) {
      return (_character['totalHD'] as num?)?.toInt() ?? _levels.length;
    }
    return _levels.length;
  }

  @override
  int getHPRolled(CharacterLevelFacade level) {
    final impl = level as CharacterLevelFacadeImpl;
    return (impl.levelData?['hpRolled'] as num?)?.toInt() ?? 0;
  }

  @override
  void setHPRolled(CharacterLevelFacade level, int hp) {
    final impl = level as CharacterLevelFacadeImpl;
    final data = impl.levelData;
    if (data is Map) data['hpRolled'] = hp;
    notifyListeners();
  }

  int getSkillPointsRemaining(int index) {
    if (index < 0 || index >= _levels.length) return 0;
    // FP-84: the reader's key is skillsRemaining.
    final d = _levels[index].levelData;
    return ((d?['skillsRemaining'] ?? d?['skillPointsRemaining']) as num?)?.toInt() ?? 0;
  }

  int getSkillPointsGained(int index) {
    if (index < 0 || index >= _levels.length) return 0;
    final d = _levels[index].levelData;
    return ((d?['skillsGained'] ?? d?['skillPointsGained']) as num?)?.toInt() ?? 0;
  }

  void reload() => _loadLevels();

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _LevelListFacade implements ListFacade<CharacterLevelFacade> {
  final List<CharacterLevelFacadeImpl> _list;
  _LevelListFacade(this._list);

  @override
  CharacterLevelFacade getElementAt(int index) => _list[index];

  @override
  int getSize() => _list.length;

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}
