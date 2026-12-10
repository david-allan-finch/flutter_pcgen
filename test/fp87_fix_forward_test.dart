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

// FP-87 fix forward (ac-check, FP-87-ac-check.md): six breakages no test
// held, now held by the plain suite.
// - the game mode's BABMAXATT (the most attacks of a cycle);
// - the attack total's TOHIT|TYPE.<type> and COMBAT|TOHIT.<type>;
// - the save parts MAGIC (equipped items) and FEATS (feat abilities);
// - a feat's WEAPON and SAVE bonuses (W3: FEATHIT and the FEATS part);
// - BONUS:WEAPONPROF=<prof>|TOHIT and DAMAGE.
// In memory and a temp folder only: nothing is saved.

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/race.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/p_c_class_loader.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_test/flutter_test.dart';

late Directory tmp;
var fileNo = 0;

CampaignSourceEntry entry(String text) {
  final f = File('${tmp.path}/f${fileNo++}.lst')..writeAsStringSync(text);
  return CampaignSourceEntry(Campaign(), Uri.file(f.path).toString());
}

T withTokens<T extends CDOMObject>(T obj, List<String> toks) {
  for (final t in toks) {
    GenericLoader<CDOMObject>(() => obj).processToken(RuntimeLoadContext(), obj, entry(''), t);
  }
  return obj;
}

Future<CharacterFacadeImpl> character({String gameMode = 'FP87FF', List<String> feats = const [], List<String> extra = const []}) async {
  final ds = DataSet()..gameModeStr = gameMode;
  final ctx = RuntimeLoadContext();
  final loader = PCClassLoader();
  await loader.loadLstFiles(ctx, [entry('CLASS:Fighter\tHD:10\n')]);
  loader.loadSubLines(ctx);
  for (final c in ctx.getReferenceContext().getAllConstructed<PCClass>(PCClass)) {
    ds.addClass(c);
  }
  // BAB 16 from the race, so the cycle has four attacks unless capped.
  ds.addRace(withTokens(Race()..setName('Veteran'), ['BONUS:COMBAT|BASEAB|16|TYPE=Base.REPLACE']));
  for (final (name, toks) in [
    ('Typed Aim', ['BONUS:TOHIT|TYPE.MELEE|2', 'BONUS:COMBAT|TOHIT.MELEE|1']),
    ('Iron Will', ['BONUS:SAVE|Will|2']),
    ('Weapon Knack', ['BONUS:WEAPON|TOHIT|1']),
    ('Sword Focus', ['BONUS:WEAPONPROF=Longsword|TOHIT|1', 'BONUS:WEAPONPROF=Longsword|DAMAGE|2']),
    ('Improved Critical', ['BONUS:WEAPONPROF=Longsword|CRITRANGEDOUBLE|1']),
    ('Brutal Blows', ['BONUS:WEAPONPROF=Longsword|CRITMULTADD|1']),
    // FP-167b: a grant (Java adds nothing from a WEAPONPROF line without a SOURCE).
    ('Unarmed Training', ['AUTO:WEAPONPROF|Unarmed Strike']),
  ]) {
    ds.addAbility(AbilityCategory.feat, withTokens(Ability()
      ..setName(name)
      ..setCDOMCategory(AbilityCategory.feat), toks));
  }
  ds.addEquipment(withTokens(Equipment()..setName('Longsword'),
      ['TYPE:Weapon.Melee.Martial.Standard.Slashing', 'PROFICIENCY:WEAPON|Longsword', 'DAMAGE:1d8', 'CRITRANGE:2', 'CRITMULT:x2']));
  ds.addEquipment(withTokens(Equipment()..setName('Keen Sword'),
      ['TYPE:Weapon.Melee.Martial.Standard.Slashing', 'PROFICIENCY:WEAPON|Keen Sword', 'DAMAGE:1d8', 'CRITRANGE:2', 'CRITMULT:x2',
       'BONUS:EQMWEAPON|CRITRANGEDOUBLE|1']));
  ds.addEquipment(withTokens(Equipment()..setName('Rock'),
      ['TYPE:Weapon.Melee.Simple.Standard.Bludgeoning', 'PROFICIENCY:WEAPON|Rock', 'DAMAGE:1d3']));
  ds.addEquipment(withTokens(Equipment()..setName('Cloak of Warding'),
      ['TYPE:Magic.Wondrous', 'SLOTS:1', 'BONUS:SAVE|Fortitude|3|TYPE=Resistance']));
  final c = PCGCharacterIO.read([
    'PCGVERSION:2.0',
    'CHARACTERNAME:FF',
    'GAMEMODE:$gameMode',
    'RACE:Veteran',
    'CLASS:Fighter|LEVEL:1',
    'CLASSABILITIESLEVEL:Fighter=1|HITPOINTS:10',
    for (final f in feats) 'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:$f|TYPE:x',
    ...extra,
    'EQUIPNAME:Cloak of Warding|OUTPUTORDER:1|COST:0|WT:0.0|QUANTITY:1.0',
    'EQUIPNAME:Longsword|OUTPUTORDER:2|COST:0|WT:0.0|QUANTITY:1.0',
    'EQUIPSET:Default Set|ID:0.1|USETEMPMODS:Y',
    'EQUIPSET:Equipped|ID:0.1.1|VALUE:Cloak of Warding|QUANTITY:1.0|USETEMPMODS:Y',
    'EQUIPSET:Primary Hand|ID:0.1.2|VALUE:Longsword|QUANTITY:1.0|USETEMPMODS:Y',
    'CALCEQUIPSET:0.1',
  ].join('\n'), dataset: ds)
    ..restoreFromDataset(ds)
    ..rebuildBonuses(ds);
  return c;
}

