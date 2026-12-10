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

// FP-189 (35e_Dave: 21 of Java's automatic feats missing), as Java 798:
//   - an ABILITY grant's item "Key(choice)" is the ability Key with that
//     choice (AbilityLst 228-252); a key that is itself an ability keeps
//     its brackets ("Brackets (comment)");
//   - `ABILITY:FEAT|AUTOMATIC|%LIST` on a CHOOSE:ABILITYSELECTION ability
//     grants each of its choices (AbilityLst 215-219, AbilitySelector),
//     decoded as AbilitySelection.decodeFeatSelectionChoice (121-138);
//   - that holds on every grant path: a feat's AUTOMATIC and VIRTUAL
//     grants, a class level line, a chosen feat's choices;
//   - a CHOOSE:ABILITYSELECTION choice shows as "Key (sel)"
//     (AbilitySelection.toString 191-203); a CHOOSE:NOCHOICE grant has one
//     association "" (ASSOCIATEDCOUNT 1).
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/race.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/ability_category_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/ability_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_test/flutter_test.dart';

late Directory tmp;
late DataSet lastDs;

const abilities = [
  'Giver\tCATEGORY:FEAT\tTYPE:G\tSTACK:YES\tMULT:YES\tCHOOSE:ABILITYSELECTION|FEAT|TYPE=T\tABILITY:FEAT|AUTOMATIC|%LIST',
  'VGiver\tCATEGORY:FEAT\tTYPE:G\tSTACK:YES\tMULT:YES\tCHOOSE:ABILITYSELECTION|FEAT|TYPE=T\tABILITY:FEAT|AUTOMATIC|%LIST',
  'Picker\tCATEGORY:FEAT\tTYPE:G\tSTACK:YES\tMULT:YES\tCHOOSE:ABILITYSELECTION|FEAT|TYPE=P\tABILITY:FEAT|AUTOMATIC|%LIST',
  'Plain\tCATEGORY:FEAT\tTYPE:T',
  'Choice\tCATEGORY:FEAT\tTYPE:T\tMULT:YES\tCHOOSE:SKILL|ANY',
  'Brackets (comment)\tCATEGORY:FEAT\tTYPE:T',
  'NoCh\tCATEGORY:FEAT\tTYPE:T\tSTACK:YES\tMULT:YES\tCHOOSE:NOCHOICE',
  'Picked\tCATEGORY:FEAT\tTYPE:P',
  // As pcgen_test_advanced's AutoFeat_ParentThingyType1..8 and ParentThingyType1..8.
  'Parent\tCATEGORY:FEAT\tABILITY:FEAT|AUTOMATIC|Giver(Plain)|Giver(Choice(Ride))|Giver(Brackets (comment))',
  'VParent\tCATEGORY:FEAT\tABILITY:FEAT|VIRTUAL|VGiver(NoCh)',
  // Key(%LIST): the granter's own choices (Java AbilityTargetSelector), as
  // pcgen_test_advanced's "Feat Main" (Feat Choice (%LIST)); with none,
  // nothing (the Bar Ball domain's Weapon Focus(%LIST) in 35e_Bob).
  'Targeter\tCATEGORY:FEAT\tMULT:YES\tCHOOSE:SKILL|ANY\tABILITY:FEAT|AUTOMATIC|Choice(%LIST)',
  'Lone\tCATEGORY:FEAT\tTYPE:X',
  'Lonely\tCATEGORY:FEAT\tABILITY:FEAT|AUTOMATIC|Lone(%LIST)',
];

