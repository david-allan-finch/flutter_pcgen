// FP-63 N1/N2: COMPANIONMOD's FOLLOWER token as Java's companionmod
// FollowerToken on AbstractTokenWithSeparator: the separator is '|' (not at
// the start or end, not doubled); the class list is split on ',' with empty
// parts skipped (StringTokenizer); a level that Integer.valueOf can't read is
// Java's "Token processing failed" (TokenSupport), with nothing stored.
import 'package:flutter_pcgen/src/cdom/enumeration/integer_key.dart';
import 'package:flutter_pcgen/src/core/character/companion_mod.dart';
import 'package:flutter_pcgen/src/persistence/lst/companion_mod_loader.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  (String?, CompanionMod) parse(String value) {
    final m = CompanionMod();
    return (CompanionModLoader.companionModToken(null, m, 'FOLLOWER', value), m);
  }

  test("N1: empty ',' parts are skipped, as Java's StringTokenizer", () {
    final (err, m) = parse(',Druid,,Ranger,=4');
    expect(err, isNull);
    expect(m.getMapFor(CompanionMod.appliedVariableKey), {'Druid': 4, 'Ranger': 4});
    expect(m.getInt(IntegerKey.level), 4);
  });

  test("N1: '|' at the start or end, or doubled, fails", () {
    expect(parse('|Druid=4').$1, contains('may not start with |'));
    expect(parse('Druid=4|').$1, contains('may not end with |'));
    expect(parse('Dru||id=4').$1, contains('double separator ||'));
  });

  test("N2: a level Java's Integer.valueOf can't read fails, nothing stored", () {
    for (final v in ['Druid=x', 'Druid=', 'Druid=0x10', 'Druid= 4', 'Druid=4.0']) {
      final (err, m) = parse(v);
      expect(err, 'Token processing failed', reason: v);
      expect(m.getMapFor(CompanionMod.appliedVariableKey), isEmpty, reason: v);
    }
    expect(parse('Druid=+3').$2.getMapFor(CompanionMod.appliedVariableKey), {'Druid': 3});
    expect(parse('Druid=-1').$2.getMapFor(CompanionMod.appliedVariableKey), {'Druid': -1});
  });

  test("Java's other errors stay: no '=', more than one '='", () {
    expect(parse('Druid').$1, 'No = in token.');
    expect(parse('Druid=4=5').$1, 'Too many = in token.');
  });
}
