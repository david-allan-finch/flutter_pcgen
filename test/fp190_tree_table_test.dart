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

// FP-190: the rewritten tree table, its models and the integer editor, as
// their callers use them (tabs/ability, tabs/equip, SortableTreeTableModel).

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/gui2/util/j_tree_table.dart';
import 'package:flutter_pcgen/src/gui2/util/table/integer_editor.dart';
import 'package:flutter_pcgen/src/gui2/util/treetable/abstract_tree_table_model.dart';
import 'package:flutter_pcgen/src/gui2/util/treetable/default_tree_table_node.dart';
import 'package:flutter_pcgen/src/gui2/util/treetable/tree_table_model.dart';
import 'package:flutter_pcgen/src/gui2/util/treetable/tree_table_node.dart';
import 'package:flutter_test/flutter_test.dart';

/// Gear by location, as EquipmentTreeTableModel builds it: the root given
/// to the base class.
class _Gear extends AbstractTreeTableModel {
  _Gear(DefaultTreeTableNode super.root);

  static const _names = ['Name', 'Qty'];

  @override
  int get columnCount => _names.length;

  @override
  String getColumnName(int column) => _names[column];
}

/// A model that overrides root, as AbilityTreeTableModel does (no root
/// passed to the base class).
class _OwnRoot extends AbstractTreeTableModel {
  _OwnRoot(this._top);

  final DefaultTreeTableNode _top;

  @override
  TreeTableNode get root => _top;

  @override
  int get columnCount => 1;

  @override
  String getColumnName(int column) => 'Name';
}

DefaultTreeTableNode _node(String name, [String qty = '', List<DefaultTreeTableNode> kids = const []]) {
  final n = DefaultTreeTableNode([name, qty]);
  for (final k in kids) {
    n.add(k);
  }
  return n;
}

({DefaultTreeTableNode root, DefaultTreeTableNode carried, DefaultTreeTableNode pack, DefaultTreeTableNode rope, DefaultTreeTableNode sword})
    _tree() {
  final rope = _node('Rope', '1');
  final pack = _node('Backpack', '1', [rope]);
  final sword = _node('Longsword', '1');
  final carried = _node('Carried', '', [pack, sword]);
  final root = _node('root', '', [carried, _node('Stored')]);
  return (root: root, carried: carried, pack: pack, rope: rope, sword: sword);
}

List<String> _names(List<TreeTableRow> rows) => [for (final r in rows) '${'  ' * r.depth}${r.node.getValueAt(0)}'];

