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

// FP-79 (FP-74 point 1): the character's AUTOMATIC abilities, as Java's
// GrantedAbilityFacet: every `ABILITY:<category>|AUTOMATIC|<key>` grant of an
// object the character has (race, templates, the game mode's stats, classes
// on their main line and their level lines up to the character's level, the
// abilities chosen, and the templates those grant), the grants of what is
// granted too, once each, judged as FP-21's grants are; listed on the sheet as
// ABILITYAUTO / FEATAUTO rows and counted by countdistinct NATURE=AUTOMATIC.
// Before FP-79, FP-64's walk had no classes and only the applied templates.
// A grant behind a PRE kind the list does not judge yet (PRETEMPLATE, ...)
// passes, as in FP-64's list, until FP-65 judges every kind (the leader
// dropped FP-74's option (b) for FP-79: it now cost more rows than it
// saved). PREVAR is judged against the character's variables (FP-64).
// Review F1: levelling up in the app no longer copies a level's AUTOMATIC
// abilities into the chosen ones; the walk grants them. Before, the export
// listed each twice and the PCG wrote it as TYPE:NORMAL.
// In memory and a temp folder only: nothing is saved.

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/pc_stat.dart';
import 'package:flutter_pcgen/src/core/pc_template.dart';
import 'package:flutter_pcgen/src/core/race.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/ability_category_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/ability_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_test/flutter_test.dart';

late Directory tmp;
var fileNo = 0;

CampaignSourceEntry entry(String text) {
  final f = File('${tmp.path}/f${fileNo++}.lst')..writeAsStringSync(text);
  return CampaignSourceEntry(Campaign(), Uri.file(f.path).toString());
}

const abilities = [
  'Racial Traits\tKEY:Racial Traits ~ Kin\tCATEGORY:Internal\tABILITY:Special Ability|AUTOMATIC|Keen Senses',
  'Keen Senses\tCATEGORY:Special Ability',
  'Darkvision\tCATEGORY:Special Ability',
  'Default\tCATEGORY:Internal\tVISIBLE:NO',
  'Sneak Attack\tCATEGORY:Special Ability',
  'Trap Sense\tCATEGORY:Special Ability',
  'Shadow Step\tCATEGORY:Special Ability',
  'Chosen Feat\tCATEGORY:FEAT\tABILITY:FEAT|AUTOMATIC|Granted Feat',
  'Granted Feat\tCATEGORY:FEAT',
  'Burrow ~ 05\tCATEGORY:Internal',
  'Base Size ~ Medium\tCATEGORY:Internal',
  'Rogue Core\tCATEGORY:Special Ability',
  'Creature Type\tCATEGORY:Internal\tVISIBLE:NO\tTEMPLATE:Base Race Type',
  'Type Gift\tCATEGORY:Special Ability',
  'Virtual Gift\tCATEGORY:Special Ability',
  'Normal Gift\tCATEGORY:Special Ability',
  'Gated Gift\tCATEGORY:Special Ability',
  'Night Gift\tCATEGORY:Special Ability',
  'Current Size ~ Small\tCATEGORY:Internal',
  'Current Size ~ Medium\tCATEGORY:Internal',
  'Current Size ~ Large\tCATEGORY:Internal',
  // 3.5e's Uncanny Dodge shape: a class feature of a type, a tracker that
  // the stat's Default grants on PREABILITY of that type and that counts it,
  // and a gift gated on the tracker.
  'Typed Feature\tCATEGORY:Special Ability\tTYPE:Marker',
  'Tracker Base\tCATEGORY:Internal\tDEFINE:Tr|0\tBONUS:VAR|Tr|count("ABILITIES","CATEGORY=Special Ability","TYPE=Marker")'
      '\tABILITY:Special Ability|AUTOMATIC|Tracked Gift|PREVARGTEQ:Tr,1',
  'Tracked Gift\tCATEGORY:Special Ability',
];

