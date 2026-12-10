// Copyright 2010 Connor Petty <cpmeister@users.sourceforge.net>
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
// Translation of pcgen.facade.core.CharacterLevelsFacade

import 'package:flutter_pcgen/src/facade/core/character_level_facade.dart';

abstract interface class CharacterLevelsFacade {
  bool investSkillPoints(CharacterLevelFacade level, dynamic skill, int points);
  dynamic getClassTaken(CharacterLevelFacade level);
  dynamic getSkillCost(CharacterLevelFacade level, dynamic skill);
  int getGainedSkillPoints(CharacterLevelFacade level);
  void setGainedSkillPoints(CharacterLevelFacade level, int points);
  int getSpentSkillPoints(CharacterLevelFacade level);
  int getRemainingSkillPoints(CharacterLevelFacade level);
  int getHPGained(CharacterLevelFacade level);
  int getHPRolled(CharacterLevelFacade level);
  void setHPRolled(CharacterLevelFacade level, int hp);
  double getSkillRanks(CharacterLevelFacade level, dynamic skill);
  dynamic getSkillBreakdown(CharacterLevelFacade level, dynamic skill);
  double getMaxRanks(CharacterLevelFacade level, dynamic cost, bool isClassForMaxRanks);
  bool isClassSkillForMaxRanks(CharacterLevelFacade level, dynamic skill);
  void addClassListener(dynamic listener);
  void addHitPointListener(dynamic listener);
  void removeHitPointListener(dynamic listener);
  void addSkillBonusListener(dynamic listener);
  void removeSkillBonusListener(dynamic listener);
}
