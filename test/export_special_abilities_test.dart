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

// FP-74 point 2: the special abilities (SAB) as Java (pcgen-java 798dca368e):
// - SabLst: one SAB token is one special ability, `text|var...|PRE...`; the
//   port used to split it on every `|`;
// - PlayerCharacter.getSpecialAbilityTimesList (COUNT[SA], SPECIALABILITY.n,
//   SPECIALLIST): the text of every qualifying SAB of every object the
//   character has, `%` filled by the variables, '' when they are all 0,
//   sorted, a repeated text once with " (n)";
// - RaceToken RACE.ABILITYLIST: the race's SAB names, joined;
// - ClassToken CLASS.n (the subclass's name when one is taken) and
//   CLASS.n.SALIST: the class's SABs and its level lines' up to its level,
//   the subclass's SUBCLASSLEVEL lines too; one whose values are all 0 left out.
// Before FP-74 these tokens listed the "Special Ability" abilities, CLASS.n
// was '' and RACE.ABILITYLIST was the race's name. A SAB behind a PRE kind
// the port does not judge yet is left out (until FP-65) and counted.
// In memory and a temp folder only: nothing is saved.

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/pc_template.dart';
import 'package:flutter_pcgen/src/core/race.dart';
import 'package:flutter_pcgen/src/core/special_ability.dart';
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

void tokens(CDOMObject obj, List<String> toks) {
  for (final t in toks) {
    GenericLoader<CDOMObject>(() => obj).processToken(RuntimeLoadContext(), obj, entry(''), t);
  }
}

Future<DataSet> load() async {
  final ds = DataSet()..gameModeStr = 'FP74SA';
  final ctx = RuntimeLoadContext();
  final loader = PCClassLoader();
  await loader.loadLstFiles(ctx, [
    entry('CLASS:Monk\tHD:8\tSAB:Flurry\n'
        'SUBCLASS:Monk Junior\tCOST:0\n'
        'SUBCLASSLEVEL:1\tSAB:Junior Trick\n'
        '1\tSAB:Ki Strike %|2\n'
        '2\tSAB:Still Mind %|0\n'
        '5\tSAB:Purity of Body\n'),
  ]);
  loader.loadSubLines(ctx);
  for (final c in ctx.getReferenceContext().getAllConstructed<PCClass>(PCClass)) {
    ds.addClass(c);
  }
  final race = Race()..setName('Kin');
  tokens(race, [
    'SAB:Darkvision %ft.|60',
    'SAB:Low Light|PRERACE:1,Nobody',
    // A PRE kind the port does not judge yet: left out, and counted.
    'SAB:Burrowing|PREVARGT:TotalSpeed_Burrow,0',
    'SAB:Shared Text',
  ]);
  ds.addRace(race);
  final tpl = PCTemplate()..setName('Shadowy');
  tokens(tpl, ['SAB:Shared Text', 'SAB:Zero Value %|0']);
  ds.addTemplate(tpl);
  return ds;
}

late CharacterFacadeImpl last;

Future<PcgenTokenContext> sheet({int monkLevels = 2}) async {
  final ds = await load();
  final c = PCGCharacterIO.read([
    'PCGVERSION:2.0',
    'CHARACTERNAME:SA Test',
    'RACE:Kin',
    'CLASS:Monk|SUBCLASS:Monk Junior|LEVEL:$monkLevels',
    for (var i = 1; i <= monkLevels; i++) 'CLASSABILITIESLEVEL:Monk=$i|HITPOINTS:6',
    'TEMPLATESAPPLIED:[NAME:Shadowy]',
  ].join('\n'), dataset: ds)
    ..restoreFromDataset(ds);
  last = c;
  return PcgenTokenContext(c, ds);
}

