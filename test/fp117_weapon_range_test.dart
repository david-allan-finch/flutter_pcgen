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

// FP-117: WEAPON.n.RANGE and RANGELIST as Java's WeaponToken and
// EqToken.getRange: the item's RANGE and EQMWEAPON RANGEADD/RANGEMULT, the
// thrown and projectile bonuses, the game mode's short range and range
// penalty, the damage at a range. In memory and a temp folder only.

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/eq_mod_equipment.dart';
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

Future<CharacterFacadeImpl> character({List<String> feats = const [], String gm = 'FP117'}) async {
  final ds = DataSet()..gameModeStr = gm;
  final ctx = RuntimeLoadContext();
  final loader = PCClassLoader();
  await loader.loadLstFiles(ctx, [entry('CLASS:Fighter\tHD:10\n')]);
  loader.loadSubLines(ctx);
  for (final c in ctx.getReferenceContext().getAllConstructed<PCClass>(PCClass)) {
    ds.addClass(c);
  }
  ds.addRace(withTokens(Race()..setName('Veteran'), ['BONUS:COMBAT|BASEAB|6|TYPE=Base.REPLACE']));
  for (final (name, toks) in [
    ('Far Throw', ['BONUS:RANGEADD|THROWN|10']),
    ('Point Blank', ['BONUS:COMBAT|TOHIT-SHORTRANGE|1', 'BONUS:COMBAT|DAMAGE-SHORTRANGE|1']),
    ('Strong Arm', ['BONUS:COMBAT|DAMAGE.Thrown|3']),
    ('Close Aim', ['BONUS:COMBAT|RANGEPENALTY|1']),
    // FP-150: the character's RANGEMULT (percent) and POSTRANGEADD.
    ('Far Shot', ['BONUS:RANGEMULT|PROJECTILE|50']),
    ('Last Step', ['BONUS:POSTRANGEADD|THROWN|5']),
  ]) {
    ds.addAbility(AbilityCategory.feat, withTokens(Ability()
      ..setName(name)
      ..setCDOMCategory(AbilityCategory.feat), toks));
  }
  ds.addEquipment(withTokens(Equipment()..setName('Javelin'),
      ['TYPE:Weapon.Ranged.Thrown.Simple.Standard.Piercing', 'PROFICIENCY:WEAPON|Javelin', 'DAMAGE:1d6', 'RANGE:30']));
  ds.addEquipment(withTokens(Equipment()..setName('Great Bow'),
      ['TYPE:Weapon.Ranged.Projectile.Martial.Standard.Piercing', 'PROFICIENCY:WEAPON|Great Bow', 'DAMAGE:1d8', 'RANGE:100',
       'BONUS:EQMWEAPON|RANGEMULT|2']));
  ds.addEquipment(withTokens(EqModEquipment()..setName('Distance'), ['KEY:DIST', 'TYPE:Weapon', 'BONUS:EQMWEAPON|RANGEADD|10']));
  return PCGCharacterIO.read([
    'PCGVERSION:2.0',
    'CHARACTERNAME:FR',
    'GAMEMODE:$gm',
    'RACE:Veteran',
    'CLASS:Fighter|LEVEL:1',
    'CLASSABILITIESLEVEL:Fighter=1|HITPOINTS:10',
    'WEAPONPROF:[WEAPON:Javelin|WEAPON:Great Bow]',
    for (final f in feats) 'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:$f|TYPE:x',
    'EQUIPNAME:Javelin|OUTPUTORDER:1|COST:0|WT:0.0|QUANTITY:1.0',
    'EQUIPNAME:Great Bow|OUTPUTORDER:2|COST:0|WT:0.0|QUANTITY:1.0',
    'EQUIPNAME:Javelin (Distance)|OUTPUTORDER:3|COST:0|WT:0.0|QUANTITY:1.0|CUSTOMIZATION:[BASEITEM:Javelin|DATA:NAME=Javelin (Distance)\$EQMOD=DIST]',
    'EQUIPSET:Default Set|ID:0.1|USETEMPMODS:Y',
    'EQUIPSET:Carried|ID:0.1.1|VALUE:Javelin|QUANTITY:1.0|USETEMPMODS:Y',
    'EQUIPSET:Carried|ID:0.1.2|VALUE:Great Bow|QUANTITY:1.0|USETEMPMODS:Y',
    'EQUIPSET:Carried|ID:0.1.3|VALUE:Javelin (Distance)|QUANTITY:1.0|USETEMPMODS:Y',
    'CALCEQUIPSET:0.1',
  ].join('\n'), dataset: ds)
    ..restoreFromDataset(ds)
    ..rebuildBonuses(ds);
}

/// The row of [name] and a token reader for it.
(String Function(String), int) weapon(CharacterFacadeImpl c, String name) {
  final t = PcgenTokenContext(c, c.dataSet);
  final n = int.parse(t.pcstring('COUNT[EQTYPE.WEAPON]'));
  final i = [for (var i = 0; i < n; i++) t.pcstring('WEAPON.$i.NAME')].indexOf(name);
  expect(i, isNonNegative, reason: name);
  return ((String s) => t.pcstring('WEAPON.$i.$s'), i);
}

