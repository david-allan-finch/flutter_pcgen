// Copyright 2015 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.base.format.BooleanManager

import 'package:flutter_pcgen/src/base/util/format_manager.dart';
import 'package:flutter_pcgen/src/base/util/basic_indirect.dart';
import 'package:flutter_pcgen/src/base/util/indirect.dart';
import 'package:flutter_pcgen/src/base/util/object_container.dart';

class _BoolContainer implements ObjectContainer<bool> {
  final bool _value;
  const _BoolContainer(this._value);

  @override
  List<bool> getContainedObjects() => [_value];

  @override
  String getLSTformat([bool useAny = false]) => _value ? 'TRUE' : 'FALSE';
}

class BooleanManager extends FormatManager<bool> {
  const BooleanManager();

  @override
  bool convert(String inputStr) {
    final upper = inputStr.toUpperCase();
    if (upper == 'TRUE') return true;
    if (upper == 'FALSE') return false;
    throw ArgumentError('Cannot convert "$inputStr" to Boolean');
  }

  @override
  Indirect<bool> convertIndirect(String inputStr) =>
      BasicIndirect(convert(inputStr), inputStr);

  @override
  ObjectContainer<bool> convertObjectContainer(String inputStr) =>
      _BoolContainer(convert(inputStr));

  @override
  String unconvert(bool obj) => obj ? 'TRUE' : 'FALSE';

  @override
  Type getManagedClass() => bool;

  @override
  String getIdentifierType() => 'BOOLEAN';

  @override
  FormatManager<dynamic>? getComponentManager() => null;
}
