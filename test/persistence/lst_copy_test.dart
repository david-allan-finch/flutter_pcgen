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

// FP-15: `.COPY` makes the copy, as Java's LstObjectFileLoader.performCopy
// and getCopy, and RuntimeReferenceContext.performCopy (pcgen-java
// 798dca368e). Also Java's completeObject: an excluded object is forgotten.
// The .lst files are written to a temp folder.

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/loadable.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/persistence/lst/ability_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/load_drop_report.dart';
import 'package:flutter_pcgen/src/persistence/lst/lst_object_file_loader.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';

late Directory tmp;
var fileNo = 0;

typedef Loaded<T> = ({List<T> objects, List<LogRecord> logs, List<String> drops, List<String> made});

/// Loads [lst] (each a file's text) with [loader] and returns the objects
/// constructed, the log records at WARNING or above, the drops and the copies
/// made.
Future<Loaded<T>> load<T extends Object>(LstObjectFileLoader loader, Type type, List<String> lst,
    {List<String> include = const [], List<String> exclude = const []}) async {
  final entries = <CampaignSourceEntry>[];
  for (final text in lst) {
    final f = File('${tmp.path}/f${fileNo++}.lst')..writeAsStringSync(text);
    final e = CampaignSourceEntry(Campaign(), Uri.file(f.path).toString());
    if (include.isNotEmpty) e.getIncludeItems().addAll(include);
    if (exclude.isNotEmpty) e.getExcludeItems().addAll(exclude);
    entries.add(e);
  }
  final logs = <LogRecord>[];
  final drops = <String>[], made = <String>[];
  final sub = Logger.root.onRecord.where((r) => r.level >= Level.WARNING).listen(logs.add);
  final before = LoadDropReport.listener, beforeMade = LoadDropReport.madeListener;
  LoadDropReport.listener = (kind, detail) => drops.add('$kind: $detail');
  LoadDropReport.madeListener = (kind, detail) => made.add('$kind: $detail');
  final ctx = RuntimeLoadContext();
  try {
    await loader.loadLstFiles(ctx, entries);
  } finally {
    LoadDropReport.listener = before;
    LoadDropReport.madeListener = beforeMade;
  }
  await Future<void>.delayed(Duration.zero);
  await sub.cancel();
  final objects = ctx.getReferenceContext().getAllConstructed<Loadable>(type).cast<T>().toSet().toList();
  return (objects: objects, logs: logs, drops: drops, made: made);
}

GenericLoader<Equipment> equipLoader() => GenericLoader<Equipment>(() => Equipment());

T named<T extends Object>(List<T> all, String key) =>
    all.singleWhere((o) => (o as dynamic).getKeyName() == key);

int bonusCount(dynamic o) =>
    ((o.getSafeListFor(ListKey.getConstant<dynamic>('PARSED_BONUS')) as List?) ?? const []).length;

