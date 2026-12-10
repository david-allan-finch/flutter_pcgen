// Copyright (c) Thomas Parker, 2018-9.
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
// Translation of pcgen.cdom.formula.VariableWrapperFactoryInst

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/formula/variable_utilities.dart';
import 'package:flutter_pcgen/src/cdom/formula/variable_wrapper.dart';
import 'package:flutter_pcgen/src/cdom/formula/variable_wrapper_factory.dart';

/// Standard implementation of VariableWrapperFactory using facet lookups.
class VariableWrapperFactoryInst implements VariableWrapperFactory {
  final dynamic mgrFacet;
  final dynamic resultFacet;
  final Map<dynamic, VariableWrapper> _wrappers = {};

  VariableWrapperFactoryInst(this.mgrFacet, this.resultFacet);

  @override
  VariableWrapper getWrapper(CharID id, dynamic owner, String name) {
    final varID = VariableUtilities.getLocalVariableID(id, owner, name);
    return _getWrapper(id, varID);
  }

  @override
  VariableWrapper getGlobalWrapper(CharID id, String name) {
    final varID = VariableUtilities.getGlobalVariableID(id, name);
    return _getWrapper(id, varID);
  }

  @override
  void disconnect(VariableWrapper variableWrapper) {
    _wrappers.remove(variableWrapper.getVariableID());
    variableWrapper.disconnect();
  }

  VariableWrapper _getWrapper(CharID id, dynamic varID) {
    return _wrappers.putIfAbsent(varID, () {
      final varStore = resultFacet.get(id);
      final w = VariableWrapper.construct(mgrFacet.get(id), varStore, varID);
      varStore.addVariableListener(varID, w);
      return w;
    });
  }
}
