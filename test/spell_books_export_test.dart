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

// FP-86 (ac-check of f822df46): the spell books as Java's.
// - Java's PlayerCharacter always has the books "Known Spells" (0) and
//   "Innate" (1), then the character's own (its SPELLBOOK lines, in the
//   order read). base-xml.ftl prints a known level's spells from book 0 and
//   the memorized section only when COUNT[SPELLBOOKS] is above 2. The port
//   made a "<class> Spellbook" per spell class at 2 and up: no spell in the
//   known block, and a memorized section where Java prints
//   <memorized_spells/>.
// - The saved file is not changed: SPELLNAME and SPELLBOOK lines read and
//   write back as before, and FP-68's prepare / unprepare work with the new
//   book numbers.
// - The three breakages the ac-check found no test for: the known row read
//   at the caster level, BONUS:STAT to plain BASESPELLSTAT, and the Spells
//   tab asking the DC without the class.
// A tiny data set made from LST text in a temp folder; nothing is saved to
// a file.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/spell/prepared_spells.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/tabs/spells_info_tab.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP86B';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _files = <String, String>{
  'FILE_STAT': '''
Charisma\tSORTKEY:1\tABB:CHA\tKEY:CHA\tSTATMOD:floor(SCORE/2)-5
Intelligence\tSORTKEY:2\tABB:INT\tKEY:INT\tSTATMOD:floor(SCORE/2)-5
''',
  'FILE_RACE': '''
Plainfolk\tSIZE:M\tMOVE:Walk,30
''',
  // The caster level is twice the class level, so a row read at the caster
  // level differs from Java's (the class level).
  'FILE_CLASS': '''
CLASS:Sorcerer\tHD:4\tTYPE:Base.PC\tFACT:SpellType|Arcane\tSPELLSTAT:CHA\tBONUS:CASTERLEVEL|Sorcerer|CL*2
1\tCAST:5,3\tKNOWN:4,2
2\tCAST:6,4\tKNOWN:5,2
4\tCAST:6,6,3\tKNOWN:6,3,1
''',
  'FILE_ABILITY_CATEGORY': '''
ABILITYCATEGORY:FEAT\tVISIBLE:YES\tEDITABLE:YES\tEDITPOOL:YES\tCATEGORY:FEAT
''',
  'FILE_FEAT': '''
Keen Mind\tCATEGORY:FEAT\tBONUS:STAT|BASESPELLSTAT|4
''',
  'FILE_SPELL': '''
Magic Missile\tCLASSES:Sorcerer=1\tSCHOOL:Evocation\tDESCRIPTOR:Force\tSAVEINFO:None
Burning Hands\tCLASSES:Sorcerer=1\tSCHOOL:Evocation\tDESCRIPTOR:Fire\tSAVEINFO:Reflex half
''',
};

