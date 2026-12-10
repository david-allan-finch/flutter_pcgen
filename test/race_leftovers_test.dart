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

// FP-64: the PRE fixes the race work needed, and the race panel's skill
// text. On the real data these are checked by
// test/compat/race_leftovers_compat_test.dart.
import 'package:flutter_pcgen/src/gui2/tabs/race_info_tab.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_test/flutter_test.dart';

/// Variables only; everything else is not asked for here.
class _Vars implements PrereqContext {
  @override
  int? moveOf(String kind) => null; // FP-84: speeds not known here

  _Vars(this.vars);
  final Map<String, double> vars;
  @override
  double getVariable(String name) => vars[name] ?? 0;
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

bool judge(String pre, Map<String, double> vars) =>
    ParsedPrereq.parse(pre)!.evaluate(_Vars(vars));

/// Base size and age set only (FP-64 rework).
class _Body implements PrereqContext {
  @override
  int? moveOf(String kind) => null; // FP-84: speeds not known here

  _Body({this.baseSizeKey = 'M', this.sizeKey = 'M', this.ageSetIndex = 0, this.names = const {}});
  @override
  final String baseSizeKey;
  @override
  final String sizeKey;
  @override
  final int ageSetIndex;
  final Map<String, int> names;
  @override
  int ageSetNamed(String name) => names[name] ?? -1;
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

bool _judgeBody(String pre, _Body ctx) => ParsedPrereq.parse(pre)!.evaluate(ctx);

/// Race key and TYPEs only (PRERACE).
class _Race implements PrereqContext {
  @override
  int? moveOf(String kind) => null; // FP-84: speeds not known here

  _Race(this.raceKey, [this.raceTypes = const []]);
  @override
  final String raceKey;
  @override
  final List<String> raceTypes;
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

bool judgeRace(String pre, String race, [List<String> types = const []]) =>
    ParsedPrereq.parse(pre)!.evaluate(_Race(race, types));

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
    test('review F3: a comma inside () or [] does not split a pair (Java ParsingSeparator)', () {
      expect(ParsedPrereq.splitTopLevel('count("ABILITIES","CATEGORY=Special Ability","NAME=X"),3'),
          ['count("ABILITIES","CATEGORY=Special Ability","NAME=X")', '3']);
      expect(ParsedPrereq.splitTopLevel('A,[B,C],max(D,E),1'), ['A', '[B,C]', 'max(D,E)', '1']);
      // One pair: the formula's value (looked up whole here) against 3.
      const pre = 'PREVARLT:count("ABILITIES","NAME=X"),3';
      expect(judge(pre, {'count("ABILITIES","NAME=X")': 1}), isTrue);
      expect(judge(pre, {'count("ABILITIES","NAME=X")': 5}), isFalse);
    });
    test('review F3: an odd count passes (a STUB says so) rather than judging half', () {
      expect(judge('PREVARGTEQ:A,1,B', {}), isTrue);
    });
  });

  group("PRERACE as Java's PreRaceTester (rework: monsters' senses)", () {
    const doppel = ['Humanoid', 'RACETYPE:Monstrous Humanoid', 'RACESUBTYPE:Shapechanger'];
    test('% is any race; none chosen fails', () {
      expect(judgeRace('PRERACE:1,%', 'Doppelganger'), isTrue);
      expect(judgeRace('PRERACE:1,%', ''), isFalse);
    });
    test('Name% matches the start of the key; a plain name is the whole key', () {
      expect(judgeRace('PRERACE:1,Elf%', 'Elf (Wood)'), isTrue);
      expect(judgeRace('PRERACE:1,Elf', 'Elf (Wood)'), isFalse);
      expect(judgeRace('PRERACE:1,Elf', 'Half-Elf'), isFalse, reason: 'was a substring match');
      expect(judgeRace('PRERACE:1,elf', 'Elf'), isTrue);
    });
    test('RACETYPE=, RACESUBTYPE=, TYPE=', () {
      expect(judgeRace('PRERACE:1,RACETYPE=Monstrous Humanoid', 'Doppelganger', doppel), isTrue);
      expect(judgeRace('PRERACE:1,RACETYPE=Giant', 'Doppelganger', doppel), isFalse);
      expect(judgeRace('PRERACE:1,RACESUBTYPE=Shapechanger', 'Doppelganger', doppel), isTrue);
      expect(judgeRace('PRERACE:1,TYPE=Humanoid', 'Doppelganger', doppel), isTrue);
      expect(judgeRace('!PRERACE:1,RACETYPE=Monstrous Humanoid', 'Human', ['RACETYPE:Humanoid']), isTrue);
    });
    test('N of the list', () {
      expect(judgeRace('PRERACE:2,Elf,%', 'Elf'), isTrue);
      expect(judgeRace('PRERACE:2,Elf,Dwarf', 'Elf'), isFalse);
    });
  });

