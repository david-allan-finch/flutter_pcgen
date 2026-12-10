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

// FP-182: PREABILITY / PREFEAT match an ability's key exactly (case
// ignored), as Java 798 PrerequisiteUtilities.passesAbilityTest (195:
// abilityKey.equalsIgnoreCase(strippedKey)). A lone CATEGORY= is the key ANY
// (PreAbilityParser.extractCategory 131), which counts every ability of the
// category (passesAbilityTest 179). '%' is a wildcard only in a choice
// (dealWithSubKey / countSubKeyWildcardMatch), never in the key.

import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_test/flutter_test.dart';

class _Ctx extends PrereqContext {
  _Ctx(this.held, {this.types = const {}});
  final Map<String, List<String>> held; // category -> keys ("Key" or "Key|choice")
  final Map<String, List<String>> types; // key -> TYPEs

  @override
  List<String> selectedAbilityKeys([String? category]) =>
      category == null ? [for (final l in held.values) ...l] : held[category] ?? const [];

  @override
  List<String> abilityTypes(String key, [String? category]) => types[key] ?? const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

bool _pre(String text, _Ctx ctx) => ParsedPrereq.parse(text)!.evaluate(ctx);

void main() {
  // pf_Cleric: the class grants the Special Ability "Cleric" (its favoured
  // class marker) and "Cleric ~ Channel Positive Energy".
  final cleric = _Ctx({
    'Special Ability': ['Cleric', 'Cleric ~ Channel Positive Energy'],
    'FEAT': ['Power Attack', 'Skill Focus|Perception'],
  });

  test('the Cleric case: a held "Cleric" does not pass a PRE for "Cleric ~ Channel Negative Energy"', () {
    expect(_pre('PREABILITY:1,CATEGORY=Special Ability,Cleric ~ Channel Negative Energy', cleric), isFalse);
    expect(_pre('PREABILITY:1,CATEGORY=Special Ability,Cleric ~ Channel Positive Energy', cleric), isTrue);
    expect(_pre('!PREABILITY:1,CATEGORY=Special Ability,Cleric ~ Channel Negative Energy', cleric), isTrue);
  });

  test('an exact key passes, case ignored; the choice part of a held key is not part of the key', () {
    expect(_pre('PREABILITY:1,CATEGORY=FEAT,Power Attack', cleric), isTrue);
    expect(_pre('PREFEAT:1,power attack', cleric), isTrue);
    expect(_pre('PREABILITY:1,CATEGORY=FEAT,Skill Focus', cleric), isTrue);
    expect(_pre('PREABILITY:1,CATEGORY=Special Ability,Cleric', cleric), isTrue);
  });

  test('a near name does not pass, either way round', () {
    // asked is longer than held (the old n.startsWith(baseKey))
    expect(_pre('PREABILITY:1,CATEGORY=FEAT,Power Attack Improved', cleric), isFalse);
    // asked is shorter than held (the old baseKey.startsWith(n))
    expect(_pre('PREABILITY:1,CATEGORY=FEAT,Power', cleric), isFalse);
    expect(_pre('PREABILITY:1,CATEGORY=Special Ability,Cleric ~ Channel', cleric), isFalse);
    // two of two needed, one exact and one near
    expect(_pre('PREABILITY:2,CATEGORY=FEAT,Power Attack,Skill', cleric), isFalse);
    expect(_pre('PREABILITY:2,CATEGORY=FEAT,Power Attack,Skill Focus', cleric), isTrue);
  });

  test('the wildcard: % in a choice matches a choice by its start; % in the key is no wildcard', () {
    expect(_pre('PREABILITY:1,CATEGORY=FEAT,Skill Focus (Per%)', cleric), isTrue);
    expect(_pre('PREABILITY:1,CATEGORY=FEAT,Skill Focus (Ste%)', cleric), isFalse);
    expect(_pre('PREABILITY:1,CATEGORY=FEAT,Skill Focus (Perception)', cleric), isTrue);
    expect(_pre('PREABILITY:1,CATEGORY=FEAT,Power%', cleric), isFalse);
  });

  test('ANY: a lone CATEGORY= (or the key ANY) counts every ability of the category', () {
    expect(_pre('PREABILITY:1,CATEGORY=Special Ability', cleric), isTrue);
    expect(_pre('PREABILITY:3,CATEGORY=Special Ability', cleric), isFalse);
    expect(_pre('PREABILITY:2,CATEGORY=FEAT,ANY', cleric), isTrue);
    expect(_pre('PREABILITY:1,CATEGORY=Mythic Path', cleric), isFalse);
    final none = _Ctx({'FEAT': []});
    expect(_pre('PREABILITY:1,CATEGORY=FEAT', none), isFalse);
  });

  // R1 (ac-check undo 3): the key ANY beside another key. Java judges each
  // key on its own (passesAbilityTest 179: keyIsAny = "ANY" ignoring case),
  // so ANY passes on any held ability of the category even when the other
  // key names nothing held. Here the lone-CATEGORY form cannot stand in.
  test('the key ANY beside a named key counts every ability of the category', () {
    expect(_pre('PREABILITY:1,CATEGORY=FEAT,ANY,No Such Feat', cleric), isTrue);
    expect(_pre('PREABILITY:1,CATEGORY=FEAT,No Such Feat,any', cleric), isTrue);
    expect(_pre('PREABILITY:1,CATEGORY=FEAT,No Such Feat', cleric), isFalse);
    expect(_pre('PREABILITY:1,CATEGORY=FEAT,ANY,No Such Feat', _Ctx({'FEAT': []})), isFalse);
  });

  test('TYPE= still counts by the ability type', () {
    final ctx = _Ctx({'FEAT': ['Power Attack']}, types: {'Power Attack': ['Combat', 'General']});
    expect(_pre('PREABILITY:1,CATEGORY=FEAT,TYPE=Combat', ctx), isTrue);
    expect(_pre('PREABILITY:1,CATEGORY=FEAT,TYPE=Metamagic', ctx), isFalse);
  });
}
