// Copyright (c) Thomas Parker, 2004-2007.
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
// Translation of pcgen.base.graph.inst.DefaultGraphEdge

import 'package:flutter_pcgen/src/base/graph/base/graph_edge.dart';

class DefaultGraphEdge<N> implements GraphEdge<N> {
  final N _node1;
  final N _node2;

  const DefaultGraphEdge(this._node1, this._node2);

  @override
  List<N> getAdjacentNodes() => [_node1, _node2];

  @override
  bool isConnected(N node) => node == _node1 || node == _node2;

  @override
  N getNodeAt(int index) {
    if (index == 0) return _node1;
    if (index == 1) return _node2;
    throw RangeError('Index $index out of range');
  }
}
