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

// FP-21: a race's granted abilities are checked as Java checks them (the PRE
// tokens on the ABILITY: grant, and the ability's own prerequisites), every
// name on an ABILITY: line is granted, and all their bonuses count, STAT
// included. Small LST data in a temp folder; nothing else is touched.

import 'dart:io';

import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/race.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/persistence/lst/ability_category_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/ability_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_pcgen/src/system/character_manager.dart';
import 'package:flutter_test/flutter_test.dart';

late Directory tmp;
var fileNo = 0;

CampaignSourceEntry entry(String text) {
  final f = File('${tmp.path}/f${fileNo++}.lst')..writeAsStringSync(text);
  return CampaignSourceEntry(Campaign(), Uri.file(f.path).toString());
}

// The shape of the 3.5 RSRD and Pathfinder race chains, with a distinct
// stat for each piece so each one can be seen.
const abilities = [
  // Two names on one line, a subrace grant with Java's !PREABILITY TYPE.x
  // condition, and a trait an alternate trait replaces (Pathfinder's switch
  // on the grant). FP-94: the PRE that stops a grant is the grant's own, as
  // Java; Poise carries the switch only on itself, so it is still granted.
  'Race Traits ~ Elfy\tCATEGORY:Internal'
      '\tABILITY:Special Ability|AUTOMATIC|Keen Eyes|Sharp Mind'
      '\tABILITY:Internal|AUTOMATIC|Elfy ~ High|!PREABILITY:1,CATEGORY=Internal,TYPE.AltSubraceChoice'
      '\tABILITY:Special Ability|AUTOMATIC|Elfy ~ Grace|!PREFACT:1,ABILITIES,Elfy_ReplaceGrace=true'
      '\tABILITY:Special Ability|AUTOMATIC|Elfy ~ Poise',
  'High\tKEY:Elfy ~ High\tCATEGORY:Internal\tTYPE:ElfySubrace.ElfyBase'
      '\tBONUS:STAT|WIS|2|TYPE=Racial',
  'Wood\tKEY:Elfy ~ Wood\tCATEGORY:Internal\tTYPE:ElfySubrace.AltSubraceChoice'
      '\tBONUS:STAT|STR|2|TYPE=Racial',
  // Untyped, so it would stack if it were counted twice.
  'Keen Eyes\tCATEGORY:Special Ability\tBONUS:STAT|CON|2',
  'Sharp Mind\tCATEGORY:Special Ability\tBONUS:STAT|INT|1|TYPE=Racial',
  'Grace\tKEY:Elfy ~ Grace\tCATEGORY:Special Ability\t!PREFACT:1,ABILITIES,Elfy_ReplaceGrace=true'
      '\tBONUS:STAT|DEX|2|TYPE=Racial',
  'Poise\tKEY:Elfy ~ Poise\tCATEGORY:Special Ability\t!PREFACT:1,ABILITIES,Elfy_ReplaceGrace=true'
      '\tBONUS:STAT|CHA|1|TYPE=Racial',
  'Clumsy Upbringing\tCATEGORY:Special Ability\tFACT:Elfy_ReplaceGrace|true',
  // Review fixes: grants behind PREs the grant context cannot judge, a key
  // granted twice, TYPE.a.b, PREs that see granted abilities, and the
  // multi-field PREFACT.
  'Darkvision\tCATEGORY:Special Ability',
  // FP-65 D2: what sets DarkvisionRange, as the RSRD races' abilities do.
  'Night Eyes\tCATEGORY:Special Ability\tDEFINE:DarkvisionRange|0\tBONUS:VAR|DarkvisionRange|60',
  'Twice\tCATEGORY:Special Ability',
  'Keen Friend\tCATEGORY:Special Ability',
  'Common Kin\tCATEGORY:Special Ability',
  'Moss\tKEY:Elfy ~ Moss\tCATEGORY:Internal\tTYPE:ElfySubrace.AltSubraceChoice.Rare',
  'Fact A1\tCATEGORY:Special Ability\tFACT:Elfy_F1|true',
  'Fact A2\tCATEGORY:Special Ability\tFACT:Elfy_F1|true',
  'Fact B\tCATEGORY:Special Ability\tFACT:Elfy_F2|true',
  'Two Facts\tCATEGORY:Special Ability',
];

const raceGrants = [
  'ABILITY:Internal|AUTOMATIC|Race Traits ~ Elfy',
  'ABILITY:Special Ability|AUTOMATIC|Darkvision|PREVARGTEQ:DarkvisionRange,1',
  // The passing grant first, so a check of only the last grant fails.
  'ABILITY:Special Ability|AUTOMATIC|Twice|PRERACE:1,Elfy',
  'ABILITY:Special Ability|AUTOMATIC|Twice|PRERACE:1,Nobody',
  'ABILITY:Special Ability|AUTOMATIC|Keen Friend|PREABILITY:1,CATEGORY=Special Ability,Keen Eyes',
  'ABILITY:Special Ability|AUTOMATIC|Common Kin|!PREABILITY:1,CATEGORY=Internal,TYPE.AltSubraceChoice.Rare',
  'ABILITY:Special Ability|AUTOMATIC|Two Facts|PREFACT:2,ABILITIES,Elfy_F1=true,Elfy_F2=true',
];

Future<(DataSet, Race)> load() async {
  final ctx = RuntimeLoadContext();
  await AbilityLoader().loadLstFiles(ctx, [entry(abilities.join('\n'))]);
  final ds = DataSet()..gameModeStr = 'FP21';
  for (final a in ctx.getReferenceContext().getAllConstructed<Ability>(Ability)) {
    ds.addAbilityFlat(a);
  }
  final race = Race()..setName('Elfy');
  for (final t in raceGrants) {
    GenericLoader<Race>(() => Race()).processToken(RuntimeLoadContext(), race, entry(''), t);
  }
  ds.addRace(race);
  return (ds, race);
}

