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

// FP-63 part B: the companion side, as Java's PlayerCharacter.setMaster and
// getMasterPC. A companion read while its master is open (openCharacters,
// Java's Globals.getPCList) gets the companion mods of its MASTER TYPE whose
// FOLLOWER class level is at most the master's level in that class plus the
// ADJUSTMENT, or whose FOLLOWER variable is at most the master's value, and
// whose PREs pass on the companion. Opened alone, it gets none (Java too).
// Two characters open together, from LST text through the real loader;
// the files are written to a temp folder only.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/pc_stat.dart';
import 'package:flutter_pcgen/src/core/skill.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/system/character_manager.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp63b_');
    File lst(String name, List<String> lines) =>
        File(p.join(tmp.path, name))..writeAsStringSync(lines.join('\n'));
    final files = <String, File>{
      'FILE_CLASS': lst('classes.lst', [
        'CLASS:Druid\tHD:8\tTYPE:Base.PC\tBONUS:COMBAT|BASEAB|CL*3/4\tBONUS:SAVE|BASE.Will|CL',
        '1\tDEFINE:CompanionLevel|2',
        'CLASS:Animal\tHD:8\tTYPE:Monster',
      ]),
      'FILE_RACE': lst('races.lst', ['Human\tSIZE:M', 'Wolf\tSIZE:M', 'Cat\tSIZE:T', 'Dog\tSIZE:M\tMONSTERCLASS:Animal:2']),
      'FILE_SKILL': lst('skills.lst', ['Listen\tKEYSTAT:WIS', 'Spot\tKEYSTAT:WIS', 'Hide\tKEYSTAT:DEX', 'Swim\tKEYSTAT:STR']),
      'FILE_COMPANION_MOD': lst('mods.lst', [
        'FOLLOWER:Druid=1\tTYPE:Animal Companion\tBONUS:SKILL|Listen|2',
        'FOLLOWER:Druid=3\tTYPE:Animal Companion\tBONUS:SKILL|Spot|4',
        'FOLLOWER:Druid=6\tTYPE:Animal Companion\tBONUS:SKILL|Hide|8',
        'FOLLOWER:Druid=1\tTYPE:Animal Companion\tPRERACE:1,Cat\tBONUS:SKILL|Swim|16',
        'FOLLOWER:Druid=1\tTYPE:Familiar\tBONUS:SKILL|Swim|32',
        'FOLLOWER:CompanionLevel=2\tTYPE:Mount\tBONUS:SKILL|Hide|64',
        'FOLLOWER:Druid=1\tTYPE:Bonded\tCOPYMASTERBAB:MASTER\tCOPYMASTERCHECK:MASTER+1\tCOPYMASTERHP:max(1,MASTER/2)',
        'FOLLOWER:Druid=1\tTYPE:Bonded\tBONUS:SKILL|Listen|MASTERVAR("CompanionLevel")*10',
        'FOLLOWER:Druid=1\tTYPE:Bonded\tDEFINESTAT:MINVALUE|INT|4+MASTERVAR("CompanionLevel")*5',
        'FOLLOWER:Druid=1\tTYPE:Linked\tUSEMASTERSKILL:YES',
        'FOLLOWER:Druid=1\tTYPE:Grown\tHD:2',
        'FOLLOWER:Druid=3\tTYPE:Grown\tHD:2',
      ]),
    };
    final c = Campaign()..setName('FP63B');
    for (final e in files.entries) {
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, e.value.uri.toString()));
    }
    final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP63BMode');
    await loader.run();
    ds = loader.getDataSetFacade() as DataSet;
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  String write(String name, List<String> lines) {
    final f = File(p.join(tmp.path, 'chars', name))
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(['PCGVERSION:2.0', ...lines].join('\n'));
    return f.path;
  }

  CharacterFacadeImpl read(String path, {List<CharacterFacadeImpl> open = const []}) =>
      PCGCharacterIO.read(File(path).readAsStringSync(), dataset: ds, path: path, openCharacters: open)
        ..rebuildBonuses(ds);

  CharacterFacadeImpl druid(int level, {String name = 'Mara', String file = 'mara.pcg'}) => read(write(file, [
        'CHARACTERNAME:$name',
        'RACE:Human',
        'CLASS:Druid|LEVEL:$level',
        for (var i = 1; i <= level; i++) 'CLASSABILITIESLEVEL:Druid=$i|HITPOINTS:5',
      ]));

  String companion({String race = 'Wolf', String type = 'Animal Companion', String master = 'Mara',
          String file = 'mara.pcg', int adjustment = 0}) =>
      write('pet.pcg', [
        'CHARACTERNAME:Pet',
        'RACE:$race',
        'MASTER:$master|TYPE:$type|HITDICE:0|FILE:$file|ADJUSTMENT:$adjustment',
      ]);

  int bonus(CharacterFacadeImpl c, String skill) => c.getSkillBonus(skill, skill).toInt();

  test('opened with its master open: the mods up to the master level apply', () {
    final m = druid(3);
    final pet = read(companion(), open: [m]);
    expect(pet.masterCharacter, same(m));
    expect([bonus(pet, 'Listen'), bonus(pet, 'Spot'), bonus(pet, 'Hide')], [2, 4, 0]);
  });

  group('FP-134: through CharacterFileIO.load, as the app opens files', () {
    test("the app's open characters are passed (Java Globals.getPCList)", () async {
      final m = druid(3);
      CharacterManager.getCharacters().addElement(m);
      try {
        final pet = await CharacterFileIO.load(companion(), dataset: ds);
        expect(pet!.masterCharacter, same(m));
        expect(bonus(pet, 'Spot'), 4);
      } finally {
        CharacterManager.getCharacters().removeElement(m);
      }
    });

    test('an explicit list; none open: no master (a master opened later changes nothing, as Java)', () async {
      final m = druid(3);
      expect(bonus((await CharacterFileIO.load(companion(), dataset: ds, openCharacters: [m]))!, 'Spot'), 4);
      final alone = await CharacterFileIO.load(companion(), dataset: ds);
      expect(alone!.masterCharacter, isNull);
      expect(bonus(alone, 'Spot'), 0);
    });
  });

  test('opened alone, or with no MASTER line: no mods (Java: no master open)', () {
    expect(bonus(read(companion()), 'Listen'), 0);
    final m = druid(3);
    expect(bonus(read(write('x.pcg', ['CHARACTERNAME:X', 'RACE:Wolf']), open: [m]), 'Listen'), 0);
  });

  test("a mod's PREs are judged on the companion; another list's mods do not apply", () {
    final m = druid(3);
    expect(bonus(read(companion(), open: [m]), 'Swim'), 0);
    expect(bonus(read(companion(race: 'Cat'), open: [m]), 'Swim'), 16);
  });

  test('ADJUSTMENT adds to the master level', () {
    final m = druid(3);
    expect(bonus(read(companion(adjustment: 3), open: [m]), 'Hide'), 8);
    expect(bonus(read(companion(adjustment: -2), open: [m]), 'Spot'), 0);
  });

  test("a FOLLOWER variable: the master's value counts", () {
    final m = druid(1);
    expect(bonus(read(companion(type: 'Mount'), open: [m]), 'Hide'), 64);
  });

  test('the master is found by its file, then by its name; the FILE must exist', () {
    final m = druid(3);
    final other = druid(6, name: 'Mara', file: 'other.pcg');
    expect(read(companion(), open: [other, m]).masterCharacter, same(m), reason: 'by file first');
    expect(read(companion(file: 'missing.pcg'), open: [m]).masterCharacter, isNull);
    final renamed = druid(3, name: 'Someone', file: 'mara2.pcg');
    expect(read(companion(file: 'mara.pcg'), open: [renamed]).masterCharacter, isNull,
        reason: 'neither the file nor the name match');
    final byName = druid(6, name: 'Mara', file: 'mara3.pcg');
    expect(read(companion(file: 'mara.pcg'), open: [byName]).masterCharacter, same(byName));
  });

  group('B2: COPYMASTERBAB, COPYMASTERCHECK, COPYMASTERHP (Java baseAttackBonus, getBaseCheck, hitPoints)', () {
    test("the master's BAB, the higher base check, the master's HP through the formula", () {
      final m = druid(4);
      expect([m.getBABInt(), m.savePart('Will', 'BASE'), m.getMaxHP()], [3, 4, 20], reason: 'the master');
      final pet = read(companion(type: 'Bonded'), open: [m]);
      expect(pet.getBABInt(), 3);
      expect(pet.prereqHooks.baseAttackTotal!(), 3,
          reason: "FP-158: PRETOTALAB reads Java's baseAttackBonus, COPYMASTERBAB included");
      expect(pet.savePart('Will', 'BASE'), 5, reason: 'max(own 0, MASTER+1)');
      expect(pet.getWillSave(), 5);
      expect(pet.getMaxHP(), 10, reason: 'max(1, 20/2)');
    });

    test("the check copy is a max: the companion's own higher base stays", () {
      final m = druid(4);
      final pet = read(write('pet8.pcg', [
        'CHARACTERNAME:Pet',
        'RACE:Wolf',
        'CLASS:Druid|LEVEL:8',
        for (var i = 1; i <= 8; i++) 'CLASSABILITIESLEVEL:Druid=$i|HITPOINTS:1',
        'MASTER:Mara|TYPE:Bonded|HITDICE:0|FILE:mara.pcg|ADJUSTMENT:0',
      ]), open: [m]);
      expect(pet.savePart('Will', 'BASE'), 8);
    });

    test("B3: MASTERVAR reads the open master's variable (Java MasterVarCommand)", () {
      final m = druid(2);
      expect(m.getVariable('CompanionLevel'), 2, reason: 'the master');
      expect(bonus(read(companion(type: 'Bonded'), open: [m]), 'Listen'), 20);
    });

    test("B4: a mod's DEFINESTAT MINVALUE with MASTERVAR (the familiar's INT minimum)", () {
      final m = druid(2);
      final pet = read(companion(type: 'Bonded'), open: [m]);
      final intStat = PCStat()..setName('INT');
      expect(pet.getBaseStatFor(intStat), 14, reason: '4 + 2*5; the base is lower');
      expect(read(companion(type: 'Bonded')).getBaseStatFor(intStat), lessThan(14), reason: 'alone: no mod');
    });

    test("B5: USEMASTERSKILL: the master's total rank where its whole number is higher (Java setMaster)", () {
      final m = read(write('mara.pcg', [
        'CHARACTERNAME:Mara',
        'RACE:Human',
        'CLASS:Druid|LEVEL:1',
        'CLASSABILITIESLEVEL:Druid=1|HITPOINTS:5',
        'SKILL:Spot|OUTPUTORDER:1|CLASSBOUGHT:[CLASS:Druid|RANKS:4.0|COST:1|CLASSSKILL:Y]',
        'SKILL:Listen|OUTPUTORDER:2|CLASSBOUGHT:[CLASS:Druid|RANKS:1.0|COST:1|CLASSSKILL:Y]',
      ]));
      Skill sk(String n) => ds.skills.firstWhere((s) => s.getKeyName() == n);
      String pet(String type) => write('pet.pcg', [
            'CHARACTERNAME:Pet',
            'RACE:Wolf',
            'SKILL:Listen|OUTPUTORDER:1|CLASSBOUGHT:[CLASS:None|RANKS:3.0|COST:1|CLASSSKILL:N]',
            'MASTER:Mara|TYPE:$type|HITDICE:0|FILE:mara.pcg|ADJUSTMENT:0',
          ]);
      final linked = read(pet('Linked'), open: [m]);
      expect(linked.getSkillBaseRank(sk('Spot')), 4, reason: 'only the master has it');
      expect(linked.getSkillBaseRank(sk('Listen')), 3, reason: 'its own is higher');
      expect(linked.getSkillPointsSpent(), read(pet('Linked')).getSkillPointsSpent(),
          reason: 'no class: no points (modRanks with a null class)');
      expect(read(pet('Animal Companion'), open: [m]).getSkillBaseRank(sk('Spot')), 0, reason: 'no USEMASTERSKILL');
      expect(read(pet('Linked')).getSkillBaseRank(sk('Spot')), 0, reason: 'alone');
    });

    group("B6: added HD (Java setMaster: the mods' HD less the MASTER HITDICE, as MONSTERCLASS levels)", () {
      PCClass animal() => ds.classes.firstWhere((c) => c.getKeyName() == 'Animal');
      String dog({int hitDice = 0, String race = 'Dog'}) => write('dog.pcg', [
            'CHARACTERNAME:Rex',
            'RACE:$race',
            'CLASS:Animal|LEVEL:2',
            for (var i = 1; i <= 2; i++) 'CLASSABILITIESLEVEL:Animal=$i|HITPOINTS:4',
            'MASTER:Mara|TYPE:Grown|HITDICE:$hitDice|FILE:mara.pcg|ADJUSTMENT:0',
          ]);
      String masterLine(CharacterFacadeImpl c) => ((c.toJson()['pcgRaw'] as Map)['MASTER'] as List).first as String;

      test('levels added, no hit points, and the MASTER line holds the new total', () {
        final pet = read(dog(), open: [druid(3)]);
        expect(pet.getClassLevel(animal()), 6, reason: '2 + (2 + 2) - 0');
        expect(pet.getMaxHP(), 8, reason: 'the added levels have none (Java without the GUI)');
        expect(masterLine(pet), contains('|HITDICE:4|'));
      });

      test('HITDICE already counts them: nothing added (a reload after a save)', () {
        expect(read(dog(hitDice: 4), open: [druid(3)]).getClassLevel(animal()), 2);
      });

      test('fewer mods than HITDICE: levels taken off', () {
        final pet = read(dog(hitDice: 4), open: [druid(1)]);
        expect(pet.getClassLevel(animal()), 0, reason: '2 - (4 - 2)');
        expect(masterLine(pet), contains('|HITDICE:2|'));
      });

      test('alone, or a race with no MONSTERCLASS: nothing', () {
        expect(read(dog()).getClassLevel(animal()), 2);
        expect(read(dog(race: 'Wolf'), open: [druid(3)]).getClassLevel(animal()), 2);
      });
    });

    test('opened alone: its own numbers', () {
      final pet = read(companion(type: 'Bonded'));
      expect([pet.getBABInt(), pet.savePart('Will', 'BASE'), pet.getMaxHP()], [0, 0, 0]);
    });

    test("a list without COPYMASTER mods keeps the companion's own", () {
      final pet = read(companion(), open: [druid(4)]);
      expect([pet.getBABInt(), pet.savePart('Will', 'BASE')], [0, 0]);
    });
  });

  test('the MASTER line is written back as read', () {
    final pet = read(companion(adjustment: 1), open: [druid(3)]);
    expect(PCGCharacterIO.write(pet), contains('MASTER:Mara|TYPE:Animal Companion|HITDICE:0|FILE:mara.pcg|ADJUSTMENT:1'));
  });
}