void main() {
  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('fp87_ff_');
    SystemCollections.addToGameModeList(GameMode('FP87FF')..setBabMaxAtt(2));
  });
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test("the game mode's BABMAXATT caps the attacks", () async {
    final c = await character();
    expect(c.getBABAsInt(), 16);
    expect(c.attackCycle(), [16, 11], reason: 'BABMAXATT 2 (four attacks without it)');
    final open = await character(gameMode: 'FP87FFNone');
    expect(open.attackCycle(), [16, 11, 6, 1], reason: 'no game mode: four, the default');
  });

  test("the attack total takes TOHIT|TYPE.<type> and COMBAT|TOHIT.<type>", () async {
    final c = await character(feats: ['Typed Aim']);
    expect(c.attackTotalBonus('MELEE'), 3);
    expect(c.attackTotalBonus('RANGED'), 0);
  });

  test("save part MAGIC is the equipped items' SAVE bonus", () async {
    final c = await character();
    expect(c.savePart('Fortitude', 'MAGIC'), 3);
    expect(c.savePart('Will', 'MAGIC'), 0);
  });

  test("save part FEATS is the feats' SAVE bonus", () async {
    final c = await character(feats: ['Iron Will']);
    expect(c.savePart('Will', 'FEATS'), 2);
    expect(c.savePart('Fortitude', 'FEATS'), 0, reason: "the cloak's is MAGIC, not a feat's");
  });

  test("a feat's WEAPON and SAVE bonuses are read (W3)", () async {
    final c = await character(feats: ['Weapon Knack', 'Iron Will']);
    expect(c.featBonusTo('WEAPON', 'TOHIT'), 1);
    expect(c.featBonusTo('SAVE', 'WILL'), 2);
    final t = PcgenTokenContext(c, c.dataSet);
    expect(t.pcstring('WEAPON.0.NAME'), '*Longsword');
    expect(t.pcstring('WEAPON.0.FEATHIT'), '+1');
  });

  test('BONUS:WEAPONPROF=<prof> gives its to-hit and damage to that weapon', () async {
    final c = await character(feats: ['Sword Focus']);
    expect(c.getWeaponTypeTohitBonus('Longsword'), 1);
    expect(c.getWeaponTypeDamageBonus('Longsword'), 2);
    expect(c.getWeaponTypeTohitBonus('Dagger'), 0);
    final p0 = await character();
    final plain = PcgenTokenContext(p0, p0.dataSet);
    final focus = PcgenTokenContext(c, c.dataSet);
    int first(String hit) => int.parse(hit.split('/').first.replaceAll('+', ''));
    expect(first(focus.pcstring('WEAPON.0.TOTALHIT')) - first(plain.pcstring('WEAPON.0.TOTALHIT')), 1);
    expect(focus.pcstring('WEAPON.0.DAMAGE'), isNot(plain.pcstring('WEAPON.0.DAMAGE')));
  });

  test('FP-116: the unarmed strike (WEAPONH) takes the non-proficiency penalty without its proficiency', () async {
    final without = PcgenTokenContext(await character(), null);
    final c = await character(feats: ['Unarmed Training']);
    final withProf = PcgenTokenContext(c, c.dataSet);
    int first(String hit) => int.parse(hit.split('/').first.replaceAll('+', ''));
    expect(first(withProf.pcstring('WEAPONH.TOTALHIT')) - first(without.pcstring('WEAPONH.TOTALHIT')), 4);
  });

  test('FP-116 review F1: CRIT and MULT take Improved Critical, a keen weapon and CRITMULTADD; no range is none', () async {
    final plain = await character();
    final t0 = PcgenTokenContext(plain, plain.dataSet);
    expect(t0.pcstring('WEAPON.0.NAME'), '*Longsword');
    expect(t0.pcstring('WEAPON.0.CRIT'), '19-20');
    expect(t0.pcstring('WEAPON.0.MULT'), '2');
    final ic = await character(feats: ['Improved Critical', 'Brutal Blows']);
    final t1 = PcgenTokenContext(ic, ic.dataSet);
    expect(t1.pcstring('WEAPON.0.CRIT'), '17-20', reason: 'WEAPONPROF=Longsword|CRITRANGEDOUBLE|1');
    expect(t1.pcstring('WEAPON.0.MULT'), '3', reason: 'WEAPONPROF=Longsword|CRITMULTADD|1');
    final kc = await character(extra: [
      'EQUIPNAME:Keen Sword|OUTPUTORDER:3|COST:0|WT:0.0|QUANTITY:1.0',
      'EQUIPNAME:Rock|OUTPUTORDER:4|COST:0|WT:0.0|QUANTITY:1.0',
      'EQUIPSET:Carried|ID:0.1.3|VALUE:Keen Sword|QUANTITY:1.0|USETEMPMODS:Y',
      'EQUIPSET:Carried|ID:0.1.4|VALUE:Rock|QUANTITY:1.0|USETEMPMODS:Y',
    ]);
    final t2 = PcgenTokenContext(kc, kc.dataSet);
    expect(t2.pcstring('WEAPON.1.NAME'), 'Keen Sword');
    expect(t2.pcstring('WEAPON.1.CRIT'), '17-20', reason: "the item's EQMWEAPON|CRITRANGEDOUBLE");
    expect(t2.pcstring('WEAPON.2.NAME'), 'Rock');
    expect(t2.pcstring('WEAPON.2.CRIT'), 'none', reason: 'no CRITRANGE');
  });
}
