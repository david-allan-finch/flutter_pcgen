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
// Translation of pcgen.core.display.VisionDisplay

/// Utilities for formatting a character's vision list for display.
class VisionDisplay {
  VisionDisplay._();

  /// Returns a semicolon-separated string of vision entries from a CDOMObject's
  /// VISIONLIST modified list, resolved against [aPC].
  static String getVisionFromObject(dynamic aPC, dynamic cdo) {
    if (aPC == null) return '';
    final mods = cdo.getListMods('VISIONLIST') as Iterable? ?? const [];
    final parts = <String>[];
    for (final ref in mods) {
      for (final vision in ref.getContainedObjects() as Iterable) {
        parts.add(vision.toStringForPC(aPC) as String);
      }
    }
    return parts.join(';');
  }

  /// Returns a comma-separated string of vision entries from the character's
  /// resolved vision list via [CharacterDisplay].
  static String getVisionFromDisplay(dynamic display) {
    final visions = display.getVisionList() as Iterable? ?? const [];
    return visions.map((v) => v.toString()).join(', ');
  }
}
