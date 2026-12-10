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

// FP-17 and FP-38: the class loader reads SUBCLASS:, SUBCLASSLEVEL:,
// SUBSTITUTIONCLASS:, SUBSTITUTIONLEVEL: and N:REPEATLEVEL:M lines as Java's
// PCClassLoader does (pcgen-java 798dca368e), instead of taking their first
// field as a class name. The .lst files are written to a temp folder.

import 'package:flutter_pcgen/src/core/qualified_domain.dart';
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/sub_class.dart';
import 'package:flutter_pcgen/src/core/substitution_class.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/p_c_class_loader.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';

late Directory tmp;
var fileNo = 0;

typedef Loaded = ({Map<String, PCClass> classes, List<String> logs});

/// Loads [text] as a class file, then runs loadSubLines as SourceFileLoader
/// does after every file type.
Future<Loaded> load(String text) async {
  final f = File('${tmp.path}/c${fileNo++}.lst')..writeAsStringSync(text);
  final logs = <String>[];
  final sub = Logger.root.onRecord.where((r) => r.level >= Level.WARNING).listen((r) => logs.add(r.message));
  final ctx = RuntimeLoadContext();
  final loader = PCClassLoader();
  await loader.loadLstFiles(ctx, [CampaignSourceEntry(Campaign(), Uri.file(f.path).toString())]);
  loader.loadSubLines(ctx);
  await Future<void>.delayed(Duration.zero);
  await sub.cancel();
  final classes = {
    for (final c in ctx.getReferenceContext().getAllConstructed<PCClass>(PCClass)) c.getKeyName(): c,
  };
  return (classes: classes, logs: logs);
}

List<SubClass> subClasses(PCClass c) => c.getSafeListFor<SubClass>(ListKey.getConstant<SubClass>('SUB_CLASS'));
List<SubstitutionClass> substClasses(PCClass c) =>
    c.getSafeListFor<SubstitutionClass>(ListKey.getConstant<SubstitutionClass>('SUBSTITUTION_CLASS'));

List<String> list(dynamic o, String key) =>
    (o.getSafeListFor(ListKey.getConstant<String>(key)) as List).cast<String>();

