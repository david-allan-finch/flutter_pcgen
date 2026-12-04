// FP-50 point 3: a PCG ability line's pool category round-trips, as Java's
// PCGVer2Parser / PCGVer2Creator.appendAbilityLines write it
// (pcgen-java 798dca368e): `ABILITY:<pool>|TYPE:NORMAL|CATEGORY:<own
// category>|KEY:...`, one group per pool sorted by key, each followed by
// its USERPOOL line. Before FP-50 `ABILITY:Combat Feat|...|CATEGORY:FEAT`
// came back as `ABILITY:FEAT|...|CATEGORY:FEAT` (138 such lines in Java's
// test PCG files). Strings only: nothing is saved to disk.

import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_test/flutter_test.dart';

const lines = [
  'ABILITY:Android Upgrade Slot|TYPE:NORMAL|CATEGORY:Racial Trait|KEY:Upgrade ~ Armor|TYPE:Racial|DESC:',
  'ABILITY:Combat Feat|TYPE:NORMAL|CATEGORY:FEAT|KEY:Barricade|TYPE:Combat|DESC:Quick cover.',
  'ABILITY:Combat Feat|TYPE:NORMAL|CATEGORY:FEAT|KEY:Deadly Aim|TYPE:Combat|DESC:Weak points.',
  'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Fleet|TYPE:Combat|DESC:Faster.',
  'ABILITY:Faction|TYPE:NORMAL|CATEGORY:Internal|KEY:Abolitionist Front|TYPE:Faction|DESC:',
];

void main() {
  test('pool categories come back as written, grouped by pool in key order with USERPOOL lines', () {
    final source = [
      'PCGVERSION:2.0',
      'CHARACTERNAME:Pool Test',
      // Deliberately out of Java's order: the writer sorts the pools.
      lines[4], lines[1], lines[3], lines[0], lines[2],
    ].join('\n');
    final c = PCGCharacterIO.read(source);
    final out = PCGCharacterIO.write(c).split(RegExp(r'\r?\n'));
    final abilityBlock = out.where((l) => l.startsWith('ABILITY:') || l.startsWith('USERPOOL:')).toList();
    expect(abilityBlock, [
      lines[0],
      'USERPOOL:Android Upgrade Slot|POOLPOINTS:0.0',
      lines[1],
      lines[2],
      'USERPOOL:Combat Feat|POOLPOINTS:0.0',
      lines[3],
      'USERPOOL:FEAT|POOLPOINTS:0.0',
      lines[4],
      'USERPOOL:Faction|POOLPOINTS:0.0',
    ]);
  });
}
