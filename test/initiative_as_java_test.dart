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

// FP-65 B (the DEX double count): initiative as Java's
// InitiativeFacet.getInitiative (pcgen-java 798dca368e): BONUS:COMBAT|
// Initiative plus the variable INITCOMP, nothing else. DEX comes in through
// the data: the 3.5e / Pathfinder Dexterity stat has `DEFINE:INITCOMP|0` and
// `BONUS:VAR|INITCOMP|DEX`. Before, the port added the DEX modifier as well,
// so DEX counted twice. The export's INITIATIVEBONUS and INITIATIVEMISC are
// the initiative less INITCOMP (InitiativeBonusToken, InitiativeMiscToken).
// In memory and a temp folder only: nothing is saved.

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/pc_stat.dart';
import 'package:flutter_pcgen/src/core/race.dart';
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

late DataSet lastDs;

Future<CharacterFacadeImpl> character({bool dexStatLine = true, bool quick = false, bool quickRace = false}) async {
  final ds = DataSet()..gameModeStr = 'FP65Init';
  final ctx = RuntimeLoadContext();
  final loader = PCClassLoader();
  await loader.loadLstFiles(ctx, [entry('CLASS:Fighter\tHD:10\n')]);
  loader.loadSubLines(ctx);
  for (final c in ctx.getReferenceContext().getAllConstructed<PCClass>(PCClass)) {
    ds.addClass(c);
  }
  // The 3.5e RSRD Dexterity line, as far as initiative goes.
  ds.addStat(withTokens(PCStat()..setName('Dexterity'), [
    'ABB:DEX',
    'KEY:DEX',
    if (dexStatLine) ...['DEFINE:INITCOMP|0', 'BONUS:VAR|INITCOMP|DEX'],
  ]));
  ds.addAbility(AbilityCategory.feat,
      withTokens(Ability()..setName('Improved Initiative'), ['BONUS:COMBAT|INITIATIVE|4']));
  ds.addRace(Race()..setName('Kin'));
  ds.addRace(withTokens(Race()..setName('Quick Kin'), ['BONUS:STAT|DEX|4']));
  lastDs = ds;
  final c = PCGCharacterIO.read([
    'PCGVERSION:2.0',
    'CHARACTERNAME:Init Test',
    quickRace ? 'RACE:Quick Kin' : 'RACE:Kin',
    'STAT:DEX|SCORE:14',
    'CLASS:Fighter|LEVEL:1',
    'CLASSABILITIESLEVEL:Fighter=1|HITPOINTS:10',
    if (quick) 'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Improved Initiative|TYPE:x',
  ].join('\n'), dataset: ds)
    ..restoreFromDataset(ds)
    ..rebuildBonuses(ds);
  return c;
}

void main() {
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp65_init_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test('DEX 14 counts once: through INITCOMP, as Java', () async {
    final c = await character();
    expect(c.getVariable('INITCOMP'), 2, reason: 'BONUS:VAR|INITCOMP|DEX on the Dexterity stat');
    expect(c.getInitiative(), 2, reason: 'Java: COMBAT|Initiative 0 + INITCOMP 2 (the port gave 4)');
  });

  test("INITCOMP's DEX is the stat's total, racial bonus included, as Java's formulas", () async {
    final c = await character(quickRace: true);
    expect(c.getVariable('INITCOMP'), 4, reason: 'DEX 14 + 4 = 18, modifier +4 (the base score gave +2)');
    expect(c.getInitiative(), 4);
  });

  test('BONUS:COMBAT|INITIATIVE adds to it', () async {
    expect((await character(quick: true)).getInitiative(), 6);
  });

  test('a game mode whose Dexterity has no INITCOMP line gives no DEX to initiative, as Java', () async {
    expect((await character(dexStatLine: false)).getInitiative(), 0);
  });

  test('export: INITIATIVEMOD the total; INITIATIVEBONUS and INITIATIVEMISC less INITCOMP', () async {
    final c = await character(quick: true);
    final api = PcgenTokenContext(c, lastDs);
    expect(api.pcstring('INITIATIVEMOD'), '+6');
    expect(api.pcstring('INITIATIVEBONUS'), '+4');
    expect(api.pcstring('INITIATIVEMISC'), '+4', reason: 'the port did not know INITIATIVEMISC');
  });
}
