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

// FP-214: a table laid out as a browser does (CSS 2.1 section 17.5.2.2,
// automatic table layout, simplified), for the in-app character sheet.
//
// A column is never narrower than the widest unbreakable content of its
// cells (min-content: for text, its longest word). The width left is shared
// out by the template's widths (percent or pixel hints, as shares). A cell
// spanning several columns or rows gets their total, and a row is as tall as
// its tallest cell; each cell fills its row (its border and background
// reach the row's bottom, as in a browser).

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals, visibleForTesting;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Where a [CssTable] child sits: its first row and column and its spans.
class CssCell extends ParentDataWidget<CssTableParentData> {
  final int row;
  final int col;
  final int rowspan;
  final int colspan;

  const CssCell({
    super.key,
    required this.row,
    required this.col,
    this.rowspan = 1,
    this.colspan = 1,
    required super.child,
  });

  @override
  void applyParentData(RenderObject renderObject) {
    final pd = renderObject.parentData! as CssTableParentData;
    if (pd.row != row || pd.col != col || pd.rowspan != rowspan || pd.colspan != colspan) {
      pd
        ..row = row
        ..col = col
        ..rowspan = rowspan
        ..colspan = colspan;
      renderObject.parent?.markNeedsLayout();
    }
  }

  @override
  Type get debugTypicalAncestorWidgetClass => CssTable;
}

class CssTableParentData extends ContainerBoxParentData<RenderBox> {
  int row = 0;
  int col = 0;
  int rowspan = 1;
  int colspan = 1;
}

/// A table of [CssCell] children over [shares].length columns. A column's
/// share is its part of the width beyond the columns' minimums; a share of 0
/// is a hidden column (no width, its cells are not shown).
class CssTable extends MultiChildRenderObjectWidget {
  final List<double> shares;
  final int rows;

  const CssTable({super.key, required this.shares, required this.rows, required List<CssCell> super.children});

  @override
  RenderCssTable createRenderObject(BuildContext context) => RenderCssTable(shares, rows);

  @override
  void updateRenderObject(BuildContext context, RenderCssTable renderObject) {
    renderObject
      ..shares = shares
      ..rows = rows;
  }
}

class RenderCssTable extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, CssTableParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, CssTableParentData> {
  RenderCssTable(this._shares, this._rows);

  List<double> _shares;
  set shares(List<double> v) {
    if (listEquals(v, _shares)) return;
    _shares = v;
    markNeedsLayout();
  }

  int _rows;
  set rows(int v) {
    if (v == _rows) return;
    _rows = v;
    markNeedsLayout();
  }

