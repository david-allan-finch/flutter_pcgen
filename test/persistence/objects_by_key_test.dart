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

// FP-54: every object type keeps one object per KEY, the first, as Java
// (pcgen-java 798dca368e):
// - AbstractReferenceManufacturer: `active` keeps the first object under a
//   key (letter case ignored, KeyMap); a later one goes to `duplicates`;
//   forgetObject makes the oldest duplicate active.
// - LstObjectFileLoader.storeObject: when a line is complete and another
//   object is active under its key, the new one is forgotten (no SOURCEDATE
//   in the port: FP-50).
// - PCClassLoader.parseClassLine: each CLASS: line is a new class unless it
//   continues the class being read, which is completed first.
// The .lst files are written to a temp folder.

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/base/loadable.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/deity.dart';
import 'package:flutter_pcgen/src/core/domain.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/core/kit.dart';
import 'package:flutter_pcgen/src/core/language.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/pc_template.dart';
import 'package:flutter_pcgen/src/core/race.dart';
import 'package:flutter_pcgen/src/core/skill.dart';
import 'package:flutter_pcgen/src/core/spell/spell.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/kit_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/load_drop_report.dart';
import 'package:flutter_pcgen/src/persistence/lst/lst_object_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/p_c_class_loader.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';

late Directory tmp;
var fileNo = 0;

typedef LstFile = ({String text, List<String> exclude});

LstFile f(String text, {List<String> exclude = const []}) => (text: text, exclude: exclude);

typedef Loaded = ({RuntimeLoadContext ctx, List<String> files, List<String> logs, List<String> made});

/// Loads [files] with [loader]; returns the context, the file names (to tell
/// objects apart by source), the log messages at WARNING or above and the
/// things made.
Future<Loaded> load(LstObjectFileLoader loader, List<LstFile> files) async {
  final entries = <CampaignSourceEntry>[];
  final names = <String>[];
  for (final file in files) {
    final fl = File('${tmp.path}/k${fileNo++}.lst')..writeAsStringSync(file.text);
    names.add(fl.uri.pathSegments.last);
    final e = CampaignSourceEntry(Campaign(), Uri.file(fl.path).toString());
    e.getExcludeItems().addAll(file.exclude);
    entries.add(e);
  }
  final logs = <String>[], made = <String>[];
  final sub = Logger.root.onRecord.where((r) => r.level >= Level.WARNING).listen((r) => logs.add(r.message));
  final beforeMade = LoadDropReport.madeListener;
  LoadDropReport.madeListener = (kind, detail) => made.add('$kind: $detail');
  final ctx = RuntimeLoadContext();
  try {
    await loader.loadLstFiles(ctx, entries);
  } finally {
    LoadDropReport.madeListener = beforeMade;
  }
  await Future<void>.delayed(Duration.zero);
  await sub.cancel();
  return (ctx: ctx, files: names, logs: logs, made: made);
}

String fileOf(Loadable o) => Uri.parse((o as CDOMObject).getSourceURI()!).pathSegments.last;

