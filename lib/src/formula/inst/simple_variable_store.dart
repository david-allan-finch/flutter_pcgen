// Copyright 2014 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.base.formula.inst.SimpleVariableStore

import 'package:flutter_pcgen/src/formula/base/variable_id.dart';
import 'package:flutter_pcgen/src/formula/base/writeable_variable_store.dart';

class SimpleVariableStore implements WriteableVariableStore {
  final Map<VariableID<dynamic>, dynamic> _store = {};

  @override
  T? get<T>(VariableID<T> varID) => _store[varID] as T?;

  @override
  bool containsVariable(VariableID<dynamic> varID) => _store.containsKey(varID);

  @override
  Iterable<VariableID<dynamic>> getVariables() => _store.keys;

  @override
  void put<T>(VariableID<T> varID, T value) => _store[varID] = value;
}
