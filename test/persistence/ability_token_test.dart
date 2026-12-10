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

// FP-50 point 2: the ABILITY token keeps every key on the line, as Java's
// plugin.lsttokens.AbilityLst reads it (pcgen-java 798dca368e): items up
// to the first PRExxx, which then applies to all of them. Before FP-50 the
// generic and the class loader kept only the first key of an AUTOMATIC
// token, and nothing of a VIRTUAL or NORMAL one.
// Every key of an AUTOMATIC token is granted, each with the token's PREs
// as its condition (FP-21, judged in DataSet.autoGrantedAbilities); on a class
// level line too, on the level object (FP-39; before, a token with PREs
// kept only its first key there).

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/race.dart';
import 'package:flutter_pcgen/src/persistence/lst/ability_token.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/lst_object_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/p_c_class_loader.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_test/flutter_test.dart';

late Directory tmp;
var fileNo = 0;

Future<RuntimeLoadContext> load(LstObjectFileLoader loader, String text) async {
  final f = File('${tmp.path}/a${fileNo++}.lst')..writeAsStringSync(text);
  final ctx = RuntimeLoadContext();
  await loader.loadLstFiles(ctx, [CampaignSourceEntry(Campaign(), Uri.file(f.path).toString())]);
  return ctx;
}

List<String> list(dynamic o, String key) => (o.getSafeListFor(ListKey.getConstant<String>(key)) as List).cast<String>();

void main() {
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp50_abtok_test_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test('the parts, as Java: items up to the first PRExxx', () {
    final t = parseAbilityToken('Internal|AUTOMATIC|Weapon Prof ~ Martial|Weapon Prof ~ Simple|PREVARGT:X,1|!PRERACE:1,Elf')!;
    expect(t.category, 'Internal');
    expect(t.nature, 'AUTOMATIC');
    expect(t.items, ['Weapon Prof ~ Martial', 'Weapon Prof ~ Simple']);
    expect(t.prereqs, ['PREVARGT:X,1', '!PRERACE:1,Elf']);
    expect(abilityKeysOf(parseAbilityToken('FEAT|VIRTUAL|.CLEAR|%LIST|TYPE=Combat|Dodge')!), ['Dodge']);
    expect(parseAbilityToken('FEAT|AUTOMATIC'), isNull);
    expect(parseAbilityToken('FEAT|AUTOMATIC|PRELEVEL:MIN=1'), isNull, reason: 'Java: only PRExxx');
  });

  test('a race keeps and grants every key of an AUTOMATIC token without prerequisites', () async {
    final ctx = await load(GenericLoader<Race>(() => Race()),
        'Elf\tABILITY:Internal|AUTOMATIC|Weapon Prof ~ Martial|Weapon Prof ~ Simple\n');
    final elf = ctx.getReferenceContext().getConstructed<Race>(Race, 'Elf')!;
    expect(list(elf, 'AUTO_ABILITY_REFS'), ['Internal|Weapon Prof ~ Martial', 'Internal|Weapon Prof ~ Simple']);
    expect(list(elf, 'AUTO_ABILITIES'), ['Weapon Prof ~ Martial', 'Weapon Prof ~ Simple']);
    expect(list(elf, 'AUTO_ABILITY_REF_PRES'), ['Internal|Weapon Prof ~ Martial', 'Internal|Weapon Prof ~ Simple']);
    expect(list(elf, 'ABILITY_TOKEN_ENTRIES'),
        ['Internal|AUTOMATIC|Weapon Prof ~ Martial', 'Internal|AUTOMATIC|Weapon Prof ~ Simple']);
  });

  test('with prerequisites: every key is granted, each with the PREs as its condition (FP-21)', () async {
    final ctx = await load(GenericLoader<Race>(() => Race()),
        'Dwarf\tABILITY:Special Ability|AUTOMATIC|Darkvision|Stonecunning|PRELEVEL:MIN=2\n');
    final dwarf = ctx.getReferenceContext().getConstructed<Race>(Race, 'Dwarf')!;
    expect(list(dwarf, 'AUTO_ABILITY_REFS'), ['Special Ability|Darkvision', 'Special Ability|Stonecunning']);
    expect(list(dwarf, 'AUTO_ABILITY_REF_PRES'),
        ['Special Ability|Darkvision\tPRELEVEL:MIN=2', 'Special Ability|Stonecunning\tPRELEVEL:MIN=2']);
    expect(list(dwarf, 'ABILITY_TOKEN_ENTRIES'), [
      'Special Ability|AUTOMATIC|Darkvision|PRELEVEL:MIN=2',
      'Special Ability|AUTOMATIC|Stonecunning|PRELEVEL:MIN=2',
    ]);
  });

  test('a VIRTUAL token is stored, not granted as automatic', () async {
    final ctx = await load(GenericLoader<Race>(() => Race()), 'Orc\tABILITY:FEAT|VIRTUAL|Toughness|Endurance\n');
    final orc = ctx.getReferenceContext().getConstructed<Race>(Race, 'Orc')!;
    expect(list(orc, 'AUTO_ABILITY_REFS'), isEmpty);
    expect(list(orc, 'ABILITY_TOKEN_ENTRIES'), ['FEAT|VIRTUAL|Toughness', 'FEAT|VIRTUAL|Endurance']);
  });

  test('a class level line grants every key of an AUTOMATIC token', () async {
    final ctx = await load(PCClassLoader(),
        'CLASS:Monk\tHD:8\n1\tABILITY:Special Ability|AUTOMATIC|Flurry of Blows|Unarmed Strike\n');
    final monk = ctx.getReferenceContext().getConstructed<PCClass>(PCClass, 'Monk')!;
    // FP-39: on the level object, as Java's PCClassLevel.
    expect(list(monk.getOriginalClassLevel(1), 'AUTO_ABILITY_REFS'),
        ['Special Ability|Flurry of Blows', 'Special Ability|Unarmed Strike']);
    expect(list(monk, 'LEVEL_ABILITY_TOKEN_ENTRIES'), [
      '1|Special Ability|AUTOMATIC|Flurry of Blows',
      '1|Special Ability|AUTOMATIC|Unarmed Strike',
    ]);
  });

  // FP-39 (FP-65 point 6): every key of a level line's token with PREs, each
  // with the PREs, as on a race. Before, only the first key was kept (in a
  // store nothing read after FP-79, whose walk reads every entry).
  test('a class level line with PREs grants every key, each with the PREs', () async {
    final ctx = await load(PCClassLoader(),
        'CLASS:Ranger\tHD:8\n2\tABILITY:Special Ability|AUTOMATIC|Track|Wild Empathy|PRELEVEL:MIN=3\n');
    final ranger = ctx.getReferenceContext().getConstructed<PCClass>(PCClass, 'Ranger')!;
    expect(list(ranger.getOriginalClassLevel(2), 'AUTO_ABILITY_REF_PRES'), [
      'Special Ability|Track\tPRELEVEL:MIN=3',
      'Special Ability|Wild Empathy\tPRELEVEL:MIN=3',
    ]);
    expect(list(ranger, 'LEVEL_ABILITY_TOKEN_ENTRIES'), hasLength(2));
  });
}
