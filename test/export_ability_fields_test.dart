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

// FP-74 point 5: from the FP-70 review notes, as Java (pcgen-java 798dca368e):
// - AbilityToken fields: .ASPECT (all aspects, "Name: text", sorted by name),
//   .ASPECT.n, .ASPECT.<name>, .HASASPECT.<name>, .ASPECTCOUNT (Aspect:
//   the last whose PREs pass, %n filled from its variables), .INFO.<name> /
//   .HASINFO.<name> (InfoLst), .SOURCE / .SOURCESHORT (SourceFormat). Before,
//   a bare ASPECT gave the name, ASPECT.<name> the raw definition,
//   ASPECTCOUNT 0, SOURCE '' and INFO the name;
// - COUNT[FEATS...]: 1 per CNAbility (ability and nature), not per PCG line;
// - EQ.ADD.<type>: the character's items of that type appended (PlayerCharacter
//   addEqType); before, ignored;
// - PCGVer2Parser: an ability key the migration rules change is kept changed,
//   so the file is written with the new key, as Java writes it.
// In memory and a temp folder only: nothing is saved.

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/core/system/migration_rule.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/migration/ability_migration.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_test/flutter_test.dart';

late Directory tmp;
var fileNo = 0;

CampaignSourceEntry entry() {
  final f = File('${tmp.path}/f${fileNo++}.lst')..writeAsStringSync('');
  return CampaignSourceEntry(Campaign(), Uri.file(f.path).toString());
}

T withTokens<T extends CDOMObject>(T obj, List<String> toks) {
  for (final t in toks) {
    GenericLoader<CDOMObject>(() => obj).processToken(RuntimeLoadContext(), obj, entry(), t);
  }
  return obj;
}

Ability ab(String name, [List<String> toks = const []]) => withTokens(Ability()..setName(name), toks);

Equipment eq(String name, String type) => withTokens(Equipment()..setName(name), ['TYPE:$type']);

DataSet dataset() {
  final sa = AbilityCategory('Special Ability'), feat = AbilityCategory.feat;
  return DataSet()
    ..addAbility(sa, ab('Turn Undead', [
      'ASPECT:TurnType|Turn',
      'ASPECT:TurnDamage|%1d%2+%3|2|"6"|NoSuchVar',
      'ASPECT:Hidden Aspect|Never|PRERACE:1,Nobody',
      'ASPECT:Layered|First',
      'ASPECT:Layered|Second %%, by %1|%NAME',
      'ASPECT:Layered|Third|PRERACE:1,Nobody',
      'INFO:Prayer|Lift up %1 voices',
      'SOURCEPAGE:p.42',
      'SOURCESHORT:CoreRulebook',
      'SOURCELONG:Core Rulebook',
      'OUTPUTNAME:Turning',
    ]))
    ..addAbility(feat, ab('Weapon Focus'))
    ..addAbility(feat, ab('Trap Sense', ['KEY:Rogue Talent ~ Trap Sense']))
    ..addEquipment(eq('Dagger', 'Weapon.Melee'))
    ..addEquipment(eq('Torch', 'Goods.LightSource'));
}

const pcg = [
  'PCGVERSION:2.0',
  'CHARACTERNAME:Fields Test',
  'VERSION:6.01.03',
  'GAMEMODE:FP74Fields',
  'ABILITY:Special Ability|TYPE:NORMAL|CATEGORY:Special Ability|KEY:Turn Undead|TYPE:x',
  // A feat with two lines of one nature (the port can write that; Java's
  // CNAbility is one) and one more of another nature.
  'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Weapon Focus|APPLIEDTO:Dagger|TYPE:x',
  'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Weapon Focus|APPLIEDTO:Club|TYPE:x',
  'ABILITY:FEAT|TYPE:VIRTUAL|CATEGORY:FEAT|KEY:Weapon Focus|APPLIEDTO:Sling|TYPE:x',
  // An old key, migrated at read.
  'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Trap Sense|TYPE:x',
  'EQUIPNAME:Dagger|OUTPUTORDER:1|COST:0|WT:0.0|QUANTITY:1.0',
  'EQUIPNAME:Torch|OUTPUTORDER:2|COST:0|WT:0.0|QUANTITY:1.0',
  'EQUIPSET:Default Set|ID:0.1|USETEMPMODS:Y',
  'EQUIPSET:Primary Hand|ID:0.1.1|VALUE:Dagger|QUANTITY:1.0|USETEMPMODS:Y',
  'EQUIPSET:Carried|ID:0.1.2|VALUE:Torch|QUANTITY:1.0|USETEMPMODS:Y',
  'CALCEQUIPSET:0.1',
];

PcgenTokenContext sheet() {
  final ds = dataset();
  final c = PCGCharacterIO.read(pcg.join('\n'), dataset: ds)..restoreFromDataset(ds);
  return PcgenTokenContext(c, ds);
}

