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
// Translation of pcgen.base.formula.inst.FormulaUtilities

import 'package:flutter_pcgen/src/formula/base/evaluation_manager.dart';
import 'package:flutter_pcgen/src/formula/base/function_library.dart';
import 'package:flutter_pcgen/src/formula/base/operator_library.dart';
import 'package:flutter_pcgen/src/formula/base/scope_implementer.dart';
import 'package:flutter_pcgen/src/formula/base/scope_instance.dart';
import 'package:flutter_pcgen/src/formula/base/scope_instance_factory.dart';
import 'package:flutter_pcgen/src/formula/base/variable_library.dart';
import 'package:flutter_pcgen/src/formula/base/variable_store.dart';
import 'package:flutter_pcgen/src/formula/inst/simple_function_library.dart';
import 'package:flutter_pcgen/src/formula/inst/simple_operator_library.dart';
import 'package:flutter_pcgen/src/formula/operator/number/number_add.dart';
import 'package:flutter_pcgen/src/formula/operator/number/number_subtract.dart';
import 'package:flutter_pcgen/src/formula/operator/number/number_multiply.dart';
import 'package:flutter_pcgen/src/formula/operator/number/number_divide.dart';
import 'package:flutter_pcgen/src/formula/operator/number/number_exp.dart';
import 'package:flutter_pcgen/src/formula/operator/number/number_remainder.dart';
import 'package:flutter_pcgen/src/formula/operator/bool/boolean_and.dart';
import 'package:flutter_pcgen/src/formula/operator/bool/boolean_or.dart';
import 'package:flutter_pcgen/src/formula/operator/bool/boolean_not.dart';
import 'package:flutter_pcgen/src/formula/function/abs_function.dart';
import 'package:flutter_pcgen/src/formula/function/min_function.dart';
import 'package:flutter_pcgen/src/formula/function/max_function.dart';
import 'package:flutter_pcgen/src/formula/function/floor_function.dart';
import 'package:flutter_pcgen/src/formula/function/ceil_function.dart';
import 'package:flutter_pcgen/src/formula/function/round_function.dart';
import 'package:flutter_pcgen/src/formula/function/if_function.dart';

class FormulaUtilities {
  FormulaUtilities._();

  static SimpleOperatorLibrary buildStandardOperatorLibrary() {
    final lib = SimpleOperatorLibrary();
    lib.addAction(NumberAdd());
    lib.addAction(NumberSubtract());
    lib.addAction(NumberMultiply());
    lib.addAction(NumberDivide());
    lib.addAction(NumberExp());
    lib.addAction(NumberRemainder());
    lib.addAction(BooleanAnd());
    lib.addAction(BooleanOr());
    lib.addUnaryAction(BooleanNot());
    return lib;
  }

  static SimpleFunctionLibrary buildStandardFunctionLibrary() {
    final lib = SimpleFunctionLibrary();
    lib.addFunction(AbsFunction());
    lib.addFunction(MinFunction());
    lib.addFunction(MaxFunction());
    lib.addFunction(FloorFunction());
    lib.addFunction(CeilFunction());
    lib.addFunction(RoundFunction());
    lib.addFunction(IfFunction());
    return lib;
  }

  static EvaluationManager buildEvaluationManager({
    required ScopeImplementer scopeLib,
    required FunctionLibrary functionLib,
    required VariableLibrary varLib,
    required VariableStore results,
    required ScopeInstanceFactory siFactory,
    required OperatorLibrary opLib,
    required ScopeInstance instance,
  }) {
    return EvaluationManager()
        .getWith(EvaluationManager.scopelib, scopeLib)
        .getWith(EvaluationManager.function, functionLib)
        .getWith(EvaluationManager.varlib, varLib)
        .getWith(EvaluationManager.results, results)
        .getWith(EvaluationManager.sifactory, siFactory)
        .getWith(EvaluationManager.oplib, opLib)
        .getWith(EvaluationManager.instance, instance);
  }
}
