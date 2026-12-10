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

// FP-14: ability .MOD lines with CATEGORY= find their target, as Java's
// AbilityLoader.getObjectKeyed and LstObjectFileLoader.performMod do
// (pcgen-java 798dca368e). The .lst files are written to a temp folder.

import 'package:flutter_pcgen/src/core/description.dart' as pd;
import 'dart:io';

import 'package:flutter_pcgen/src/base/logging/pcgen_logging.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/race.dart';
import 'package:flutter_pcgen/src/persistence/lst/ability_category_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/ability_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/load_drop_report.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_test/flutter_test.dart' hide Description;
import 'package:logging/logging.dart';

late Directory tmp;
var fileNo = 0;

/// Loads [lst] (one or more files' text) with a fresh AbilityLoader and
/// returns the abilities, the log records at WARNING or above, and the
/// .MOD drops reported.
Future<({List<Ability> abilities, List<LogRecord> logs, List<String> drops})> load(
    List<String> lst, {List<String> include = const [], List<String> exclude = const []}) async {
  final entries = <CampaignSourceEntry>[];
  for (final text in lst) {
    final f = File('${tmp.path}/f${fileNo++}.lst')..writeAsStringSync(text);
    final e = CampaignSourceEntry(Campaign(), Uri.file(f.path).toString());
    if (include.isNotEmpty) e.getIncludeItems().addAll(include);
    if (exclude.isNotEmpty) e.getExcludeItems().addAll(exclude);
    entries.add(e);
  }
  final logs = <LogRecord>[];
  final drops = <String>[];
  final sub = Logger.root.onRecord.where((r) => r.level >= Level.WARNING).listen(logs.add);
  final before = LoadDropReport.listener;
  LoadDropReport.listener = (kind, detail) { if (kind == '.MOD target not found') drops.add(detail); };
  final ctx = RuntimeLoadContext();
  try {
    await AbilityLoader().loadLstFiles(ctx, entries);
  } finally {
    LoadDropReport.listener = before;
  }
  await Future<void>.delayed(Duration.zero);
  await sub.cancel();
  return (
    abilities: ctx.getReferenceContext().getAllConstructed<Ability>(Ability).toList(),
    logs: logs,
    drops: drops,
  );
}

// FP-158: by the category's key; the built-in FEAT prints as Java's "Feat".
Ability one(List<Ability> all, String key, String category) => all.singleWhere(
    (a) => a.getKeyName() == key && (a.getCDOMCategory() as dynamic).getKeyName() == category);

const twoFighters = 'Fighter\tCATEGORY:Special Ability\tTYPE:FavoredClass\n'
    'Fighter\tCATEGORY:Class\tTYPE:BaseClass\n';

