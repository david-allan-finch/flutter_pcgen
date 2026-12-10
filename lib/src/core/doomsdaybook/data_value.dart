// Copyright 2003 (C) Devon Jones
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
// Translation of pcgen.core.doomsdaybook.DataValue

import 'package:flutter_pcgen/src/core/doomsdaybook/data_sub_value.dart';

/// A value produced by a DataElement, optionally with a linked list of sub-values.
class DataValue {
  final String value;
  DataSubValue? subValue;

  DataValue(this.value, [this.subValue]);

  /// Returns the main string value.
  String getValue() => value;

  /// Returns the sub-value linked list, or null if none.
  DataSubValue? getSubValue() => subValue;

  /// Sets the sub-value linked list.
  void setSubValue(DataSubValue? sv) {
    subValue = sv;
  }

  @override
  String toString() => value;
}
