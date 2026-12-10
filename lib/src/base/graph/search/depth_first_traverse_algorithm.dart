// Copyright 2020 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.base.graph.search.DepthFirstTraverseAlgorithm

import 'package:flutter_pcgen/src/base/graph/base/edge.dart';
import 'package:flutter_pcgen/src/base/graph/base/graph.dart';

class DepthFirstTraverseAlgorithm<N, ET extends Edge<N>> {
  final Graph<N, ET> _graph;

  DepthFirstTraverseAlgorithm(this._graph);

  List<N> traverse(N startNode) {
    final visited = <N>[];
    final stack = <N>[startNode];
    while (stack.isNotEmpty) {
      final node = stack.removeLast();
      if (visited.contains(node)) continue;
      visited.add(node);
      for (final adjacent in _graph.getAdjacentNodes(node)) {
        if (!visited.contains(adjacent)) {
          stack.add(adjacent);
        }
      }
    }
    return visited;
  }
}
