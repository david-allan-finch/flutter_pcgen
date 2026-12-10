// Copyright (c) Thomas Parker, 2016.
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
// Translation of pcgen.cdom.formula.MonitorableVariableStore

import 'package:flutter_pcgen/src/formula/base/variable_id.dart';

// TODO: Translate VariableListener and full listener infrastructure.

/// A variable store that allows [VariableListener] objects to listen for
/// changes to variables. Backed by a simple map keyed by [VariableID].
class MonitorableVariableStore {
  final Map<VariableID<dynamic>, dynamic> _values = {};

  T? get<T>(VariableID<T> varID) => _values[varID] as T?;

  void put<T>(VariableID<T> varID, T value) {
    _values[varID] = value;
  }

  /// Copies all values from [other] into this store.
  void importFrom(MonitorableVariableStore other) {
    _values.addAll(other._values);
  }

  // TODO: implement listener infrastructure (DoubleKeyMapToList equivalent).
  void addVariableListener<T>(VariableID<T> varID, Object listener) {}
  void removeVariableListener<T>(VariableID<T> varID, Object listener) {}
}
