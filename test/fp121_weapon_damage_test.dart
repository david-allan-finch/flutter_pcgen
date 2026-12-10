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

// FP-121: weapon damage as Java's WeaponToken: the hand modes (getDamage,
// DAMAGEMULT), two-handed and N/A, the die of a resized weapon, an item's
// EQMOD bonuses judged on the item, the non-proficiency penalty of a weapon
// with no PROFICIENCY, EQSIZEPENALTY, the common export fields. In memory
// and a temp folder only: nothing is saved.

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
import 'package:flutter_pcgen/src/core/pc_stat.dart';
import 'package:flutter_pcgen/src/core/pc_template.dart';
import 'package:flutter_pcgen/src/core/race.dart';
import 'package:flutter_pcgen/src/core/settings_handler.dart';
import 'package:flutter_pcgen/src/core/weapon_prof.dart';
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

Future<CharacterFacadeImpl> character({List<String> feats = const [], int str = 16, bool buckler = false, bool clumsy = false, bool shieldBorn = false, bool bothHands = false, bool sizeMod = false}) async {
  final ds = DataSet()..gameModeStr = 'FP121';
  final ctx = RuntimeLoadContext();
  final loader = PCClassLoader();
  await loader.loadLstFiles(ctx, [entry('CLASS:Fighter\tHD:10\n')]);
  loader.loadSubLines(ctx);
  for (final c in ctx.getReferenceContext().getAllConstructed<PCClass>(PCClass)) {
    ds.addClass(c);
  }
  ds.addRace(withTokens(Race()..setName('Human'), [
    'SIZE:M', 'BONUS:COMBAT|BASEAB|6|TYPE=Base.REPLACE',
    // FP-167b: the proficiencies granted (Java adds nothing from a
    // WEAPONPROF line without a SOURCE).
    'AUTO:WEAPONPROF|Longsword|Greatsword|Dagger|Club|Javelin|Sling',
    // FP-150: SIZEMOD reads category TOHIT (Java getSizeAdjustmentBonusTo("TOHIT", "TOHIT")),
    // so the COMBAT one does not count.
    if (sizeMod) ...['BONUS:TOHIT|TOHIT|1|TYPE=Size', 'BONUS:COMBAT|TOHIT|2|TYPE=Size'],
  ]));
  // The Strength line as the data has it: its damage to melee and thrown
  // weapons, and the hands' multipliers.
  ds.addStat(withTokens(PCStat()..setName('Strength'), [
    'ABB:STR', 'KEY:STR', 'STATMOD:floor(SCORE/2)-5',
    'BONUS:COMBAT|DAMAGE.Melee,DAMAGE.Thrown|STR',
    'BONUS:COMBAT|DAMAGEMULT:0|0.5', 'BONUS:COMBAT|DAMAGEMULT:1|1', 'BONUS:COMBAT|DAMAGEMULT:2|1.5',
  ]));
  for (final (name, type) in [('Longsword', 'Martial'), ('Greatsword', 'Martial'), ('Dagger', 'Simple'),
      ('Club', 'Simple'), ('Javelin', 'Simple'), ('Sling', 'Simple')]) {
    ds.addWeaponProf(withTokens(WeaponProf()..setName(name), ['TYPE:$type']));
  }
  ds.addAbility(AbilityCategory.feat, withTokens(Ability()
    ..setName('Spear Eye')
    ..setCDOMCategory(AbilityCategory.feat), ['BONUS:WEAPONPROF=TYPE.Simple|TOHIT-SHORTRANGE|1']));
  ds.addAbility(AbilityCategory.feat, withTokens(Ability()
    ..setName('Keen Eye')
    ..setCDOMCategory(AbilityCategory.feat), ['BONUS:WEAPONPROF=Longsword|CRITRANGEADD|1']));
  ds.addAbility(AbilityCategory.feat, withTokens(Ability()
    ..setName('Shield Drill')
    ..setCDOMCategory(AbilityCategory.feat), ['AUTO:SHIELDPROF|SHIELDTYPE=Buckler']));
  // FP-150 (N1): a template's grant, in the dot form Java's
  // ShieldProfToken takes too.
  // FP-150 fix round (ac-check N8): and an armour grant, which the armour
  // proficiencies read from the templates too.
  ds.addTemplate(withTokens(PCTemplate()..setName('Shield Born'),
      ['AUTO:SHIELDPROF|SHIELDTYPE.Buckler', 'AUTO:ARMORPROF|ARMORTYPE.Heavy']));
  ds.addEquipment(withTokens(Equipment()..setName('Buckler'),
      ['TYPE:Shield.Light.Buckler', 'PROFICIENCY:SHIELD|Buckler', 'ACCHECK:-1']));
  for (final (name, toks) in [
    ('Longsword', ['TYPE:Weapon.Melee.Martial.Standard.Slashing', 'PROFICIENCY:WEAPON|Longsword', 'DAMAGE:1d8', 'WIELD:OneHanded',
        'CRITRANGE:2']),
    ('Greatsword', ['TYPE:Weapon.Melee.Martial.Standard.Slashing', 'PROFICIENCY:WEAPON|Greatsword', 'DAMAGE:2d6',
        'WIELD:TwoHanded', 'QUALITY:Bulk|2']),
    ('Dagger', ['TYPE:Weapon.Melee.Simple.Standard.Piercing', 'PROFICIENCY:WEAPON|Dagger', 'DAMAGE:1d4', 'WIELD:Light']),
    ('Club', ['TYPE:Weapon.Melee.Simple.Standard.Bludgeoning', 'PROFICIENCY:WEAPON|Club', 'DAMAGE:1d6', 'WIELD:OneHanded',
        'BONUS:WEAPON|ATTACKS|1', 'FUMBLERANGE:1']),
    ('Flask', ['TYPE:Weapon.Ranged.Thrown.Splash', 'DAMAGE:1d6', 'RANGE:10']),
    // No PROFICIENCY, though the character has a proficiency of its name.
    ('Sling', ['TYPE:Weapon.Ranged.Simple.Standard.Bludgeoning', 'DAMAGE:1d4', 'RANGE:50']),
    ('Javelin', ['TYPE:Weapon.Ranged.Thrown.Simple.Standard.Piercing', 'PROFICIENCY:WEAPON|Javelin', 'DAMAGE:1d6', 'RANGE:30']),
  ]) {
    ds.addEquipment(withTokens(Equipment()..setName(name), toks));
  }
  ds.addEquipment(withTokens(EqModEquipment()..setName('Clumsy'), ['KEY:CLUMSY', 'TYPE:Weapon', 'FUMBLERANGE:1-2']));
  ds.addEquipment(withTokens(EqModEquipment()..setName('Plus One'), ['KEY:PLUS1W', 'TYPE:Weapon', 'BONUS:WEAPON|TOHIT|1']));
  ds.addEquipment(withTokens(EqModEquipment()..setName('Silvered'),
      ['KEY:SILV', 'TYPE:Weapon', 'BONUS:WEAPON|DAMAGE|-1|PRETYPE:1,Piercing,Slashing']));
  String gear(String name, int n, [String custom = '']) =>
      'EQUIPNAME:$name|OUTPUTORDER:$n|COST:0|WT:0.0|QUANTITY:1.0${custom.isEmpty ? '' : '|CUSTOMIZATION:[$custom]'}';
  return PCGCharacterIO.read([
    'PCGVERSION:2.0',
    'CHARACTERNAME:FD',
    'GAMEMODE:FP121',
    'RACE:Human',
    'STAT:STR|SCORE:$str',
    'CLASS:Fighter|LEVEL:1',
    'CLASSABILITIESLEVEL:Fighter=1|HITPOINTS:10',
    if (shieldBorn) 'TEMPLATESAPPLIED:[NAME:Shield Born]',
    for (final f in feats) 'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:$f|TYPE:x',
    gear('Longsword', 1),
    gear('Dagger', 2),
    gear('Greatsword', 3),
    gear('Dagger (Small)', 4, 'BASEITEM:Dagger|DATA:NAME=Dagger (Small)\$SIZE=S'),
    gear('Longsword (Silver)', 5, 'BASEITEM:Longsword|DATA:NAME=Longsword (Silver)\$EQMOD=SILV'),
    gear('Club (Silver)', 6, 'BASEITEM:Club|DATA:NAME=Club (Silver)\$EQMOD=SILV'),
    gear('Flask', 7),
    gear('Javelin', 8),
    gear('Javelin (Large)', 9, 'BASEITEM:Javelin|DATA:NAME=Javelin (Large)\$SIZE=L'),
    gear('Sling', 10),
    if (buckler) gear('Buckler', 11),
    gear('Longsword +1', 13, 'BASEITEM:Longsword|DATA:NAME=Longsword +1\$EQMOD=PLUS1W'),
    gear('Greatsword (Large)', 12, 'BASEITEM:Greatsword|DATA:NAME=Greatsword (Large)\$SIZE=L'),
    if (clumsy) gear('Club (Clumsy)', 14, 'BASEITEM:Club|DATA:NAME=Club (Clumsy)\$EQMOD=CLUMSY'),
    'EQUIPSET:Default Set|ID:0.1|USETEMPMODS:Y',
    'EQUIPSET:${bothHands ? 'Both Hands' : 'Primary Hand'}|ID:0.1.1|VALUE:Longsword|QUANTITY:1.0|USETEMPMODS:Y',
    'EQUIPSET:Secondary Hand|ID:0.1.2|VALUE:Dagger|QUANTITY:1.0|USETEMPMODS:Y',
    for (final (i, n) in ['Greatsword', 'Dagger (Small)', 'Longsword (Silver)', 'Club (Silver)', 'Flask', 'Javelin',
        'Javelin (Large)', 'Sling', 'Greatsword (Large)', 'Longsword +1'].indexed)
      'EQUIPSET:Carried|ID:0.1.${i + 3}|VALUE:$n|QUANTITY:1.0|USETEMPMODS:Y',
    if (clumsy) 'EQUIPSET:Carried|ID:0.1.21|VALUE:Club (Clumsy)|QUANTITY:1.0|USETEMPMODS:Y',
    if (buckler) 'EQUIPSET:Shield|ID:0.1.20|VALUE:Buckler|QUANTITY:1.0|USETEMPMODS:Y',
    'CALCEQUIPSET:0.1',
  ].join('\n'), dataset: ds)
    ..restoreFromDataset(ds)
    ..rebuildBonuses(ds);
}

