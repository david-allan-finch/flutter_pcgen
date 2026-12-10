// Copyright (c) Thomas Parker, 2016-9.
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
// Translation of pcgen.cdom.formula.VariableWrapper

import 'package:flutter_pcgen/src/cdom/formula/monitorable_variable_store.dart';
import 'package:flutter_pcgen/src/cdom/formula/variable_change_event.dart';
import 'package:flutter_pcgen/src/cdom/formula/variable_listener.dart';

/// A read-only wrapper around a variable backed by a SolverManager.
/// Notifies listeners when the variable changes.
class VariableWrapper<T> implements VariableListener<T> {
  final dynamic _manager;
  final dynamic _varID;
  final MonitorableVariableStore _varStore;
  final List<void Function(T oldVal, T newVal)> _referenceListeners = [];

  VariableWrapper._(this._manager, this._varStore, this._varID);

  static VariableWrapper<T> construct<T>(
      dynamic manager, MonitorableVariableStore varStore, dynamic varID) {
    final w = VariableWrapper<T>._(manager, varStore, varID);
    varStore.addVariableListener(varID, w);
    return w;
  }

  T get() {
    final value = _varStore.get(_varID) as T?;
    if (value == null) {
      return _manager.getDefaultValue(_varID.getFormatManager()) as T;
    }
    return value;
  }

  @override
  void variableChanged(VariableChangeEvent<T> event) {
    for (final l in _referenceListeners) {
      l(event.oldValue, event.newValue);
    }
  }

  void addReferenceListener(void Function(T oldVal, T newVal) listener) {
    _referenceListeners.add(listener);
  }

  void removeReferenceListener(void Function(T oldVal, T newVal) listener) {
    _referenceListeners.remove(listener);
  }

  void disconnect() {
    _varStore.removeVariableListener(_varID, this);
  }

  dynamic getVariableID() => _varID;
}