CharacterFacadeImpl elfy(DataSet ds, Race race, [List<(String, String)> chosen = const []]) {
  final c = CharacterManager.createNewCharacter(null, ds) as CharacterFacadeImpl
    ..restoreFromDataset(ds);
  addTearDown(() => CharacterManager.closeCharacter(c));
  for (final (cat, key) in chosen) {
    c.addSelectedAbility(cat, key);
  }
  c.setRace(race);
  c.rebuildBonuses(ds);
  return c;
}

Map<String, int> stats(CharacterFacadeImpl c) =>
    {for (final s in ['STR', 'DEX', 'CON', 'INT', 'WIS']) s: c.getStatMiscBonus(s)};

List<String> granted(CharacterFacadeImpl c) =>
    c.getRaceGrantedAbilities().map((a) => a.getKeyName()).toList();

void main() {
  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('fp21_test_');
    final l = AbilityCategoryLoader();
    for (final line in [
      'ABILITYCATEGORY:Internal\tCATEGORY:Internal',
      'ABILITYCATEGORY:Special Ability\tCATEGORY:Special Ability',
    ]) {
      l.parseLine(null, line, Uri.parse('file:///abilitycategories.lst'));
    }
  });
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test('the whole chain counts, STAT bonuses included, and every name on an '
      'ABILITY: line is granted', () async {
    final (ds, race) = await load();
    final c = elfy(ds, race);
    expect(granted(c), containsAll(['Race Traits ~ Elfy', 'Keen Eyes', 'Sharp Mind', 'Elfy ~ High', 'Elfy ~ Grace']));
    expect(stats(c), {'STR': 0, 'DEX': 2, 'CON': 2, 'INT': 1, 'WIS': 2});
  });

  test('the PRE on the grant: a character with an alternate subrace (a Wood '
      'Elfy) does not get the default subrace (High)', () async {
    final (ds, race) = await load();
    final c = elfy(ds, race, [('Internal', 'Elfy ~ Wood')]);
    expect(granted(c), isNot(contains('Elfy ~ High')));
    expect(stats(c)['WIS'], 0, reason: "High's change is not applied");
    expect(stats(c)['STR'], 2, reason: "Wood's own change is");
    expect(stats(c)['CON'], 2, reason: 'the other racial traits still are');
  });

  test('an alternate trait (FACT Elfy_ReplaceGrace) replaces the trait through '
      'the PRE on its grant; the ability\'s own PRE does not stop an AUTOMATIC '
      'grant (FP-94, as Java ConditionalAbilityFacet)', () async {
    final (ds, race) = await load();
    final c = elfy(ds, race, [('Special Ability', 'Clumsy Upbringing')]);
    expect(granted(c), isNot(contains('Elfy ~ Grace')));
    expect(stats(c)['DEX'], 0);
    expect(granted(c), contains('Elfy ~ Poise'));
  });

  test('a granted ability the character also has chosen counts once', () async {
    final (ds, race) = await load();
    final c = elfy(ds, race, [('Special Ability', 'Keen Eyes')]);
    expect(stats(c)['CON'], 2);
  });

  // FP-65 D2: the grant's PREVARGTEQ is judged against the character's
  // variables, as Java's; before, the grant context could not judge it, so
  // it was kept whatever the range (review F1's interim).
  test('a grant behind a PREVARGTEQ (as the RSRD Darkvision grant) is judged '
      'on the variable', () async {
    final (ds, race) = await load();
    expect(granted(elfy(ds, race)), isNot(contains('Darkvision')), reason: 'DarkvisionRange 0');
    expect(granted(elfy(ds, race, [('Special Ability', 'Night Eyes')])), contains('Darkvision'),
        reason: 'DarkvisionRange 60');
  });

  test('review F1: PREABILITY on a grant sees granted abilities, not only '
      'chosen ones (Java counts abilities of every source)', () async {
    final (ds, race) = await load();
    expect(granted(elfy(ds, race)), contains('Keen Friend'),
        reason: 'Keen Eyes is granted by the race chain, not chosen');
  });

  test('review F2: a key granted twice under different PREs is granted when '
      'either passes', () async {
    final (ds, race) = await load();
    expect(granted(elfy(ds, race)), contains('Twice'),
        reason: 'PRERACE:1,Nobody fails, PRERACE:1,Elfy passes');
  });

  test('review N1: PREABILITY TYPE.a.b needs all of the types', () async {
    final (ds, race) = await load();
    expect(granted(elfy(ds, race, [('Internal', 'Elfy ~ Wood')])), contains('Common Kin'),
        reason: 'Wood is AltSubraceChoice but not Rare');
    expect(granted(elfy(ds, race, [('Internal', 'Elfy ~ Moss')])), isNot(contains('Common Kin')),
        reason: 'Moss is both');
  });

  test('review N2: multi-field PREFACT counts fields, as PreFactParser '
      '(N of the Field=value each had by one ability)', () async {
    final (ds, race) = await load();
    expect(granted(elfy(ds, race, [('Special Ability', 'Fact A1'), ('Special Ability', 'Fact A2')])),
        isNot(contains('Two Facts')), reason: 'two abilities, one field');
    expect(granted(elfy(ds, race, [('Special Ability', 'Fact A1'), ('Special Ability', 'Fact B')])),
        contains('Two Facts'), reason: 'both fields');
  });
}
