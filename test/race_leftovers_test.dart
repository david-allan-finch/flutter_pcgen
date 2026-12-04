// FP-64: the PRE fixes the race work needed, and the race panel's skill
// text. On the real data these are checked by
// test/compat/race_leftovers_compat_test.dart.
import 'package:flutter_pcgen/src/gui2/tabs/race_info_tab.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_test/flutter_test.dart';

/// Variables only; everything else is not asked for here.
class _Vars implements PrereqContext {
  _Vars(this.vars);
  final Map<String, double> vars;
  @override
  double getVariable(String name) => vars[name] ?? 0;
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

bool judge(String pre, Map<String, double> vars) =>
    ParsedPrereq.parse(pre)!.evaluate(_Vars(vars));

void main() {
  group('PREMULT parts that hold commas (3.5e Default: Low-Light Vision)', () {
    const lowLight = 'PREMULT:1,[PREVARGTEQ:LowLightRange,1],[PREVARGTEQ:HasLowlightVision,1]';
    test('fails when no part passes', () {
      expect(judge(lowLight, {}), isFalse);
    });
    test('passes when one part passes', () {
      expect(judge(lowLight, {'HasLowlightVision': 1}), isTrue);
      expect(judge(lowLight, {'LowLightRange': 60}), isTrue);
    });
    test('N counts the parts that pass', () {
      const two = 'PREMULT:2,[PREVARGTEQ:A,1],[PREVARGTEQ:B,1],[PREVARGTEQ:C,1]';
      expect(judge(two, {'A': 1}), isFalse);
      expect(judge(two, {'A': 1, 'C': 2}), isTrue);
    });
    test('multParts keeps each part whole', () {
      final (n, parts) = ParsedPrereq.multParts(
          '1,[PRERACE:1,RACESUBTYPE=Mindless],[!PREVARGTEQ:Mindless,1]');
      expect(n, 1);
      expect(parts, ['PRERACE:1,RACESUBTYPE=Mindless', '!PREVARGTEQ:Mindless,1']);
    });
  });

  group('PREVAR', () {
    test('every pair must pass (Totem-Bonded Companion Enlargement)', () {
      const pre = 'PREVARGTEQ:MasterLevel,7,RaceReducedCompanion,1';
      expect(judge(pre, {}), isFalse);
      expect(judge(pre, {'MasterLevel': 7}), isFalse);
      expect(judge(pre, {'MasterLevel': 7, 'RaceReducedCompanion': 1}), isTrue);
    });
    test('a value may be another variable (PF Save Bonus: Poison)', () {
      const pre = '!PREVAREQ:SaveBonus_vs_Poison,SaveBonus_vs_Spells';
      expect(judge(pre, {'SaveBonus_vs_Poison': 2, 'SaveBonus_vs_Spells': 2}), isFalse);
      expect(judge(pre, {'SaveBonus_vs_Poison': 2, 'SaveBonus_vs_Spells': 0}), isTrue);
    });
    test('a number value as before', () {
      expect(judge('PREVARGTEQ:DarkvisionRange,1', {'DarkvisionRange': 60}), isTrue);
      expect(judge('PREVARGTEQ:DarkvisionRange,1', {}), isFalse);
    });
  });

  test("race panel: a TYPE= skill target is named, not shown raw (point 8)", () {
    expect(raceSkillTargetText('TYPE=Craft (Stonemasonry)'), 'skills of type Craft (Stonemasonry)');
    expect(raceSkillTargetText('Craft (Armorsmithing)'), 'Craft (Armorsmithing)');
  });
}
