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

// FP-153 point 1: the races and classes to choose from, and whether the
// character qualifies, from the facade as Java (pcgen-java 798dca368e):
// - DataSet.initLists: only races and classes visible to display (VISIBLE);
// - CharacterFacadeImpl.isQualifiedFor(Race / PCClass): the object's PREs,
//   a class always when the CLASSPRE rule is on (PCClass.qualifies);
// - InfoFactory.getNumMonsterClassLevels (the Race tab's "No Racial HD");
// - validateAddLevel: not qualified, or MAXLEVEL reached unless LEVELCAP.
// Before, the tabs listed every race and class, judged no PRE and filtered
// on a fixed list of types in the widget.
// Tiny data in a temp folder and game modes made here; nothing is saved.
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

const _mode = 'FP153A';
const _modeFree = 'FP153B'; // CLASSPRE and LEVELCAP on

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _files = <String, String>{
  'FILE_STAT': '''
Strength\tSORTKEY:1\tABB:STR\tKEY:STR\tSTATMOD:floor(SCORE/2)-5
Intelligence\tSORTKEY:2\tABB:INT\tKEY:INT\tSTATMOD:floor(SCORE/2)-5
''',
  'FILE_RACE': '''
Human\tSIZE:M\tMOVE:Walk,30
Elf\tSIZE:M\tMOVE:Walk,30\tPRESTAT:1,INT=12
Hill Giant\tSIZE:M\tMOVE:Walk,30\tMONSTERCLASS:Giant:4
Hidden Race\tSIZE:M\tMOVE:Walk,30\tVISIBLE:NO
''',
  'FILE_SIZE': 'Medium\tABB:M\tDISPLAYNAME:Medium\tISDEFAULTSIZE:Y\n',
  'FILE_CLASS': '''
CLASS:Fighter\tHD:10\tTYPE:Base.PC
CLASS:Wizard\tHD:4\tTYPE:Base.PC\tPRESTAT:1,INT=13
CLASS:Capped\tHD:6\tTYPE:Base.PC\tMAXLEVEL:1
CLASS:Hidden Class\tHD:6\tTYPE:Base.PC\tVISIBLE:NO
''',
};

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    SystemCollections.addToGameModeList(GameMode(_mode));
    SystemCollections.addToGameModeList(GameMode(_modeFree)..ruleDefaults.addAll({'CLASSPRE': true, 'LEVELCAP': true}));
    tmp = Directory.systemTemp.createTempSync('fp153_');
    final c = Campaign()
      ..setName('FP153 Test')
      ..setKeyName('FP153 Test');
    c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), _mode);
    var n = 0;
    for (final e in _files.entries) {
      final f = File(p.join(tmp.path, 'f${n++}.lst'))..writeAsStringSync(e.value);
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, f.uri.toString()));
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

  CharacterFacadeImpl load({String mode = _mode, int intScore = 10}) => PCGCharacterIO.read(
          ['PCGVERSION:2.0', 'GAMEMODE:$mode', 'CHARACTERNAME:FP153', 'STAT:STR|SCORE:10', 'STAT:INT|SCORE:$intScore', 'RACE:Human']
              .join('\n'),
          dataset: ds)
      ..restoreFromDataset(ds);

  List<String> keys(Iterable<dynamic> l) => [for (final o in l) o.getKeyName() as String];

  test('the races and classes listed are those visible to display (VISIBLE:NO left out)', () {
    final c = load();
    expect(keys(c.availableRaces()), ['Human', 'Elf', 'Hill Giant']);
    expect(keys(c.availableClasses()), ['Fighter', 'Wizard', 'Capped']);
  });

  test("a race's PREs decide whether the character qualifies, and its monster levels are MONSTERCLASS's", () {
    Iterable<bool> q(CharacterFacadeImpl c) => [for (final r in c.availableRaces()) c.isQualifiedForRace(r)];
    expect(q(load()), [true, false, true]);
    expect(q(load(intScore: 14)), [true, true, true]);
    expect([for (final r in load().availableRaces()) load().raceMonsterLevels(r)], [0, 0, 4]);
  });

  test("a class's PREs decide, unless the game mode's CLASSPRE rule is on", () {
    bool wizard(CharacterFacadeImpl c) => c.isQualifiedForClass(ds.findClass('Wizard')!);
    expect(wizard(load()), isFalse);
    expect(wizard(load(intScore: 13)), isTrue);
    expect(wizard(load(mode: _modeFree)), isTrue);
  });

  test("adding a level is refused with Java's message when not qualified or at MAXLEVEL (not with LEVELCAP)", () {
    final c = load();
    expect(c.addClassLevel(ds.findClass('Wizard')!), 'You are not qualified to take the class');
    expect(c.getClassLevel(ds.findClass('Wizard')!), 0);
    expect(c.addClassLevel(ds.findClass('Capped')!), isNull);
    expect(c.addClassLevel(ds.findClass('Capped')!), 'Maximum level is 1');
    expect(c.getClassLevel(ds.findClass('Capped')!), 1);
    final free = load(mode: _modeFree);
    expect(free.addClassLevel(ds.findClass('Capped')!), isNull);
    expect(free.addClassLevel(ds.findClass('Capped')!), isNull);
    expect(free.getClassLevel(ds.findClass('Capped')!), 2);
  });
}
