// Copyright (c) Thomas Parker, 2018.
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
// Translation of pcgen.cdom.formula.VariableChannelFactoryInst

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/formula/variable_channel.dart';
import 'package:flutter_pcgen/src/cdom/formula/variable_channel_factory.dart';
import 'package:flutter_pcgen/src/cdom/formula/variable_utilities.dart';

/// Standard implementation of VariableChannelFactory using facet lookups.
class VariableChannelFactoryInst implements VariableChannelFactory {
  final dynamic mgrFacet;
  final dynamic resultFacet;
  final Map<dynamic, VariableChannel> _channels = {};

  VariableChannelFactoryInst(this.mgrFacet, this.resultFacet);

  @override
  VariableChannel getChannel(CharID id, dynamic owner, String name) {
    final varName = _createVarName(name);
    final varID = VariableUtilities.getLocalVariableID(id, owner, varName);
    return _getChannel(id, varID);
  }

  @override
  VariableChannel getGlobalChannel(CharID id, String name) {
    final varName = _createVarName(name);
    final varID = VariableUtilities.getGlobalVariableID(id, varName);
    return _getChannel(id, varID);
  }

  @override
  void disconnect(VariableChannel variableChannel) {
    _channels.remove(variableChannel.getVariableID());
    variableChannel.disconnect();
  }

  VariableChannel _getChannel(CharID id, dynamic varID) {
    return _channels.putIfAbsent(varID, () {
      final varStore = resultFacet.get(id);
      return VariableChannel.construct(mgrFacet.get(id), varStore, varID);
    });
  }

  static String _createVarName(String name) => 'CHANNEL.$name';
}
