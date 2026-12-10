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
// Translation of pcgen.base.graph.inst.DefaultDirectionalGraphEdge

import 'package:flutter_pcgen/src/base/graph/base/directional_graph_edge.dart';

class DefaultDirectionalGraphEdge<N> implements DirectionalGraphEdge<N> {
  final N _source;
  final N _sink;

  const DefaultDirectionalGraphEdge(this._source, this._sink);

  @override
  N getSource() => _source;

  @override
  N getSink() => _sink;

  @override
  List<N> getAdjacentNodes() => [_source, _sink];

  @override
  bool isConnected(N node) => node == _source || node == _sink;

  @override
  N getNodeAt(int index) {
    if (index == 0) return _source;
    if (index == 1) return _sink;
    throw RangeError('Index $index out of range');
  }
}
