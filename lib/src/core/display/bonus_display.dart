// Copyright 2014 (c) Tom Parker <thpr@users.sourceforge.net>
// derived from BonusManager
// Copyright 2009 (c) Tom Parker <thpr@users.sourceforge.net>
// Copyright 2001 (C) Bryan McRoberts <merton_monk@yahoo.com>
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
// Translation of pcgen.core.display.BonusDisplay

/// Utilities for building user-facing display strings for bonus entries.
class BonusDisplay {
  BonusDisplay._();

  /// Returns a display name for a TempBonusInfo (source + target).
  static String getBonusDisplayNameFromInfo(dynamic ti) {
    return getBonusDisplayName(ti.source, ti.target);
  }

  /// Returns a display name for a bonus based on its [sourceObj] and [targetObj].
  ///
  /// The target is shown as "PC" for a PlayerCharacter, the equipment name for
  /// Equipment, or "NONE" for anything else.
  static String getBonusDisplayName(Object sourceObj, Object targetObj) {
    final buf = StringBuffer()..write(sourceObj)..write(' [');

    final typeName = targetObj.runtimeType.toString();
    if (typeName.contains('PlayerCharacter')) {
      buf.write('PC');
    } else if (typeName.contains('Equipment')) {
      buf.write((targetObj as dynamic).getName());
    } else {
      buf.write('NONE');
    }

    buf.write(']');
    return buf.toString();
  }
}