void main() {
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp17_test_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test('SUBCLASS and SUBCLASSLEVEL lines belong to the Wizard, which keeps its CAST lines', () async {
    // As cr_classes.lst: CLASS lines, SUBCLASS/SUBCLASSLEVEL pairs, then the
    // level lines.
    final r = await load('CLASS:Wizard\tHD:6\tMAXLEVEL:20\n'
        'CLASS:Wizard\tSPELLSTAT:INT\n'
        'SUBCLASS:Abjurer\t\tCOST:0\tCHOICE:SCHOOL|Abjuration\n'
        'SUBCLASSLEVEL:1\tABILITY:Wizard Class Feature|AUTOMATIC|Abjuration School\n'
        'SUBCLASS:Conjurer\t\tCOST:0\tCHOICE:SCHOOL|Conjuration\n'
        'SUBCLASSLEVEL:1\tCAST:0,2\n'
        '1\tCAST:0,1\tKNOWN:4,2\n'
        '2\tCAST:0,2\tKNOWN:5,3\n');
    expect(r.classes.keys, ['Wizard']);
    final wizard = r.classes['Wizard']!;
    expect(wizard.hasSpells, isTrue);
    expect(wizard.getCastSlotsAt(1), [0, 1]);
    expect(wizard.getCastSlotsAt(2), [0, 2]);
    expect(list(wizard.getOriginalClassLevel(1), 'AUTO_ABILITIES'), isEmpty);
    final subs = subClasses(wizard);
    expect(subs.map((s) => s.getKeyName()), ['Abjurer', 'Conjurer']);
    // loadSubLines: each subclass has the Wizard's levels, then its own lines.
    final abjurer = subs[0], conjurer = subs[1];
    expect(abjurer.getCastSlotsAt(2), [0, 2]);
    expect(list(abjurer.getOriginalClassLevel(1), 'AUTO_ABILITIES'), ['Abjuration School']); // FP-39: on the level
    expect(conjurer.getCastSlotsAt(1), [0, 2], reason: 'its SUBCLASSLEVEL:1 CAST replaces the Wizard\'s');
    expect(wizard.getCastSlotsAt(1), [0, 1], reason: 'the Wizard keeps its own');
    expect(r.logs, isEmpty);
  });

  test('SUBSTITUTIONCLASS and SUBSTITUTIONLEVEL lines likewise', () async {
    final r = await load('CLASS:Fighter\tHD:10\n'
        'SUBSTITUTIONCLASS:Dwarven Fighter\tPRERACE:1,Dwarf\n'
        'SUBSTITUTIONLEVEL:1\tCAST:9\n'
        '1\tKNOWN:1\n');
    expect(r.classes.keys, ['Fighter']);
    final fighter = r.classes['Fighter']!;
    final subst = substClasses(fighter);
    expect(subst.map((s) => s.getKeyName()), ['Dwarven Fighter']);
    expect(subst.single.getCastSlotsAt(1), [9]);
    expect(subst.single.getKnownSlotsAt(1), isEmpty, reason: 'a substitution class does not copy the levels');
    expect(fighter.getCastSlotsAt(1), isEmpty);
  });

  test('a SUBCLASS line before any CLASS line is logged and ignored', () async {
    final r = await load('SUBCLASS:Abjurer\tCOST:0\nSUBSTITUTIONCLASS:Odd\tCOST:0\nCLASS:Wizard\tHD:6\n');
    expect(r.classes.keys, ['Wizard']);
    expect(subClasses(r.classes['Wizard']!), isEmpty);
    expect(r.logs, [
      'Ignoring line: SUBCLASS:Abjurer\tCOST:0 as SUBCLASS* type line appeared before CLASS: line',
      'Ignoring line: SUBSTITUTIONCLASS:Odd\tCOST:0 as SUBSTITUTIONCLASS* type line appeared before CLASS: line',
    ]);
  });

  test('N:REPEATLEVEL:M applies every M levels up to MAXLEVEL, and makes no class', () async {
    final r = await load('CLASS:Cleric\tMAXLEVEL:10\n'
        '1:REPEATLEVEL:3\tCAST:1\n');
    expect(r.classes.keys, ['Cleric']);
    final cleric = r.classes['Cleric']!;
    expect([for (var l = 1; l <= 12; l++) if (cleric.getCastSlotsAt(l).isNotEmpty) l], [1, 4, 7, 10]);
  });

  test('REPEATLEVEL without a level limit goes to level 100 (MAXLEVEL:NOLIMIT)', () async {
    final r = await load('CLASS:Monk\tMAXLEVEL:NOLIMIT\n'
        '2:REPEATLEVEL:49\tCAST:1\n');
    final monk = r.classes['Monk']!;
    expect(monk.definedCastLevels, [2, 51, 100]);
    expect(monk.hasMaxLevel(), isFalse);
  });

  test('REPEATLEVEL with SKIP= and MAX= as Java', () async {
    // 1|SKIP=2|MAX=6: two levels on, one off, from level 1, up to 6.
    final r = await load('CLASS:Ranger\tMAXLEVEL:20\n'
        '1:REPEATLEVEL:1|SKIP=2|MAX=6\tCAST:1\n'
        '3:REPEATLEVEL:5|MAX=13\tKNOWN:2\n');
    final ranger = r.classes['Ranger']!;
    expect(ranger.definedCastLevels, [1, 2, 4, 5]);
    expect([for (var l = 1; l <= 20; l++) if (ranger.getKnownSlotsAt(l).isNotEmpty) l], [3, 8, 13]);
  });

  test('a SUBCLASSLEVEL line with REPEATLEVEL repeats on the subclass only', () async {
    final r = await load('CLASS:Wizard\tMAXLEVEL:6\n'
        'SUBCLASS:Abjurer\tCOST:0\n'
        'SUBCLASSLEVEL:1:REPEATLEVEL:2\tCAST:7\n'
        '1\tCAST:0,1\n');
    final wizard = r.classes['Wizard']!;
    final abjurer = subClasses(wizard).single;
    // Java reads the level limit of the class being parsed, here the
    // subclass, which has no MAXLEVEL of its own: so up to level 100.
    expect(abjurer.definedCastLevels, [for (var l = 1; l <= 99; l += 2) l]);
    expect(abjurer.getCastSlotsAt(1), [7]);
    expect(wizard.definedCastLevels, [1]);
  });

  test('a level 0 line is a class line, as Java (DOMAIN kept, no CAST level 0)', () async {
    // ism_classes.lst: 0<tab>DOMAIN:Exploration Subdomain|PREABILITY:...
    final r = await load('CLASS:Pilgrim\tHD:8\n'
        '0\tDOMAIN:Exploration Subdomain|PREABILITY:1,CATEGORY=Special Ability,X\n');
    final pilgrim = r.classes['Pilgrim']!;
    expect(r.classes.keys, ['Pilgrim']);
    // FP-146: a QualifiedDomain on the class line (level 0) with its PRE.
    expect([for (final d in pilgrim.getSafeListFor(classDomainsKey)) '${d.level}:${d.text}'],
        ['0:Exploration Subdomain|PREABILITY:1,CATEGORY=Special Ability,X']);
    expect(r.logs, isEmpty);
  });
}
