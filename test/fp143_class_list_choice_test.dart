// FP-143 part 3: SPELLLIST and SKILLLIST on a class line, as Java's
// SpelllistToken / SkilllistToken: "count|list|list" is one choice, the last
// token wins, and a token Java refuses is dropped. The inputs are Java's
// SpellListTokenTest and SkillListTokenTest's.
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test("Java's refused SPELLLIST / SKILLLIST values are refused", () {
    for (final v in [
      'String', '1', '1|', '|TestWP1', '1||TestWP1', 'NaN|TestWP1', 'x|TestWP1|TestWP2', '1|TYPE=Test',
      '|TestWP1|TestWP2', '1|TestWP1|', '0|TestWP1', '-1|TestWP1|TestWP2', '1|TestWP2||TestWP1',
      '1|ALL|TestWP1', '1|TestWP1|ALL', '1|TestWP3|ALL', '',
    ]) {
      expect(classListChoiceValid(v), isFalse, reason: v);
    }
  });

  test("Java's accepted values are kept", () {
    for (final v in [
      '1|String', '1|DOMAIN.String', '1|TestWP1.TestWP2', '1|ALL', '1|TestWP1|TestWP2',
      '1|DOMAIN.TestWP1', '2|TestWP1|TestWP2|DOMAIN.AestWP3',
    ]) {
      expect(classListChoiceValid(v), isTrue, reason: v);
    }
  });
}
