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
// Translation of pcgen.base.graph.base.GraphChangeListener

import 'package:flutter_pcgen/src/base/graph/base/edge.dart';
import 'package:flutter_pcgen/src/base/graph/base/node_change_event.dart';
import 'package:flutter_pcgen/src/base/graph/base/edge_change_event.dart';

abstract interface class GraphChangeListener<N, ET extends Edge<N>> {
  void nodeAdded(NodeChangeEvent<N> event);
  void nodeRemoved(NodeChangeEvent<N> event);
  void edgeAdded(EdgeChangeEvent<N, ET> event);
  void edgeRemoved(EdgeChangeEvent<N, ET> event);
}