  group('PREBASESIZE and PREAGESET (rework: Pathfinder Size Tracker and Age)', () {
    test('base size by size order', () {
      expect(_judgeBody('PREBASESIZEEQ:M', _Body()), isTrue);
      expect(_judgeBody('PREBASESIZEEQ:S', _Body()), isFalse);
      expect(_judgeBody('PREBASESIZEEQ:S', _Body(baseSizeKey: 'S')), isTrue);
      expect(_judgeBody('PREBASESIZEGTEQ:M', _Body(baseSizeKey: 'L')), isTrue);
      expect(_judgeBody('PREBASESIZELT:M', _Body(baseSizeKey: 'L')), isFalse);
      // Review N1: size names as well as letters.
      expect(_judgeBody('PREBASESIZEEQ:Medium', _Body()), isTrue);
      expect(_judgeBody('PREBASESIZEGT:Medium', _Body(baseSizeKey: 'Large')), isTrue);
      expect(_judgeBody('PREBASESIZELT:Large', _Body(baseSizeKey: 'S')), isTrue);
      expect(_judgeBody('PREBASESIZEEQ:Colossal', _Body(baseSizeKey: 'H')), isFalse);
    });
    test('FP-68 point 8: PRESIZE by size order, names or letters', () {
      expect(_judgeBody('PRESIZEEQ:Medium', _Body()), isTrue);
      expect(_judgeBody('PRESIZEEQ:M', _Body(sizeKey: 'Medium')), isTrue);
      expect(_judgeBody('PRESIZEEQ:Large', _Body()), isFalse);
      expect(_judgeBody('PRESIZENEQ:Medium', _Body()), isFalse);
      expect(_judgeBody('PRESIZENEQ:Small', _Body()), isTrue);
      expect(_judgeBody('PRESIZEGT:Small', _Body()), isTrue);
      expect(_judgeBody('PRESIZEGT:Medium', _Body()), isFalse);
      expect(_judgeBody('PRESIZELT:Huge', _Body(sizeKey: 'L')), isTrue);
    });
    test('age set: PREAGESET is index >= the named set', () {
      final names = {'Youth': 1, 'Adult': 2, 'Venerable': 5};
      expect(_judgeBody('PREAGESET:1,Adult', _Body(ageSetIndex: 2, names: names)), isTrue);
      expect(_judgeBody('PREAGESET:1,Venerable', _Body(ageSetIndex: 2, names: names)), isFalse);
      expect(_judgeBody('!PREAGESET:1,Venerable', _Body(ageSetIndex: 2, names: names)), isTrue);
      expect(_judgeBody('PREAGESETEQ:1,Youth', _Body(ageSetIndex: 1, names: names)), isTrue);
    });
    test('an age set name the bio set does not know fails, as Java (no bio set yet: FP-34)', () {
      expect(_judgeBody('PREAGESET:1,Youth', _Body()), isFalse);
      expect(_judgeBody('!PREAGESET:1,Old', _Body()), isTrue);
    });
  });

  test("race panel: a TYPE= skill target is named, not shown raw (point 8)", () {
    expect(raceSkillTargetText('TYPE=Craft (Stonemasonry)'), 'skills of type Craft (Stonemasonry)');
    expect(raceSkillTargetText('Craft (Armorsmithing)'), 'Craft (Armorsmithing)');
  });
}
