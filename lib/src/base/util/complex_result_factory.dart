// Copyright (c) 2020 Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.base.util.ComplexResultFactory

import 'package:flutter_pcgen/src/base/util/complex_result.dart';
import 'package:flutter_pcgen/src/base/util/failure_result.dart';

class _SuccessResult<T> implements ComplexResult<T> {
  final T _value;
  const _SuccessResult(this._value);

  @override
  bool isValid() => true;

  @override
  T get() => _value;

  @override
  String? getFailedMessage() => null;

  @override
  String toString() => 'Success: $_value';
}

class ComplexResultFactory {
  ComplexResultFactory._();

  static ComplexResult<T> success<T>(T value) => _SuccessResult(value);
  static ComplexResult<T> failure<T>(String message) => FailureResult(message);
}
