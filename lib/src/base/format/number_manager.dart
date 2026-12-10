// Copyright 2014-15 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.base.format.NumberManager

import 'package:flutter_pcgen/src/base/util/format_manager.dart';
import 'package:flutter_pcgen/src/base/util/basic_indirect.dart';
import 'package:flutter_pcgen/src/base/util/indirect.dart';
import 'package:flutter_pcgen/src/base/util/object_container.dart';
import 'package:flutter_pcgen/src/base/util/value_store.dart';

class _NumberContainer implements ObjectContainer<num> {
  final num _value;
  const _NumberContainer(this._value);

  @override
  List<num> getContainedObjects() => [_value];

  @override
  String getLSTformat([bool useAny = false]) => _value.toString();
}

class NumberManager extends FormatManager<num> {
  const NumberManager();

  @override
  num convert(String inputStr) {
    final n = num.tryParse(inputStr);
    if (n == null) throw ArgumentError('Cannot convert "$inputStr" to Number');
    return n;
  }

  @override
  Indirect<num> convertIndirect(String inputStr) =>
      BasicIndirect(convert(inputStr), inputStr);

  @override
  ObjectContainer<num> convertObjectContainer(String inputStr) =>
      _NumberContainer(convert(inputStr));

  @override
  String unconvert(num obj) => obj.toString();

  @override
  Type getManagedClass() => num;

  @override
  String getIdentifierType() => 'NUMBER';

  @override
  FormatManager<dynamic>? getComponentManager() => null;
}
