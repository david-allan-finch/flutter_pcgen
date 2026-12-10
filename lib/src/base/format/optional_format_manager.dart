// Copyright (c) 2019 Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.base.format.OptionalFormatManager

import 'package:flutter_pcgen/src/base/util/format_manager.dart';
import 'package:flutter_pcgen/src/base/util/basic_indirect.dart';
import 'package:flutter_pcgen/src/base/util/indirect.dart';
import 'package:flutter_pcgen/src/base/util/object_container.dart';

class _OptionalContainer<T> implements ObjectContainer<T?> {
  final T? _value;
  final FormatManager<T> _componentFormat;

  _OptionalContainer(this._value, this._componentFormat);

  @override
  List<T?> getContainedObjects() => [_value];

  @override
  String getLSTformat([bool useAny = false]) =>
      _value == null ? '' : _componentFormat.unconvert(_value);
}

class OptionalFormatManager<T> extends FormatManager<T?> {
  final FormatManager<T> _componentFormat;

  OptionalFormatManager(this._componentFormat);

  @override
  T? convert(String inputStr) {
    if (inputStr.isEmpty) return null;
    return _componentFormat.convert(inputStr);
  }

  @override
  Indirect<T?> convertIndirect(String inputStr) =>
      BasicIndirect(convert(inputStr), inputStr);

  @override
  ObjectContainer<T?> convertObjectContainer(String inputStr) =>
      _OptionalContainer(convert(inputStr), _componentFormat);

  @override
  String unconvert(T? obj) => obj == null ? '' : _componentFormat.unconvert(obj);

  @override
  Type getManagedClass() => _componentFormat.getManagedClass();

  @override
  String getIdentifierType() => 'OPTIONAL[${_componentFormat.getIdentifierType()}]';

  @override
  FormatManager<dynamic>? getComponentManager() => _componentFormat;
}
