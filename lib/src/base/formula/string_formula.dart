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
// Based on PCGen (pcgen.org)

import 'package:flutter_pcgen/src/base/formula/formula.dart';

// A Formula backed by a String expression.
class StringFormula implements Formula {
  final String _expression;

  const StringFormula(this._expression);

  @override
  num resolve(dynamic pc, String source) {
    // Attempt to parse as number first
    final n = num.tryParse(_expression);
    if (n != null) return n;
    // Non-static: would need full formula evaluation engine
    throw StateError('Cannot resolve non-static formula without PC: $_expression');
  }

  @override
  num resolveStatic() {
    final n = num.tryParse(_expression);
    if (n != null) return n;
    throw StateError('Formula is not static: $_expression');
  }

  @override
  num resolveEquipment(dynamic equipment, bool primary, dynamic pc, String source) {
    return resolve(pc, source);
  }

  @override
  bool isStatic() => num.tryParse(_expression) != null;

  @override
  bool isValid() => _expression.isNotEmpty;

  @override
  String toString() => _expression;
}
