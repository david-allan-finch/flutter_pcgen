// Copyright 2016 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.base.formula.base.EvaluationManager

import 'package:flutter_pcgen/src/base/util/typed_key.dart';
import 'package:flutter_pcgen/src/base/util/format_manager.dart';
import 'package:flutter_pcgen/src/formula/base/function_library.dart';
import 'package:flutter_pcgen/src/formula/base/implemented_scope.dart';
import 'package:flutter_pcgen/src/formula/base/operator_library.dart';
import 'package:flutter_pcgen/src/formula/base/scope_instance.dart';
import 'package:flutter_pcgen/src/formula/base/scope_instance_factory.dart';
import 'package:flutter_pcgen/src/formula/base/scope_implementer.dart';
import 'package:flutter_pcgen/src/formula/base/variable_library.dart';
import 'package:flutter_pcgen/src/formula/base/variable_store.dart';

class EvaluationManager {
  final Map<TypedKey<dynamic>, Object?> _map = {};

  static final TypedKey<ScopeImplementer> scopelib = TypedKey();
  static final TypedKey<FunctionLibrary> function = TypedKey();
  static final TypedKey<VariableLibrary> varlib = TypedKey();
  static final TypedKey<VariableStore> results = TypedKey();
  static final TypedKey<ScopeInstanceFactory> sifactory = TypedKey();
  static final TypedKey<OperatorLibrary> oplib = TypedKey();
  static final TypedKey<ScopeInstance> instance = TypedKey();
  static final TypedKey<FormatManager<dynamic>?> asserted = TypedKey(defaultValue: null);
  static final TypedKey<Object> input = TypedKey();

  EvaluationManager getWith<T>(TypedKey<T> key, T value) {
    final replacement = EvaluationManager();
    replacement._map.addAll(_map);
    replacement._map[key] = value;
    return replacement;
  }

  T? get<T>(TypedKey<T> key) {
    final value = _map[key];
    return value == null ? key.defaultValue : value as T;
  }
}
