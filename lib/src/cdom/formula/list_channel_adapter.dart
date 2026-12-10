// Copyright (c) Thomas Parker, 2018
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
// Translation of pcgen.cdom.formula.ListChannelAdapter

import 'package:flutter_pcgen/src/cdom/formula/variable_channel.dart';

/// Adapts a VariableChannel of array type to a mutable list facade.
class ListChannelAdapter<T> {
  final VariableChannel<List<T>> _variableChannel;
  final List<void Function()> _listeners = [];

  ListChannelAdapter(VariableChannel<List<T>> underlyingChannel)
      : _variableChannel = underlyingChannel {
    underlyingChannel.addReferenceListener((oldVal, newVal) => _fireChanged());
  }

  T getElementAt(int index) => _variableChannel.get()[index];

  int get size => _variableChannel.get().length;

  void addElement(T element) {
    final current = List<T>.from(_variableChannel.get())..add(element);
    _variableChannel.set(current);
  }

  void addElementAt(int index, T element) {
    final current = List<T>.from(_variableChannel.get())..insert(index, element);
    _variableChannel.set(current);
  }

  bool removeElement(T element) {
    final current = List<T>.from(_variableChannel.get());
    final removed = current.remove(element);
    if (removed) _variableChannel.set(current);
    return removed;
  }

  void removeElementAt(int index) {
    final current = List<T>.from(_variableChannel.get())..removeAt(index);
    _variableChannel.set(current);
  }

  List<T> toList() => List.unmodifiable(_variableChannel.get());

  void addListListener(void Function() listener) => _listeners.add(listener);
  void removeListListener(void Function() listener) => _listeners.remove(listener);

  void _fireChanged() {
    for (final l in _listeners) l();
  }
}
