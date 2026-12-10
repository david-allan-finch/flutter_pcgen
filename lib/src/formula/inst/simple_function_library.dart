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
// Translation of pcgen.base.formula.inst.SimpleFunctionLibrary

import 'package:flutter_pcgen/src/formula/base/formula_function.dart';
import 'package:flutter_pcgen/src/formula/base/function_library.dart';
import 'package:flutter_pcgen/src/formula/base/writeable_function_library.dart';

class SimpleFunctionLibrary implements WriteableFunctionLibrary {
  final Map<String, FormulaFunction> _functions = {};

  @override
  FormulaFunction? getFunction(String functionName) =>
      _functions[functionName.toUpperCase()];

  @override
  void addFunction(FormulaFunction function) {
    final name = function.getFunctionName().toUpperCase();
    if (_functions.containsKey(name)) {
      throw ArgumentError('Function already exists: ${function.getFunctionName()}');
    }
    _functions[name] = function;
  }
}
