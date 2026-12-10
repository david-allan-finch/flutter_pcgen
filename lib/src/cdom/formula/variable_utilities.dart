// Copyright (c) Thomas Parker, 2018-9.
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
// Translation of pcgen.cdom.formula.VariableUtilities

import 'package:flutter_pcgen/src/formula/base/variable_id.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';

// TODO: Wire LoadContextFacet + ScopeFacet once those are translated.
// Until then, this stub throws to flag unimplemented paths.

/// Utility class for variable lookups in the new formula system.
abstract final class VariableUtilities {
  /// Returns the [VariableID] for a global variable named [variableName]
  /// on the PC identified by [id].
  static VariableID<T> getGlobalVariableID<T>(CharID id, String variableName) {
    throw UnimplementedError(
        'VariableUtilities.getGlobalVariableID requires LoadContextFacet/ScopeFacet');
  }
}
