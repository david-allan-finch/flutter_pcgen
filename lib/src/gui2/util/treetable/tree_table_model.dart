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

// FP-190: written for the port (its models in tabs/ability and tabs/equip,
// SortableTreeTableModel and JTreeTable).

import 'package:flutter_pcgen/src/gui2/util/treetable/tree_table_node.dart';

/// The kinds of change a [TreeTableModel] reports to its listeners.
enum TreeTableChangeKind {
  /// Anything below the node may have changed; redraw it all.
  structure,

  /// New children of the node, at the given positions.
  inserted,

  /// Children of the node gone from the given positions.
  removed,
}

/// One change of a tree table: what kind, below which node, and at which
/// child positions (none for [TreeTableChangeKind.structure]).
typedef TreeTableChange = ({TreeTableChangeKind kind, TreeTableNode node, List<int> indices});

/// A function told of each [TreeTableChange].
typedef TreeTableListener = void Function(TreeTableChange change);

/// The data a tree table shows: a tree of [TreeTableNode]s below [root] (the
/// root itself is not a row), and [columnCount] columns per row. The first
/// column is the one drawn as the tree.
abstract interface class TreeTableModel {
  TreeTableNode get root;

  int get columnCount;

  String getColumnName(int column);

  /// The type of the values in [column], for a cell editor or a sort.
  Type getColumnClass(int column);

  dynamic getValueAt(TreeTableNode node, int column);

  bool isCellEditable(TreeTableNode node, int column);

  void setValueAt(dynamic value, TreeTableNode node, int column);

  /// Whether [node] is drawn without an expand handle.
  bool isLeaf(TreeTableNode node);

  void addTreeModelListener(TreeTableListener listener);

  void removeTreeModelListener(TreeTableListener listener);
}
