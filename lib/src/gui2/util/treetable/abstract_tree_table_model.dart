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

// FP-190: written for the port, from what its subclasses use.

import 'package:flutter_pcgen/src/gui2/util/treetable/tree_table_model.dart';
import 'package:flutter_pcgen/src/gui2/util/treetable/tree_table_node.dart';

/// A [TreeTableModel] with the common parts filled in: a read-only table
/// whose cells are the nodes' own values, and a list of listeners told of
/// each change through the `fire...` methods.
///
/// A subclass gives the columns, and either passes its root here or
/// overrides [root].
abstract class AbstractTreeTableModel implements TreeTableModel {
  AbstractTreeTableModel([this._root]);

  final TreeTableNode? _root;
  final List<TreeTableListener> _listeners = [];

  @override
  TreeTableNode get root =>
      _root ?? (throw StateError('$runtimeType: no root given and root not overridden'));

  @override
  Type getColumnClass(int column) => Object;

  @override
  dynamic getValueAt(TreeTableNode node, int column) => node.getValueAt(column);

  @override
  bool isCellEditable(TreeTableNode node, int column) => false;

  /// Does nothing: the cells are read-only unless a subclass says otherwise.
  @override
  void setValueAt(dynamic value, TreeTableNode node, int column) {}

  @override
  bool isLeaf(TreeTableNode node) => node.isLeaf();

  @override
  void addTreeModelListener(TreeTableListener listener) => _listeners.add(listener);

  @override
  void removeTreeModelListener(TreeTableListener listener) => _listeners.remove(listener);

  /// Tells each listener that anything below [node] may have changed.
  void fireTreeStructureChanged(TreeTableNode node) =>
      _tell((kind: TreeTableChangeKind.structure, node: node, indices: const []));

  /// Tells each listener of new children of [parent] at [indices].
  void fireTreeNodesInserted(TreeTableNode parent, List<int> indices) =>
      _tell((kind: TreeTableChangeKind.inserted, node: parent, indices: List.unmodifiable(indices)));

  /// Tells each listener that the children of [parent] at [indices] are gone.
  void fireTreeNodesRemoved(TreeTableNode parent, List<int> indices) =>
      _tell((kind: TreeTableChangeKind.removed, node: parent, indices: List.unmodifiable(indices)));

  void _tell(TreeTableChange change) {
    // A copy, so a listener may remove itself while being told.
    for (final l in [..._listeners]) {
      l(change);
    }
  }
}