void main() {
  group('rows', () {
    test('the root is no row; a closed node hides its children', () {
      final t = _tree();
      final m = _Gear(t.root);
      expect(_names(visibleTreeTableRows(m, {})), ['Carried', 'Stored']);
    });

    test('opening shows children depth first, at their depth; a closed parent hides an open child', () {
      final t = _tree();
      final m = _Gear(t.root);
      expect(_names(visibleTreeTableRows(m, {t.carried})), ['Carried', '  Backpack', '  Longsword', 'Stored']);
      expect(_names(visibleTreeTableRows(m, {t.carried, t.pack})),
          ['Carried', '  Backpack', '    Rope', '  Longsword', 'Stored']);
      expect(_names(visibleTreeTableRows(m, {t.pack})), ['Carried', 'Stored']);
    });

    test('an open leaf shows nothing below it, even with children: the model says what a leaf is', () {
      final t = _tree();
      expect(_names(visibleTreeTableRows(_Gear(t.root), {t.carried, t.sword})),
          ['Carried', '  Backpack', '  Longsword', 'Stored']);
      // Backpack has Rope below it, but this model calls it a leaf.
      final m = _LeafAt(t.root, t.pack);
      expect(m.isLeaf(t.pack), isTrue);
      expect(_names(visibleTreeTableRows(m, {t.carried, t.pack})), ['Carried', '  Backpack', '  Longsword', 'Stored']);
    });
  });

  group('AbstractTreeTableModel', () {
    test('the cells are the node values, read-only; leaf is the node\'s own', () {
      final t = _tree();
      final m = _Gear(t.root);
      expect(m.root, same(t.root));
      expect(m.getValueAt(t.pack, 0), 'Backpack');
      expect(m.getValueAt(t.pack, 1), '1');
      expect(m.isCellEditable(t.pack, 1), isFalse);
      m.setValueAt('9', t.pack, 1);
      expect(m.getValueAt(t.pack, 1), '1');
      expect(m.isLeaf(t.pack), isFalse);
      expect(m.isLeaf(t.rope), isTrue);
      expect(m.getColumnClass(0), Object);
    });

    test('a subclass may give its own root; with neither, root throws', () {
      final t = _tree();
      expect(_OwnRoot(t.carried).root, same(t.carried));
      expect(() => _Gear2().root, throwsStateError);
    });

    test('each listener is told each change, until removed', () {
      final t = _tree();
      final m = _Gear(t.root);
      final seen = <String>[];
      void l(TreeTableChange c) => seen.add('${c.kind.name} ${c.node.getValueAt(0)} ${c.indices}');
      m.addTreeModelListener(l);
      m.fireTreeStructureChanged(t.root);
      m.fireTreeNodesInserted(t.carried, [1]);
      m.fireTreeNodesRemoved(t.carried, [0, 1]);
      m.removeTreeModelListener(l);
      m.fireTreeStructureChanged(t.root);
      expect(seen, ['structure root []', 'inserted Carried [1]', 'removed Carried [0, 1]']);
    });
  });

  group('JTreeTable', () {
    Future<JTreeTableState> pump(WidgetTester tester, TreeTableModel m, {ValueChanged<TreeTableNode>? onSelected}) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: JTreeTable(treeTableModel: m, onSelected: onSelected))));
      return tester.state<JTreeTableState>(find.byType(JTreeTable));
    }

    testWidgets('the header, then the top rows; the handle opens and closes', (tester) async {
      final t = _tree();
      final s = await pump(tester, _Gear(t.root));
      expect(find.text('Name'), findsOneWidget);
      expect(find.text('Qty'), findsOneWidget);
      expect(find.text('Carried'), findsOneWidget);
      expect(find.text('Backpack'), findsNothing);
      // Carried has children, Stored has none: one handle.
      expect(find.byIcon(Icons.chevron_right), findsOneWidget);

      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pump();
      expect(s.isExpanded(t.carried), isTrue);
      expect(find.text('Backpack'), findsOneWidget);
      expect(find.text('Longsword'), findsOneWidget);
      expect(find.byIcon(Icons.expand_more), findsOneWidget);

      await tester.tap(find.byIcon(Icons.expand_more));
      await tester.pump();
      expect(s.isExpanded(t.carried), isFalse);
      expect(find.text('Backpack'), findsNothing);
    });

    testWidgets('expand and collapse from the state; a tap selects a row', (tester) async {
      final t = _tree();
      TreeTableNode? told;
      final s = await pump(tester, _Gear(t.root), onSelected: (n) => told = n);
      s.expand(t.carried);
      s.expand(t.pack);
      await tester.pump();
      expect(_names(s.rows), ['Carried', '  Backpack', '    Rope', '  Longsword', 'Stored']);
      expect(find.text('Rope'), findsOneWidget);

      await tester.tap(find.text('Longsword'));
      await tester.pump();
      expect(s.selectedNode, same(t.sword));
      expect(told, same(t.sword));

      s.collapse(t.carried);
      await tester.pump();
      expect(find.text('Rope'), findsNothing);
    });

    testWidgets('a structure change from the model redraws the rows', (tester) async {
      final t = _tree();
      final m = _Gear(t.root);
      await pump(tester, m);
      t.root.add(_node('Mount'));
      m.fireTreeStructureChanged(t.root);
      await tester.pump();
      expect(find.text('Mount'), findsOneWidget);
    });
  });

  group('IntegerEditor', () {
    test('read: digits within the bounds pass; empty is null; others do not pass', () {
      expect(IntegerEditor.read('42'), (ok: true, value: 42));
      expect(IntegerEditor.read(''), (ok: true, value: null));
      expect(IntegerEditor.read('4x').ok, isFalse);
      expect(IntegerEditor.read('5', minValue: 1, maxValue: 5), (ok: true, value: 5));
      expect(IntegerEditor.read('6', minValue: 1, maxValue: 5).ok, isFalse);
      expect(IntegerEditor.read('0', minValue: 1).ok, isFalse);
    });

    Future<List<int?>> pump(WidgetTester tester, {int? value, int? min, int? max}) async {
      final got = <int?>[];
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(body: IntegerEditor(value: value, minValue: min, maxValue: max, onChanged: got.add))));
      return got;
    }

    testWidgets('it shows the value; typed digits come back as the number', (tester) async {
      final got = await pump(tester, value: 7);
      expect(find.text('7'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '12');
      expect(got, [12]);
      await tester.enterText(find.byType(TextField), '');
      expect(got, [12, null]);
    });

    testWidgets('anything but digits is refused', (tester) async {
      final got = await pump(tester);
      await tester.enterText(find.byType(TextField), '-3a4.5');
      expect(find.text('345'), findsOneWidget);
      expect(got, [345]);
    });

    testWidgets('a number out of range is not passed on', (tester) async {
      final got = await pump(tester, min: 1, max: 10);
      await tester.enterText(find.byType(TextField), '11');
      await tester.enterText(find.byType(TextField), '0');
      await tester.enterText(find.byType(TextField), '9');
      expect(got, [9]);
    });

    testWidgets('a new value from the parent replaces the text', (tester) async {
      await pump(tester, value: 3);
      await pump(tester, value: 8);
      expect(find.text('8'), findsOneWidget);
      expect(find.text('3'), findsNothing);
    });
  });
}

/// A model whose own isLeaf calls [_leaf] a leaf, children or not.
class _LeafAt extends _Gear {
  _LeafAt(super.root, this._leaf);

  final TreeTableNode _leaf;

  @override
  bool isLeaf(TreeTableNode node) => identical(node, _leaf) || super.isLeaf(node);
}

class _Gear2 extends AbstractTreeTableModel {
  @override
  int get columnCount => 0;

  @override
  String getColumnName(int column) => '';
}
