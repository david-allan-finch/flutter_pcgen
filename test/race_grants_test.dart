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
  // condition, and a trait an alternate trait replaces (Pathfinder's !PREFACT).
  'Race Traits ~ Elfy\tCATEGORY:Internal'
      '\tABILITY:Special Ability|AUTOMATIC|Keen Eyes|Sharp Mind'
      '\tABILITY:Internal|AUTOMATIC|Elfy ~ High|!PREABILITY:1,CATEGORY=Internal,TYPE.AltSubraceChoice'
      '\tABILITY:Special Ability|AUTOMATIC|Elfy ~ Grace',
  'High\tKEY:Elfy ~ High\tCATEGORY:Internal\tTYPE:ElfySubrace.ElfyBase'
      '\tBONUS:STAT|WIS|2|TYPE=Racial',
  'Wood\tKEY:Elfy ~ Wood\tCATEGORY:Internal\tTYPE:ElfySubrace.AltSubraceChoice'
      '\tBONUS:STAT|STR|2|TYPE=Racial',
  // Untyped, so it would stack if it were counted twice.
  'Keen Eyes\tCATEGORY:Special Ability\tBONUS:STAT|CON|2',
  'Sharp Mind\tCATEGORY:Special Ability\tBONUS:STAT|INT|1|TYPE=Racial',
  'Grace\tKEY:Elfy ~ Grace\tCATEGORY:Special Ability\t!PREFACT:1,ABILITIES,Elfy_ReplaceGrace=true'
      '\tBONUS:STAT|DEX|2|TYPE=Racial',
  'Clumsy Upbringing\tCATEGORY:Special Ability\tFACT:Elfy_ReplaceGrace|true',
];

Future<(DataSet, Race)> load() async {
  final ctx = RuntimeLoadContext();
  await AbilityLoader().loadLstFiles(ctx, [entry(abilities.join('\n'))]);
  final ds = DataSet()..gameModeStr = 'FP21';
  for (final a in ctx.getReferenceContext().getAllConstructed<Ability>(Ability)) {
    ds.addAbilityFlat(a);
  }
  final race = Race()..setName('Elfy');
  GenericLoader<Race>(() => Race()).processToken(
      RuntimeLoadContext(), race, entry(''), 'ABILITY:Internal|AUTOMATIC|Race Traits ~ Elfy');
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

  test("the ability's own PRE: an alternate trait (FACT Elfy_ReplaceGrace) "
      'replaces the trait (Pathfinder !PREFACT:1,ABILITIES,...)', () async {
    final (ds, race) = await load();
    final c = elfy(ds, race, [('Special Ability', 'Clumsy Upbringing')]);
    expect(granted(c), isNot(contains('Elfy ~ Grace')));
    expect(stats(c)['DEX'], 0);
  });

  test('a granted ability the character also has chosen counts once', () async {
    final (ds, race) = await load();
    final c = elfy(ds, race, [('Special Ability', 'Keen Eyes')]);
    expect(stats(c)['CON'], 2);
  });
}
