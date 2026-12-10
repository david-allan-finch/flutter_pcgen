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

// FP-139: the spell block of a class held at level 0 through a race's
// ADD:SPELLCASTER (a gold dragon's Sorcerer/Cleric (Arcane)), as Java 798.
// - SOURCELEVEL (SpellMemToken.replaceTokenSpellMemSourceLevel 495): the
//   spell's level in each of the character's spell lists, by the list's own
//   class abbreviation. A class with a SPELLLIST choice has the lists it
//   chose, which the PCG saves as `SPELLLIST:<class>|CLASS.x|...`
//   (ClassSpellListFacet.process; PCGVer2Parser.parseSpellListLines 4141).
//   Before, a level-0 class gave '' and its chosen lists were not read.
// - A spell text's "(1 pint)" is no formula: Java's JEP fails, the legacy
//   parser gives 0, and parseSpellString prints "[1 pint]". The port's
//   parser kept the "1".
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/spell/spell.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/rules/formula_evaluator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP139';
const _mixed = 'Sorcerer/Cleric (Arcane)';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _files = <(String, String)>[
  ('FILE_STAT', '''
Charisma\tSORTKEY:1\tABB:CHA\tKEY:CHA\tSTATMOD:floor(SCORE/2)-5\tDEFINE:MAXLEVELSTAT=CHA|CHASCORE-10
'''),
  ('FILE_RACE', '''
Gold Folk\tSIZE:H\tMOVE:Walk,60\tBONUS:PCLEVEL|Sorcerer/Cleric (Arcane)|5\tADD:SPELLCASTER|Sorcerer/Cleric (Arcane)\tSPELLLEVEL:CLASS|Cleric=2|Bless
'''),
  ('FILE_CLASS', '''
CLASS:Sorcerer\tHD:4\tTYPE:Base.PC\tFACT:SpellType|Arcane\tFACT:Abb|Sor\tSPELLSTAT:CHA
1\tCAST:5,3
CLASS:Cleric\tHD:8\tTYPE:Base.PC\tFACT:SpellType|Divine\tFACT:Abb|Clr\tSPELLSTAT:WIS
1\tCAST:3,1
CLASS:Sorcerer/Cleric (Arcane)\tFACT:SpellType|Arcane\tSPELLSTAT:CHA\tMEMORIZE:NO\tSPELLLIST:2|Cleric|Sorcerer
1\tCAST:5,3
6\tCAST:6,6,6,4
'''),
  ('FILE_SPELL', '''
Light\tCLASSES:Sorcerer=0|Cleric=0
Bless\tCLASSES:Cleric=1
Daylight\tCLASSES:Cleric=3|Sorcerer=3
Curse Water\tCLASSES:Cleric=1\tDESC:This spell imbues a flask (1 pint) of water, (CASTERLEVEL) times.
Fire Rain\tCLASSES:Cleric=1\tDESC:1d6 a level (maximum 10d6), (max(0,-2)) or (MAXIMUM) bolts.
'''),
];

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp139_');
    final c = Campaign()
      ..setName('FP139 Test')
      ..setKeyName('FP139 Test');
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

  CharacterFacadeImpl read(List<String> lines) => PCGCharacterIO.read([
        'PCGVERSION:2.0',
        'GAMEMODE:$_mode',
        'CHARACTERNAME:Goldie',
        'STAT:CHA|SCORE:16',
        ...lines,
      ].join('\n'), dataset: ds)
        ..restoreFromDataset(ds)
        ..rebuildBonuses(ds);

  // The gold dragon of pf_goldielocks, cut down: the class at level 0 from
  // the race's saved choice, its saved spell lists, a known spell.
  List<String> goldie({bool lists = true}) => [
        'RACE:Gold Folk|ADD:[SPELLCASTER:$_mixed|CHOICE:$_mixed]',
        'CLASS:$_mixed|LEVEL:0',
        if (lists) 'SPELLLIST:$_mixed|CLASS.Sorcerer|CLASS.$_mixed|CLASS.Cleric',
        'SPELLNAME:Daylight|TIMES:1|CLASS:$_mixed|BOOK:Known Spells|SPELLLEVEL:3|SOURCE:[TYPE:CLASS|NAME:$_mixed]',
      ];

  Spell spell(String name) => ds.spells.firstWhere((s) => s.getKeyName() == name);
  String tok(CharacterFacadeImpl c, String t) => PcgenTokenContext(c, ds).pcstring(t);

  test('SOURCELEVEL of a level-0 class: the lists it chose, each by its own abbreviation', () {
    final c = read(goldie());
    expect(c.spellcasterZeroLevelClasses, [_mixed]);
    expect(c.spellSourceLevel(spell('Light')), 'Clr0, Sor0');
    // R1 M2: inside a chosen list, every level the spell has on it (FP-169):
    // Bless is Cleric 1 by CLASSES and Cleric 2 by the race's SPELLLEVEL.
    expect(c.spellSourceLevel(spell('Bless')), 'Clr1, Clr2');
    expect(c.spellSourceLevel(spell('Daylight')), 'Clr3, Sor3');
  });

  test('the export: SPELLMEM SOURCELEVEL of the known spell', () {
    final c = read(goldie());
    expect(tok(c, 'SPELLLISTCLASS.0'), _mixed);
    expect(tok(c, 'SPELLMEM.0.0.3.0.NAME'), 'Daylight');
    expect(tok(c, 'SPELLMEM.0.0.3.0.SOURCELEVEL'), 'Clr3, Sor3');
  });

  test('with no saved SPELLLIST line the class has its own list (none here); a held class its own', () {
    expect(read(goldie(lists: false)).spellSourceLevel(spell('Light')), '');
    final sor = read(['RACE:Gold Folk', 'CLASS:Sorcerer|LEVEL:1', 'CLASSABILITIESLEVEL:Sorcerer=1|HITPOINTS:4']);
    expect(sor.spellSourceLevel(spell('Light')), 'Sor0');
  });

  test('"(1 pint)" is no formula: "[1 pint]", as Java; "(CASTERLEVEL)" is worked out', () {
    final c = read(goldie());
    expect(c.spellFields(spell('Curse Water'), classKey: _mixed)['EFFECT'],
        'This spell imbues a flask [1 pint] of water, ${c.getCasterLevel(_mixed)} times.');
    expect(c.getCasterLevel(_mixed), greaterThan(0));
    expect(FormulaEvaluator.evaluateWhole('1 pint', const FormulaContext()), 0);
    expect(FormulaEvaluator.evaluateWhole('2*3', const FormulaContext()), 6);
    expect(FormulaEvaluator.evaluate('1 pint', const FormulaContext()), 1, reason: 'evaluate itself is unchanged');
  });

  // R1 N1: Java parseSpellString 5522-5524 counts MIN/MAX only as written
  // (upper case), or MIN(/MAX( in any case.
  test('a lower-case maximum is no formula; max( and MAXIMUM are', () {
    final c = read(goldie());
    expect(c.spellFields(spell('Fire Rain'), classKey: _mixed)['EFFECT'], '1d6 a level [maximum 10d6], 0 or 0 bolts.');
  });
}
