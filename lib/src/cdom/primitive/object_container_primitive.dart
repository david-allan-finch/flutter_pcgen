// Copyright (c) 2014-15 Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.cdom.primitive.ObjectContainerPrimitive

import 'package:flutter_pcgen/src/cdom/enumeration/grouping_state.dart';
import 'package:flutter_pcgen/src/core/player_character.dart';

// Wraps an ObjectContainer as a PrimitiveCollection.
class ObjectContainerPrimitive<T> {
  final dynamic _group; // ObjectContainer<T>

  ObjectContainerPrimitive(dynamic oc) : _group = oc;

  List getCollection(PlayerCharacter pc, dynamic c) =>
      List.from(c.convert(_group));

  Type getReferenceClass() => _group.getReferenceClass();

  GroupingState getGroupingState() => GroupingState.any;

  String getLSTformat([bool useAny = false]) => _group.getLSTformat(useAny) as String;

  @override
  int get hashCode => _group.hashCode - 1;

  @override
  bool operator ==(Object obj) =>
      obj is ObjectContainerPrimitive && obj._group == _group;
}
