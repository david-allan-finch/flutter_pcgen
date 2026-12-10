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

// FP-86: the exported sheet's spells per day as Java (pcgen-java 798dca368e).
// - base.xml.ftl loops the spell blocks to COUNT[SPELLRACE]+COUNT[CLASSES]-1;
//   the port read only one "+n"/"-n" after the first COUNT[...], so that
//   bound was 0 and only the first class got a block (cause 1).
// - SPELLLISTCAST is the facade's spells per day, the one the Spells tab
//   shows: the CAST table at the class level plus BONUS:PCLEVEL (Java
//   SpellSupportForPCClass.getCastForLevel), not the caster level (cause 3),
//   and bonus spells 1 + (mod - level) / 4, not at most 1 (cause 2).
// - The spell tokens are numbered by Java's spell-class index
//   (getSpellClassAtIndex: the classes with spells, in the order taken), and
//   SPELLLISTCLASS.N.CASTERLEVEL is the caster level, not the class name
//   (cause 5); .LEVEL is the class level plus BONUS:PCLEVEL.
// - Review F1: a class with FACT:SpellType is a spell class whatever its
//   caster level (the test Paladin's CL-3 is below 1 at level 2); F2:
//   MAXLEVELSTAT and the stat's CAST / BASESPELLSTAT bonuses.
// - BONUS:SPELLCAST and SPELLCASTMULT count (cause 4), and the DC is Java's
//   10 + level + BASESPELLSTAT (with BONUS:STAT|CAST.x) + BONUS:DC; the
//   Spells tab's rows used INT's modifier (Fria 13 + level, Java 19 + level).
// A tiny data set made from LST text in a temp folder; nothing is saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/system/character_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP86U';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _files = <String, String>{
  'FILE_STAT': '''
Wisdom\tSORTKEY:1\tABB:WIS\tKEY:WIS\tSTATMOD:floor(SCORE/2)-5
Charisma\tSORTKEY:2\tABB:CHA\tKEY:CHA\tSTATMOD:floor(SCORE/2)-5
Intelligence\tSORTKEY:3\tABB:INT\tKEY:INT\tSTATMOD:floor(SCORE/2)-5\tDEFINE:MAXLEVELSTAT=INT|INTSCORE-10
''',
  'FILE_RACE': '''
Plainfolk\tSIZE:M\tMOVE:Walk,30
''',
  // The Sorcerer's caster level is twice its level, so the caster-level row
  // and the class-level row differ.
  'FILE_CLASS': '''
CLASS:Sorcerer\tHD:4\tTYPE:Base.PC\tFACT:SpellType|Arcane\tSPELLSTAT:CHA\tBONUS:CASTERLEVEL|Sorcerer|CL*2
1\tCAST:5,3
2\tCAST:6,4
3\tCAST:6,5
4\tCAST:6,6,3
CLASS:Cleric\tHD:8\tTYPE:Base.PC\tFACT:SpellType|Divine\tSPELLSTAT:WIS
1\tCAST:3,1
CLASS:Fighter\tHD:10\tTYPE:Base.PC
CLASS:Wizard\tHD:4\tTYPE:Base.PC\tFACT:SpellType|Arcane\tSPELLSTAT:INT
1\tCAST:3,1
5\tCAST:4,3,2,1
CLASS:Paladin\tHD:10\tTYPE:Base.PC\tFACT:SpellType|Divine\tSPELLSTAT:WIS\tBONUS:CASTERLEVEL|Paladin|CL-3
4\tCAST:-1,0
CLASS:Theurge\tHD:6\tTYPE:PC.Prestige
1\tADD:SPELLCASTER|Arcane
2\tADD:SPELLCASTER|Arcane
''',
  'FILE_ABILITY_CATEGORY': '''
ABILITYCATEGORY:FEAT\tVISIBLE:YES\tEDITABLE:YES\tEDITPOOL:YES\tCATEGORY:FEAT
''',
  'FILE_FEAT': '''
Arcane Step\tCATEGORY:FEAT\tBONUS:PCLEVEL|Sorcerer|1
Ring Of Doubling\tCATEGORY:FEAT\tBONUS:SPELLCASTMULT|TYPE=Arcane;LEVEL=1|2
Extra Slot\tCATEGORY:FEAT\tBONUS:SPELLCAST|CLASS=Sorcerer;LEVEL=1|1
Focused Mind\tCATEGORY:FEAT\tBONUS:STAT|CAST.CHA|4\tBONUS:DC|CLASS.Sorcerer|1
''',
};

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp86_unit_');
    final c = Campaign()
      ..setName('FP86 Unit')
      ..setKeyName('FP86 Unit');
    c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), _mode);
    var n = 0;
    for (final e in _files.entries) {
      final f = File(p.join(tmp.path, 'f${n++}.lst'))..writeAsStringSync(e.value);
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key),
          CampaignSourceEntry(c, f.uri.toString()));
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

  CharacterFacadeImpl make(Map<String, int> levels,
      {List<String> feats = const [], int cha = 10, int intel = 10}) {
    final c = CharacterManager.createNewCharacter(null, ds) as CharacterFacadeImpl
      ..restoreFromDataset(ds);
    addTearDown(() => CharacterManager.closeCharacter(c));
    for (final f in feats) {
      c.addSelectedAbility('FEAT', f);
    }
    for (final e in levels.entries) {
      final cls = ds.classes.firstWhere((x) => x.getKeyName() == e.key);
      c.addCharacterLevels(List<PCClass>.filled(e.value, cls));
    }
    c.setRace(ds.findRace('Plainfolk')!);
    c.setScoreBase(ds.stats.firstWhere((s) => s.getAbb() == 'CHA'), cha);
    c.setScoreBase(ds.stats.firstWhere((s) => s.getAbb() == 'INT'), intel);
    c.rebuildBonuses(ds);
    return c;
  }

  test('cause 1: COUNT[...] terms in arithmetic are each counted, as Java pcvar', () {
    int count(String inner) => switch (inner) { 'SPELLRACE' => 0, 'CLASSES' => 3, _ => 7 };
    expect(PcgenTokenContext.countArithmetic('COUNT[SPELLRACE]+COUNT[CLASSES]-1', count), '2');
    expect(PcgenTokenContext.countArithmetic('COUNT[CLASSES]-1', count), '2');
    expect(PcgenTokenContext.countArithmetic('COUNT[CLASSES]*2+COUNT[X]', count), '13');
    expect(PcgenTokenContext.countArithmetic('COUNT[CLASSES]', count), isNull,
        reason: 'a single term is left to the old path');
    expect(PcgenTokenContext.countArithmetic('COUNT[CLASSES]+FOO', count), isNull);
  });

  test('cause 1: the spell loop bound covers every class', () {
    final c = make({'Sorcerer': 1, 'Cleric': 1, 'Fighter': 1});
    final api = PcgenTokenContext(c, ds);
    expect(api.pcvar('COUNT[SPELLRACE]+COUNT[CLASSES]-1'), 2, reason: 'the port gave 0');
  });

  test('cause 3: the CAST table is read at the class level, not the caster level', () {
    final c = make({'Sorcerer': 2});
    expect(c.getCasterLevel('Sorcerer'), 4);
    expect(c.getSpellsPerDay('Sorcerer'), [6, 4], reason: 'level 2 row; the level 4 row is 6,6,3');
    final api = PcgenTokenContext(c, ds);
    expect(api.pcstring('SPELLLISTCAST.0.1'), '4');
    expect(api.pcstring('SPELLLISTCAST.0.2'), '0', reason: 'no level 2 spells at class level 2');
  });

  test("BONUS:PCLEVEL moves the table row, as Java's getCastForLevel", () {
    final c = make({'Sorcerer': 2}, feats: ['Arcane Step']);
    expect(c.spellTableLevel(ds.classes.firstWhere((x) => x.getKeyName() == 'Sorcerer')), 3);
    expect(c.getSpellsPerDay('Sorcerer'), [6, 5]);
  });

  test('cause 2: bonus spells 1 + (mod - level) / 4, in the export too', () {
    final c = make({'Sorcerer': 4}, cha: 30); // mod +10
    expect(c.getSpellsPerDay('Sorcerer'), [6, 6 + 3, 3 + 3], reason: '(10-1)/4+1 = 3, (10-2)/4+1 = 3');
    final api = PcgenTokenContext(c, ds);
    expect(api.pcstring('SPELLLISTCAST.0.1'), '9', reason: 'the export gave at most 1 bonus: 7');
    expect(api.pcstring('SPELLLISTCAST.0.2'), '6');
  });

  test("spell tokens by Java's spell-class index; SPELLLISTCLASS fields (cause 5)", () {
    final c = make({'Fighter': 1, 'Cleric': 1, 'Sorcerer': 2});
    final api = PcgenTokenContext(c, ds);
    expect(api.pcstring('SPELLLISTCLASS.0'), 'Cleric', reason: 'the Fighter casts nothing; Java index 0 is the Cleric');
    expect(api.pcstring('SPELLLISTCLASS.1'), 'Sorcerer');
    expect(api.pcstring('SPELLLISTCLASS.2'), '');
    expect(api.pcstring('SPELLLISTCLASS.1.CASTERLEVEL'), '4', reason: 'the port gave the class name');
    expect(api.pcstring('SPELLLISTCLASS.1.LEVEL'), '2');
    expect(api.pcstring('SPELLLISTCAST.1.1'), '4', reason: "the Sorcerer's level 2 row");
    expect(api.pcstring('SPELLLISTCAST.0.1'), '1', reason: "the Cleric's level 1 row");
  });

  test('cause 4: SPELLCASTMULT multiplies the table, SPELLCAST adds, as Java getCastForLevel', () {
    expect(make({'Sorcerer': 2}, feats: ['Ring Of Doubling']).getSpellsPerDay('Sorcerer'), [6, 8],
        reason: 'TYPE=Arcane;LEVEL=1 doubles the 4');
    expect(make({'Sorcerer': 2}, feats: ['Extra Slot']).getSpellsPerDay('Sorcerer'), [6, 5]);
    final c = make({'Sorcerer': 2}, feats: ['Ring Of Doubling'], cha: 14); // mod +2: one bonus at 1
    expect(c.getSpellsPerDay('Sorcerer'), [6, 4 * 2 + 1], reason: 'the stat bonus is not doubled');
    expect(PcgenTokenContext(c, ds).pcstring('SPELLLISTCAST.0.1'), '9');
  });

  test("the DC as Java: 10 + level + BASESPELLSTAT + BONUS:DC, the class's stat", () {
    final c = make({'Sorcerer': 1}, cha: 30); // mod +10
    expect(c.getSpellSaveDC(1, 'Sorcerer'), 21);
    final f = make({'Sorcerer': 1}, feats: ['Focused Mind'], cha: 30);
    expect(f.getSpellSaveDC(1, 'Sorcerer'), 10 + 1 + 12 + 1, reason: 'CHA 30 + CAST.CHA 4 = 34, mod +12; DC +1');
    expect(f.getSpellSaveDC(1), 10 + 1 + 0, reason: 'no class: INT, as before');
  });

  test("a non-caster has Java's two default spellbooks: the memorized loop is 0", () {
    final api = PcgenTokenContext(make({'Fighter': 1}), ds);
    expect(api.pcvar('COUNT[SPELLBOOKS]'), 2);
    expect(api.pcvar('COUNT[SPELLRACE]+COUNT[SPELLBOOKS]-2'), 0,
        reason: 'base.xml.ftl prints <memorized_spells/> only for 0, as Java');
  });

  test("ADD:SPELLCASTER is BONUS:PCLEVEL as Java's applyChoice: the table rises too", () {
    final c = make({'Sorcerer': 1, 'Theurge': 2});
    expect(c.spellTableLevel(ds.classes.firstWhere((k) => k.getKeyName() == 'Sorcerer')), 3);
    expect(c.getSpellsPerDay('Sorcerer'), [6, 5], reason: 'the level 3 row; the port used level 1 [5, 3]');
    expect(c.getCasterLevel('Sorcerer'), 4, reason: 'CL*2 for its own level, + 2: as before');
  });

  test("review F1: every class with a SpellType is a spell class, in the order taken, as Java", () {
    final c = make({'Paladin': 2, 'Wizard': 1}, intel: 14);
    final api = PcgenTokenContext(c, ds);
    expect(api.pcstring('SPELLLISTCLASS.0'), 'Paladin', reason: 'caster level 0, but Java counts it');
    expect(api.pcstring('SPELLLISTCLASS.1'), 'Wizard');
    expect(c.getCasterLevel('Paladin'), 1,
        reason: 'CL-3 is below 1; FP-197f: at least 1, as Java tallyCasterlevelBonuses (before: -1)');
    final alone = PcgenTokenContext(make({'Paladin': 2}), ds);
    expect(alone.pcstring('SPELLLISTCLASS.0'), 'Paladin', reason: 'Java has a block with 0 slots');
    expect(alone.pcstring('SPELLLISTCAST.0.1'), '0');
  });

  test('review F2: MAXLEVELSTAT limits the levels, bonusStat raises the bonus spells, as getCastForLevel', () {
    final w = make({'Wizard': 5}, intel: 12); // MAXLEVELSTAT=INT 2, mod +1
    expect(w.getSpellsPerDay('Wizard'), [4, 3 + 1, 2, 0], reason: 'Java: no third-level spells; the port gave the table 1');
    expect(make({'Sorcerer': 2}, cha: 26).getSpellsPerDay('Sorcerer'), [6, 4 + 2]);
    expect(make({'Sorcerer': 2}, cha: 26, feats: ['Focused Mind']).getSpellsPerDay('Sorcerer'), [6, 4 + 3],
        reason: 'CHA 26 + CAST.CHA 4: mod +10, the same stat the DC uses');
  });
}
