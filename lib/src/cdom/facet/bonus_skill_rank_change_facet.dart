// Copyright (c) Thomas Parker, 2014.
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
// Translation of pcgen.cdom.facet.BonusSkillRankChangeFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/core/skill.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_storage_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/bonus_checking_facet.dart';

/// Tracks SKILLRANK bonus changes and fires [SkillRankChangeEvent]s.
class BonusSkillRankChangeFacet extends AbstractStorageFacet<CharID> {
  final _support = SkillRankChangeSupport();
  late BonusCheckingFacet bonusCheckingFacet;

  /// Checks current SKILLRANK bonuses against cached values; fires on change.
  void reset(CharID id, Iterable<Skill> allSkills) {
    final map = _getConstructingInfo(id);
    for (final s in allSkills) {
      double newValue =
          bonusCheckingFacet.getBonus(id, 'SKILLRANK', s.getKeyName());
      for (final singleType in s.getTrueTypeList(false)) {
        newValue +=
            bonusCheckingFacet.getBonus(id, 'SKILLRANK', 'TYPE.$singleType');
      }
      final oldValue = map[s];
      if (oldValue == null || newValue != oldValue) {
        map[s] = newValue;
        _support.fireSkillRankChange(id, s, oldValue, newValue);
      }
    }
  }

  double getRank(CharID id, Skill skill) {
    return _getInfo(id)?[skill] ?? 0.0;
  }

  @override
  void copyContents(CharID source, CharID copy) {
    final map = _getInfo(source);
    if (map != null) {
      _getConstructingInfo(copy).addAll(map);
    }
  }

  void addSkillRankChangeListener(SkillRankChangeListener listener) {
    _support.addSkillRankChangeListener(listener);
  }

  void removeSkillRankChangeListener(SkillRankChangeListener listener) {
    _support.removeSkillRankChangeListener(listener);
  }

  Map<Skill, double>? _getInfo(CharID id) =>
      getCache(id) as Map<Skill, double>?;

  Map<Skill, double> _getConstructingInfo(CharID id) {
    var map = _getInfo(id);
    if (map == null) {
      map = {};
      setCache(id, map);
    }
    return map;
  }
}

typedef SkillRankChangeListener = void Function(SkillRankChangeEvent srce);

class SkillRankChangeEvent {
  final CharID charID;
  final Skill skill;
  final double? oldVal;
  final double newVal;

  const SkillRankChangeEvent(this.charID, this.skill, this.oldVal, this.newVal);
}

class SkillRankChangeSupport {
  final List<SkillRankChangeListener> _listeners = [];

  void addSkillRankChangeListener(SkillRankChangeListener listener) {
    _listeners.add(listener);
  }

  void removeSkillRankChangeListener(SkillRankChangeListener listener) {
    _listeners.remove(listener);
  }

  void fireSkillRankChange(
      CharID id, Skill skill, double? oldValue, double newValue) {
    final event = SkillRankChangeEvent(id, skill, oldValue, newValue);
    for (final target in _listeners) {
      target(event);
    }
  }
}
