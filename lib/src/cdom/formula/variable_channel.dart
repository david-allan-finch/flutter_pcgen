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
// Translation of pcgen.cdom.formula.VariableChannel

import 'package:flutter_pcgen/src/cdom/formula/monitorable_variable_store.dart';
import 'package:flutter_pcgen/src/cdom/formula/variable_change_event.dart';
import 'package:flutter_pcgen/src/cdom/formula/variable_listener.dart';

/// A Channel providing read/write access to a variable backed by a SolverManager.
/// Notifies listeners when the variable changes.
class VariableChannel<T> {
  final dynamic _manager;
  final dynamic _varID;
  final MonitorableVariableStore _varStore;
  final List<void Function(T oldVal, T newVal)> _referenceListeners = [];
  List<bool Function(T, T)>? _vetoList;

  VariableChannel._(this._manager, this._varStore, this._varID);

  static VariableChannel<T> construct<T>(
      dynamic manager, MonitorableVariableStore varStore, dynamic varID) {
    final ch = VariableChannel<T>._(manager, varStore, varID);
    varStore.addVariableListener(varID, _VariableListenerImpl(ch));
    return ch;
  }

  T get() {
    final value = _varStore.get(_varID) as T?;
    if (value == null) {
      return _manager.getDefaultValue(_varID.getFormatManager()) as T;
    }
    return value;
  }

  void set(T object) {
    if (_vetoList != null) {
      final current = get();
      for (final veto in _vetoList!) {
        if (!veto(current, object)) return;
      }
    }
    _varStore.put(_varID, object);
  }

  void addReferenceListener(void Function(T oldVal, T newVal) listener) {
    _referenceListeners.add(listener);
  }

  void removeReferenceListener(void Function(T oldVal, T newVal) listener) {
    _referenceListeners.remove(listener);
  }

  void addVetoListener(bool Function(T oldVal, T newVal) veto) {
    _vetoList ??= [];
    _vetoList!.add(veto);
  }

  void _fireChanged(T oldVal, T newVal) {
    for (final l in _referenceListeners) {
      l(oldVal, newVal);
    }
  }

  void disconnect() {
    _varStore.removeVariableListener(_varID, null);
  }

  dynamic getVariableID() => _varID;
}

class _VariableListenerImpl<T> implements VariableListener<T> {
  final VariableChannel<T> _channel;
  _VariableListenerImpl(this._channel);

  @override
  void variableChanged(VariableChangeEvent<T> vcEvent) {
    _channel._fireChanged(vcEvent.oldValue, vcEvent.newValue);
  }
}
