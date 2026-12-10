// Copyright 2008 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.core.display.DescriptionFormatting

/// Utilities for formatting description text, optionally wrapping PI content
/// in HTML bold/italic tags.
class DescriptionFormatting {
  DescriptionFormatting._();

  /// Wraps [desc] in `<b><i>…</i></b>` if the object's DESC_PI flag is set
  /// and [desc] is non-empty. Adds `<html>…</html>` wrapper when [useHeader]
  /// is true.
  static String piWrapDesc(dynamic cdo, String desc, bool useHeader) {
    final descPi = cdo.getSafeObject(CDOMObjectKey.getConstant('DESC_PI')) as bool? ?? false;
    if (descPi && desc.isNotEmpty) {
      final buf = StringBuffer();
      if (useHeader) buf.write('<html>');
      buf.write('<b><i>');
      buf.write(desc);
      buf.write('</i></b>');
      if (useHeader) buf.write('</html>');
      return buf.toString();
    }
    return desc;
  }
}