Future<DataSet> load() async {
  final ctx = RuntimeLoadContext();
  await AbilityLoader().loadLstFiles(ctx, [entry(abilities.join('\n'))]);
  final ds = DataSet()..gameModeStr = 'FP74';
  for (final a in ctx.getReferenceContext().getAllConstructed<Ability>(Ability)) {
    ds.addAbilityFlat(a);
  }
  void grant(CDOMObject obj, List<String> tokens) {
    for (final t in tokens) {
      GenericLoader<CDOMObject>(() => obj).processToken(RuntimeLoadContext(), obj, entry(''), t);
    }
  }
  final race = Race()..setName('Kin');
  grant(race, [
    'ABILITY:Internal|AUTOMATIC|Racial Traits ~ Kin',
    // PREVAR, judged (FP-64): the variable is 0, so not granted.
    'ABILITY:Internal|AUTOMATIC|Burrow ~ 05|PREVAREQ:TotalSpeed_Burrow,5',
    // A PRE kind the list does not judge yet: it passes, until FP-65.
    'ABILITY:Internal|AUTOMATIC|Base Size ~ Medium|PRETEMPLATE:1,Shadowy',
    // 3.5e shape: a hidden ability that grants a template, which grants.
    'ABILITY:Internal|AUTOMATIC|Creature Type',
  ]);
  ds.addRace(race);
  final str = PCStat()..setName('Strength');
  grant(str, ['ABILITY:Internal|AUTOMATIC|Default']);
  ds.addStat(str);
  final tpl = PCTemplate()..setName('Shadowy');
  grant(tpl, ['ABILITY:Special Ability|AUTOMATIC|Shadow Step', 'ABILITY:Special Ability|AUTOMATIC|Darkvision|PRERACE:1,Nobody']);
  ds.addTemplate(tpl);
  final brt = PCTemplate()..setName('Base Race Type');
  grant(brt, ['ABILITY:Special Ability|AUTOMATIC|Type Gift']);
  ds.addTemplate(brt);
  final rogue = PCClass()..setName('Rogue');
  grant(rogue, ['ABILITY:Special Ability|AUTOMATIC|Rogue Core']);
  for (final e in ['1|Special Ability|AUTOMATIC|Sneak Attack', '3|Special Ability|AUTOMATIC|Trap Sense']) {
    rogue.addToListFor(ListKey.getConstant<String>('LEVEL_ABILITY_TOKEN_ENTRIES'), e);
    // As PCClassLoader stores an AUTOMATIC level grant (the level-up copy
    // that review F1 removed read these).
    final p = e.split('|');
    rogue.addLevelAbility(int.parse(p[0]), p[3], p[1]);
  }
  ds.addClass(rogue);
  return ds;
}

const visAuto = 'countdistinct("ABILITIES","CATEGORY=Special Ability","VISIBILITY=DEFAULT[or]VISIBILITY=OUTPUT_ONLY","NATURE=AUTOMATIC")';

Future<PcgenTokenContext> sheet({int rogueLevels = 2}) async {
  final ds = await load();
  final c = PCGCharacterIO.read([
    'PCGVERSION:2.0',
    'CHARACTERNAME:Auto Test',
    'RACE:Kin',
    for (var i = 1; i <= rogueLevels; i++) 'CLASSABILITIESLEVEL:Rogue=$i|HITPOINTS:6',
    'CLASS:Rogue|LEVEL:$rogueLevels',
    'TEMPLATESAPPLIED:[NAME:Shadowy]',
    'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Chosen Feat|TYPE:General',
  ].join('\n'), dataset: ds)
    ..restoreFromDataset(ds);
  return PcgenTokenContext(c, ds);
}

