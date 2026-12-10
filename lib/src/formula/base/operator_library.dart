// Copyright 2014-16 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.base.formula.base.OperatorLibrary

import 'package:flutter_pcgen/src/base/util/format_manager.dart';
import 'package:flutter_pcgen/src/formula/base/operator_action.dart';
import 'package:flutter_pcgen/src/formula/base/unary_action.dart';
import 'package:flutter_pcgen/src/formula/parse/operator.dart';

abstract interface class OperatorLibrary {
  void addAction(OperatorAction action);
  void addUnaryAction(UnaryAction action);

  Object evaluate(Operator operator, Object left, Object right,
      FormatManager<dynamic>? asserted);

  FormatManager<dynamic>? processAbstract(Operator operator, Type format1,
      Type format2, FormatManager<dynamic>? asserted);

  Object evaluateUnary(Operator operator, Object argument);

  FormatManager<dynamic>? processAbstractUnary(Operator operator, Type format);
}
