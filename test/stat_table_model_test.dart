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
