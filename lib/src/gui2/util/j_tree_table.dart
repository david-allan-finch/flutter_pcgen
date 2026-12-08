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

// FP-190: written for the port: a table whose first column is a tree.

import 'package:flutter/material.dart';

import 'package:flutter_pcgen/src/gui2/util/treetable/tree_table_model.dart';
import 'package:flutter_pcgen/src/gui2/util/treetable/tree_table_node.dart';

/// One row a [JTreeTable] shows: its node and how deep it is (the root's
/// children are depth 0).
typedef TreeTableRow = ({TreeTableNode node, int depth});

/// The rows of [model] in the order they are shown: each child of the root,
/// and below a node in [open] its own children, depth first. The root is
/// not a row, and a leaf has no children shown even when in [open].
List<TreeTableRow> visibleTreeTableRows(TreeTableModel model, Set<TreeTableNode> open) {
  final rows = <TreeTableRow>[];
  void addChildren(TreeTableNode parent, int depth) {
    for (var i = 0; i < parent.getChildCount(); i++) {
      final child = parent.getChildAt(i);
      if (child == null) continue;
      rows.add((node: child, depth: depth));
      if (open.contains(child) && !model.isLeaf(child)) addChildren(child, depth + 1);
    }
  }

  addChildren(model.root, 0);
  return rows;
}

/// A table for a [TreeTableModel]: a header of column names, then one row
/// per visible node. Column 0 is indented by depth and has a handle that
/// opens or closes a node with children; a tap on a row selects it.
class JTreeTable extends StatefulWidget {
  const JTreeTable({
    super.key,
    this.treeTableModel,
    this.rowHeight = 24.0,
    this.treeColumnWidth = 200.0,
    this.columnWidth = 120.0,
    this.onSelected,
  });

  final TreeTableModel? treeTableModel;
  final double rowHeight;
  final double treeColumnWidth;
  final double columnWidth;

  /// Told of the node a tap selects.
  final ValueChanged<TreeTableNode>? onSelected;

  @override
  State<JTreeTable> createState() => JTreeTableState();
}

class JTreeTableState extends State<JTreeTable> {
  final Set<TreeTableNode> _open = {};
  TreeTableNode? _selected;

  /// The node last tapped, if any.
  TreeTableNode? get selectedNode => _selected;

  bool isExpanded(TreeTableNode node) => _open.contains(node);

  /// The rows shown now.
  List<TreeTableRow> get rows {
    final m = widget.treeTableModel;
    return m == null ? const [] : visibleTreeTableRows(m, _open);
  }

  void expand(TreeTableNode node) => setState(() => _open.add(node));

  void collapse(TreeTableNode node) => setState(() => _open.remove(node));

  void toggle(TreeTableNode node) => isExpanded(node) ? collapse(node) : expand(node);

  void select(TreeTableNode node) {
    setState(() => _selected = node);
    widget.onSelected?.call(node);
  }

  void _modelChanged(TreeTableChange change) {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    widget.treeTableModel?.addTreeModelListener(_modelChanged);
  }

  @override
  void didUpdateWidget(JTreeTable old) {
    super.didUpdateWidget(old);
    if (!identical(widget.treeTableModel, old.treeTableModel)) {
      old.treeTableModel?.removeTreeModelListener(_modelChanged);
      widget.treeTableModel?.addTreeModelListener(_modelChanged);
      _open.clear();
      _selected = null;
    }
  }

  @override
  void dispose() {
    widget.treeTableModel?.removeTreeModelListener(_modelChanged);
    super.dispose();
  }

  double _width(int column) => column == 0 ? widget.treeColumnWidth : widget.columnWidth;

  Widget _cell(int column, Widget child) => SizedBox(
        width: _width(column),
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: child),
      );

  Widget _treeCell(TreeTableModel model, TreeTableRow row) {
    final leaf = model.isLeaf(row.node);
    final open = isExpanded(row.node);
    return SizedBox(
      width: widget.treeColumnWidth,
      child: Row(children: [
        SizedBox(width: 4 + 16.0 * row.depth),
        SizedBox(
          width: 20,
          child: leaf
              ? null
              : InkWell(
                  onTap: () => toggle(row.node),
                  child: Icon(open ? Icons.expand_more : Icons.chevron_right, size: 18),
                ),
        ),
        Expanded(
          child: Text('${model.getValueAt(row.node, 0) ?? ''}', overflow: TextOverflow.ellipsis),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final model = widget.treeTableModel;
    if (model == null) return const SizedBox.shrink();
    final columns = model.columnCount;
    final highlight = Theme.of(context).colorScheme.primaryContainer;
    final header = Row(children: [
      for (var c = 0; c < columns; c++)
        _cell(c, Text(model.getColumnName(c), style: const TextStyle(fontWeight: FontWeight.bold))),
    ]);
    final body = [
      for (final row in rows)
        InkWell(
          onTap: () => select(row.node),
          child: Container(
            height: widget.rowHeight,
            color: identical(row.node, _selected) ? highlight : null,
            child: Row(children: [
              _treeCell(model, row),
              for (var c = 1; c < columns; c++)
                _cell(c, Text('${model.getValueAt(row.node, c) ?? ''}', overflow: TextOverflow.ellipsis)),
            ]),
          ),
        ),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: [for (var c = 0; c < columns; c++) _width(c)].fold<double>(0, (a, b) => a + b),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            header,
            const Divider(height: 1),
            Flexible(child: SingleChildScrollView(child: Column(children: body))),
          ],
        ),
      ),
    );
  }
}