/// [hits] ("+6/+1") with [d] added to each.
String shift(String hits, int d) =>
    hits.split('/').map((h) => int.parse(h)).map((v) => v + d).map((v) => v >= 0 ? '+$v' : '$v').join('/');

void main() {
  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('fp117_');
    SystemCollections.addToGameModeList(GameMode('FP117')
      ..setRangePenalty(-2)
      ..setShortRangeDistance(30));
    SystemCollections.addToGameModeList(GameMode('FP117B')
      ..setRangePenalty(-3)
      ..setShortRangeDistance(30));
  });
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test("a thrown weapon's range list: 5 increments of its RANGE, in the standard unit set (~')", () async {
    final (w, _) = weapon(await character(), 'Javelin');
    expect(w('RANGE'), "30'");
    expect(w('RANGE.NOUNITS'), '30');
    expect([for (var i = 0; i < 6; i++) w('RANGELIST.$i')], ["30'", "60'", "90'", "120'", "150'", '']);
  });

  test('each increment past the first takes the range penalty (RANGEPENALTY plus COMBAT|RANGEPENALTY)', () async {
    final (w, _) = weapon(await character(), 'Javelin');
    final hit = w('TOTALHIT');
    expect(w('RANGELIST.0.TOTALHIT'), hit);
    expect(w('RANGELIST.1.TOTALHIT'), shift(hit, -2));
    expect(w('RANGELIST.4.TOTALHIT'), shift(hit, -8));
    expect(w('RANGELIST.5.TOTALHIT'), '');
    final (w2, _) = weapon(await character(feats: ['Close Aim']), 'Javelin');
    expect(w2('RANGELIST.4.TOTALHIT'), shift(hit, -4), reason: 'penalty -2 + 1 per increment');
  });

  test("RANGEADD|THROWN lengthens a thrown weapon; the short range comes first when shorter", () async {
    final (w, _) = weapon(await character(feats: ['Far Throw']), 'Javelin');
    expect(w('RANGE'), "40'");
    expect([for (var i = 0; i < 7; i++) w('RANGELIST.$i')], ["30'", "40'", "80'", "120'", "160'", "200'", '']);
    final hit = w('TOTALHIT');
    expect(w('RANGELIST.0.TOTALHIT'), hit, reason: '30 of 40: no increment past the first');
    expect(w('RANGELIST.2.TOTALHIT'), shift(hit, -2));
  });

  test("the item's own EQMWEAPON|RANGEMULT multiplies its range; a projectile has 10 increments", () async {
    final (w, _) = weapon(await character(feats: ['Far Throw']), 'Great Bow');
    expect(w('RANGE'), "200'", reason: "100 times 2; RANGEADD|THROWN is not a projectile's");
    expect([for (var i = 0; i < 12; i++) w('RANGELIST.$i')].where((s) => s.isNotEmpty).length, 11);
    expect(w('RANGELIST.10'), "2000'");
  });

  test('within the short range: TOHIT-SHORTRANGE and DAMAGE-SHORTRANGE; at a range the DAMAGE.<type> bonuses', () async {
    final (w, _) = weapon(await character(feats: ['Point Blank', 'Strong Arm']), 'Javelin');
    final hit = w('TOTALHIT');
    expect(w('DAMAGE'), '1d6', reason: "the row's own damage has no DAMAGE.Thrown (Java skips Thrown at no range)");
    expect(w('RANGELIST.0.TOTALHIT'), shift(hit, 1));
    expect(w('RANGELIST.0.DAMAGE'), '1d6+4');
    expect(w('RANGELIST.1.TOTALHIT'), shift(hit, -2));
    expect(w('RANGELIST.1.DAMAGE'), '1d6+3');
  });

  // FP-150: the FP-117 behaviours its ac-check found no test for.
  test("an EQMOD's EQMWEAPON|RANGEADD lengthens the item's range", () async {
    final (w, _) = weapon(await character(), 'Javelin (Distance)');
    expect(w('RANGE'), "40'");
  });

  test("the character's RANGEMULT (Far Shot, percent) multiplies a projectile weapon's range", () async {
    final (w, _) = weapon(await character(feats: ['Far Shot']), 'Great Bow');
    expect(w('RANGE'), "250'", reason: '100 x (2 + 0.5)');
    final (j, _) = weapon(await character(feats: ['Far Shot']), 'Javelin');
    expect(j('RANGE'), "30'", reason: 'PROJECTILE only');
  });

  test('POSTRANGEADD|THROWN is added after the multipliers', () async {
    final (w, _) = weapon(await character(feats: ['Last Step']), 'Javelin');
    expect(w('RANGE'), "35'");
  });

  test("the range penalty is the game mode's RANGEPENALTY", () async {
    final (w, _) = weapon(await character(gm: 'FP117B'), 'Javelin');
    final hit = w('TOTALHIT');
    expect(w('RANGELIST.1.TOTALHIT'), shift(hit, -3));
  });
}
