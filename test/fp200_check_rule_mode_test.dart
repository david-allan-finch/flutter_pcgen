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

// FP-200: Globals.checkRule with no mode uses the current game mode, as
// Java's Globals.checkRule (798: 531-546, SettingsHandler.getGameAsProperty()),
// which SourceFileLoader sets (SettingsHandler.setGame). KitSkill (SKILLMAX)
// and SpellSupportForPCClass (BONUSSPELLKNOWN) call it with no mode; both
// are uncompiled stubs (analysis_options excludes them), so the test asks
// Globals.checkRule as they do. The
// rule is found ignoring case (silentlyGetConstructedCDOMObject); the
// user's choice by the key as written (Java's ruleCheckMap is a HashMap).
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/core/settings_handler.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late GameMode before;
  setUp(() => before = SettingsHandler.getGameAsProperty());
  tearDown(() {
    if (SystemCollections.getGameModeNamed(before.getName()) == null) SystemCollections.addToGameModeList(before);
    SettingsHandler.setGame(before.getName());
  });

  GameMode current(String name, Map<String, bool> rules) {
    final gm = GameMode(name)..ruleDefaults.addAll(rules);
    SystemCollections.addToGameModeList(gm);
    SettingsHandler.setGame(name);
    expect(SettingsHandler.getGameAsProperty(), same(gm));
    return gm;
  }

  test("SKILLMAX and BONUSSPELLKNOWN left at the current mode's default", () {
    current('Fp200Yes', {'SKILLMAX': true, 'BONUSSPELLKNOWN': true});
    expect(Globals.checkRule('SKILLMAX'), isTrue, reason: 'as kit_skill.dart asks');
    expect(Globals.checkRule('BONUSSPELLKNOWN'), isTrue, reason: 'as spell_support_for_pc_class.dart asks');
    current('Fp200No', {'SKILLMAX': false, 'BONUSSPELLKNOWN': false});
    expect(Globals.checkRule('SKILLMAX'), isFalse);
    expect(Globals.checkRule('BONUSSPELLKNOWN'), isFalse);
  });

  test("a rule the current mode lacks is false, even with a user's choice", () {
    current('Fp200None', {});
    SettingsHandler.setRuleCheck('FP200ONLYUSER', true);
    expect(Globals.checkRule('FP200ONLYUSER'), isFalse);
  });

  test('a mode given wins over the current one', () {
    final other = GameMode('Fp200Other')..ruleDefaults['FP200R'] = true;
    current('Fp200Cur', {'FP200R': false});
    expect(Globals.checkRule('FP200R'), isFalse);
    expect(Globals.checkRule('FP200R', other), isTrue);
  });

  test("the rule's name in any case; the user's choice by the key as written", () {
    current('Fp200Case', {'FP200CASE': true, 'FP200SET': true});
    expect(Globals.checkRule('fp200case'), isTrue);
    expect(Globals.checkRule('Fp200Case'), isTrue);
    SettingsHandler.setRuleCheck('FP200SET', false);
    expect(Globals.checkRule('FP200SET'), isFalse);
    expect(Globals.checkRule('fp200set'), isTrue, reason: 'the choice was set for FP200SET only: the default');
  });
}