void main() {
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp54_test_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  group('the registry, as Java\'s reference manufacturer', () {
    test('the first object under a key stays active (case ignored); later ones are duplicates; '
        'forgetting the active one makes the oldest duplicate active', () {
      final ref = RuntimeLoadContext().getReferenceContext();
      final a = Equipment()..setName('Rope');
      final b = Equipment()..setName('ROPE');
      final c = Equipment()..setName('rope');
      ref.register(a);
      ref.register(b);
      ref.register(c);
      expect(ref.getConstructed<Equipment>(Equipment, 'rope'), same(a));
      expect(ref.getAllConstructed<Equipment>(Equipment), [a], reason: 'Java getAllObjects lists active objects only');
      expect(ref.getDuplicates(Equipment, 'Rope'), [b, c]);

      expect(ref.forgetLoadable(c), isTrue, reason: 'a duplicate is removed from the duplicates');
      expect(ref.getDuplicates(Equipment, 'Rope'), [b]);
      expect(ref.forgetLoadable(a), isTrue);
      expect(ref.getConstructed<Equipment>(Equipment, 'Rope'), same(b));
      expect(ref.forgetLoadable(b), isTrue);
      expect(ref.getConstructed<Equipment>(Equipment, 'Rope'), isNull);
      expect(ref.forgetLoadable(b), isFalse);
    });

    test('with three objects under one key, forgetting the active one makes the OLDEST duplicate '
        'active, not the newest (Java forgetObject: duplicates element 0)', () {
      final ref = RuntimeLoadContext().getReferenceContext();
      final first = Equipment()..setName('Rope');
      final second = Equipment()..setName('Rope');
      final third = Equipment()..setName('Rope');
      ref.register(first);
      ref.register(second);
      ref.register(third);
      expect(ref.forgetLoadable(first), isTrue);
      expect(ref.getConstructed<Equipment>(Equipment, 'Rope'), same(second));
      expect(ref.getDuplicates(Equipment, 'Rope'), [third]);
      expect(ref.forgetLoadable(second), isTrue);
      expect(ref.getConstructed<Equipment>(Equipment, 'Rope'), same(third));
      expect(ref.getDuplicates(Equipment, 'Rope'), isEmpty);
    });

    test('moving an object to its KEY leaves its name to the object there before', () {
      final ref = RuntimeLoadContext().getReferenceContext();
      final first = Skill()..setName('Disable Device');
      final second = Skill()..setName('Disable Device');
      ref.register(first);
      ref.register(second); // a duplicate under the name, as Java's importObject
      second.putString(StringKey.keyName, 'Untrained ~ Disable Device');
      ref.reassociateKey(second);
      expect(ref.getConstructed<Skill>(Skill, 'Disable Device'), same(first));
      expect(ref.getConstructed<Skill>(Skill, 'Untrained ~ Disable Device'), same(second));
      expect(ref.getDuplicates(Skill, 'Disable Device'), isEmpty);
    });
  });

  group('every type keeps the first object under a key', () {
    final cases = <String, (LstObjectFileLoader, Type, String)>{
      'skill': (GenericLoader<Skill>(() => Skill()), Skill, 'Climb'),
      'race': (GenericLoader<Race>(() => Race()), Race, 'Elf'),
      'template': (GenericLoader<PCTemplate>(() => PCTemplate()), PCTemplate, 'Half-Dragon'),
      'equipment': (GenericLoader<Equipment>(() => Equipment()), Equipment, 'Longsword'),
      'spell': (GenericLoader<Spell>(() => Spell()), Spell, 'Fireball'),
      'deity': (GenericLoader<Deity>(() => Deity()), Deity, 'Pelor'),
      'domain': (GenericLoader<Domain>(() => Domain()), Domain, 'Fire'),
      'language': (GenericLoader<Language>(() => Language()), Language, 'Elven'),
      'class': (PCClassLoader(), PCClass, 'CLASS:Fighter'),
      'kit': (KitLoader(), Kit, 'STARTPACK:Thug'),
    };
    cases.forEach((what, c) {
      final (loader, type, first) = c;
      test(what, () async {
        final key = first.contains(':') ? first.substring(first.indexOf(':') + 1) : first;
        final lower = first.replaceFirst(key, key.toLowerCase());
        final r = await load(loader, [f('$first\n'), f('$first\n'), f('$lower\n')]);
        final all = r.ctx.getReferenceContext().getAllConstructed<Loadable>(type);
        expect(all, hasLength(1));
        expect(fileOf(all.single), r.files.first, reason: 'Java storeObject: the first stays');
        expect(r.ctx.getReferenceContext().getDuplicates(type, key), isEmpty, reason: 'later ones are forgotten');
        expect(r.made, ['Duplicate key forgotten: $type', 'Duplicate key forgotten: $type']);
        expect(r.logs, isEmpty, reason: 'Java forgets them without a message');
      });
    });
  });

  test('two skills with one display name and different KEYs stay apart; the .MOD finds the first '
      '(cr_skills.lst Disable Device)', () async {
    final r = await load(GenericLoader<Skill>(() => Skill()), [
      f('Disable Device\tKEYSTAT:DEX\n'
          'Disable Device.MOD\tKEYSTAT:INT\n'
          'Disable Device\tKEY:Untrained ~ Disable Device\tKEYSTAT:DEX\n'),
    ]);
    final ref = r.ctx.getReferenceContext();
    expect(ref.getAllConstructed<Skill>(Skill).map((s) => s.getKeyName()),
        unorderedEquals(['Disable Device', 'Untrained ~ Disable Device']));
    expect(r.logs.where((l) => l.contains('not found')), isEmpty);
    expect(r.made, isEmpty);
  });

  test('a .COPY to a key that is taken does not displace the object there (Java storeObject)', () async {
    final r = await load(GenericLoader<Equipment>(() => Equipment()), [
      f('Longsword\nDagger\n'),
      f('Dagger.COPY=Longsword\n'),
    ]);
    final ref = r.ctx.getReferenceContext();
    final longsword = ref.getConstructed<Equipment>(Equipment, 'Longsword')!;
    expect(fileOf(longsword), r.files.first);
    expect(ref.getAllConstructed<Equipment>(Equipment), hasLength(2));
    expect(r.made, ['.COPY made: Dagger', 'Duplicate key forgotten: Equipment']);
  });

  group('class files, as Java parseClassLine', () {
    test('each class of a file is completed: moved to its KEY, and EXCLUDE applies to it', () async {
      final r = await load(PCClassLoader(), [
        f('CLASS:Fighter\tKEY:Fighter (Core)\tHD:10\n1\tBONUS:VAR|X|1\n'
            'CLASS:Rogue\tHD:8\n'
            'CLASS:Wizard\tHD:4\n',
            exclude: ['Rogue']),
      ]);
      final ref = r.ctx.getReferenceContext();
      expect(ref.getAllConstructed<PCClass>(PCClass).map((c) => c.getKeyName()),
          unorderedEquals(['Fighter (Core)', 'Wizard']));
      expect(ref.getConstructed<PCClass>(PCClass, 'Fighter'), isNull, reason: 'moved to its KEY');
    });

    test('a CLASS: line continuing the class being read adds to it; the same class in another file '
        'is a duplicate, not merged', () async {
      final r = await load(PCClassLoader(), [
        f('CLASS:Bard\tHD:6\nCLASS:Bard\tMAXLEVEL:20\n'),
        f('CLASS:Bard\tHD:12\n'),
      ]);
      final bard = r.ctx.getReferenceContext().getAllConstructed<PCClass>(PCClass).single;
      expect(fileOf(bard), r.files.first);
      expect(r.made, ['Duplicate key forgotten: PCClass']);
    });

    test('the class lookup takes CLASS: off the key and ignores case (.MOD)', () async {
      final r = await load(PCClassLoader(), [
        f('CLASS:Bard\tHD:6\n'),
        f('CLASS:bard.MOD\tHD:8\n'),
      ]);
      expect(r.logs.where((l) => l.contains('not found')), isEmpty);
      final loader = PCClassLoader();
      expect(loader.getObjectKeyed(r.ctx, 'CLASS:BARD'), isNotNull);
    });
  });

  test('the kit lookup ignores case, as the other types (FP-18 review N2)', () async {
    final loader = KitLoader();
    final r = await load(loader, [f('STARTPACK:Thug\n')]);
    expect(loader.getObjectKeyed(r.ctx, 'thug'), isNotNull);
  });
}
