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

// FP-74 review F1: a template's HD:, LEVEL: and REPEATLEVEL: tokens make
// conditional templates (Java plugin.lsttokens.template HdToken, LevelToken,
// RepeatlevelToken; pcgen-java 798dca368e), and their SABs reach COUNT[SA],
// SPECIALABILITY and SPECIALLIST once the character's level is in range (Java
// ConditionalTemplateFacet feeds TemplateFacet). Before, a template's HD: was
// read as a hit die and LEVEL: / REPEATLEVEL: were dropped, so none of these
// SABs counted. The template here is shaped like the RSRD Half-Fiend's
// HD-ranged abilities.
// In memory and a temp folder only: nothing is saved.

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/integer_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/pc_template.dart';
import 'package:flutter_pcgen/src/core/race.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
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

PCTemplate fiendish() => withTokens(PCTemplate()..setName('Fiendish Kin'), [
      'SAB:Darkvision 60 ft.',
      'HD:1-3:SAB:Smite Good 1/day',
      'HD:4-7:SAB:Smite Good 2/day',
      'HD:8+:SAB:Smite Good 3/day',
      'LEVEL:3:SAB:Darkness 3/day',
      'LEVEL:5:SAB:Desecrate',
    ]);

PcgenTokenContext sheet(int level) {
  final ds = DataSet()
    ..gameModeStr = 'FP74Cond'
    ..addRace(Race()..setName('Kin'))
    ..addClass(PCClass()..setName('Fighter'))
    ..addTemplate(fiendish());
  final c = PCGCharacterIO.read([
    'PCGVERSION:2.0',
    'CHARACTERNAME:Conditional Test',
    'RACE:Kin',
    'TEMPLATESAPPLIED:[NAME:Fiendish Kin]',
    'CLASS:Fighter|LEVEL:$level',
    for (var i = 1; i <= level; i++) 'CLASSABILITIESLEVEL:Fighter=$i|HITPOINTS:10',
  ].join('\n'), dataset: ds)
    ..restoreFromDataset(ds);
  return PcgenTokenContext(c, ds);
}

List<String> saList(PcgenTokenContext t) =>
    [for (var i = 0; i < t.pcvar('COUNT[SA]').toInt(); i++) t.pcstring('SPECIALABILITY.$i')];

void main() {
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp74_cond_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test('the loader: HD and LEVEL give hidden derivative templates, as Java', () {
    final t = fiendish();
    final hd = t.getSafeListFor(ListKey.getConstant<PCTemplate>('HD_TEMPLATES'));
    expect([for (final x in hd) '${x.getInt(IntegerKey.hdMin)}-${x.getInt(IntegerKey.hdMax)}'],
        ['1-3', '4-7', '8-2147483647']);
    final lv = t.getSafeListFor(ListKey.getConstant<PCTemplate>('LEVEL_TEMPLATES'));
    expect([for (final x in lv) x.getInt(IntegerKey.level)], [3, 5]);
    expect(t.getConditionalTemplates(4, 4).length, 2, reason: 'HD 4-7 and LEVEL 3');
    expect(withTokens(PCTemplate(), ['HD:8:4']).getSafeListFor(ListKey.getConstant<PCTemplate>('HD_TEMPLATES')),
        isEmpty, reason: 'two parts: malformed, dropped as Java fails it');
  });

  test('the loader: REPEATLEVEL gives one derivative per repeat, LEVEL = the count, as Java', () {
    // Java RepeatlevelToken: 3|2|12 at level 3 visits 3, 6, 9, 12 with the
    // count 2, 1, 0 (skipped), 2, and stores the count as LEVEL.
    final t = withTokens(PCTemplate(), ['REPEATLEVEL:3|2|12:3:SAB:Every third']);
    final rep = t.getSafeListFor(ListKey.getConstant<PCTemplate>('REPEATLEVEL_TEMPLATES'));
    expect(rep, hasLength(1));
    final lv = rep.single.getSafeListFor(ListKey.getConstant<PCTemplate>('LEVEL_TEMPLATES'));
    expect([for (final x in lv) x.getInt(IntegerKey.level)], [2, 1, 2]);
  });

  test('level 4: the HD 4-7 and LEVEL 3 SABs count, the others not', () {
    final t = sheet(4);
    final list = saList(t);
    expect(list, containsAll(['Darkness 3/day', 'Darkvision 60 ft.', 'Smite Good 2/day']));
    expect(list, isNot(contains('Smite Good 1/day')));
    expect(list, isNot(contains('Desecrate')));
    expect(t.pcstring('SPECIALLIST'), list.join(', '));
    expect(t.pcstring('TEMPLATE.0.SA'), 'Darkvision 60 ft., Darkness 3/day, Smite Good 2/day',
        reason: 'Java getConditionalTemplates: REPEATLEVEL, then LEVEL, then HD');
    expect(t.pcvar('COUNT[TEMPLATES]'), 1, reason: 'the derivatives are not templates of their own');
  });

  test('level 8: the HD 8+ and LEVEL 5 SABs count', () {
    final list = saList(sheet(8));
    expect(list, containsAll(['Desecrate', 'Smite Good 3/day']));
    expect(list, isNot(contains('Smite Good 2/day')));
  });
}