void main() {
  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('fp15_test_');
    // The categories the lines use, as the game mode's category file defines
    // them (FP-50: an ability line with an unknown category is refused, as Java).
    for (final c in ['FEAT', 'Class', 'Special Ability']) {
      AbilityCategory(c);
    }
  });
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test('an equipment copy takes new COST and BONUS; the base keeps its own', () async {
    final r = await load<Equipment>(equipLoader(), Equipment, [
      'Breastplate\tTYPE:Armor.Medium\tCOST:200\tWT:30\tBONUS:COMBAT|AC|6|TYPE=Armor\n'
          'Breastplate.COPY=Breastplate of Command\tCOST:1000\tBONUS:SKILL|Diplomacy|2\n',
    ]);
    final base = named(r.objects, 'Breastplate');
    final copy = named(r.objects, 'Breastplate of Command');
    expect(copy.getDisplayName(), 'Breastplate of Command');
    expect(copy.getString(StringKey.cost), '1000');
    expect(base.getString(StringKey.cost), '200');
    expect(bonusCount(base), 1);
    expect(bonusCount(copy), 2, reason: 'the base bonus plus its own');
    expect(copy.isType('Armor'), isTrue, reason: 'TYPE comes from the base');
    expect(r.made, ['.COPY made: Breastplate']);
    expect(r.logs, isEmpty);
  });

  test('a .COPY with no tokens is a plain copy', () async {
    final r = await load<Equipment>(equipLoader(), Equipment, [
      'Handwraps\tCOST:1\n',
      'Handwraps.COPY=Infested Bandages\n',
    ]);
    expect(named(r.objects, 'Infested Bandages').getString(StringKey.cost), '1');
  });

  test('an ability copy in CATEGORY= form stays in its category', () async {
    final r = await load<Ability>(AbilityLoader(), Ability, [
      'Lay on Hands\tKEY:Paladin ~ Lay on Hands\tCATEGORY:Special Ability\tTYPE:ClassFeature\n'
          'Lay on Hands\tCATEGORY:FEAT\n',
      'CATEGORY=Special Ability|Paladin ~ Lay on Hands.COPY=Agathion ~ Lay on Hands\tTYPE:Racial\n',
    ]);
    final copy = named(r.objects, 'Agathion ~ Lay on Hands');
    expect(copy.getCDOMCategory().toString(), 'Special Ability');
    expect(copy.isType('ClassFeature'), isTrue);
    expect(copy.isType('Racial'), isTrue);
    expect(named(r.objects, 'Paladin ~ Lay on Hands').isType('Racial'), isFalse);
  });

  test('a .MOD on a copy works, because copies are made first', () async {
    final r = await load<Ability>(AbilityLoader(), Ability, [
      'CATEGORY=Special Ability|Agathion ~ Lay on Hands.MOD\tOUTPUTNAME:Lay on Hands\n',
      'Lay on Hands\tKEY:Paladin ~ Lay on Hands\tCATEGORY:Special Ability\n'
          'CATEGORY=Special Ability|Paladin ~ Lay on Hands.COPY=Agathion ~ Lay on Hands\n',
    ]);
    expect(named(r.objects, 'Agathion ~ Lay on Hands').getString(StringKey.outputName), 'Lay on Hands');
    expect(named(r.objects, 'Paladin ~ Lay on Hands').getString(StringKey.outputName), isNull);
    expect(r.drops.where((d) => d.startsWith('.MOD target not found')), isEmpty);
  });

  test('a missing base is logged as Java does', () async {
    final r = await load<Equipment>(equipLoader(), Equipment, ['Nothing.COPY=Something\tCOST:5\n']);
    expect(r.objects, isEmpty);
    expect(r.drops, ['.COPY base not found: Nothing']);
    expect(r.logs.map((l) => l.message), ['PObject Nothing not found; .COPY skipped.']);
    expect(r.made, isEmpty);
  });

  test('an excluded copy is silent and is not made', () async {
    final r = await load<Equipment>(equipLoader(), Equipment, [
      'Handwraps\tCOST:1\nHandwraps.COPY=Infested Bandages\nNothing.COPY=Other\n',
    ], exclude: ['Infested Bandages', 'Other']);
    expect(r.objects.map((o) => o.getKeyName()), ['Handwraps']);
    expect(r.logs, isEmpty, reason: 'the missing base of an excluded copy is not logged');
  });

  test('an excluded object is forgotten, as Java\'s completeObject does', () async {
    final r = await load<Equipment>(equipLoader(), Equipment, [
      'Handwraps\tCOST:1\nDagger\tCOST:2\n',
    ], exclude: ['Dagger']);
    expect(r.objects.map((o) => o.getKeyName()), ['Handwraps']);
  });

  test('an excluded ability\'s CATEGORY= .MOD is still logged, as in Java', () async {
    // Java records an excluded object by its bare key ("Fighter"); the .MOD
    // key is "CATEGORY=Class|Fighter", so Java logs it (moved from FP-14).
    final r = await load<Ability>(AbilityLoader(), Ability, [
      'Fighter\tCATEGORY:Class\n',
      'CATEGORY=Class|Fighter.MOD\tTYPE:Modded\n',
    ], exclude: ['Fighter']);
    expect(r.objects, isEmpty);
    expect(r.logs.where((l) => l.message.contains('PObject CATEGORY=Class|Fighter not found')), hasLength(1));
  });

  test('a file listed in full and again with INCLUDE keeps every object', () async {
    // e.g. arg_spells.lst: in full from the ARG .pcc, and with
    // (INCLUDE:Stone Shield|...) from the ACG .pcc. Java keeps the first
    // object active and forgets only the excluded second one.
    final f = File('${tmp.path}/twice${fileNo++}.lst')
      ..writeAsStringSync('Mudball\tCOST:1\nStone Shield\tCOST:2\nWeb Bolt\tCOST:3\n');
    final full = CampaignSourceEntry(Campaign(), Uri.file(f.path).toString());
    final some = CampaignSourceEntry(Campaign(), Uri.file(f.path).toString())
      ..getIncludeItems().add('Mudball');
    final ctx = RuntimeLoadContext();
    await equipLoader().loadLstFiles(ctx, [full, some]);
    final keys = ctx.getReferenceContext().getAllConstructed<Equipment>(Equipment)
        .map((e) => e.getKeyName()).toSet();
    expect(keys, {'Mudball', 'Stone Shield', 'Web Bolt'});
  });

  test('INCLUDE:CATEGORY=cat,key1,key2 is read as Java reads it', () {
    expect(CampaignSourceEntry.splitInExString('CATEGORY=Special Ability,Domain Power ~ Feed on Fear,Other|CATEGORY=FEAT,Dodge'),
        ['Special Ability,Domain Power ~ Feed on Fear', 'Special Ability,Other', 'FEAT,Dodge']);
    expect(CampaignSourceEntry.splitInExString('Cannon|Katana'), ['Cannon', 'Katana']);
    expect(CampaignSourceEntry.splitInExString('CATEGORY=FEAT,Dodge|Katana'), isNull,
        reason: 'mixed forms are an LST error in Java');
  });

  test('an ability INCLUDE in the CATEGORY= form keeps only those abilities', () async {
    final f = File('${tmp.path}/isg${fileNo++}.lst')..writeAsStringSync(
        'Feed on Fear\tKEY:Domain Power ~ Feed on Fear\tCATEGORY:Special Ability\n'
        'Other Power\tKEY:Domain Power ~ Other\tCATEGORY:Special Ability\n'
        'Feed on Fear\tKEY:Domain Power ~ Feed on Fear\tCATEGORY:FEAT\n');
    final e = CampaignSourceEntry.getNewCSE(Campaign(), Uri.file(f.path).toString(),
        '${Uri.file(f.path)}|(INCLUDE:CATEGORY=Special Ability,Domain Power ~ Feed on Fear)')!;
    final ctx = RuntimeLoadContext();
    await AbilityLoader().loadLstFiles(ctx, [e]);
    final kept = ctx.getReferenceContext().getAllConstructed<Ability>(Ability)
        .map((a) => '${a.getCDOMCategory()},${a.getKeyName()}').toSet();
    expect(kept, {'Special Ability,Domain Power ~ Feed on Fear'});
  });

  test('a copy named like its base\'s name leaves the base for later copies', () async {
    // cr_equip_arms_armor.lst: Breastplate KEY:Breastplate (Base), then
    // Breastplate (Base).COPY=Breastplate, then more copies of the base.
    final r = await load<Equipment>(equipLoader(), Equipment, [
      'Breastplate\tKEY:Breastplate (Base)\tCOST:200\n'
          'Breastplate (Base).COPY=Breastplate\tKEY:Breastplate\n'
          'Breastplate (Base).COPY=Breastplate of Command\tKEY:Breastplate of Command\tCOST:1000\n',
    ]);
    expect(r.drops, isEmpty);
    expect(r.objects.map((e) => e.getKeyName()).toSet(),
        {'Breastplate (Base)', 'Breastplate', 'Breastplate of Command'});
    expect(r.objects, hasLength(3));
  });

  test('the base of a .COPY is found whatever its letter case, as Java', () async {
    // pathfinder_rpg_core: Touch Of Fatigue.COPY=... against Touch of Fatigue.
    final r = await load<Equipment>(equipLoader(), Equipment, [
      'Touch of Fatigue\tCOST:5\n',
      'Touch Of Fatigue.COPY=Wand of Fatigue\tCOST:750\n',
    ]);
    expect(r.drops, isEmpty);
    expect(r.objects.map((e) => e.getKeyName()).toSet(), {'Touch of Fatigue', 'Wand of Fatigue'});
  });
}