void main() {
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp74_sa_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test('SabLst: one special ability per token, its variables and PREs kept with it', () {
    final p = SpecialAbility.parseSab('Sneak Attack +%d6|SneakDice|PRELEVEL:MIN=1');
    expect(p.error, isNull);
    expect(p.sa!.getKeyName(), 'Sneak Attack +%d6|SneakDice');
    expect(p.sa!.getSafeListFor(ListKey.getConstant('PARSED_PREREQ')), hasLength(1));
    final c = SpecialAbility.parseSab('.CLEAR|Fresh');
    expect((c.clear, c.sa!.getKeyName()), (true, 'Fresh'));
    expect(SpecialAbility.parseSab('PRELEVEL:MIN=1').error, isNotNull, reason: 'only a PRE');
    expect(SpecialAbility.parseSab('Text|PRELEVEL:MIN=1|Var').error, isNotNull, reason: 'text after a PRE');
  });

  test('the SA list: every object, variables filled, sorted, repeats counted', () async {
    final t = await sheet();
    // Race: Darkvision 60ft., Shared Text (Low Light fails PRERACE,
    // Burrowing fails its PREVARGT); template: Shared Text, Zero Value (all 0: '');
    // Monk: Flurry, Ki Strike 2, Still Mind (all 0: ''), Junior Trick
    // (subclass level 1); not Purity of Body (level 5). The two '' are one
    // entry " (2)", as Java's.
    final list = [for (var i = 0; i < t.pcvar('COUNT[SA]').toInt(); i++) t.pcstring('SPECIALABILITY.$i')];
    expect(list, [' (2)', 'Darkvision 60ft.', 'Flurry', 'Junior Trick', 'Ki Strike 2', 'Shared Text (2)']);
    expect(t.pcstring('SPECIALABILITY.1.DESCRIPTION'), '');
    expect(t.pcstring('SPECIALLIST'), list.join(', '));
    // FP-65 D2: Burrowing's PREVARGT is judged now (TotalSpeed_Burrow is 0),
    // so it is left out as Java leaves it out, not as a kind not judged.
    expect(list.any((e) => e.startsWith('Burrowing')), isFalse);
  });

  test('RACE.ABILITYLIST, CLASS.n and CLASS.n.SALIST as Java', () async {
    final t = await sheet();
    expect(t.pcstring('RACE'), isNot(''));
    expect(t.pcstring('RACE.ABILITYLIST'), 'Darkvision %ft.|60, Shared Text',
        reason: 'Java writes the names as they are, variables unfilled');
    expect(t.pcstring('CLASS.0'), 'Monk Junior', reason: 'the subclass taken');
    expect(t.pcstring('CLASS.0.SALIST'), 'Flurry, Junior Trick, Ki Strike 2',
        reason: 'Still Mind (all 0) left out');
    final t5 = await sheet(monkLevels: 5);
    expect(t5.pcstring('CLASS.0.SALIST'), 'Flurry, Junior Trick, Ki Strike 2, Purity of Body');
  });

  test('point 7: a Special Ability ability is not an SA row (Java lists SAB texts, not ability keys)', () async {
    // The FP-64 app run showed "Elf ~ Vision", "Dwarf ~ Greed" ... in the
    // sheet's SPECIAL ABILITIES: the old list was the "Special Ability"
    // abilities by key. The joined row under it is the sheet's SPECIALLIST,
    // as in Java's Standard.htm.ftl.
    final ds = await load();
    final c = PCGCharacterIO.read([
      'PCGVERSION:2.0',
      'CHARACTERNAME:SA Test',
      'ABILITY:Special Ability|TYPE:NORMAL|CATEGORY:Special Ability|KEY:Elf ~ Vision|TYPE:RaceTrait',
    ].join('\n'), dataset: ds)
      ..restoreFromDataset(ds);
    final t = PcgenTokenContext(c, ds);
    expect(t.pcvar('COUNT[SA]'), 0);
    expect(t.pcstring('SPECIALABILITY.0'), '');
    expect(t.pcstring('SPECIALLIST'), '');
  });

  test('the subclass is written back as read', () async {
    await sheet();
    expect(PCGCharacterIO.write(last), contains('CLASS:Monk|SUBCLASS:Monk Junior|LEVEL:2'));
  });
}