/// The token reader for the row named [name] ('*' for an equipped one).
String Function(String) weapon(CharacterFacadeImpl c, String name) {
  final t = PcgenTokenContext(c, c.dataSet);
  final n = int.parse(t.pcstring('COUNT[EQTYPE.WEAPON]'));
  final i = [for (var i = 0; i < n; i++) t.pcstring('WEAPON.$i.NAME.NOSTAR')].indexOf(name);
  expect(i, isNonNegative, reason: name);
  return (String s) => t.pcstring('WEAPON.$i.$s');
}

int first(String hits) => int.parse(hits.split('/').first);

void main() {
  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('fp121_');
    SystemCollections.addToGameModeList(GameMode('FP121')
      // FP-180 R1: the rule as the modes' rules.lst give it (Java checkRule: none is off).
      ..ruleDefaults['SYS_35WP'] = true
      // FP-150 (FP-116's tests): the game mode's own penalty and categories.
      ..nonProfPenalty = -5
      ..addWeaponCategoryName('Simple')
      ..addWeaponCategoryName('Martial')
      ..setShortRangeDistance(30)
      ..setRangePenalty(-2)
      ..addBaseDice('BASEDICE:1d4\tUP:1d6,1d8,2d6\tDOWN:1d3,1d2,1')
      ..addBaseDice('BASEDICE:1d6\tUP:1d8,2d6,3d6\tDOWN:1d4,1d3,1d2')
      ..addEqSizePenaltyBonus('WEAPON|TOHIT|(EQUIP.SIZE.INT-PC.SIZE.INT)*-2|PREVARGT:EQUIP.SIZE.INT,PC.SIZE.INT|'
          'TYPE=DifferentEQSizePenalty|!PRETYPE:2,Melee,Natural'));
  });
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test('each hand mode takes its share of Strength (DAMAGEMULT 0.5, 1, 1.5); DAMAGE by where the weapon is', () async {
    final c = await character();
    final sword = weapon(c, 'Longsword'), dagger = weapon(c, 'Dagger');
    expect(sword('BASICDAMAGE'), '1d8+3');
    expect(sword('OHDAMAGE'), '1d8+1', reason: '3 x 0.5, truncated');
    expect(sword('THDAMAGE'), '1d8+4', reason: '3 x 1.5, truncated');
    expect(sword('DAMAGE'), '1d8+3', reason: 'in the primary hand');
    expect(dagger('DAMAGE'), '1d4+1', reason: 'in the off hand');
    expect(dagger('THDAMAGE'), '1d4+3', reason: "a light weapon's two hands count as one");
  });

  test('a two-handed weapon is N/A outside two hands; carried, its DAMAGE is two-handed (QUALITY keeps WIELD)', () async {
    final w = weapon(await character(), 'Greatsword');
    expect(w('BASICDAMAGE'), 'N/A');
    expect(w('OHDAMAGE'), 'N/A');
    expect(w('THDAMAGE'), '2d6+4');
    expect(w('DAMAGE'), '2d6+4');
  });

  test("a resized weapon's die moves by the game mode's BASEDICE", () async {
    final c = await character();
    expect(weapon(c, 'Dagger (Small)')('BASICDAMAGE'), '1d3+3');
    expect(weapon(c, 'Javelin (Large)')('DAMAGE'), '1d8');
  });

  test("an EQMOD's bonus is judged on the item (PRETYPE:1,Piercing,Slashing)", () async {
    final c = await character();
    expect(weapon(c, 'Longsword (Silver)')('BASICDAMAGE'), '1d8+2');
    expect(weapon(c, 'Longsword (Silver)')('MAGICDAMAGE'), '-1');
    expect(weapon(c, 'Club (Silver)')('BASICDAMAGE'), '1d6+3', reason: 'a club is bludgeoning');
  });

  test("Java truncates Strength's share alone, before the item's own bonus", () async {
    final w = weapon(await character(str: 12), 'Longsword (Silver)');
    expect(w('BASICDAMAGE'), '1d8', reason: 'STR +1, silver -1');
    expect(w('OHDAMAGE'), '1d8-1', reason: '1 x 0.5 is 0, then -1 (not -0.5 truncated to 0)');
  });

  test('a weapon with no PROFICIENCY takes the non-proficiency penalty; EQSIZEPENALTY for a ranged one', () async {
    final c = await character();
    final javelin = first(weapon(c, 'Javelin')('TOTALHIT'));
    expect(first(weapon(c, 'Flask')('TOTALHIT')), javelin + c.nonProficiencyPenalty());
    expect(c.nonProficiencyPenalty(), lessThan(0));
    expect(first(weapon(c, 'Sling')('TOTALHIT')), javelin + c.nonProficiencyPenalty(),
        reason: "Java's ref == null: no PROFICIENCY, though a proficiency has its name");
    expect(first(weapon(c, 'Javelin (Large)')('TOTALHIT')), javelin - 2, reason: 'one size up: -2');
  });

  test("a shield worn without proficiency puts its armour check penalty on every attack", () async {
    final plain = first(weapon(await character(), 'Longsword')('BASEHIT'));
    final c = await character(buckler: true);
    expect(c.armorNonProficiencyToHit(), -1);
    expect(first(weapon(c, 'Longsword')('BASEHIT')), plain - 1);
    final drilled = await character(buckler: true, feats: ['Shield Drill']);
    expect(drilled.armorNonProficiencyToHit(), 0, reason: 'AUTO:SHIELDPROF|SHIELDTYPE=Buckler');
    expect(first(weapon(drilled, 'Longsword')('BASEHIT')), plain);
    // FP-150 N1: the check is FP-85's isProficientWithArmorOrShield, which
    // now reads the templates and SHIELDTYPE. as FP-121's own walk did.
    final born = await character(buckler: true, shieldBorn: true);
    expect(born.armorNonProficiencyToHit(), 0, reason: 'template AUTO:SHIELDPROF|SHIELDTYPE.Buckler');
  });

  // FP-150 fix round (ac-check N8): the armour proficiencies walk the
  // applied templates too (Java's ArmorProfProvider on any object).
  test("a template's AUTO:ARMORPROF is one of the armour proficiencies", () async {
    expect((await character()).getArmorProficiencies(), isNot(contains('ARMORTYPE.Heavy')));
    expect((await character(shieldBorn: true)).getArmorProficiencies(), contains('ARMORTYPE.Heavy'));
  });

  test('the common fields: ATTACKS, HEFT, ISLIGHT, SIZEMOD, MISC and the damage bonus tokens', () async {
    final c = await character();
    final sword = weapon(c, 'Longsword');
    expect(sword('ATTACKS'), '0');
    expect(weapon(c, 'Club (Silver)')('ATTACKS'), '1');
    expect(sword('HEFT'), 'MEDIUM');
    expect(weapon(c, 'Dagger (Small)')('HEFT'), 'LIGHT');
    expect(weapon(c, 'Javelin (Large)')('HEFT'), 'HEAVY');
    expect(sword('ISLIGHT'), 'FALSE');
    expect(weapon(c, 'Dagger')('ISLIGHT'), 'TRUE');
    expect(sword('SIZEMOD'), '+0');
    expect(sword('MISC'), '+0');
    expect(sword('DAMAGEBONUS'), '+3');
    expect(sword('BASEDAMAGE'), '1d8');
    expect(sword('BASEDAMAGEBONUS'), '+0');
    expect(sword('THDAMAGEBONUS'), '+4');
    expect(sword('OHDAMAGEBONUS'), '+1');
  });

  // FP-150: the FP-121 behaviours its ac-check found no test for.
  test('a two-handed weapon one size too big is N/A in every hand, two hands too', () async {
    final w = weapon(await character(), 'Greatsword (Large)');
    for (final t in ['BASEHIT', 'THHIT', 'OHHIT', 'BASICDAMAGE', 'THDAMAGE', 'DAMAGE']) {
      expect(w(t), 'N/A', reason: t);
    }
    expect(weapon(await character(), 'Greatsword')('THHIT'), isNot('N/A'));
  });

  test('a one-handed weapon in Both Hands has its two-handed DAMAGE (STR x 1.5)', () async {
    final w = weapon(await character(bothHands: true), 'Longsword');
    expect(w('DAMAGE'), '1d8+4');
    expect(weapon(await character(), 'Longsword')('DAMAGE'), '1d8+3');
  });

  test("SIZEMOD is the character's Size to-hit bonus", () async {
    expect(weapon(await character(sizeMod: true), 'Longsword')('SIZEMOD'), '+1');
  });

  test('with rule SYS_35WP off, a weapon of another size takes no EQSIZEPENALTY', () async {
    final c = await character();
    final javelin = first(weapon(c, 'Javelin')('TOTALHIT'));
    expect(first(weapon(c, 'Javelin (Large)')('TOTALHIT')), javelin - 2);
    SettingsHandler.setRuleCheck('SYS_35WP', false);
    try {
      final off = await character();
      expect(first(weapon(off, 'Javelin (Large)')('TOTALHIT')), first(weapon(off, 'Javelin')('TOTALHIT')));
    } finally {
      SettingsHandler.setRuleCheck('SYS_35WP', true);
    }
  });

  // FP-150: the FP-116 behaviours its ac-check found no test for.
  test("the non-proficiency penalty is the game mode's WEAPONNONPROFPENALTY", () async {
    final c = await character();
    expect(c.nonProficiencyPenalty(), -5);
    expect(first(weapon(c, 'Flask')('TOTALHIT')), first(weapon(c, 'Javelin')('TOTALHIT')) - 5);
  });

  test('CRITRANGEADD widens the threat range (Java getCritToken)', () async {
    expect(weapon(await character(), 'Longsword')('CRIT'), '19-20');
    expect(weapon(await character(feats: ['Keen Eye']), 'Longsword')('CRIT'), '18-20');
  });

  test('a weapon in the off hand keeps one attack; the primary keeps every attack', () async {
    final c = await character();
    expect(weapon(c, 'Longsword')('TOTALHIT').split('/'), hasLength(2), reason: 'BAB 6: two attacks');
    expect(weapon(c, 'Dagger')('TOTALHIT').split('/'), hasLength(1));
    expect(weapon(c, 'Dagger')('BASEHIT').split('/'), hasLength(1), reason: 'hit modes cut too');
    expect(weapon(c, 'Longsword')('BASEHIT').split('/'), hasLength(2));
  });

  test("CATEGORY names the game mode's weapon category of the item's types", () async {
    final c = await character();
    expect(weapon(c, 'Longsword')('CATEGORY'), 'Martial-Melee');
    expect(weapon(c, 'Dagger')('CATEGORY'), 'Simple-Melee');
    expect(weapon(c, 'Flask')('CATEGORY'), 'Non-Standard-Ranged');
  });

  test("MAGICHIT is the item's own WEAPON|TOHIT bonus", () async {
    final c = await character();
    expect(weapon(c, 'Longsword +1')('MAGICHIT'), '+1');
    expect(weapon(c, 'Longsword')('MAGICHIT'), '+0');
  });

  test("FP-117 review N1: WEAPONPROF=TYPE.<type> short-range bonuses count at short range", () async {
    final w = weapon(await character(feats: ['Spear Eye']), 'Javelin');
    final hit = first(w('TOTALHIT'));
    expect(first(w('RANGELIST.0.TOTALHIT')), hit + 1, reason: '30 ft.: WEAPONPROF=TYPE.Simple|TOHIT-SHORTRANGE');
    expect(first(w('RANGELIST.1.TOTALHIT')), hit - 2, reason: '60 ft.: no short-range bonus, one increment');
  });

  // FP-143: FUMBLERANGE stored (StringKey.fumbleRange) and read by EQ.x.FUMBLERANGE as Java's
  // EqToken.getFumbleRangeToken: a modifier's first, else the item's own, else empty.
  test("EQ.x.FUMBLERANGE: the item's modifier's, else its own, else empty", () async {
    final c = await character(clumsy: true);
    final t = PcgenTokenContext(c, c.dataSet);
    String eq(String name) {
      for (var i = 0; i < 40; i++) {
        if (t.pcstring('EQ.$i.NAME') == name) return t.pcstring('EQ.$i.FUMBLERANGE');
      }
      fail('no EQ row $name');
    }
    expect(eq('Club (Silver)'), '1', reason: 'its modifier has none: the item\'s own');
    expect(eq('Club (Clumsy)'), '1-2');
    expect(eq('Dagger'), '');
  });
}