/// The PCG's spell lines: two known spells, one prepared list (in the
/// order the writer puts them, so a save gives the same text).
const _spellLines = [
  'SPELLBOOK:Prepared Spells|TYPE:2',
  'SPELLNAME:Burning Hands|TIMES:1|CLASS:Sorcerer|BOOK:Known Spells|SPELLLEVEL:1|SOURCE:[TYPE:CLASS|NAME:Sorcerer]',
  'SPELLNAME:Magic Missile|TIMES:1|CLASS:Sorcerer|BOOK:Known Spells|SPELLLEVEL:1|SOURCE:[TYPE:CLASS|NAME:Sorcerer]',
  'SPELLNAME:Magic Missile|TIMES:2|CLASS:Sorcerer|BOOK:Prepared Spells|SPELLLEVEL:1|SOURCE:[TYPE:CLASS|NAME:Sorcerer]',
];

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp86_books_');
    final c = Campaign()
      ..setName('FP86 Books')
      ..setKeyName('FP86 Books');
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

  String pcgText({int level = 2, int cha = 30, List<String> feats = const [], bool spells = true}) => [
        'PCGVERSION:2.0',
        'CHARACTERNAME:Book Test',
        'GAMEMODE:$_mode',
        'RACE:Plainfolk',
        'STAT:CHA|SCORE:$cha',
        'STAT:INT|SCORE:10',
        'CLASS:Sorcerer|LEVEL:$level',
        for (var i = 1; i <= level; i++) 'CLASSABILITIESLEVEL:Sorcerer=$i|HITPOINTS:4',
        for (final f in feats) 'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:$f|TYPE:x',
        if (spells) ..._spellLines,
      ].join('\n');

  CharacterFacadeImpl read(String text) =>
      PCGCharacterIO.read(text, dataset: ds)
        ..restoreFromDataset(ds)
        ..rebuildBonuses(ds);

  test("Java's books: 0 Known Spells, 1 Innate, then the character's own", () {
    final api = PcgenTokenContext(read(pcgText()), ds);
    expect(api.pcvar('COUNT[SPELLBOOKS]'), 3, reason: 'the port counted 2 + one book per spell class');
    expect(api.pcstring('SPELLBOOKNAME.0'), 'Known Spells');
    expect(api.pcstring('SPELLBOOKNAME.1'), 'Innate');
    expect(api.pcstring('SPELLBOOKNAME.2'), 'Prepared Spells', reason: 'the port: "Sorcerer Spellbook"');
    expect(api.pcvar('COUNT[SPELLRACE]+COUNT[SPELLBOOKS]-2'), 1);
    final none = PcgenTokenContext(read(pcgText(spells: false)), ds);
    expect(none.pcvar('COUNT[SPELLRACE]+COUNT[SPELLBOOKS]-2'), 0,
        reason: 'a caster with no book of its own: <memorized_spells/>, as Java');
  });

  test('book 0 holds the known spells, by name; a prepared list its own', () {
    final api = PcgenTokenContext(read(pcgText()), ds);
    expect(api.pcvar('COUNT[SPELLSINBOOK.0.0.1]'), 2, reason: 'the port had none in book 0');
    expect(api.pcstring('SPELLMEM.0.0.1.0.NAME'), 'Burning Hands');
    expect(api.pcstring('SPELLMEM.0.0.1.1.NAME'), 'Magic Missile');
    expect(api.pcstring('SPELLMEM.0.0.1.0.DC'), '${10 + 1 + 10}', reason: 'CHA 30');
    expect(api.pcstring('SPELLMEM.0.0.1.1.DC'), '', reason: 'SAVEINFO:None: no DC, as Java');
    expect(api.pcstring('SPELLMEM.0.0.1.0.CASTERLEVEL'), '4');
    expect(api.pcstring('SPELLMEM.0.0.1.0.FULLSCHOOL'), 'Evocation [Fire]');
    expect(api.pcvar('COUNT[SPELLSINBOOK.0.0.0]'), 0);
    expect(api.pcvar('COUNT[SPELLSINBOOK.0.2.1]'), 1);
    expect(api.pcstring('SPELLMEM.0.2.1.0.NAME'), 'Magic Missile');
    expect(api.pcstring('SPELLMEM.0.2.1.0.TIMES'), '2');
  });

  test('breakage 3b: the known row is read at the class level, not the caster level', () {
    final api = PcgenTokenContext(read(pcgText()), ds);
    expect(api.pcstring('SPELLLISTKNOWN.0.0'), '5', reason: 'class level 2; the caster level 4 row is 6');
    expect(api.pcstring('SPELLLISTKNOWN.0.1'), '2');
    expect(api.pcstring('SPELLLISTKNOWN.0.2'), '0', reason: 'the level 4 row has 1');
  });

  test('breakage: BONUS:STAT to plain BASESPELLSTAT raises the DC and the bonus spells', () {
    final plain = read(pcgText(cha: 16, spells: false)); // mod +3
    final keen = read(pcgText(cha: 16, feats: ['Keen Mind'], spells: false)); // 20: +5
    expect(plain.getSpellSaveDC(1, 'Sorcerer'), 14);
    expect(keen.getSpellSaveDC(1, 'Sorcerer'), 16);
    expect(plain.getSpellsPerDay('Sorcerer'), [6, 4 + 1], reason: '1 + (3 - 1) / 4');
    expect(keen.getSpellsPerDay('Sorcerer'), [6, 4 + 2], reason: '1 + (5 - 1) / 4');
  });

  test("prepare and unprepare (FP-68) work with Java's book numbers", () {
    final c = read(pcgText());
    final data = c.toJson();
    prepareSpell(data, name: 'Burning Hands', cls: 'Sorcerer', level: 1, book: 'Ready List');
    var api = PcgenTokenContext(c, ds);
    expect(api.pcvar('COUNT[SPELLBOOKS]'), 4);
    expect(api.pcstring('SPELLBOOKNAME.3'), 'Ready List');
    expect(api.pcvar('COUNT[SPELLSINBOOK.0.3.1]'), 1);
    expect(api.pcvar('COUNT[SPELLSINBOOK.0.2.1]'), 1, reason: 'the other list is untouched');
    prepareSpell(data, name: 'Magic Missile', cls: 'Sorcerer', level: 1); // Prepared Spells
    api = PcgenTokenContext(c, ds);
    expect(api.pcstring('SPELLMEM.0.2.1.0.TIMES'), '3');
    unprepareSpell(data, name: 'Burning Hands', cls: 'Sorcerer', level: 1, book: 'Ready List');
    api = PcgenTokenContext(c, ds);
    expect(api.pcvar('COUNT[SPELLSINBOOK.0.3.1]'), 0);
  });

  test('save and reload: the spell lines are written back as read, the books the same', () {
    final c = read(pcgText());
    final text = PCGCharacterIO.write(c);
    List<String> spellLines(String t) =>
        t.split(RegExp(r'\r?\n')).where((l) => l.startsWith('SPELLNAME:') || l.startsWith('SPELLBOOK:')).toList();
    expect(spellLines(text), _spellLines, reason: 'the book change must not alter the saved file');
    final back = read(text);
    expect(spellLines(PCGCharacterIO.write(back)), _spellLines);
    final a = PcgenTokenContext(c, ds), b = PcgenTokenContext(back, ds);
    for (final t in [
      'SPELLBOOKNAME.2', 'SPELLMEM.0.0.1.0.NAME', 'SPELLMEM.0.0.1.1.NAME',
      'SPELLMEM.0.2.1.0.TIMES', 'SPELLLISTKNOWN.0.1', 'SPELLLISTCAST.0.1',
    ]) {
      expect(b.pcstring(t), a.pcstring(t), reason: t);
    }
    expect(b.pcvar('COUNT[SPELLBOOKS]'), 3);
  });

  testWidgets("breakage 7c: the Spells tab's known rows show the class's DC", (tester) async {
    final c = read(pcgText());
    addTearDown(() {
      currentCharacter.value = null;
      loadedDataSet.value = null;
    });
    loadedDataSet.value = ds;
    currentCharacter.value = c;
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SpellsInfoTab())));
    await tester.pumpAndSettle();
    expect(find.text('Burning Hands'), findsOneWidget);
    expect(find.text('DC 21'), findsWidgets, reason: "CHA 30, the Sorcerer's stat");
    expect(find.text('DC 11'), findsNothing, reason: 'without the class the DC is INT 10: 11');
  });
}