void main() {
  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('fp74_fields_');
    SystemCollections.addToMigrationRulesList(
        MigrationRule.categorized(ObjectType.ability, 'FEAT', 'Trap Sense')
          ..newKey = 'Rogue Talent ~ Trap Sense'
          ..maxVer = '6.4.00',
        'FP74Fields');
  });
  tearDownAll(() => tmp.deleteSync(recursive: true));

  const turn = 'ABILITY.Special Ability.VISIBLE.0';

  test('aspects: all, by index, by name, HASASPECT and ASPECTCOUNT as Java', () {
    final t = sheet();
    expect(t.pcstring('$turn.ASPECTCOUNT'), '4');
    // Sorted by name (String order): "Hidden Aspect" (no passing one: ''),
    // Layered (the last passing: Second), TurnDamage, TurnType.
    expect(t.pcstring('$turn.ASPECT'), 'Layered: Second %, by Turning, TurnDamage: 2d6+0, TurnType: Turn',
        reason: 'Java writes ", " only once its buffer has text: the empty first one leaves none');
    expect(t.pcstring('$turn.ASPECT.0'), '');
    expect(t.pcstring('$turn.ASPECT.2'), 'TurnDamage: 2d6+0');
    expect(t.pcstring('$turn.ASPECT.TurnDamage'), '2d6+0', reason: 'by name: the value only');
    expect(t.pcstring('$turn.ASPECT.turntype'), 'Turn', reason: 'Java AspectName ignores case');
    expect(t.pcstring('$turn.HASASPECT.TurnType'), 'Y');
    expect(t.pcstring('$turn.HASASPECT.Hidden Aspect'), 'N', reason: 'its PRE fails');
    expect(t.pcstring('$turn.HASASPECT.Nothing'), 'N');
    expect(t.pcstring('ABILITY.Special Ability.VISIBLE.0.ASPECT=TurnType'), 'Turning');
    expect(t.pcstring('ABILITYALL.Special Ability.0.ASPECT=TurnType.ASPECT.TurnDamage'), '2d6+0',
        reason: 'base-xml.ftl turning line');
    expect(t.pcstring('ABILITY.Special Ability.VISIBLE.0.ASPECT=Nothing'), '');
  });

  test('INFO, HASINFO, SOURCE and SOURCESHORT', () {
    final t = sheet();
    expect(t.pcstring('$turn.INFO.prayer'), 'Lift up %1 voices', reason: 'the pattern, as Java toPattern');
    expect(t.pcstring('$turn.HASINFO.Prayer'), 'Y');
    expect(t.pcstring('$turn.INFO.Other'), '');
    expect(t.pcstring('$turn.HASINFO.Other'), 'N');
    expect(t.pcstring('$turn.SOURCE'), 'Core Rulebook, p.42');
    expect(t.pcstring('$turn.SOURCESHORT'), 'CoreRule', reason: 'cut to 8');
  });

  test('feat counts: 1 per ability and nature, not per PCG line', () {
    final t = sheet();
    expect(t.pcvar('COUNT[FEATS]'), 2, reason: 'Weapon Focus (two lines) once, Rogue Talent ~ Trap Sense once');
    expect(t.pcvar('COUNT[VFEATS]'), 1);
    expect(t.pcvar('COUNT[FEATSALL]'), 3, reason: 'Weapon Focus NORMAL and VIRTUAL are two CNAbilities');
  });

  test('EQ.ADD.<type> appends the items of that type', () {
    final t = sheet();
    expect(t.pcstring('EQ.IS.Weapon.0.NAME'), 'Dagger');
    expect(t.pcstring('EQ.IS.Weapon.1.NAME'), '');
    expect(t.pcstring('EQ.IS.Weapon.ADD.LightSource.1.NAME'), 'Torch');
    expect(t.pcstring('EQ.ADD.Weapon.2.NAME'), 'Dagger', reason: 'Java adds it again');
  });

  test('a migrated ability key is kept, and written back new', () {
    expect(AbilityMigration.getNewAbilityKey('FEAT', 'Trap Sense', [6, 1, 3], 'FP74Fields').key,
        'Rogue Talent ~ Trap Sense');
    final ds = dataset();
    final c = PCGCharacterIO.read(pcg.join('\n'), dataset: ds)..restoreFromDataset(ds);
    final out = PCGCharacterIO.write(c);
    expect(out, contains('CATEGORY:FEAT|KEY:Rogue Talent ~ Trap Sense'));
    expect(out, isNot(contains('KEY:Trap Sense|')));
    expect(ds.findSelectedAbility('FEAT', 'Rogue Talent ~ Trap Sense')?.getString(StringKey.outputName), isNull);
  });
}