  int get _cols => _shares.length;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! CssTableParentData) child.parentData = CssTableParentData();
  }

  Iterable<RenderBox> get _children sync* {
    var c = firstChild;
    while (c != null) {
      yield c;
      c = childAfter(c);
    }
  }

  CssTableParentData _pd(RenderBox c) => c.parentData! as CssTableParentData;

  bool _shown(RenderBox c) {
    final pd = _pd(c);
    for (var i = pd.col; i < pd.col + pd.colspan && i < _cols; i++) {
      if (_shares[i] > 0) return true;
    }
    return false;
  }

  /// Per column: the widest of its cells' [measure] (min- or max-content).
  /// A spanning cell whose content is wider than its columns together adds
  /// the difference to them by their shares.
  List<double> _contentWidths(double Function(RenderBox) measure) {
    final w = List<double>.filled(_cols, 0);
    final spanning = <RenderBox>[];
    for (final c in _children) {
      if (!_shown(c)) continue;
      final pd = _pd(c);
      if (pd.colspan == 1) {
        w[pd.col] = math.max(w[pd.col], measure(c));
      } else {
        spanning.add(c);
      }
    }
    spanning.sort((a, b) => _pd(a).colspan.compareTo(_pd(b).colspan));
    for (final c in spanning) {
      final pd = _pd(c);
      final end = math.min(pd.col + pd.colspan, _cols);
      var have = 0.0, share = 0.0;
      for (var i = pd.col; i < end; i++) {
        have += w[i];
        share += _shares[i];
      }
      final need = measure(c) - have;
      if (need <= 0 || share <= 0) continue;
      for (var i = pd.col; i < end; i++) {
        w[i] += need * _shares[i] / share;
      }
    }
    return w;
  }

  /// The column widths for [maxWidth] (infinite: each column's max-content).
  List<double> _columnWidths(double maxWidth) {
    final min = _contentWidths((c) => c.getMinIntrinsicWidth(double.infinity));
    if (!maxWidth.isFinite) {
      final max = _contentWidths((c) => c.getMaxIntrinsicWidth(double.infinity));
      return [for (var i = 0; i < _cols; i++) math.max(min[i], max[i])];
    }
    final total = _shares.fold<double>(0, (a, b) => a + b);
    final w = [
      for (var i = 0; i < _cols; i++) total <= 0 ? min[i] : math.max(min[i], maxWidth * _shares[i] / total)
    ];
    // Too wide: the columns above their minimum give back the excess, each
    // by how far it is above it; never below the minimum.
    final excess = w.fold<double>(0, (a, b) => a + b) - maxWidth;
    if (excess > 0) {
      final slack = [for (var i = 0; i < _cols; i++) w[i] - min[i]];
      final slackTotal = slack.fold<double>(0, (a, b) => a + b);
      if (slackTotal > 0) {
        final take = math.min(1.0, excess / slackTotal);
        for (var i = 0; i < _cols; i++) {
          w[i] -= slack[i] * take;
        }
      }
    }
    return w;
  }

  double _spanWidth(List<double> cols, CssTableParentData pd) {
    var s = 0.0;
    for (var i = pd.col; i < pd.col + pd.colspan && i < _cols; i++) {
      s += cols[i];
    }
    return s;
  }

  /// Row heights, from each cell's height at its width ([height]).
  List<double> _rowHeights(List<double> cols, double Function(RenderBox, double) height) {
    final h = List<double>.filled(_rows, 0);
    final spanning = <RenderBox>[];
    for (final c in _children) {
      if (!_shown(c)) continue;
      final pd = _pd(c);
      if (pd.row >= _rows) continue;
      if (pd.rowspan == 1) {
        h[pd.row] = math.max(h[pd.row], height(c, _spanWidth(cols, pd)));
      } else {
        spanning.add(c);
      }
    }
    for (final c in spanning) {
      final pd = _pd(c);
      final end = math.min(pd.row + pd.rowspan, _rows);
      var have = 0.0;
      for (var r = pd.row; r < end; r++) {
        have += h[r];
      }
      final need = height(c, _spanWidth(cols, pd)) - have;
      if (need > 0) h[end - 1] += need;
    }
    return h;
  }

  Size _size(BoxConstraints constraints, List<double> cols, List<double> rows) => constraints.constrain(Size(
      cols.fold<double>(0, (a, b) => a + b), rows.fold<double>(0, (a, b) => a + b)));

  @override
  double computeMinIntrinsicWidth(double height) =>
      _contentWidths((c) => c.getMinIntrinsicWidth(double.infinity)).fold<double>(0, (a, b) => a + b);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _columnWidths(double.infinity).fold<double>(0, (a, b) => a + b);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _rowHeights(_columnWidths(width), (c, w) => c.getMinIntrinsicHeight(w)).fold<double>(0, (a, b) => a + b);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _rowHeights(_columnWidths(width), (c, w) => c.getMaxIntrinsicHeight(w)).fold<double>(0, (a, b) => a + b);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final cols = _columnWidths(constraints.maxWidth);
    final rows = _rowHeights(cols, (c, w) => c.getDryLayout(BoxConstraints.tightFor(width: w)).height);
    return _size(constraints, cols, rows);
  }

  @override
  void performLayout() {
    final cols = _columnWidths(constraints.maxWidth);
    // Natural heights first, then each cell is laid out again to fill its
    // rows (a cell's border and background reach its rows' bottom).
    final rows = _rowHeights(cols, (c, w) {
      c.layout(BoxConstraints.tightFor(width: w), parentUsesSize: true);
      return c.size.height;
    });
    final colX = [0.0];
    for (final w in cols) {
      colX.add(colX.last + w);
    }
    final rowY = [0.0];
    for (final h in rows) {
      rowY.add(rowY.last + h);
    }
    for (final c in _children) {
      final pd = _pd(c);
      if (!_shown(c) || pd.row >= _rows) {
        c.layout(const BoxConstraints.tightFor(width: 0, height: 0));
        pd.offset = Offset.zero;
        continue;
      }
      final colEnd = math.min(pd.col + pd.colspan, _cols);
      final rowEnd = math.min(pd.row + pd.rowspan, _rows);
      c.layout(BoxConstraints.tightFor(width: colX[colEnd] - colX[pd.col], height: rowY[rowEnd] - rowY[pd.row]));
      pd.offset = Offset(colX[pd.col], rowY[pd.row]);
    }
    columnWidths = List.unmodifiable(cols);
    size = _size(constraints, cols, rows);
  }

  /// The column widths of the last layout; their sum is wider than [size]
  /// only when the columns' minimums do not fit (the table overflows).
  @visibleForTesting
  List<double> columnWidths = const [];

  /// True when the columns' minimums do not fit: the cells are then clipped
  /// to the table, not painted over its neighbours (FP-214 R1, N1).
  bool get overflows => columnWidths.fold<double>(0, (a, b) => a + b) > size.width + 0.5;

  final _clip = LayerHandle<ClipRectLayer>();

  @override
  void paint(PaintingContext context, Offset offset) {
    void cells(PaintingContext context, Offset offset) {
      for (final c in _children) {
        if (_shown(c) && c.size.width > 0) context.paintChild(c, offset + _pd(c).offset);
      }
    }

    if (overflows) {
      _clip.layer = context.pushClipRect(needsCompositing, offset, Offset.zero & size, cells, oldLayer: _clip.layer);
    } else {
      _clip.layer = null;
      cells(context, offset);
    }
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// The sheet's page: at least [floor] wide, and never narrower than its
/// content's min-content (its tables' columns at their minimums), so, as in
/// a browser, a sheet that cannot fit makes the page wider (the caller
/// scrolls it sideways) and nothing is clipped or broken (FP-214 R1, N1).
class CssPage extends SingleChildRenderObjectWidget {
  const CssPage({super.key, required this.floor, required Widget super.child});

  final double floor;

  @override
  RenderCssPage createRenderObject(BuildContext context) => RenderCssPage(floor);

  @override
  void updateRenderObject(BuildContext context, RenderCssPage renderObject) => renderObject.floor = floor;
}

class RenderCssPage extends RenderProxyBox {
  RenderCssPage(this._floor);

  double _floor;
  set floor(double v) {
    if (v == _floor) return;
    _floor = v;
    markNeedsLayout();
  }

  /// The page's width for [constraints].
  double widthFor(BoxConstraints constraints) {
    final min = child == null ? 0.0 : child!.getMinIntrinsicWidth(double.infinity);
    return constraints.constrainWidth(math.max(_floor, min));
  }

  @override
  double computeMinIntrinsicWidth(double height) => math.max(_floor, super.computeMinIntrinsicWidth(height));

  @override
  double computeMaxIntrinsicWidth(double height) => math.max(_floor, super.computeMaxIntrinsicWidth(height));

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final w = widthFor(constraints);
    final c = BoxConstraints(minWidth: w, maxWidth: w, minHeight: constraints.minHeight, maxHeight: constraints.maxHeight);
    return child == null ? c.constrain(Size.zero) : child!.getDryLayout(c);
  }

  @override
  void performLayout() {
    final w = widthFor(constraints);
    final c = BoxConstraints(minWidth: w, maxWidth: w, minHeight: constraints.minHeight, maxHeight: constraints.maxHeight);
    if (child == null) {
      size = c.constrain(Size.zero);
      return;
    }
    child!.layout(c, parentUsesSize: true);
    size = child!.size;
  }
}
