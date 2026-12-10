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

// FP-46: abilities are kept apart by category + key, as Java's per-category
// reference manufacturers keep them (pcgen-java 798dca368e: AbilityLoader,
// AbilityCategory.populate/isMember, PCGVer2Parser.parseAbilityLine).
// The .lst files are written to a temp folder; nothing else is touched.

import 'dart:io';

import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/domain.dart';
import 'package:flutter_pcgen/src/core/race.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/ability_category_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/ability_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/load_drop_report.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

late Directory tmp;
var fileNo = 0;

CampaignSourceEntry entry(String text) {
  final f = File('${tmp.path}/f${fileNo++}.lst')..writeAsStringSync(text);
  return CampaignSourceEntry(Campaign(), Uri.file(f.path).toString());
}

/// Loads ability [lst] files into a fresh context; returns the context and a
/// DataSet filled the way SourceFileLoader fills it.
Future<(RuntimeLoadContext, DataSet)> load(List<String> lst) async {
  final ctx = RuntimeLoadContext();
  await AbilityLoader().loadLstFiles(ctx, [for (final t in lst) entry(t)]);
  final ds = DataSet();
  for (final a in ctx.getReferenceContext().getAllConstructed<Ability>(Ability)) {
    ds.addAbilityFlat(a);
  }
  return (ctx, ds);
}

const twoFighters =
    'Fighter\tCATEGORY:Special Ability\tTYPE:FavoredClass\tDESC:favoured\n'
    'Fighter\tCATEGORY:Class\tTYPE:BaseClass\tDESC:the class feature\n';

