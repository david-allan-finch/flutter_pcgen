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

// FP-74 points 3 and 6: the sheet's templates as Java's TemplateToken
// (pcgen-java 798dca368e):
// - TEMPLATE.n.<STAT>MOD: the template's own BONUS:STAT to that stat
//   (BonusCalc.getStatMod); CR, SR; SA: its SAB texts; DR: the character's;
//   FEAT and any other field (BONUSLIST): '' (FP-70 left them all '');
// - the list holds the templates granted by what the character has (Java
//   TemplateFacet: TEMPLATE: on its race, classes, abilities, templates),
//   not only the PCG's applied ones;
// - TemplateLst: TEMPLATE:CHOOSE:a|b is a choice, nothing granted (the
//   port granted every choice after the first).
// In memory and a temp folder only: nothing is saved.

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/pc_stat.dart';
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

CampaignSourceEntry entry(String text) {
  final f = File('${tmp.path}/f${fileNo++}.lst')..writeAsStringSync(text);
  return CampaignSourceEntry(Campaign(), Uri.file(f.path).toString());
}

void tokens(CDOMObject obj, List<String> toks) {
  for (final t in toks) {
    GenericLoader<CDOMObject>(() => obj).processToken(RuntimeLoadContext(), obj, entry(''), t);
  }
}

PCTemplate template(String name, List<String> toks) => PCTemplate()..setName(name)..let((t) => tokens(t, toks));

extension<T> on T {
  T let(void Function(T) f) {
    f(this);
    return this;
  }
}

DataSet dataset() {
  final ds = DataSet()..gameModeStr = 'FP74TPL';
  for (final s in ['STR', 'DEX', 'CON', 'INT', 'WIS', 'CHA']) {
    ds.addStat(PCStat()..setName(s));
  }
  final race = Race()..setName('Kin');
  tokens(race, ['TEMPLATE:Base Kind|Gone.REMOVE']);
  ds.addRace(race);
  ds.addTemplate(template('Hulking', [
    'BONUS:STAT|STR|4',
    'BONUS:STAT|STR,CON|2',
    'BONUS:STAT|DEX|-2',
    'SR:12',
    'SAB:Hulking Charge',
    'TEMPLATE:CHOOSE:Choice A|Choice B',
  ]));
  ds.addTemplate(template('Base Kind', ['VISIBLE:YES', 'TEMPLATE:Inner Kind']));
  ds.addTemplate(template('Inner Kind', []));
  ds.addTemplate(template('Hidden Kind', ['VISIBLE:NO']));
  ds.addTemplate(template('Choice A', []));
  ds.addTemplate(template('Choice B', []));
  ds.addTemplate(template('Gone', []));
  return ds;
}

PcgenTokenContext sheet() {
  final ds = dataset();
  final c = PCGCharacterIO.read([
    'PCGVERSION:2.0',
    'CHARACTERNAME:Template Test',
    'RACE:Kin',
    'TEMPLATESAPPLIED:[NAME:Hulking]',
  ].join('\n'), dataset: ds)
    ..restoreFromDataset(ds);
  return PcgenTokenContext(c, ds);
}

void main() {
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp74_tpl_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test('TemplateLst: CHOOSE is a choice, .REMOVE a removal; plain names are granted', () {
    final t = template('T', ['TEMPLATE:CHOOSE:Choice A|Choice B', 'TEMPLATE:One|Two.REMOVE|%LIST']);
    expect(t.getSafeListFor(ListKey.getConstant<String>('AUTO_TEMPLATES')), ['One']);
    expect(t.getSafeListFor(ListKey.getConstant<String>('TEMPLATE_CHOICES')), ['CHOOSE:Choice A|Choice B']);
    expect(t.getSafeListFor(ListKey.getConstant<String>('REMOVE_TEMPLATES')), ['Two']);
  });

  test('the list: applied and granted templates (the race, and what they grant), by key', () {
    final t = sheet();
    expect(t.pcvar('COUNT[TEMPLATES]'), 3);
    expect([for (var i = 0; i < 3; i++) t.pcstring('TEMPLATE.$i.NAME')], ['Base Kind', 'Hulking', 'Inner Kind'],
        reason: 'not the choices Choice A / Choice B, nor Gone');
  });

  test('the fields as Java: stat mods, CR, SR, SA; FEAT and BONUSLIST empty', () {
    final t = sheet();
    expect(t.pcstring('TEMPLATE.1.STRMOD'), '6');
    expect(t.pcstring('TEMPLATE.1.CONMOD'), '2');
    expect(t.pcstring('TEMPLATE.1.DEXMOD'), '-2');
    expect(t.pcstring('TEMPLATE.1.WISMOD'), '0');
    expect(t.pcstring('TEMPLATE.1.CR'), '0');
    expect(t.pcstring('TEMPLATE.1.SR'), '12');
    expect(t.pcstring('TEMPLATE.1.SA'), 'Hulking Charge');
    expect(t.pcstring('TEMPLATE.1.FEAT'), '');
    expect(t.pcstring('TEMPLATE.1.BONUSLIST'), '');
    expect(t.pcstring('TEMPLATE.0.SR'), '0');
  });
}
