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

// FP-92 ac-check: the ability modifier is floor((score - 10) / 2), as the
// data's STATMOD floor(SCORE/2)-5. `~/ 2` rounds toward zero, so a score of
// 7 gave -1 where Java has -2.
import 'package:flutter_pcgen/src/gui2/tabs/summary/stat_table_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('modifiers round down for odd scores below 10', () {
    final m = StatTableModel()
      ..setData([
        for (final s in [3, 7, 8, 9, 10, 11, 18]) (name: 'S$s', base: s, racial: 0, other: 0),
      ]);
    expect([for (var r = 0; r < m.rowCount; r++) m.modifier(r)], [-4, -2, -1, -1, 0, 0, 4]);
  });
}
