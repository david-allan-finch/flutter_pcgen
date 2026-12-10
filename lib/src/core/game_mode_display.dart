// Copyright 2001 (C) Greg Bingleman <byngl@hotmail.com>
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
// Translation of pcgen.core.GameModeDisplay

import 'package:flutter_pcgen/src/core/game_mode.dart';

// Wraps a GameMode for display/comparison in mode selection lists.
final class GameModeDisplay implements Comparable<Object> {
  final GameMode gameMode;

  GameModeDisplay(this.gameMode);

  GameMode getGameMode() => gameMode;

  @override
  String toString() => gameMode.getDisplayName();

  @override
  int compareTo(Object obj) {
    if (obj is GameModeDisplay) {
      final iOrder = obj.gameMode.getDisplayOrder();
      if (iOrder < gameMode.getDisplayOrder()) return 1;
      if (iOrder > gameMode.getDisplayOrder()) return -1;
      return gameMode
          .getDisplayName()
          .toLowerCase()
          .compareTo(obj.gameMode.getDisplayName().toLowerCase());
    }
    return 1;
  }
}
