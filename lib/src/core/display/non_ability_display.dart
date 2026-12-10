// Copyright 2012 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.core.display.NonAbilityDisplay

/// Utilities for determining whether a stat is treated as a non-ability
/// for a given CDOMObject.
class NonAbilityDisplay {
  NonAbilityDisplay._();

  /// Returns true if [stat] is locked as a non-ability in [po].
  ///
  /// An explicit unlock (NONSTAT_TO_STAT_STATS) always overrides a lock
  /// (NONSTAT_STATS).
  static bool isNonAbilityForObject(dynamic stat, dynamic po) {
    if (po == null) return false;

    // An unlock overrides a lock — check it first.
    final unlocked = po.getSafeListFor('NONSTAT_TO_STAT_STATS') as List? ?? [];
    if (unlocked.any((v) => v.get() == stat)) return false;

    final locked = po.getSafeListFor('NONSTAT_STATS') as List? ?? [];
    return locked.any((v) => v.get() == stat);
  }
}