void main() {
  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('fp74_auto_');
    final l = AbilityCategoryLoader();
    for (final c in ['Internal', 'Special Ability', 'FEAT']) {
      l.parseLine(null, 'ABILITYCATEGORY:$c\tCATEGORY:$c', Uri.parse('file:///abilitycategories.lst'));
    }
  });
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test('grants of race (with its chain), template, stat, class levels and chosen abilities', () async {
    final t = await sheet();
    expect([for (var i = 0; i < t.pcvar(visAuto).toInt(); i++) t.pcstring('ABILITYAUTO.Special Ability.VISIBLE.$i')],
        ['Keen Senses', 'Rogue Core', 'Shadow Step', 'Sneak Attack', 'Type Gift'],
        reason: 'Keen Senses through Racial Traits ~ Kin; Rogue Core on the class line; Sneak Attack at '
            'Rogue 1, not Trap Sense (Rogue 3); Type Gift from the Base Race Type template that the '
            'granted Creature Type grants; not Darkvision (PRERACE fails)');
    expect(t.pcstring('ABILITYAUTO.Internal.HIDDEN.0'), 'Creature Type', reason: 'VISIBLE:NO, sorted by name');
    expect(t.pcstring('ABILITYAUTO.Internal.HIDDEN.1'), 'Default', reason: "the stat's grant, VISIBLE:NO");
    expect(t.pcstring('ABILITYAUTO.Internal.VISIBLE.0'), 'Base Size ~ Medium', reason: 'PRETEMPLATE passes, unjudged');
    expect(t.pcstring('ABILITYAUTO.Internal.VISIBLE.1'), 'Racial Traits');
    expect(t.pcstring('FEATAUTO.VISIBLE.0'), 'Granted Feat', reason: 'granted by the chosen feat');
    expect(t.pcvar('COUNT[FEATSAUTO]'), 1);
    expect(t.pcstring('ABILITY.FEAT.VISIBLE.0'), 'Chosen Feat', reason: 'the chosen one stays NORMAL');
  });

  test('a class level line counts from its level on', () async {
    final t = await sheet(rogueLevels: 3);
    expect(t.pcstring('ABILITYAUTO.Special Ability.VISIBLE.4'), 'Trap Sense');
  });

  test('a grant behind an unjudged PRE kind passes (no option (b)); PREVAR is judged', () async {
    final t = await sheet();
    final names = [for (var i = 0; i < 5; i++) t.pcstring('ABILITYAUTO.Internal.ALL.$i')];
    expect(names, contains('Base Size ~ Medium'), reason: 'PRETEMPLATE is not judged yet: it passes');
    expect(names, isNot(contains('Burrow ~ 05')), reason: 'PREVAREQ judged: TotalSpeed_Burrow is 0');
  });

  const normalSA = 'countdistinct("ABILITIES","CATEGORY=Special Ability","NATURE=NORMAL")';
  const autoSA = 'countdistinct("ABILITIES","CATEGORY=Special Ability","NATURE=AUTOMATIC")';

  test('review F1: a level taken in the app grants its abilities as AUTOMATIC only', () async {
    final ds = await load();
    final c = PCGCharacterIO.read([
      'PCGVERSION:2.0',
      'CHARACTERNAME:Level Up',
      'RACE:Kin',
    ].join('\n'), dataset: ds)
      ..restoreFromDataset(ds);
    c.addCharacterLevels([ds.findClass('Rogue')!]);
    final t = PcgenTokenContext(c, ds);
    expect(c.getSelectedAbilityKeys('Special Ability'), isNot(contains('Sneak Attack')));
    expect(t.pcvar(normalSA), 0, reason: 'not chosen');
    final auto = [for (var i = 0; i < t.pcvar(autoSA).toInt(); i++) t.pcstring('ABILITYAUTO.Special Ability.ALL.$i')];
    expect(auto.where((n) => n == 'Sneak Attack'), hasLength(1), reason: 'once, granted at Rogue 1');
    final pcg = PCGCharacterIO.write(c);
    expect(pcg, isNot(contains('KEY:Sneak Attack')), reason: 'no TYPE:NORMAL line for a granted ability');
  });

  test('a file saved before with a NORMAL line for a class ability reads as before: one row, both natures', () async {
    // Described in the FP-79 report; how such a file reads is not changed.
    final ds = await load();
    final c = PCGCharacterIO.read([
      'PCGVERSION:2.0',
      'CHARACTERNAME:Old Save',
      'RACE:Kin',
      'CLASSABILITIESLEVEL:Rogue=1|HITPOINTS:6',
      'CLASS:Rogue|LEVEL:1',
      'ABILITY:Special Ability|TYPE:NORMAL|CATEGORY:Special Ability|KEY:Sneak Attack|TYPE:x',
    ].join('\n'), dataset: ds)
      ..restoreFromDataset(ds);
    final t = PcgenTokenContext(c, ds);
    expect(t.pcvar(normalSA), 1, reason: 'the old NORMAL line is still a chosen ability');
    expect(t.pcvar(autoSA), greaterThanOrEqualTo(1));
    expect(t.pcstring('ABILITY.Special Ability.ALL.0'), 'Sneak Attack');
    expect(PCGCharacterIO.write(c), contains('KEY:Sneak Attack'), reason: 'written back as it was read');
  });

  test("PRESIZE is judged against the character's size (3.5e's Current Size ~ X)", () async {
    final ds = await load();
    final race = ds.findRace('Kin')!; // no SIZE: Medium
    for (final t in [
      'ABILITY:Internal|AUTOMATIC|Current Size ~ Small|PRESIZEEQ:S',
      'ABILITY:Internal|AUTOMATIC|Current Size ~ Medium|PRESIZEEQ:M',
      'ABILITY:Internal|AUTOMATIC|Current Size ~ Large|PRESIZEGT:Medium',
    ]) {
      GenericLoader<CDOMObject>(() => race).processToken(RuntimeLoadContext(), race, entry(''), t);
    }
    final c = PCGCharacterIO.read(['PCGVERSION:2.0', 'CHARACTERNAME:Size', 'RACE:Kin'].join('\n'), dataset: ds)
      ..restoreFromDataset(ds);
    final names = c.getShownGrantedAbilities().map((a) => a.getKeyName()).toList();
    expect(names, contains('Current Size ~ Medium'));
    expect(names, isNot(contains('Current Size ~ Small')), reason: 'PRESIZEEQ:S fails for a Medium character');
    expect(names, isNot(contains('Current Size ~ Large')), reason: 'PRESIZEGT:Medium fails');
  });

  test('a count("ABILITIES",...) tracker set by a newly granted ability grants what it gates (3.5e Uncanny Dodge)',
      () async {
    Future<List<String>> at(int levels) async {
      final ds = await load();
      ds.findClass('Rogue')!.addToListFor(
          ListKey.getConstant<String>('LEVEL_ABILITY_TOKEN_ENTRIES'), '2|Special Ability|AUTOMATIC|Typed Feature');
      final str = ds.stats.first;
      GenericLoader<CDOMObject>(() => str).processToken(RuntimeLoadContext(), str, entry(''),
          'ABILITY:Internal|AUTOMATIC|Tracker Base|PREABILITY:1,CATEGORY=Special Ability,TYPE.Marker');
      final c = PCGCharacterIO.read([
        'PCGVERSION:2.0',
        'CHARACTERNAME:Tracker',
        'RACE:Kin',
        for (var i = 1; i <= levels; i++) 'CLASSABILITIESLEVEL:Rogue=$i|HITPOINTS:6',
        'CLASS:Rogue|LEVEL:$levels',
      ].join('\n'), dataset: ds)
        ..restoreFromDataset(ds); // one bonus rebuild, as on opening a file
      expect(c.getVariable('Tr'), levels >= 2 ? 1 : 0, reason: 'count of TYPE=Marker abilities');
      return c.getShownGrantedAbilities().map((a) => a.getKeyName()).toList();
    }

    expect(await at(1), isNot(contains('Tracked Gift')));
    expect(await at(2), containsAll(['Typed Feature', 'Tracker Base', 'Tracked Gift']));
  });

  // FP-79 ac-check: three breakages no test caught.
  test("a class's level lines: only AUTOMATIC grants, their PREs judged, a LEVEL template from its level", () async {
    Future<List<String>> autoAt(int levels) async {
      final ds = await load();
      final rogue = ds.findClass('Rogue')!;
      for (final e in [
        '1|Special Ability|VIRTUAL|Virtual Gift',
        '1|Special Ability|NORMAL|Normal Gift',
        '1|Special Ability|AUTOMATIC|Gated Gift|PREVAREQ:Nothing,5',
      ]) {
        rogue.addToListFor(ListKey.getConstant<String>('LEVEL_ABILITY_TOKEN_ENTRIES'), e);
      }
      final night = PCTemplate()..setName('Night Kin');
      GenericLoader<CDOMObject>(() => night).processToken(
          RuntimeLoadContext(), night, entry(''), 'ABILITY:Special Ability|AUTOMATIC|Night Gift');
      ds.addTemplate(night);
      rogue.addToListFor(ListKey.getConstant<String>('LEVEL_TEMPLATES'), '3:Night Kin');
      final c = PCGCharacterIO.read([
        'PCGVERSION:2.0',
        'CHARACTERNAME:Level Lines',
        'RACE:Kin',
        for (var i = 1; i <= levels; i++) 'CLASSABILITIESLEVEL:Rogue=$i|HITPOINTS:6',
        'CLASS:Rogue|LEVEL:$levels',
      ].join('\n'), dataset: ds)
        ..restoreFromDataset(ds);
      final t = PcgenTokenContext(c, ds);
      return [for (var i = 0; i < t.pcvar(autoSA).toInt(); i++) t.pcstring('ABILITYAUTO.Special Ability.ALL.$i')];
    }

    final at2 = await autoAt(2);
    expect(at2, contains('Sneak Attack'));
    expect(at2, isNot(contains('Virtual Gift')), reason: 'a VIRTUAL level grant is not AUTOMATIC');
    expect(at2, isNot(contains('Normal Gift')), reason: 'a NORMAL level grant is not AUTOMATIC');
    expect(at2, isNot(contains('Gated Gift')), reason: "the level grant's PREVAREQ fails");
    expect(at2, isNot(contains('Night Gift')), reason: 'the LEVEL template comes at Rogue 3');
    expect(await autoAt(3), contains('Night Gift'), reason: 'Rogue 3 grants the Night Kin template, which grants');
  });
}
