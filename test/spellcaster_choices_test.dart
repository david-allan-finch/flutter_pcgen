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

// FP-129: spells per day as Java's getCastForLevel, for the four example
// files of FP-122 G5a and G5c.
// - A saved ADD:SPELLCASTER choice (on the RACE line or a
//   CLASSABILITIESLEVEL line) is BONUS:PCLEVEL|<class>|1, as Java's
//   SpellCasterToken.applyChoice. A class level's ADD and its saved SAVES
//   bonus are one (Java keeps one of equal bonuses per object). The race's
//   choice was not read before, and a class level's was guessed (the caster
//   class with the most levels, never one at level 0).
// - The chosen class is on the character at level 0 when it has no levels
//   (Java's incrementClassLevel(0)), so it has a spell block that reads the
//   table at its PCLEVEL bonuses: an Aranea's Sorcerer.
// - The export's count (SPELLLISTCAST) is getCastForLevel with limitByStat
//   false: a Cleric 1 with WIS 10 shows 1 first-level slot. The "+1" and the
//   Spells tab keep the MAXLEVELSTAT limit.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP129';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _files = <(String, String)>[
  ('FILE_STAT', '''
Wisdom\tSORTKEY:1\tABB:WIS\tKEY:WIS\tSTATMOD:floor(SCORE/2)-5\tDEFINE:MAXLEVELSTAT=WIS|WISSCORE-10
Charisma\tSORTKEY:2\tABB:CHA\tKEY:CHA\tSTATMOD:floor(SCORE/2)-5\tDEFINE:MAXLEVELSTAT=CHA|CHASCORE-10
'''),
  ('FILE_RACE', '''
Spider Folk\tSIZE:M\tMOVE:Walk,30\tBONUS:PCLEVEL|Sorcerer|2\tADD:SPELLCASTER|Sorcerer
Lion Folk\tSIZE:L\tMOVE:Walk,30\tBONUS:PCLEVEL|Cleric|7\tADD:SPELLCASTER|Cleric
Plainfolk\tSIZE:M\tMOVE:Walk,30
'''),
  ('FILE_CLASS', '''
CLASS:Sorcerer\tHD:4\tTYPE:Base.PC\tFACT:SpellType|Arcane\tSPELLSTAT:CHA
1\tCAST:5,3
2\tCAST:6,4
3\tCAST:6,5
4\tCAST:6,6,3
CLASS:Cleric\tHD:8\tTYPE:Base.PC\tFACT:SpellType|Divine\tSPELLSTAT:WIS
1\tCAST:3,1
8\tCAST:6,4,4,3,2
9\tCAST:6,4,4,3,2,1
CLASS:Wizard\tHD:4\tTYPE:Base.PC\tFACT:SpellType|Arcane\tSPELLSTAT:CHA
1\tCAST:3,1
2\tCAST:4,2
3\tCAST:4,2,1
CLASS:Beast\tHD:10\tTYPE:Monster
1\tADD:SPELLCASTER|Sorcerer
CLASS:Spider Shaper\tHD:10\tTYPE:Monster
1\tADD:SPELLCASTER|1|Sorcerer
CLASS:Theurge\tHD:6\tTYPE:PC.Prestige
1\tADD:SPELLCASTER|Arcane
2\tADD:SPELLCASTER|Arcane
'''),
];

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp129_');
    final c = Campaign()
      ..setName('FP129 Test')
      ..setKeyName('FP129 Test');
    c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), _mode);
    var n = 0;
    for (final e in _files) {
      final f = File(p.join(tmp.path, 'f${n++}.lst'))..writeAsStringSync(e.$2);
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.$1), CampaignSourceEntry(c, f.uri.toString()));
    }
    final l = SourceFileLoader(_QuietDelegate(), [c], _mode);
    await l.run();
    ds = l.getDataSetFacade() as DataSet;
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  CharacterFacadeImpl read(List<String> lines, {int wis = 10, int cha = 10}) => PCGCharacterIO.read([
        'PCGVERSION:2.0',
        'GAMEMODE:$_mode',
        'CHARACTERNAME:Caster',
        'STAT:WIS|SCORE:$wis',
        'STAT:CHA|SCORE:$cha',
        ...lines,
      ].join('\n'), dataset: ds)
        ..restoreFromDataset(ds)
        ..rebuildBonuses(ds);

  int table(CharacterFacadeImpl c, String cls) =>
      c.spellTableLevel(ds.classes.firstWhere((x) => x.getKeyName() == cls));
  String tok(CharacterFacadeImpl c, String t) => PcgenTokenContext(c, ds).pcstring(t);

  // Cora-Xepyrus (Aranea): Sorcerer at level 0; the race's PCLEVEL 2, the
  // race's ADD and the monster class level's ADD (with its SAVES): 4.
  List<String> aranea({bool levelAdd = true, bool levelSave = true}) => [
        'RACE:Spider Folk|ADD:[SPELLCASTER:Sorcerer|CHOICE:Sorcerer]',
        'CLASS:Beast|LEVEL:1',
        'CLASS:Sorcerer|LEVEL:0',
        'CLASSABILITIESLEVEL:Beast=1|HITPOINTS:8'
            '${levelSave ? '|SAVES:[SAVE:BONUS&pipe;PCLEVEL&pipe;SORCERER&pipe;1]' : ''}'
            '${levelAdd ? '|ADD:[SPELLCASTER:Sorcerer|CHOICE:Sorcerer]' : ''}',
      ];

  test('a class at level 0 chosen by ADD:SPELLCASTER casts from its PCLEVEL bonuses (Aranea)', () {
    final c = read(aranea(), cha: 14);
    expect(c.getBonusTo('PCLEVEL', 'Sorcerer'), 4, reason: 'race 2, race ADD 1, the level\'s ADD and SAVES once');
    expect(table(c, 'Sorcerer'), 4);
    expect(c.getSpellsPerDay('Sorcerer'), [6, 7, 4], reason: 'the table at 4, CHA 14 (as Cora: 6, 7, 4)');
    expect(c.spellcasterZeroLevelClasses, ['Sorcerer']);
    expect(tok(c, 'SPELLLISTCLASS.0'), 'Sorcerer', reason: 'the port had no spell block');
    expect(tok(c, 'SPELLLISTCAST.0.2'), '4');
  });

  test("a class level's saved SAVES bonus counts once; its ADD choice adds nothing (review N1)", () {
    expect(read(aranea(levelAdd: false)).getBonusTo('PCLEVEL', 'Sorcerer'), 4);
    expect(read(aranea(levelSave: false)).getBonusTo('PCLEVEL', 'Sorcerer'), 3,
        reason: 'Java restoreChoice returns for a class level: the ADD alone gives no bonus');
    expect(read(aranea(levelAdd: false, levelSave: false)).getBonusTo('PCLEVEL', 'Sorcerer'), 3,
        reason: 'no saved choice for the level: the guess finds no caster with levels');
  });

  test("the race's same choice saved twice counts once", () {
    // Aranea with no class-level ADD or SAVES: race PCLEVEL 2 + the race's ADD 1.
    List<String> lines(String raceAdds) => [
          'RACE:Spider Folk|$raceAdds',
          'CLASS:Beast|LEVEL:1',
          'CLASS:Sorcerer|LEVEL:0',
          'CLASSABILITIESLEVEL:Beast=1|HITPOINTS:8',
        ];
    const add = 'ADD:[SPELLCASTER:Sorcerer|CHOICE:Sorcerer]';
    expect(read(lines(add)).getBonusTo('PCLEVEL', 'Sorcerer'), 3);
    expect(read(lines('$add|$add')).getBonusTo('PCLEVEL', 'Sorcerer'), 3, reason: 'two equal ADD entries');
    expect(read(lines('ADD:[SPELLCASTER:Sorcerer|CHOICE:Sorcerer|CHOICE:SORCERER]')).getBonusTo('PCLEVEL', 'Sorcerer'), 3,
        reason: 'one ADD with the choice twice, in any case');
    expect(read(lines('$add|$add')).spellcasterZeroLevelClasses, ['Sorcerer']);
  });

  test("the race's choice counts only if the race has that ADD (Java parseAddTokenInfo)", () {
    final c = read([
      'RACE:Plainfolk|ADD:[SPELLCASTER:Sorcerer|CHOICE:Sorcerer]',
      'CLASS:Sorcerer|LEVEL:1',
      'CLASSABILITIESLEVEL:Sorcerer=1|HITPOINTS:4',
    ]);
    expect(c.getBonusTo('PCLEVEL', 'Sorcerer'), 0);
    expect(c.spellcasterZeroLevelClasses, isEmpty);
  });

  test('a race-chosen class with levels: the race PCLEVEL and the ADD add to the levels (Lammasu)', () {
    final c = read([
      'RACE:Lion Folk|ADD:[SPELLCASTER:Cleric|CHOICE:Cleric]',
      'CLASS:Cleric|LEVEL:1',
      'CLASSABILITIESLEVEL:Cleric=1|HITPOINTS:8',
    ], wis: 16);
    expect(table(c, 'Cleric'), 9, reason: 'Kiedelos: 1 + 7 + 1 (the port had 8)');
    expect(c.getSpellsPerDay('Cleric'), [6, 5, 5, 4, 2, 1]);
    expect(c.spellcasterZeroLevelClasses, isEmpty);
  });

  test("a level's saved choice replaces the guess; a level with none still guesses", () {
    // Theurge 2 with Wizard 1 and Sorcerer 3: the guess takes Sorcerer (most
    // levels); level 1 saved Wizard.
    final c = read([
      'RACE:Plainfolk',
      'CLASS:Wizard|LEVEL:1',
      'CLASS:Sorcerer|LEVEL:3',
      'CLASS:Theurge|LEVEL:2',
      'CLASSABILITIESLEVEL:Wizard=1|HITPOINTS:4',
      for (var i = 1; i <= 3; i++) 'CLASSABILITIESLEVEL:Sorcerer=$i|HITPOINTS:4',
      'CLASSABILITIESLEVEL:Theurge=1|HITPOINTS:6|SAVES:[SAVE:BONUS&pipe;PCLEVEL&pipe;WIZARD&pipe;1]|ADD:[SPELLCASTER:Arcane|CHOICE:Wizard]',
      'CLASSABILITIESLEVEL:Theurge=2|HITPOINTS:6',
    ]);
    expect(c.getBonusTo('PCLEVEL', 'Wizard'), 1);
    expect(c.getBonusTo('PCLEVEL', 'Sorcerer'), 1, reason: 'level 2 has no saved choice: the guess');
    expect([table(c, 'Wizard'), table(c, 'Sorcerer')], [2, 4]);
  });

  test("a class level's ADD choice makes no level-0 class; its count (ADD:SPELLCASTER|1|Sorcerer) is not part of the list (review N1)", () {
    final c = read([
      'RACE:Plainfolk',
      'CLASS:Spider Shaper|LEVEL:1',
      'CLASSABILITIESLEVEL:Spider Shaper=1|HITPOINTS:8|SAVES:[SAVE:BONUS&pipe;PCLEVEL&pipe;SORCERER&pipe;1]|ADD:[SPELLCASTER:Sorcerer|CHOICE:Sorcerer]',
    ]);
    expect(c.getBonusTo('PCLEVEL', 'Sorcerer'), 1, reason: 'the SAVES bonus; the choice is recognised, so no guess on top');
    expect(c.spellcasterZeroLevelClasses, isEmpty, reason: 'restoreChoice returns for a class level');
    expect(table(c, 'Sorcerer'), 0);
  });

  test('a class with no levels and no saved choice has no table level, whatever its PCLEVEL', () {
    final c = read(['RACE:Lion Folk', 'CLASS:Sorcerer|LEVEL:1', 'CLASSABILITIESLEVEL:Sorcerer=1|HITPOINTS:4']);
    expect(c.getBonusTo('PCLEVEL', 'Cleric'), 7);
    expect(table(c, 'Cleric'), 0);
    expect(c.getSpellsPerDay('Cleric'), isEmpty);
  });

  test('a Cleric 1 with WIS 10: the export shows 1 first-level slot (no stat limit), the tab 0', () {
    final c = read([
      'RACE:Plainfolk',
      'CLASS:Cleric|LEVEL:1',
      'CLASSABILITIESLEVEL:Cleric=1|HITPOINTS:8',
    ]);
    expect(c.getSpellsPerDay('Cleric'), [3, 0], reason: 'MAXLEVELSTAT=WIS is 0');
    expect(c.getSpellsPerDay('Cleric', limitByStat: false), [3, 1]);
    expect(c.getCastString('Cleric', 1), '1', reason: 'Shallix: Java 1, the port 0');
    expect(tok(c, 'SPELLLISTCAST.0.1'), '1');
  });
}