void main() {
  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('fp46_test_');
    // The game mode's categories, as miscinfo.lst / abilitycategories.lst
    // define them (Pathfinder has both; FEAT is its own parent).
    final l = AbilityCategoryLoader();
    for (final line in [
      'ABILITYCATEGORY:Class\tCATEGORY:Class',
      'ABILITYCATEGORY:Special Ability\tCATEGORY:Special Ability',
      'ABILITYCATEGORY:FEAT\tCATEGORY:FEAT\tPLURAL:Feats',
      'ABILITYCATEGORY:Combat Feat\tCATEGORY:FEAT\tTYPE:Combat\tPLURAL:Combat Feats',
      'ABILITYCATEGORY:Fp46 All Feats\tCATEGORY:FEAT\tTYPE:*',
      'ABILITYCATEGORY:Fp46 Listed\tCATEGORY:FEAT\tABILITYLIST:Alertness',
    ]) {
      l.parseLine(null, line, Uri());
    }
  });
  tearDownAll(() => tmp.deleteSync(recursive: true));

  group('two abilities with one key in two categories', () {
    test('load as two objects, each in its own category', () async {
      final (ctx, ds) = await load([twoFighters]);
      final all = ctx.getReferenceContext().getAllConstructed<Ability>(Ability);
      final fighters = all.where((a) => a.getKeyName() == 'Fighter').toList();
      expect(fighters, hasLength(2));
      expect(fighters.map((a) => a.getCategory()).toSet(), {'Class', 'Special Ability'});
      expect(ds.findAbility('Class', 'Fighter')!.isType('BaseClass'), isTrue);
      expect(ds.findAbility('Special Ability', 'Fighter')!.isType('FavoredClass'), isTrue);
      expect(ds.findAbility('Class', 'Fighter')!.isType('FavoredClass'), isFalse);
    });

    test('are found in the registry by category + key, case ignored', () async {
      final (ctx, _) = await load([twoFighters]);
      final ref = ctx.getReferenceContext();
      final cls = ref.getConstructedAbility(AbilityCategory.get('Class'), 'FIGHTER');
      final sa = ref.getConstructedAbility(AbilityCategory.get('special ability'), 'fighter');
      expect(cls, isNotNull);
      expect(sa, isNotNull);
      expect(identical(cls, sa), isFalse);
      expect(ref.getConstructedAbility(AbilityCategory.get('FEAT'), 'Fighter'), isNull);
    });

    test('a key in another category, or an unknown category, is not found', () async {
      final (_, ds) = await load([twoFighters]);
      expect(ds.findAbility('FEAT', 'Fighter'), isNull);
      expect(ds.findAbility('No Such Category', 'Fighter'), isNull);
    });

    test('a second line with the same category + key: the first is kept (Java storeObject)', () async {
      final drops = <String>[];
      final before = LoadDropReport.madeListener;
      // FP-54: Java forgets it too, so it is counted apart from the drops.
      LoadDropReport.madeListener = (kind, detail) { if (kind == 'Duplicate key forgotten') drops.add(detail); };
      try {
        final (ctx, ds) = await load(['Fighter\tCATEGORY:Class\tTYPE:A\n', 'fighter\tCATEGORY:Class\tTYPE:B\n']);
        final all = ctx.getReferenceContext().getAllConstructed<Ability>(Ability);
        expect(all, hasLength(1));
        expect(ds.findAbility('Class', 'Fighter')!.isType('A'), isTrue);
        expect(ds.findAbility('Class', 'Fighter')!.isType('B'), isFalse);
        expect(drops, ['Ability']);
      } finally {
        LoadDropReport.madeListener = before;
      }
    });

    test('lines with one display name and different KEYs stay apart, each listed once', () async {
      // Before FP-46 every "Poison" line merged into one object, registered
      // again under each KEY.
      final (ctx, ds) = await load([
        'Poison\tKEY:Spider ~ Poison\tCATEGORY:Special Ability\tTYPE:Spider\n'
            'Poison\tKEY:Snake ~ Poison\tCATEGORY:Special Ability\tTYPE:Snake\n'
      ]);
      final all = ctx.getReferenceContext().getAllConstructed<Ability>(Ability);
      expect(all, hasLength(2));
      expect(all.map((a) => a.getKeyName()).toSet(), {'Spider ~ Poison', 'Snake ~ Poison'});
      expect(ds.findAbility('Special Ability', 'Spider ~ Poison')!.isType('Snake'), isFalse);
      expect(ds.findAbility('Special Ability', 'Snake ~ Poison')!.isType('Snake'), isTrue);
      expect(ds.findAbility('Special Ability', 'Poison'), isNull);
    });
  });

  group('child categories draw from their parent, as Java populate does', () {
    const feats = 'Power Attack\tCATEGORY:FEAT\tTYPE:General.Combat\n'
        'Alertness\tCATEGORY:FEAT\tTYPE:General\n'
        'Power Attack\tCATEGORY:Special Ability\tTYPE:Combat\n';

    test('CATEGORY: on ABILITYCATEGORY is the parent, not the display name', () {
      final combat = AbilityCategory.get('Combat Feat')!;
      expect(combat.getParentCategory(), AbilityCategory.get('FEAT'));
      expect(combat.getDisplayName(), 'Combat Feat');
      expect(AbilityCategory.get('FEAT')!.getParentCategory(), AbilityCategory.get('FEAT'));
    });

    test('TYPE picks the parent\'s abilities of that type', () async {
      final (_, ds) = await load([feats]);
      final combat = ds.getAbilitiesByCategoryName('Combat Feat');
      expect(combat.map((a) => '${a.getCategory()}/${a.getKeyName()}'), ['FEAT/Power Attack']);
      expect(ds.findAbility('Combat Feat', 'Power Attack')!.getCategory(), 'FEAT');
      expect(ds.findAbility('Combat Feat', 'Alertness'), isNull);
    });

    test('TYPE:* takes all of the parent, ABILITYLIST the ones it names', () async {
      final (_, ds) = await load([feats]);
      expect(ds.getAbilitiesByCategoryName('Fp46 All Feats').map((a) => a.getKeyName()).toSet(),
          {'Power Attack', 'Alertness'});
      expect(ds.getAbilitiesByCategoryName('Fp46 Listed').map((a) => a.getKeyName()), ['Alertness']);
    });

    test('isMember: the category itself or its parent (Java isMember)', () async {
      final (_, ds) = await load([feats]);
      final pa = ds.findAbility('FEAT', 'Power Attack')!;
      expect(AbilityCategory.get('Combat Feat')!.isMember(pa), isTrue);
      expect(AbilityCategory.get('Special Ability')!.isMember(pa), isFalse);
    });
  });

  group('lookups that carry a category', () {
    test('ABILITY:<category>|AUTOMATIC|<key> grants the one in that category', () async {
      final (_, ds) = await load([twoFighters]);
      final race = Race();
      GenericLoader<Race>(() => Race())
          .processToken(RuntimeLoadContext(), race, entry(''), 'ABILITY:Class|AUTOMATIC|Fighter');
      final granted = ds.autoGrantedAbilities(race);
      expect(granted, hasLength(1));
      expect(granted.single.getCategory(), 'Class');
    });

    test('the port\'s legacy Class Ability bucket finds a key only if it is unique', () async {
      final (_, ds) = await load([twoFighters, 'Bravery\tCATEGORY:Special Ability\n']);
      expect(ds.findAbility(DataSet.legacyClassAbilityBucket, 'Bravery')!.getKeyName(), 'Bravery');
      expect(ds.findAbility(DataSet.legacyClassAbilityBucket, 'Fighter'), isNull,
          reason: 'two Fighters: no "first one found"');
    });

    test('a domain grant goes into its own category; the old Special Ability copy moves', () async {
      final (_, ds) = await load(['Power Attack\tCATEGORY:FEAT\n', twoFighters]);
      final war = Domain()..setName('War');
      final gl = GenericLoader<Domain>(() => Domain());
      for (final t in [
        'ABILITY:FEAT|AUTOMATIC|Power Attack',
        'ABILITY:Special Ability|AUTOMATIC|Fighter',
        'ABILITY:FEAT|AUTOMATIC|Weapon Focus(%LIST)',
      ]) {
        gl.processToken(RuntimeLoadContext(), war, entry(''), t);
      }
      ds.addDomain(war);
      // A file the port saved before FP-46: every domain grant under Special Ability.
      final c = PCGCharacterIO.read('PCGVERSION:2.0\nDOMAIN:War\n'
          'ABILITY:Special Ability|TYPE:NORMAL|CATEGORY:Special Ability|KEY:Power Attack|TYPE:|DESC:\n'
          'ABILITY:Special Ability|TYPE:NORMAL|CATEGORY:Special Ability|KEY:Weapon Focus(%LIST)|TYPE:|DESC:\n',
          dataset: ds);
      final selected = c.toJson()['selectedAbilities'] as Map;
      expect(selected['FEAT'], ['Power Attack']);
      // Unresolved %LIST (the port makes no domain CHOOSE) is not granted, and
      // the old copy is gone.
      expect(selected['Special Ability'], ['Fighter']);
    });

    test('a real Special Ability with the key of a domain grant stays', () async {
      final (_, ds) = await load([
        'Power Attack\tCATEGORY:FEAT\n',
        'Power Attack\tCATEGORY:Special Ability\n',
      ]);
      final war = Domain()..setName('War');
      GenericLoader<Domain>(() => Domain())
          .processToken(RuntimeLoadContext(), war, entry(''), 'ABILITY:FEAT|AUTOMATIC|Power Attack');
      ds.addDomain(war);
      final c = PCGCharacterIO.read('PCGVERSION:2.0\nDOMAIN:War\n'
          'ABILITY:Special Ability|TYPE:NORMAL|CATEGORY:Special Ability|KEY:Power Attack|TYPE:|DESC:\n',
          dataset: ds);
      final selected = c.toJson()['selectedAbilities'] as Map;
      expect(selected['FEAT'], ['Power Attack']);
      expect(selected['Special Ability'], ['Power Attack']);
    });

    test('the output sheet finds a selected ability in its own category', () async {
      // The Special Ability is loaded first, so "any category" would find it.
      final (_, ds) = await load([
        'Eschew Materials\tCATEGORY:Special Ability\tDESC:A sorcerer gains it.\n'
            'Eschew Materials\tCATEGORY:FEAT\tDESC:No material components.\n',
      ]);
      final c = PCGCharacterIO.read('PCGVERSION:2.0\n'
          'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Eschew Materials|TYPE:General|DESC:\n'
          'ABILITY:Special Ability|TYPE:NORMAL|CATEGORY:Special Ability|KEY:Eschew Materials|TYPE:|DESC:\n',
          dataset: ds);
      final ctx = PcgenTokenContext(c, ds);
      expect(ctx.pcstring('FEAT.0.DESC'), 'No material components.');
      expect(ctx.pcstring('ABILITYALL.Special Ability.0.DESC'), 'A sorcerer gains it.');
    });
  });

  group('a PCG with each Fighter', () {
    const pcg = 'PCGVERSION:2.0\n'
        'ABILITY:Special Ability|TYPE:NORMAL|CATEGORY:Special Ability|KEY:Fighter|TYPE:FavoredClass|DESC:\n'
        'ABILITY:Class|TYPE:NORMAL|CATEGORY:Class|KEY:Fighter|TYPE:BaseClass|DESC:\n';

    test('reads back to the right ability in each category', () async {
      final (_, ds) = await load([twoFighters]);
      final c = PCGCharacterIO.read(pcg);
      final selected = c.toJson()['selectedAbilities'] as Map;
      expect(selected['Class'], ['Fighter']);
      expect(selected['Special Ability'], ['Fighter']);
      expect(ds.findSelectedAbility('Class', 'Fighter')!.isType('BaseClass'), isTrue);
      expect(ds.findSelectedAbility('Special Ability', 'Fighter')!.isType('FavoredClass'), isTrue);
    });

    test('is saved with both lines, each in its category', () async {
      final (_, ds) = await load([twoFighters]);
      final before = loadedDataSet.value;
      try {
        loadedDataSet.value = ds;
        final c = PCGCharacterIO.read(pcg);
        final lines = CharacterFileIO.saveText(c).split('\n')
            .where((l) => l.startsWith('ABILITY:')).toList();
        expect(lines.where((l) => l.startsWith('ABILITY:Class|') && l.contains('|CATEGORY:Class|KEY:Fighter|')),
            hasLength(1));
        expect(lines.where((l) => l.startsWith('ABILITY:Special Ability|') &&
            l.contains('|CATEGORY:Special Ability|KEY:Fighter|')), hasLength(1));
      } finally {
        loadedDataSet.value = before;
      }
    });
  });
}
