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

// FP-106: flat-footed AC as Java's ACTYPE:Flatfooted line through
// ArmorClassFacet.calcACOfType (pcgen-java 798dca368e). In 3.5e and
// Pathfinder (miscinfo.lst): ADD:TOTAL, REMOVE:Ability when DEX is 10 or
// more, REMOVE:Dodge, both unless the character has `Retain Dex To AC ~
// Flat-footed`. Armour, shield and natural armour stay. Before, the port left
// those out (as touch AC does) and took DEX off a sum that never had it.
// The game mode loader keeps each ADD:/REMOVE: token's PREs (Java ACControl).
// A mode with no Flatfooted line gives 0, as Java (review P1).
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

// Pathfinder's line (miscinfo.lst 135), tabs as in the file.
const pathfinderLine = 'ACTYPE:Flatfooted\t\t\t\tADD:TOTAL\t\tREMOVE:TouchMisc\t\t'
    'REMOVE:CMD|!PREABILITY:1,CATEGORY=Special Ability,Retain Dex To AC ~ Flat-footed\t\t'
    'REMOVE:Ability|PRESTAT:1,DEX=10|!PREABILITY:1,CATEGORY=Special Ability,Retain Dex To AC ~ Flat-footed\t\t'
    'REMOVE:Dodge|!PREABILITY:1,CATEGORY=Special Ability,Retain Dex To AC ~ Flat-footed';

Future<CharacterFacadeImpl> character({int dex = 14, bool retain = false, String gameMode = 'FP106Plain'}) async {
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
  ds.addAbility(AbilityCategory('Special Ability'), Ability()..setName('Retain Dex To AC ~ Flat-footed'));
  final c = PCGCharacterIO.read([
    'PCGVERSION:2.0',
    'CHARACTERNAME:Flat Test',
    'RACE:Hidebound',
    'STAT:DEX|SCORE:$dex',
    'CLASS:Fighter|LEVEL:1',
    'CLASSABILITIESLEVEL:Fighter=1|HITPOINTS:10',
    'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Armored|TYPE:x',
    'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Dodge|TYPE:x',
    if (retain)
      'ABILITY:Special Ability|TYPE:NORMAL|CATEGORY:Special Ability|KEY:Retain Dex To AC ~ Flat-footed|TYPE:x',
  ].join('\n'), dataset: ds)
    ..restoreFromDataset(ds)
    ..rebuildBonuses(ds);
  return c;
}

void main() {
  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('fp106_flat_');
    final gm = GameMode('FP106PF');
    GameModeLoader.parseMiscGameInfoLine(gm, pathfinderLine, Uri.parse('file:///miscinfo.lst'), 1);
    SystemCollections.addToGameModeList(gm);
    // Review: a mode whose own line differs from 3.5e's (keeps Dodge,
    // removes Armor) must be the line used.
    final odd = GameMode('FP106Odd');
    GameModeLoader.parseMiscGameInfoLine(
        odd, 'ACTYPE:Flatfooted	ADD:TOTAL	REMOVE:Armor	REMOVE:Ability|PRESTAT:1,DEX=10',
        Uri.parse('file:///miscinfo.lst'), 1);
    SystemCollections.addToGameModeList(odd);
  });
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test('the loader keeps each ADD:/REMOVE: token with its PREs (Java ACControl)', () {
    final line = SystemCollections.getGameModeNamed('FP106PF')!.getACType('Flatfooted')!;
    expect(line.addControls.map((c) => c.types), [['TOTAL']]);
    expect(line.removeControls.map((c) => c.types), [['TouchMisc'], ['CMD'], ['Ability'], ['Dodge']]);
    expect(line.removeControls[2].pres, [
      'PRESTAT:1,DEX=10',
      '!PREABILITY:1,CATEGORY=Special Ability,Retain Dex To AC ~ Flat-footed',
    ]);
    expect(line.remove, isNot(contains(startsWith('!PRE'))), reason: 'a !PRE part was taken for a bonus type');
  });

  test('review P1: a game mode with no Flatfooted line gives 0, as Java calcACOfType', () async {
    final c = await character(gameMode: 'FP106Plain');
    expect(c.getAC(), 19);
    expect(c.getFlatFootedAC(), 0, reason: 'Java logs "Invalid ACType" and returns 0 (Killshot, default)');
  });

  test("review: the game mode's own Flatfooted line is the one used", () async {
    final c = await character(gameMode: 'FP106Odd');
    expect(c.getFlatFootedAC(), 13, reason: '19 - Armor 4 - Ability 2; Dodge and natural armour stay');
  });

  for (final mode in ['FP106PF']) {
    test('$mode: flat-footed keeps armour and natural armour, loses DEX and Dodge', () async {
      final c = await character(gameMode: mode);
      expect(c.getAC(), 19, reason: '10 + DEX 2 + Armor 4 + Dodge 1 + NaturalArmor 2');
      expect(c.getFlatFootedAC(), 16, reason: 'Java: 19 - Ability 2 - Dodge 1 (the port gave 12)');
    });

    test('$mode: DEX under 10 keeps its penalty, as PRESTAT:1,DEX=10', () async {
      final c = await character(dex: 8, gameMode: mode);
      expect(c.getAC(), 16);
      expect(c.getFlatFootedAC(), 15, reason: 'only Dodge goes; DEX -1 stays');
    });

    test('$mode: Retain Dex To AC ~ Flat-footed keeps DEX and Dodge', () async {
      final c = await character(retain: true, gameMode: mode);
      expect(c.getFlatFootedAC(), c.getAC());
    });
  }
}
