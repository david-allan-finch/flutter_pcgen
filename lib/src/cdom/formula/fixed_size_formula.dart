// Copyright 2007, 2008 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.cdom.formula.FixedSizeFormula

import 'package:flutter_pcgen/src/cdom/reference/cdom_single_ref.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/integer_key.dart';

/// A Formula that always resolves to the SIZEORDER of a fixed SizeAdjustment.
class FixedSizeFormula {
  final CDOMSingleRef<dynamic> size;

  FixedSizeFormula(this.size);

  bool get isStatic => true;
  bool get isValid => true;

  int resolveStatic() {
    return size.get().getInt(IntegerKey.getConstant('SIZEORDER')) as int? ?? 0;
  }

  int resolve(dynamic pc, String source) => resolveStatic();

  @override
  String toString() => size.getLSTformat(false);

  @override
  bool operator ==(Object other) =>
      other is FixedSizeFormula && size == other.size;

  @override
  int get hashCode => size.hashCode;
}