Future<PcgenTokenContext> sheet() async {
  final f = File('${tmp.path}/abilities.lst')..writeAsStringSync(abilities.join('\n'));
  final ctx = RuntimeLoadContext();
  await AbilityLoader().loadLstFiles(ctx, [CampaignSourceEntry(Campaign(), Uri.file(f.path).toString())]);
  final ds = lastDs = DataSet()..gameModeStr = 'FP189';
  for (final a in ctx.getReferenceContext().getAllConstructed<Ability>(Ability)) {
    ds.addAbilityFlat(a);
  }
  ds.addRace(Race()..setName('Kin'));
  // As pcgen_test_advanced's Test51G: "1 ABILITY:FEAT|AUTOMATIC|DirectApplication_NoStackChoiceFeat(Ride)".
  final cls = PCClass()..setName('Tester');
  cls.addToListFor(ListKey.getConstant<String>('LEVEL_ABILITY_TOKEN_ENTRIES'), '1|FEAT|AUTOMATIC|Choice(Climb)');
  ds.addClass(cls);
  final c = PCGCharacterIO.read([
    'PCGVERSION:2.0',
    'CHARACTERNAME:FP189',
    'RACE:Kin',
    'CLASSABILITIESLEVEL:Tester=1|HITPOINTS:6',
    'CLASS:Tester|LEVEL:1',
    'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Parent|TYPE:',
    'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:VParent|TYPE:',
    // As 35e_Dave's "Choose Feat Selection": the chosen feat's choices grant.
    'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Picker|APPLIEDTO:Picked|TYPE:G',
    'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Targeter|APPLIEDTO:Swim|TYPE:',
    'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Lonely|TYPE:',
  ].join('\n'), dataset: ds)
    ..restoreFromDataset(ds);
  return PcgenTokenContext(c, ds);
}

void main() {
  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('fp189_');
    AbilityCategoryLoader().parseLine(null, 'ABILITYCATEGORY:FEAT\tCATEGORY:FEAT', Uri.parse('file:///abilitycategories.lst'));
  });
  tearDownAll(() => tmp.deleteSync(recursive: true));

  List<String> list(PcgenTokenContext t, String token, String count) =>
      [for (var i = 0; i < t.pcvar(count).toInt(); i++) t.pcstring('$token.$i')];

  test('Key(choice) grants and %LIST chains on every path, shown as Java', () async {
    final t = await sheet();
    expect(list(t, 'FEATAUTO.VISIBLE', 'COUNT[FEATSAUTO]'), [
      'Brackets (comment)', // a key with brackets, through Giver's %LIST
      'Choice (Climb, Ride, Swim)', // the class level line's, Giver's, and Targeter's own (%LIST)
      'Giver (Brackets (comment), Choice (Ride), Plain)', // three grants, one row; "Key (sel)"
      'NoCh', // from VIRTUAL VGiver's AUTOMATIC %LIST
      'Picked', // the chosen Picker's choice
      'Plain',
    ]);
    expect(list(t, 'VFEAT.VISIBLE', 'COUNT[VFEATS]'), ['VGiver (NoCh)']);
    expect(list(t, 'FEAT.VISIBLE', 'COUNT[FEATS]'), ['Lonely', 'Parent', 'Picker (Picked)', 'Targeter (Swim)', 'VParent']);
    expect(list(t, 'FEATAUTO.VISIBLE', 'COUNT[FEATSAUTO]'), isNot(contains(startsWith('Lone '))),
        reason: 'Lone(%LIST) from Lonely, which has no choices: nothing, not "Lone (%LIST)"');
  });

  test('the associations: ABILITYSELECTION as "Key (sel)", NOCHOICE one ""', () async {
    final t = await sheet();
    expect(t.pcstring('ABILITYAUTO.FEAT.VISIBLE.2.ASSOCIATED'), 'Brackets (comment),Choice (Ride),Plain');
    expect(t.pcstring('ABILITYAUTO.FEAT.VISIBLE.2.ASSOCIATEDCOUNT'), '3');
    expect([t.pcstring('ABILITYAUTO.FEAT.VISIBLE.3.ASSOCIATED'), t.pcstring('ABILITYAUTO.FEAT.VISIBLE.3.ASSOCIATEDCOUNT')], ['', '1'],
        reason: 'NoCh, CHOOSE:NOCHOICE');
    expect(t.pcstring('ABILITYAUTO.FEAT.VISIBLE.5.ASSOCIATEDCOUNT'), '0', reason: 'Plain has no CHOOSE');
  });

  test('DataSet.findDecoratedAbility: the whole key first, else the last bracket group', () async {
    await sheet();
    final ds = lastDs;
    String? f(String k) => switch (ds.findDecoratedAbility('FEAT', k)) {
          (final a, final c) => '${a.getKeyName()}|${c.join(';')}',
          null => null,
        };
    expect(f('Brackets (comment)'), 'Brackets (comment)|');
    expect(f('Giver(Choice(Ride))'), 'Giver|Choice(Ride)');
    expect(f('Choice(Ride, Climb)'), 'Choice|Ride;Climb');
    expect(f('Nothing(Ride)'), isNull);
    expect(f('Giver(Plain'), isNull, reason: 'mismatched brackets');
  });
}
