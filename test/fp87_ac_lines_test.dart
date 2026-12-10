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

// FP-87 step 3: total and touch AC as Java's ACTYPE:Total and ACTYPE:Touch
// lines through ArmorClassFacet.calcACOfType, as flat-footed already was
// (FP-106), and the export's AC.<name> as Java's ACToken (calcACOfType of
// the line of that name). Pathfinder's lines (miscinfo.lst 133-155): Total
// leaves out TouchMisc and CMD; Touch leaves out armour, shield, natural
// armour and CMD, and adds the shield back when ShieldAddsToTouchAC >= 1.
// Before: total was every COMBAT|AC bonus, touch the port's own exclusions
// plus COMBAT|ALL. DD touch AC was 80 of 118.
// In memory and a temp folder only: nothing is saved.

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/pc_stat.dart';
import 'package:flutter_pcgen/src/core/race.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/game_mode_loader.dart';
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

const pfLines = [
  'ACTYPE:Total				ADD:TOTAL		REMOVE:TouchMisc|CMD',
  'ACTYPE:Touch				ADD:TOTAL		REMOVE:Armor|ArmorEnhancement|Shield|ShieldEnhancement|NaturalArmor|NaturalArmorEnhancement|CMD'
      '	ADD:Shield|ShieldEnhancement|PREVARGTEQ:ShieldAddsToTouchAC,1',
  'ACTYPE:Misc					ADD:TOTAL		REMOVE:Base|Armor|ArmorEnhancement|Shield|ShieldEnhancement|Ability|Size|NaturalArmor|NaturalArmorEnhancement|Dodge|Deflection|TouchMisc|CMD',
  'ACTYPE:CMD					ADD:Circumstance|Deflection|Dodge|Insight|Luck|Morale|Profane|Sacred',
];

Future<CharacterFacadeImpl> character({bool trick = false, String gameMode = 'FP87PF'}) async {
  final ds = DataSet()..gameModeStr = gameMode;
  final ctx = RuntimeLoadContext();
  final loader = PCClassLoader();
  await loader.loadLstFiles(ctx, [entry('CLASS:Fighter\tHD:10\n')]);
  loader.loadSubLines(ctx);
  for (final c in ctx.getReferenceContext().getAllConstructed<PCClass>(PCClass)) {
    ds.addClass(c);
  }
  // FP-65 D1: the Dexterity line as rsrd__stats.lst (AC 10 and DEX are its
  // bonuses, as Java; the port used to add them itself).
  ds.addStat(withTokens(PCStat()..setName('Dexterity'), [
    'ABB:DEX', 'KEY:DEX', 'DEFINE:MXDXEN|0',
    'BONUS:VAR|MXDXEN|1000|PREVAREQ:ENCUMBERANCE,0',
    'BONUS:COMBAT|AC|10|TYPE=Base',
    'BONUS:COMBAT|AC|min(DEX,min(MXDXEN,MODEQUIPMAXDEX))|TYPE=Ability',
  ]));
  ds.addRace(withTokens(Race()..setName('Hidebound'), ['BONUS:COMBAT|AC|2|TYPE=NaturalArmor']));
  ds.addAbility(AbilityCategory.feat, withTokens(Ability()..setName('Armored'), ['BONUS:COMBAT|AC|4|TYPE=Armor']));
  ds.addAbility(AbilityCategory.feat, withTokens(Ability()..setName('Dodge'), ['BONUS:COMBAT|AC|1|TYPE=Dodge']));
  ds.addAbility(AbilityCategory.feat, withTokens(Ability()..setName('Shielded'), ['BONUS:COMBAT|AC|3|TYPE=Shield']));
  ds.addAbility(AbilityCategory.feat, withTokens(Ability()..setName('Maneuvers'), ['BONUS:COMBAT|AC|5|TYPE=CMD']));
  ds.addAbility(AbilityCategory.feat, withTokens(Ability()..setName('Touchy'), ['BONUS:COMBAT|AC|1|TYPE=TouchMisc']));
  ds.addAbility(AbilityCategory.feat, withTokens(Ability()..setName('Shield Trick'), ['DEFINE:ShieldAddsToTouchAC|1']));
  final c = PCGCharacterIO.read([
    'PCGVERSION:2.0',
    'CHARACTERNAME:AC Test',
    'RACE:Hidebound',
    'STAT:DEX|SCORE:14',
    'CLASS:Fighter|LEVEL:1',
    'CLASSABILITIESLEVEL:Fighter=1|HITPOINTS:10',
    'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Armored|TYPE:x',
    'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Dodge|TYPE:x',
    for (final f in ['Shielded', 'Maneuvers', 'Touchy', if (trick) 'Shield Trick'])
      'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:$f|TYPE:x',
  ].join('\n'), dataset: ds)
    ..restoreFromDataset(ds)
    ..rebuildBonuses(ds);
  return c;
}

void main() {
  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('fp87_ac_');
    final gm = GameMode('FP87PF');
    for (final l in pfLines) {
      GameModeLoader.parseMiscGameInfoLine(gm, l, Uri.parse('file:///miscinfo.lst'), 1);
    }
    SystemCollections.addToGameModeList(gm);
  });
  tearDownAll(() => tmp.deleteSync(recursive: true));

  // Every bonus: Base 10, DEX 2, Armor 4, Dodge 1, NaturalArmor 2, Shield 3,
  // CMD 5, TouchMisc 1 = 28.
  test('Total leaves out TouchMisc and CMD, as the game mode line', () async {
    final c = await character();
    expect(c.getAC(), 22, reason: '28 - TouchMisc 1 - CMD 5 (the port gave 28)');
  });

  test('Touch leaves out armour, shield, natural armour and CMD; TouchMisc stays', () async {
    final c = await character();
    expect(c.getTouchAC(), 14, reason: '28 - 4 - 3 - 2 - 5 (the port gave 19)');
  });

  test('Touch adds the shield back with ShieldAddsToTouchAC 1', () async {
    final c = await character(trick: true);
    expect(c.getTouchAC(), 17);
  });

  test("AC.<name> is the game mode's line of that name, as Java's ACToken", () async {
    final c = await character();
    expect(c.acOfTypeNamed('CMD'), 1, reason: 'the CMD line adds Dodge and the like');
    expect(c.acOfTypeNamed('Misc'), 0);
    expect(c.acOfTypeNamed('NoSuchLine'), isNull);
  });

  test('a game mode with no Total or Touch line: every bonus, and the old touch exclusions', () async {
    final c = await character(gameMode: 'FP87None');
    expect(c.getAC(), 28);
    expect(c.getTouchAC(), 19);
  });
}
