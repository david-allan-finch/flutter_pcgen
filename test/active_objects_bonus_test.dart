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

// FP-65 step B: the bonuses of the other objects the character has, as
// Java's getBonusContainerList (CDOMObjectConsolidationFacet, pcgen-java
// 798dca368e): every template (granted ones too), the alignment, the deity,
// the chosen domains, and the game mode's stats and checks. Before, only the
// applied templates counted, and no alignment, deity or domain bonus.
// The stats' and checks' bonuses count only as BONUS:VAR for now: the port
// still builds AC 10 + DEX, to-hit, damage and HP itself.
// In memory and a temp folder only: nothing is saved.

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/deity.dart';
import 'package:flutter_pcgen/src/core/domain.dart';
import 'package:flutter_pcgen/src/core/pc_alignment.dart';
import 'package:flutter_pcgen/src/core/pc_check.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/pc_stat.dart';
import 'package:flutter_pcgen/src/core/pc_template.dart';
import 'package:flutter_pcgen/src/core/race.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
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

Future<CharacterFacadeImpl> character({bool withDeity = true}) async {
  final ds = DataSet()..gameModeStr = 'FP65Active';
  final ctx = RuntimeLoadContext();
  final loader = PCClassLoader();
  await loader.loadLstFiles(ctx, [entry('CLASS:Cleric\tHD:8\n')]);
  loader.loadSubLines(ctx);
  for (final c in ctx.getReferenceContext().getAllConstructed<PCClass>(PCClass)) {
    ds.addClass(c);
  }
  ds.addRace(withTokens(Race()..setName('Kin'), [
    'TEMPLATE:Kin Blood',
    for (final v in ['FromTemplate', 'FromAlign', 'FromDeity', 'FromDomain', 'FromCheck', 'FromStat'])
      'DEFINE:$v|0',
  ]));
  ds.addTemplate(withTokens(PCTemplate()..setName('Kin Blood'), ['BONUS:VAR|FromTemplate|1']));
  ds.addAlignment(withTokens(PCAlignment()..setName('LG'), ['BONUS:VAR|FromAlign|2']));
  ds.addDeity(withTokens(Deity()..setName('Sun God'), ['BONUS:VAR|FromDeity|3']));
  ds.addDomain(withTokens(Domain()..setName('Sun'), ['BONUS:VAR|FromDomain|4']));
  ds.checks.add(withTokens(PCCheck()..setName('Fortitude'),
      ['BONUS:VAR|FromCheck|5', 'BONUS:COMBAT|AC|7|TYPE=Base']));
  ds.addStat(withTokens(PCStat()..setName('Strength'),
      ['ABB:STR', 'KEY:STR', 'BONUS:VAR|FromStat|6', 'BONUS:COMBAT|AC|10|TYPE=Base']));
  final c = PCGCharacterIO.read([
    'PCGVERSION:2.0',
    'CHARACTERNAME:Active Test',
    'RACE:Kin',
    'ALIGN:LG',
    if (withDeity) 'DEITY:Sun God',
    'DOMAIN:Sun',
    'CLASS:Cleric|LEVEL:1',
    'CLASSABILITIESLEVEL:Cleric=1|HITPOINTS:8',
  ].join('\n'), dataset: ds)
    ..restoreFromDataset(ds)
    ..rebuildBonuses(ds);
  return c;
}

void main() {
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp65_active_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test("a template the race grants (not applied) gives its bonuses", () async {
    final c = await character();
    expect(c.getAppliedTemplateKeys(), isEmpty);
    expect(c.getVariable('FromTemplate'), 1);
  });

  test('the alignment, the deity and the chosen domains give their bonuses', () async {
    final c = await character();
    expect(c.getVariable('FromAlign'), 2);
    expect(c.getVariable('FromDeity'), 3);
    expect(c.getVariable('FromDomain'), 4);
    expect((await character(withDeity: false)).getVariable('FromDeity'), 0);
  });

  test("the game mode's stats and checks give their BONUS:VAR, not yet their other bonuses", () async {
    final c = await character();
    expect(c.getVariable('FromCheck'), 5);
    expect(c.getVariable('FromStat'), 6);
    expect(c.getAC(), 10, reason: 'the port still builds AC 10 + DEX itself; the AC lines would double it');
  });
}
