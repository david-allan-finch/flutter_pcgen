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

// FP-212 part 2 R3: a token sheet's SKILLSIT loop over a character whose
// skill has a situation (SITUATION on the skill, BONUS:SITUATION from the
// race), loaded from a tiny LST fixture as skill_subskills_test.dart.
//
// The port's "no more items" is the last of the entries (skills and their
// situations). Java's SkillSitToken.java:111 compares the index, which walks
// the entries, with the number of skills, so an exists-only loop drops the
// trailing situations: JB-34, a deliberate difference.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/io/token_sheet/token_sheet_export.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/level_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP212SIT';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

final _files = <String, String>{
  'FILE_STAT': '''
Strength\tSORTKEY:1\tABB:STR\tKEY:STR\tSTATMOD:floor(SCORE/2)-5
Wisdom\tSORTKEY:2\tABB:WIS\tKEY:WIS\tSTATMOD:floor(SCORE/2)-5
''',
  'FILE_SKILL': '''
Climb\tKEYSTAT:STR\tUSEUNTRAINED:YES
Survival\tKEYSTAT:WIS\tUSEUNTRAINED:YES
Survival.MOD\tSITUATION:Underground|The Planes
''',
  'FILE_RACE': '''
Delver\tSIZE:M\tMOVE:Walk,30\tBONUS:SITUATION|Survival=Underground|2
''',
  'FILE_CLASS': '''
CLASS:Rogue\tHD:6\tTYPE:Base.PC\tSTARTSKILLPTS:8\tCSKILL:Climb|Survival
''',
};

const _pcg = [
  'PCGVERSION:2.0',
  'GAMEMODE:$_mode',
  'CHARACTERNAME:Delver',
  'STAT:STR|SCORE:10',
  'STAT:WIS|SCORE:10',
  'RACE:Delver',
  'CLASS:Rogue|LEVEL:1',
  'CLASSABILITIESLEVEL:Rogue=1|HITPOINTS:6|SKILLSGAINED:32|SKILLSREMAINING:32',
];

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    final gm = GameMode(_mode);
    gm.addSkillMultiplierLevel('4');
    LevelLoader.parseLine(gm, 'LEVEL:LEVEL\tMINXP:(LEVEL*LEVEL-LEVEL)*500\tCSKILLMAX:LEVEL+3\tCCSKILLMAX:(LEVEL+3)/2',
        1, Uri.parse('file:///level.lst'));
    SystemCollections.addToGameModeList(gm);
    tmp = Directory.systemTemp.createTempSync('fp212_sit_');
    final c = Campaign()
      ..setName('FP212 Situations')
      ..setKeyName('FP212 Situations');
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
    TokenSheetExport.javaBugs = {};
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  String export(String template) {
    final pc = PCGCharacterIO.read(_pcg.join('\n'), dataset: ds)..restoreFromDataset(ds);
    final f = File(p.join(tmp.path, 'csheet_sit.txt'))..writeAsStringSync(template);
    return TokenSheetExport(f.path).character(pc, dataset: ds);
  }

  const loop = '|FOR,%s,0,10,1,1|\n[|SKILLSIT.%s.NAME|]\n|ENDFOR|\nend\n';
  final nl = TokenSheetExport.lineSeparator;

  test('DELIBERATE DIFFERENCE JB-34: an exists-only SKILLSIT loop runs to the last situation; Java stops at the skill count', () {
    // Two skills and one situation with a bonus: three entries.
    expect(export('[|SKILLSIT.0.NAME|][|SKILLSIT.1.NAME|][|SKILLSIT.2.NAME|][|SKILLSIT.3.NAME|]\n'),
        '[Climb][Survival][Survival (Underground)][]$nl',
        reason: 'the fixture: The Planes has no bonus, so it is not listed');
    expect(export(loop), '[Climb]$nl[Survival]$nl[Survival (Underground)]${nl}end$nl');
    // The measure's switch: JB-34 copied stops at index 1 (2 skills - 1).
    TokenSheetExport.javaBugs = {'JB-34'};
    addTearDown(() => TokenSheetExport.javaBugs = {});
    expect(export(loop), '[Climb]$nl[Survival]${nl}end$nl');
  });
}
