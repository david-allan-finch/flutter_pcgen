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
// Translation of pcgen.base.format.StringManager

import 'package:flutter_pcgen/src/base/util/format_manager.dart';
import 'package:flutter_pcgen/src/base/util/basic_indirect.dart';
import 'package:flutter_pcgen/src/base/util/indirect.dart';
import 'package:flutter_pcgen/src/base/util/object_container.dart';

class _StringContainer implements ObjectContainer<String> {
  final String _value;
  const _StringContainer(this._value);

  @override
  List<String> getContainedObjects() => [_value];

  @override
  String getLSTformat([bool useAny = false]) => _value;
}

class StringManager extends FormatManager<String> {
  const StringManager();

  @override
  String convert(String inputStr) => inputStr;

  @override
  Indirect<String> convertIndirect(String inputStr) =>
      BasicIndirect(inputStr, inputStr);

  @override
  ObjectContainer<String> convertObjectContainer(String inputStr) =>
      _StringContainer(inputStr);

  @override
  String unconvert(String obj) => obj;

  @override
  Type getManagedClass() => String;

  @override
  String getIdentifierType() => 'STRING';

  @override
  FormatManager<dynamic>? getComponentManager() => null;
}
