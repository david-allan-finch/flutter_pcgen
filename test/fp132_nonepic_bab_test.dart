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

// FP-132: classlevel("APPLIEDAS=NONEPIC") in a class's BAB counts the
// class's levels among the character's first MAXNONEPICLEVEL + 1 levels, in
// the order they were taken (Java ClassLevelCommand: BEFORELEVEL = max + 1,
// PlayerCharacter.getLevelBefore). A Sorcerer 19 / Rogue 4 who took the
// Rogue levels early has 16 non-epic Sorcerer levels: BAB 8 + 3 = 11, not
// 9 + 3. The saves the same; the epic saves come from the 35e check
// lines' `max(((TL-HD)-20)/2,0)`, with Java's HD the monster levels only
// (FP-132 R1; here on the race line). A game mode without MAXNONEPICLEVEL
// has no limit. In memory and a temp folder only.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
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
  final sets = <String, DataSet>{};

  setUpAll(() async {
    // As every game mode's miscinfo.lst: Monster and Companion are
    // ISMONSTER:YES (FP-132 R2).
    SystemCollections.addToGameModeList(GameMode('FP132Epic')
      ..setMaxNonEpicLevel(19)
      ..addClassType(ClassType('PC'))
      ..addClassType(ClassType('Monster', isMonster: true))
      ..addClassType(ClassType('Companion', isMonster: true)));
    SystemCollections.addToGameModeList(GameMode('FP132NoEpic'));
    tmp = Directory.systemTemp.createTempSync('fp132_bab_');
    File write(String name, List<String> lines) =>
        File(p.join(tmp.path, name))..writeAsStringSync(lines.join('\n'));
    final files = {
      'FILE_CLASS': write('classes.lst', [
        'CLASS:Sorcerer\tHD:4\tTYPE:Base.PC\tMAXLEVEL:20'
            '\tBONUS:COMBAT|BASEAB|classlevel("APPLIEDAS=NONEPIC")/2|TYPE=Base.REPLACE'
            '\tBONUS:SAVE|BASE.Will|classlevel("APPLIEDAS=NONEPIC")/2+2'
            // FP-132 tests: the non-epic level in a DEFINE, a VAR bonus and
            // the CASTERLEVEL bonus PRECLASS SPELLCASTER reads.
            '\tDEFINE:SorcDef|classlevel("APPLIEDAS=NONEPIC")\tDEFINE:SorcVar|0'
            '\tBONUS:VAR|SorcVar|classlevel("APPLIEDAS=NONEPIC")'
            '\tBONUS:CASTERLEVEL|Sorcerer|classlevel("APPLIEDAS=NONEPIC")',
        'CLASS:Rogue\tHD:6\tTYPE:Base.PC\tMAXLEVEL:20'
            '\tBONUS:COMBAT|BASEAB|classlevel("APPLIEDAS=NONEPIC")*3/4|TYPE=Base.REPLACE'
            '\tBONUS:SAVE|BASE.Will|classlevel("APPLIEDAS=NONEPIC")/3',
        'CLASS:Giant\tHD:8\tTYPE:Monster\tMAXLEVEL:NOLIMIT'
            '\tBONUS:COMBAT|BASEAB|classlevel()*3/4|TYPE=Base.REPLACE',
        'CLASS:Drake\tHD:8\tTYPE:Companion\tMAXLEVEL:NOLIMIT',
        'CLASS:Tamed\tHD:8\tTYPE:Monster\tISMONSTER:NO\tMAXLEVEL:NOLIMIT',
        // A monster by its CLASSTYPE alone (no Monster TYPE); one in another case.
        'CLASS:Brute\tHD:8\tTYPE:Base\tFACT:CLASSTYPE|Monster\tMAXLEVEL:NOLIMIT',
        'CLASS:Ogre\tHD:8\tTYPE:Base\tFACT:CLASSTYPE|MONSTER\tMAXLEVEL:NOLIMIT',
      ]),
      'FILE_RACE': write('races.lst', [
        'Gnome\tSIZE:S\tBONUS:SAVE|Will|max(((TL-HD)-20)/2,0)|TYPE=Epic'
            '\tBONUS:SAVE|BASE.Fortitude|7|PRECLASS:1,SPELLCASTER=17',
      ]),
    };
    for (final gm in ['FP132Epic', 'FP132NoEpic']) {
      final c = Campaign()..setName('FP132 $gm');
      for (final e in files.entries) {
        c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, e.value.uri.toString()));
      }
      final loader = SourceFileLoader(_QuietDelegate(), [c], gm);
      await loader.run();
      sets[gm] = loader.getDataSetFacade() as DataSet;
    }
  });
  tearDownAll(() => tmp.deleteSync(recursive: true));

  // Sorcerer 1, Rogue 1-2, Sorcerer 2-5, Rogue 3, Sorcerer 6-11, Rogue 4,
  // Sorcerer 12-19: the first 20 levels are 16 Sorcerer and 4 Rogue.
  const order = [
    'Sorcerer', 'Rogue', 'Rogue', 'Sorcerer', 'Sorcerer', 'Sorcerer', 'Sorcerer', 'Rogue',
    'Sorcerer', 'Sorcerer', 'Sorcerer', 'Sorcerer', 'Sorcerer', 'Sorcerer', 'Rogue',
    'Sorcerer', 'Sorcerer', 'Sorcerer', 'Sorcerer', 'Sorcerer', 'Sorcerer', 'Sorcerer', 'Sorcerer',
  ];

  CharacterFacadeImpl character(String gm, List<String> levels) {
    final ds = sets[gm]!;
    final n = <String, int>{};
    final lines = [
      for (final c in levels) 'CLASSABILITIESLEVEL:$c=${n[c] = (n[c] ?? 0) + 1}|HITPOINTS:4',
    ];
    return PCGCharacterIO.read([
      'PCGVERSION:2.0',
      'CHARACTERNAME:FP132',
      'GAMEMODE:$gm',
      'RACE:Gnome',
      for (final e in n.entries) 'CLASS:${e.key}|LEVEL:${e.value}',
      ...lines,
    ].join('\n'), dataset: ds)
      ..restoreFromDataset(ds)
      ..rebuildBonuses(ds);
  }

  int will(CharacterFacadeImpl c) => c.savePart('Will', 'BASE')!;
  int epic(CharacterFacadeImpl c) => c.savePart('Will', 'EPIC') ?? -99;

  test('BAB counts each class in the first MAXNONEPICLEVEL + 1 levels, in the order taken', () {
    final c = character('FP132Epic', order);
    expect(c.nonEpicClassLevels(), {'Sorcerer': 16, 'Rogue': 4});
    expect(c.getBABInt(), 8 + 3);
  });

  test('the order matters: the same classes with the Rogue levels last', () {
    final c = character('FP132Epic', [for (var i = 0; i < 19; i++) 'Sorcerer', for (var i = 0; i < 4; i++) 'Rogue']);
    expect(c.nonEpicClassLevels(), {'Sorcerer': 19, 'Rogue': 1});
    expect(c.getBABInt(), 9 + 0);
  });

  test('the saves count the non-epic levels too; the epic term adds (TL-HD-20)/2', () {
    final c = character('FP132Epic', order);
    expect(will(c), 16 ~/ 2 + 2 + 4 ~/ 3);
    expect(epic(c), (23 - 0 - 20) ~/ 2, reason: 'HD is 0 for a PC race');
  });

  test("HD is the monster levels only (Java's getMonsterLevelCount)", () {
    final c = character('FP132Epic', [for (var i = 0; i < 4; i++) 'Giant', ...order]);
    expect(c.monsterLevelCount(), 4);
    expect(epic(c), (27 - 4 - 20) ~/ 2);
  });

  test("a TYPE:Companion class is a monster class (the game mode's CLASSTYPE ISMONSTER)", () {
    final c = character('FP132Epic', [for (var i = 0; i < 4; i++) 'Drake', ...order]);
    expect(c.monsterLevelCount(), 4);
    expect(epic(c), (27 - 4 - 20) ~/ 2);
  });

  test("the class's ISMONSTER token wins over its TYPE", () {
    final c = character('FP132Epic', [for (var i = 0; i < 4; i++) 'Tamed', ...order]);
    expect(c.monsterLevelCount(), 0);
  });

  test('no MAXNONEPICLEVEL: no limit', () {
    final c = character('FP132NoEpic', order);
    expect(c.nonEpicClassLevels(), isEmpty);
    expect(c.getBABInt(), 9 + 3);
  });

  // FP-132 fix-forward (ac-check): the breakages no test caught.
  test("a class's CLASSTYPE names a monster class type, the class having no Monster TYPE", () {
    final c = character('FP132Epic', [for (var i = 0; i < 4; i++) 'Brute', ...order]);
    expect(c.monsterLevelCount(), 4);
  });

  test("the game mode's class type is found with case ignored (CLASSTYPE|MONSTER)", () {
    final c = character('FP132Epic', [for (var i = 0; i < 4; i++) 'Ogre', ...order]);
    expect(c.monsterLevelCount(), 4);
  });

  test("a class's DEFINE formula reads the non-epic class level", () {
    final c = character('FP132Epic', order);
    expect(c.getVariable('SorcDef'), 16, reason: 'Sorcerer 19, 16 of them non-epic');
  });

  test("a class's VAR bonus reads the non-epic class level", () {
    final c = character('FP132Epic', order);
    expect(c.getVariable('SorcVar'), 16);
  });

  test('the CASTERLEVEL bonus that PRECLASS SPELLCASTER reads uses the non-epic class level', () {
    // Sorcerer 16 non-epic levels: SPELLCASTER=17 fails, so no +7 Fortitude.
    final c = character('FP132Epic', order);
    expect(c.savePart('Fortitude', 'BASE'), 0);
    final low = character('FP132NoEpic', order);
    expect(low.savePart('Fortitude', 'BASE'), 7, reason: 'no limit: Sorcerer 19 >= 17');
  });
}
