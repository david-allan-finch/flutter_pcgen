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

// FP-18: the kit loader reads STARTPACK, REGION and kit task lines as Java's
// KitLoader and the plugin.lsttokens.kit parsers do (pcgen-java 798dca368e).
// The .lst files are written to a temp folder.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/kit_apply.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/kit.dart';
import 'package:flutter_pcgen/src/core/kitdata/kit_task_data.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/kit_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/load_drop_report.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_pcgen/src/util/enumeration/visibility.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';

late Directory tmp;
var fileNo = 0;

typedef Loaded = ({Map<String, Kit> kits, List<String> logs, List<String> drops});

Future<Loaded> load(String text) async {
  final f = File('${tmp.path}/k${fileNo++}.lst')..writeAsStringSync(text);
  final logs = <String>[], drops = <String>[];
  final sub = Logger.root.onRecord.where((r) => r.level >= Level.WARNING).listen((r) => logs.add(r.message));
  final before = LoadDropReport.listener;
  LoadDropReport.listener = (kind, detail) => drops.add('$kind: $detail');
  final ctx = RuntimeLoadContext();
  try {
    await KitLoader().loadLstFiles(ctx, [CampaignSourceEntry(Campaign(), Uri.file(f.path).toString())]);
  } finally {
    LoadDropReport.listener = before;
  }
  await Future<void>.delayed(Duration.zero);
  await sub.cancel();
  final kits = {for (final k in ctx.getReferenceContext().getAllConstructed<Kit>(Kit)) k.getKeyName(): k};
  return (kits: kits, logs: logs, drops: drops);
}

List<T> tasks<T>(Kit k) => k.getKitTasks().whereType<T>().toList();

