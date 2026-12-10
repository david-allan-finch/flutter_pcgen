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
// Translation of pcgen.base.formula.inst.SimpleScopeInstance

import 'package:flutter_pcgen/src/formula/base/identified.dart';
import 'package:flutter_pcgen/src/formula/base/implemented_scope.dart';
import 'package:flutter_pcgen/src/formula/base/scope_instance.dart';
import 'package:flutter_pcgen/src/formula/base/var_scoped.dart';

class SimpleScopeInstance implements ScopeInstance {
  final ImplementedScope _scope;
  final VarScoped? _owner;
  final ScopeInstance? _parent;

  SimpleScopeInstance(this._scope, this._owner, [this._parent]);

  @override
  ImplementedScope getImplementedScope() => _scope;

  @override
  VarScoped getOwningObject(ImplementedScope scope) {
    if (scope == _scope) {
      return _owner!;
    }
    if (_parent != null) {
      return _parent!.getOwningObject(scope);
    }
    throw ArgumentError('No owner found for scope: ${scope.getName()}');
  }

  @override
  String getIdentification() => _scope.getName();

  @override
  String toString() => 'ScopeInstance(${_scope.getName()})';
}