void main() {
  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('fp14_test_');
    // The categories the lines use, as the game mode's category file defines
    // them (FP-50: an ability line with an unknown category is refused, as Java).
    for (final c in ['FEAT', 'Class', 'Special Ability']) {
      AbilityCategory(c);
    }
    // A child category, as Pathfinder's abilitycategories.lst defines one.
    AbilityCategoryLoader().parseLine(
        null, 'ABILITYCATEGORY:Fp14 Combat Feat\tCATEGORY:FEAT\tTYPE:Combat', Uri());
  });
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test('a .MOD on the Class Fighter changes only that one', () async {
    final r = await load([twoFighters, 'CATEGORY=Class|Fighter.MOD\tTYPE:Modded\n']);
    expect(one(r.abilities, 'Fighter', 'Class').isType('Modded'), isTrue);
    expect(one(r.abilities, 'Fighter', 'Special Ability').isType('Modded'), isFalse);
    expect(r.drops, isEmpty);
    expect(r.logs, isEmpty);
  });

  // FP-143: Java DescLst adds each DESC to ListKey.DESCRIPTION, its PREs
  // kept on the entry (judged when shown); a .MOD's DESC is one more entry.
  List<String> descs(dynamic o) => [
        for (final d in (o as dynamic).getSafeListFor(ListKey.getConstant<pd.Description>('DESCRIPTION')) as List)
          (d as pd.Description).getPCCText()
      ];

  test('a .MOD DESC with a PRE is one more DESC entry, with its PRE', () async {
    final r = await load([
      'Master Crafter\tCATEGORY:FEAT\tDESC:You construct things quickly.\n',
      'CATEGORY=FEAT|Master Crafter.MOD\tDESC:Half time with Computers|PREABILITY:1,CATEGORY=Internal,Master Crafter ~ Computers\n'
          'CATEGORY=FEAT|Master Crafter.MOD\tTYPE:Modded\n',
    ]);
    final mc = one(r.abilities, 'Master Crafter', 'FEAT');
    expect(descs(mc), [
      'You construct things quickly.',
      'Half time with Computers|PREABILITY:1,CATEGORY=Internal,Master Crafter ~ Computers',
    ]);
    expect(mc.isType('Modded'), isTrue);
  });

  test('a base line whose only DESC has a PRE keeps the PRE on the entry', () async {
    final r = await load([
      'Blood Sweat\tCATEGORY:Special Ability\tDESC:You sweat blood.|PREVARGTEQ:BloodSweatProgression,2\n',
    ]);
    final a = one(r.abilities, 'Blood Sweat', 'Special Ability');
    expect(descs(a), ['You sweat blood.|PREVARGTEQ:BloodSweatProgression,2']);
  });

  test('a .MOD DESC with a variable and a PRE is the first entry when there was none', () async {
    final r = await load([
      'Master Crafter\tCATEGORY:FEAT\n',
      'CATEGORY=FEAT|Master Crafter.MOD\tDESC:Half time with %1|SkillRank|PREABILITY:1,CATEGORY=Internal,X\n',
    ]);
    final a = one(r.abilities, 'Master Crafter', 'FEAT');
    expect(descs(a), ['Half time with %1|SkillRank|PREABILITY:1,CATEGORY=Internal,X']);
  });

  test('an unknown category logs Java\'s message and finds nothing', () async {
    final r = await load([twoFighters, 'CATEGORY=Nonesuch|Fighter.MOD\tTYPE:Modded\n']);
    expect(r.abilities.where((a) => a.isType('Modded')), isEmpty);
    expect(r.logs.where((l) =>
        l.message == 'Attempt to fetch AbilityCategory: Nonesuch... but it does not exist'), hasLength(1));
  });

  test('a child category finds nothing at .MOD time, as Java (review N1)', () async {
    final r = await load([
      'Power Attack\tCATEGORY:FEAT\tTYPE:Combat\n',
      'CATEGORY=Fp14 Combat Feat|Power Attack.MOD\tTYPE:Modded\n',
    ]);
    expect(one(r.abilities, 'Power Attack', 'FEAT').isType('Modded'), isFalse);
    expect(r.drops, ['CATEGORY=Fp14 Combat Feat|Power Attack']);
    expect(r.logs.where((l) => l.message.contains('.MOD skipped.')), hasLength(1));
  });

  test('an excluded object\'s .MOD is silent (Java performMod, plain key)', () async {
    final f = File('${tmp.path}/race${fileNo++}.lst')
      ..writeAsStringSync('Elf\tTYPE:Humanoid\nDwarf\tTYPE:Humanoid\nElf.MOD\tTYPE:Modded\n');
    final e = CampaignSourceEntry(Campaign(), Uri.file(f.path).toString());
    e.getExcludeItems().add('Elf');
    final logs = <LogRecord>[];
    final sub = Logger.root.onRecord.where((r) => r.level >= Level.WARNING).listen(logs.add);
    final ctx = RuntimeLoadContext();
    await GenericLoader<Race>(() => Race()).loadLstFiles(ctx, [e]);
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();
    expect(logs.where((l) => l.message.contains('.MOD skipped')), isEmpty);
  });

  test('a .MOD on the Special Ability Fighter changes only that one', () async {
    final r = await load([twoFighters, 'CATEGORY=Special Ability|Fighter.MOD\tTYPE:Modded\n']);
    expect(one(r.abilities, 'Fighter', 'Special Ability').isType('Modded'), isTrue);
    expect(one(r.abilities, 'Fighter', 'Class').isType('Modded'), isFalse);
  });

  test('a .MOD in the same file, and keys and categories in another case', () async {
    final r = await load(['$twoFighters'
        'CATEGORY=Special Ability|fighter.MOD\tTYPE:Lower\n'
        'Power Attack\tCATEGORY:FEAT\n'
        'CATEGORY=FEAT|Power Attack.MOD\tTYPE:Errata\n']);
    expect(one(r.abilities, 'Fighter', 'Special Ability').isType('Lower'), isTrue);
    expect(one(r.abilities, 'Power Attack', 'FEAT').isType('Errata'), isTrue);
    expect(r.drops, isEmpty);
  });

  test('a key with no CATEGORY= is refused with Java\'s LST error', () async {
    final r = await load([twoFighters, 'Fighter.MOD\tTYPE:Modded\n']);
    expect(r.abilities.where((a) => a.isType('Modded')), isEmpty);
    expect(r.drops, ['Fighter']);
    final refused = r.logs.where((l) => l.message.startsWith(
        'Attempt to Modify/Copy/Forget an Ability (Fighter) without a CATEGORY='));
    expect(refused, hasLength(1));
    expect(refused.single.level, PCGenLogging.lstErrorLevel);
  });

  test('a missing target is logged with file, line and key, at LST_ERROR', () async {
    final r = await load([twoFighters, '# a comment\nCATEGORY=Class|Wizard.MOD\tTYPE:Modded\n']);
    expect(r.drops, ['CATEGORY=Class|Wizard']);
    final missing = r.logs.where((l) => l.message.contains('not found; .MOD skipped.')).toList();
    expect(missing, hasLength(1));
    expect(missing.single.level, PCGenLogging.lstErrorLevel);
    expect(missing.single.level > Level.WARNING, isTrue);
    expect(missing.single.message,
        matches(RegExp(r'^file:.*/f\d+\.lst \(2\): PObject CATEGORY=Class\|Wizard not found; \.MOD skipped\.$')));
  });

  test('a target in another category is not found', () async {
    final r = await load([twoFighters, 'CATEGORY=FEAT|Fighter.MOD\tTYPE:Modded\n']);
    expect(r.abilities.where((a) => a.isType('Modded')), isEmpty);
    expect(r.drops, ['CATEGORY=FEAT|Fighter']);
  });

  test('no message when the source includes only other items (Java performMod)', () async {
    final r = await load(
        [twoFighters, 'CATEGORY=Class|Wizard.MOD\tTYPE:Modded\n'],
        include: ['Fighter']);
    expect(r.drops, ['CATEGORY=Class|Wizard']); // the drop report still counts it
    expect(r.logs.where((l) => l.message.contains('.MOD skipped')), isEmpty);
  });
}