void main() {
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp18_test_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test('a STARTPACK with SKILL/RANK, ABILITY, GEAR (QTY, SIZE), FUNDS and CLASS lines is read into the kit', () async {
    final r = await load('STARTPACK:Fighter Kit\tTYPE:StartingKit\tVISIBLE:QUALIFY\tEQUIPBUY:0|PRECLASS:1,Fighter=1'
        '\tAPPLY:PERMANENT\tTOTALCOST:50\n'
        'SKILL:Climb|TYPE=Strength\tRANK:4\tFREE:YES\n'
        'ABILITY:CATEGORY=FEAT|Power Attack|Cleave\tFREE:NO\n'
        'GEAR:Longsword\tQTY:2\tSIZE:PC\tLOCATION:Equipped\tEQMOD:MWORKW|PLUS1W\n'
        'GEAR:Arrows (20)\tSIZE:M\tOPTION:1,10\t!PRERACE:1,Elf\n'
        'FUNDS:gp\tQTY:900\n'
        'CLASS:Wizard\tLEVEL:1\tSUBCLASS:Necromancer\n'
        'STARTPACK:Second Kit\tVISIBLE:NO\n'
        'FUNDS:sp\tQTY:5\n');
    expect(r.kits.keys, unorderedEquals(['Fighter Kit', 'Second Kit']));
    final kit = r.kits['Fighter Kit']!;
    expect(kit.getSafeListFor<String>(ListKey.getConstant<String>('TYPE')), contains('StartingKit'));
    expect(kit.visibility, Visibility.qualify);
    expect(kit.applyMode, KitApply.permanent);
    expect(kit.equipBuy!.formula.toString(), '0');
    expect(kit.equipBuy!.prereqs.single.type, 'PRECLASS');
    expect(kit.totalCost!.formula.toString(), '50');

    final skill = tasks<KitSkillData>(kit).single;
    expect(skill.skillList.map((s) => s.getLSTformat()), ['Climb', 'TYPE=Strength']);
    expect(skill.rank, 4.0);
    expect(skill.isFree(), isTrue);

    final abil = tasks<KitAbilitiesData>(kit).single;
    expect(abil.catRef!.getLSTformat(), 'FEAT');
    expect(abil.abilities.map((a) => a.getLSTformat()), ['Power Attack', 'Cleave']);
    expect(abil.isFree(), isFalse);

    final gear = tasks<KitGearData>(kit);
    expect(gear.length, 2);
    expect(gear[0].equip!.getLSTformat(), 'Longsword');
    expect(gear[0].quantity.toString(), '2');
    expect(gear[0].sizeToPC, isTrue);
    expect(gear[0].theLocationStr, 'Equipped');
    expect(gear[0].mods!.single.eqMod.getLSTformat(), 'MWORKW');
    expect(gear[1].size!.getLSTformat(), 'M');
    expect(gear[1].isOptional(), isTrue);
    expect(gear[1].prereqs.single.negated, isTrue);

    final funds = tasks<KitFundsData>(kit).single;
    expect((funds.name, funds.quantity.toString()), ('gp', '900'));

    final cls = tasks<KitClassData>(kit).single;
    expect(cls.pcClass!.getLSTformat(), 'Wizard');
    expect(cls.levelFormula.toString(), '1');
    expect(cls.subClass!.getLSTformat(), 'Necromancer');

    expect(r.kits['Second Kit']!.visibility, Visibility.hidden);
    expect(tasks<KitFundsData>(r.kits['Second Kit']!).single.name, 'sp');
    expect(r.drops, isEmpty);
    expect(r.logs, isEmpty);
  });

  test('an unknown token is reported (drop report), and the rest of the line is kept', () async {
    final r = await load('STARTPACK:K\n'
        'SKILL:Climb\tRANK:1\tWOBBLE:3\n'
        'FROB:x\n');
    expect(r.drops, containsAll(['KIT token: WOBBLE', 'KIT line: FROB']));
    expect(tasks<KitSkillData>(r.kits['K']!).single.rank, 1.0);
    expect(r.logs.where((l) => l.contains('Unsure what to do with line with prefix: FROB')), hasLength(1));
  });

  test('a bad value logs Java\'s message; a line whose first token fails is not added', () async {
    final r = await load('STARTPACK:K\tAPPLY:SOMETIMES\n'
        'SKILL:Climb\tRANK:-1\n'
        'ABILITY:Power Attack\n'
        'FEAT:Dodge\n');
    final kit = r.kits['K']!;
    expect(kit.applyMode, isNull);
    expect(tasks<KitSkillData>(kit).single.rank, isNull);
    expect(tasks<KitAbilitiesData>(kit), isEmpty, reason: 'ABILITY without CATEGORY= and FEAT (no FEAT token in Java)');
    expect(r.logs.any((l) => l.contains('APPLY encountered unexpected application type: SOMETIMES')), isTrue);
    expect(r.logs.any((l) => l.contains('RANK must be a positive number: -1')), isTrue);
    expect(r.logs.any((l) => l.contains('No pipe found.  ABILITY token in a Kit requires')), isTrue);
    expect(r.drops, containsAll(['KIT line not parsed: ABILITY', 'KIT token: FEAT', 'KIT line not parsed: FEAT']));
  });

  test('TABLE VALUES are gear entries with ranges, as eqmod tables in the data', () async {
    final r = await load('STARTPACK:T\n'
        'TABLE:Special Ability (B)\tVALUES:EQMOD:ARW_CAT|1,20|LOOKUP:Special Ability (B),roll("1d100")|21,40'
        '|[EQMOD:BLIND][QTY:2]|41\n');
    final table = tasks<KitTableData>(r.kits['T']!).single;
    expect(table.tableName, 'Special Ability (B)');
    final entries = table.list;
    expect(entries.length, 3);
    expect(entries[0].gear.mods!.single.eqMod.getLSTformat(), 'ARW_CAT');
    expect(entries[1].gear.lookupList!.single.name, 'Special Ability (B)');
    expect(entries[1].gear.lookupList!.single.formula.toString(), 'roll("1d100")');
    expect(entries[2].gear.quantity.toString(), '2');
    expect(r.logs, isEmpty);
  });

  test('a REGION gives the following kits a PREREGION; REGION:None clears it', () async {
    final r = await load('REGION:Sword Coast\n'
        'STARTPACK:A\n'
        'REGION:None\n'
        'STARTPACK:B\n');
    List<String> pres(String k) => r.kits[k]!
        .getSafeListFor<dynamic>(ListKey.getConstant<dynamic>('PARSED_PREREQ'))
        .map((p) => '${p.type}:${p.raw}')
        .toList();
    expect(pres('A'), ['PREREGION:Sword Coast']);
    expect(pres('B'), isEmpty);
  });

  test('a kit line before any STARTPACK is ignored and reported', () async {
    final r = await load('SKILL:Climb\tRANK:1\nSTARTPACK:K\n');
    expect(tasks<KitSkillData>(r.kits['K']!), isEmpty);
    expect(r.drops, contains('KIT line before STARTPACK: SKILL'));
  });
}
