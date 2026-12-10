// Copyright 2016-18 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.cdom.formula.AssociationUtilities

/// Utility methods for processing formula associations (e.g. PRIORITY=x).
class AssociationUtilities {
  AssociationUtilities._();

  /// Parses a PRIORITY=<n> association string and returns the integer value.
  static int processUserPriority(String assocInstructions) {
    final eqIdx = assocInstructions.indexOf('=');
    final name = assocInstructions.substring(0, eqIdx);
    final value = assocInstructions.substring(eqIdx + 1);
    if (name.toUpperCase() == 'PRIORITY') {
      final n = int.tryParse(value);
      if (n == null) {
        throw ArgumentError('Priority must be an integer: $value');
      }
      if (n < 0) {
        throw ArgumentError('Priority must be >= 0. $n is not positive');
      }
      return n;
    }
    throw ArgumentError('Association $name not recognized');
  }

  /// Converts a user priority integer back to its string form.
  static String unprocessUserPriority(int userPriority) => 'PRIORITY=$userPriority';
}
