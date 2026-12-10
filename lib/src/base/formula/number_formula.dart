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

// A Formula that represents a numeric constant.
class NumberFormula implements Formula {
  final num _value;

  const NumberFormula(this._value);

  @override
  num resolve(dynamic pc, String source) => _value;

  @override
  num resolveStatic() => _value;

  @override
  num resolveEquipment(dynamic equipment, bool primary, dynamic pc, String source) => _value;

  @override
  bool isStatic() => true;

  @override
  bool isValid() => true;

  @override
  String toString() => _value.toString();
}
