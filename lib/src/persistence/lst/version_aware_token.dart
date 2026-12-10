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
// Translation of pcgen.persistence.lst.VersionAwareToken

/// Abstract base for LST tokens that need to validate a PCGen version number.
abstract class VersionAwareToken {
  String getTokenName();

  /// Returns true if [version] is a valid PCGen version string (e.g. "6.0.2").
  /// Logs an error and returns false if the version has fewer than 3 numeric parts.
  bool validateVersionNumber(String version) {
    final tokens = version.split(RegExp(r'[ .\-]'));
    if (tokens.length < 3) {
      // TODO: log LST_ERROR
      return false;
    }
    for (int i = 0; i < 3; i++) {
      final part = tokens[i];
      if (int.tryParse(part) == null) {
        if (i == 2 && part.startsWith('RC')) {
          // Release candidate suffix — ignore
          continue;
        }
        // TODO: log LST_ERROR
        return false;
      }
    }
    return true;
  }
}
