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

// FP-214: the CSS table layout's rules (css_table_layout.dart), on boxes of
// known sizes: no column below its content's minimum, the rest of the width
// by the shares, spans, hidden columns, and rows as tall as their cells.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_pcgen/src/gui2/csheet/css_table_layout.dart';
import 'package:flutter_test/flutter_test.dart';

/// A box whose min-content width is [w] (as text's longest word) and whose
/// natural height is [h].
Widget box(double w, double h, [Key? key]) =>
    ConstrainedBox(key: key, constraints: BoxConstraints(minWidth: w, minHeight: h));

Future<RenderCssTable> lay(WidgetTester tester, double width, List<double> shares, int rows, List<CssCell> cells) async {
  await tester.pumpWidget(Directionality(
    textDirection: TextDirection.ltr,
    child: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
          width: width,
          child: CssTable(key: const Key('t'), shares: shares, rows: rows, children: cells)),
    ),
  ));
  return tester.renderObject<RenderCssTable>(find.byKey(const Key('t')));
}

Size sizeOf(WidgetTester tester, String k) => tester.getSize(find.byKey(Key(k)));

void main() {
  testWidgets('the width is shared by the shares when every minimum fits', (tester) async {
    final t = await lay(tester, 300, [1, 2], 1, [
      CssCell(row: 0, col: 0, child: box(10, 10)),
      CssCell(row: 0, col: 1, child: box(10, 10)),
    ]);
    expect(t.columnWidths, [100, 200]);
  });

  testWidgets("no column is narrower than its widest content (a browser's min-content)", (tester) async {
    // 50/50 of 200 would give 100 each; the first needs 150.
    final t = await lay(tester, 200, [1, 1], 2, [
      CssCell(row: 0, col: 0, child: box(150, 10)),
      CssCell(row: 0, col: 1, child: box(10, 10)),
      CssCell(row: 1, col: 0, child: box(20, 10)),
      CssCell(row: 1, col: 1, child: box(20, 10)),
    ]);
    expect(t.columnWidths, [150, 50], reason: 'the other column gives the width back, down to its minimum');
    expect(t.size.width, 200);
  });

  testWidgets('a spanning cell wider than its columns widens them by their shares', (tester) async {
    // (The test view is 800 px wide.)
    final t = await lay(tester, 700, [1, 3, 6], 2, [
      CssCell(row: 0, col: 0, colspan: 2, child: box(500, 10)),
      CssCell(row: 0, col: 2, child: box(10, 10)),
      CssCell(row: 1, col: 0, child: box(10, 10)),
      CssCell(row: 1, col: 1, child: box(10, 10)),
      CssCell(row: 1, col: 2, child: box(10, 10)),
    ]);
    // Each column's own minimum is 10; the 480 more the span needs is added
    // 1:3, by their shares; the third column gives back the excess.
    expect(t.columnWidths[0], closeTo(130, 0.01));
    expect(t.columnWidths[1], closeTo(370, 0.01));
    expect(t.columnWidths.reduce((a, b) => a + b), closeTo(700, 0.01));
  });

  testWidgets('when the minimums cannot fit, every column is at its minimum (the table is wider)', (tester) async {
    final t = await lay(tester, 100, [1, 1], 1, [
      CssCell(row: 0, col: 0, child: box(80, 10)),
      CssCell(row: 0, col: 1, child: box(70, 10)),
    ]);
    expect(t.columnWidths, [80, 70]);
  });

  testWidgets('a hidden column (share 0) takes no width and its cells are not laid out to show', (tester) async {
    final t = await lay(tester, 300, [1, 0, 1], 1, [
      CssCell(row: 0, col: 0, child: box(10, 10)),
      CssCell(row: 0, col: 1, child: box(90, 10, const Key('hidden'))),
      CssCell(row: 0, col: 2, child: box(10, 10)),
    ]);
    expect(t.columnWidths, [150, 0, 150]);
    expect(sizeOf(tester, 'hidden'), Size.zero);
  });

  testWidgets('rows are as tall as their tallest cell; a rowspan cell spans its rows and every cell fills its rows',
      (tester) async {
    await lay(tester, 200, [1, 1], 2, [
      CssCell(row: 0, col: 0, rowspan: 2, child: box(10, 100, const Key('span'))),
      CssCell(row: 0, col: 1, child: box(10, 20, const Key('r0'))),
      CssCell(row: 1, col: 1, child: box(10, 30, const Key('r1'))),
    ]);
    expect(sizeOf(tester, 'span'), const Size(100, 100));
    expect(sizeOf(tester, 'r0'), const Size(100, 20));
    expect(sizeOf(tester, 'r1'), const Size(100, 80), reason: 'the last spanned row takes the extra height');
    expect(tester.getTopLeft(find.byKey(const Key('r1'))).dy, 20);
  });

  testWidgets('a word in a narrow share is not broken: its column is as wide as the word', (tester) async {
    await tester.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 400,
          child: CssTable(shares: [1, 99], rows: 1, children: [
            CssCell(row: 0, col: 0, child: Text('Constitution', key: Key('word'))),
            CssCell(row: 0, col: 1, child: Text('x')),
          ]),
        ),
      ),
    ));
    final p = tester.renderObject<RenderParagraph>(find.descendant(of: find.byKey(const Key('word')), matching: find.byType(RichText)));
    expect(p.didExceedMaxLines, isFalse);
    final one = (TextPainter(text: p.text, textDirection: TextDirection.ltr)..layout()).height;
    expect(p.size.height, closeTo(one, 0.5), reason: 'one line');
  });

  testWidgets('its intrinsic widths are the columns minimums and natural widths (it can sit in a Flutter Table)',
      (tester) async {
    final t = await lay(tester, 300, [1, 1], 1, [
      CssCell(row: 0, col: 0, child: box(40, 10)),
      CssCell(row: 0, col: 1, child: box(60, 10)),
    ]);
    expect(t.getMinIntrinsicWidth(double.infinity), 100);
    expect(t.getMaxIntrinsicWidth(double.infinity), 100);
    expect(t.getMinIntrinsicHeight(300), 10);
  });

  testWidgets('with no width limit (a horizontal scroll), each column is as wide as its content (R1, N4)',
      (tester) async {
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: CssTable(key: const Key('t'), shares: const [1, 9], rows: 1, children: [
          const CssCell(row: 0, col: 0, child: Text('three short words', key: Key('a'))),
          CssCell(row: 0, col: 1, child: box(60, 10)),
        ]),
      ),
    ));
    final t = tester.renderObject<RenderCssTable>(find.byKey(const Key('t')));
    final p = tester.renderObject<RenderParagraph>(find.descendant(of: find.byKey(const Key('a')), matching: find.byType(RichText)));
    final line = p.getMaxIntrinsicWidth(double.infinity);
    expect(line, greaterThan(p.getMinIntrinsicWidth(double.infinity)));
    expect(t.columnWidths, [line, 60], reason: 'the text on one line, not at its longest word');
    expect(t.size.width, line + 60);
  });

  testWidgets('dry layout gives the size layout gives (R1, N4)', (tester) async {
    final t = await lay(tester, 300, [1, 2], 2, [
      CssCell(row: 0, col: 0, rowspan: 2, child: box(10, 70)),
      CssCell(row: 0, col: 1, child: box(150, 20)),
      CssCell(row: 1, col: 1, child: box(10, 30)),
    ]);
    for (final c in [
      const BoxConstraints(maxWidth: 300),
      const BoxConstraints(maxWidth: 120),
      const BoxConstraints(),
      BoxConstraints.tight(const Size(300, 200)),
    ]) {
      final dry = t.getDryLayout(c);
      t.layout(c, parentUsesSize: true);
      expect(dry, t.size, reason: '$c');
    }
  });

  testWidgets('when the minimums cannot fit, the cells are clipped to the table, not painted past it (R1, N1)',
      (tester) async {
    final t = await lay(tester, 100, [1, 1], 1, [
      CssCell(row: 0, col: 0, child: box(80, 10)),
      CssCell(row: 0, col: 1, child: box(70, 10)),
    ]);
    expect(t.overflows, isTrue);
    expect(t, paints..clipRect(rect: Offset.zero & t.size));
    final fits = await lay(tester, 300, [1, 1], 1, [
      CssCell(row: 0, col: 0, child: box(80, 10)),
      CssCell(row: 0, col: 1, child: box(70, 10)),
    ]);
    expect(fits.overflows, isFalse);
    expect(fits, isNot(paints..clipRect()), reason: 'no clip when it fits');
  });

  // A nowrap Text (softWrap: false, as the renderer makes it) reports its
  // whole line as its min-content in Flutter, so no wrapper is needed.
  testWidgets('a nowrap cell keeps its whole line: its min-content is the line (R1, N2)', (tester) async {
    const line = 'SPECIAL PROPERTIES OF THE ARMOUR';
    await tester.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 500,
          child: CssTable(key: Key('t'), shares: [1, 99], rows: 1, children: [
            CssCell(row: 0, col: 0, child: Text(line, softWrap: false, overflow: TextOverflow.ellipsis)),
            CssCell(row: 0, col: 1, child: Text('x')),
          ]),
        ),
      ),
    ));
    final p = tester.renderObject<RenderParagraph>(find.byType(RichText).first);
    final whole = (TextPainter(text: p.text, textDirection: TextDirection.ltr)..layout()).width;
    final t = tester.renderObject<RenderCssTable>(find.byKey(const Key('t')));
    expect(t.columnWidths[0], greaterThanOrEqualTo(whole - 0.01));
    expect(p.didExceedMaxLines, isFalse, reason: 'not ellipsized');
  });

  testWidgets('the page is its floor wide, and wider when its content cannot fit (R1, N1)', (tester) async {
    Future<double> page(double floor, double content) async {
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: CssPage(key: const Key('p'), floor: floor, child: box(content, 10)),
        ),
      ));
      return tester.getSize(find.byKey(const Key('p'))).width;
    }

    expect(await page(500, 300), 500);
    expect(await page(500, 650), 650, reason: 'never narrower than its min-content');
    final r = tester.renderObject<RenderCssPage>(find.byKey(const Key('p')));
    expect(r.getDryLayout(r.constraints), r.size);
    expect(r.getMinIntrinsicWidth(double.infinity), 650);
  });
}
