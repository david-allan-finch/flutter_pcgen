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

// FP-65 D1 review fixes, on a tiny data set made from LST text in a temp
// folder; nothing is saved.
// - F2: Pathfinder's Intelligence line gives skill points through
//   `var("STAT.3.MOD.NOEQUIP.NOTEMP")` (cr__stats.lst). The formula context
//   read that name as 0, so a Pathfinder character's pool lost INT once D1
//   took the Skills tab's own INT term out.
// - N1: the grapple takes the size line's TOHIT.GRAPPLE (Small: -4 on top
//   of the size's +1, as Java's AttackInfo), not the size's AC alone.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _mode = 'FP65DR';

const _stats = '''
Strength\tSORTKEY:1\tABB:STR\tKEY:STR\tSTATMOD:floor(SCORE/2)-5
Dexterity\tSORTKEY:2\tABB:DEX\tKEY:DEX\tSTATMOD:floor(SCORE/2)-5
Constitution\tSORTKEY:3\tABB:CON\tKEY:CON\tSTATMOD:floor(SCORE/2)-5
Intelligence\tSORTKEY:4\tABB:INT\tKEY:INT\tSTATMOD:floor(SCORE/2)-5\tDEFINE:BonusRetroSkillPoints|0\tBONUS:MODSKILLPOINTS|NUMBER|var("STAT.3.MOD.NOEQUIP.NOTEMP")+BonusRetroSkillPoints
''';

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp65dr_');
    final c = Campaign()
      ..setName('FP65DR')
      ..setKeyName('FP65DR');
    c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), _mode);
    void file(String key, String text) {
      final f = File(p.join(tmp.path, '$key.lst'))..writeAsStringSync(text);
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(key), CampaignSourceEntry(c, f.uri.toString()));
    }

    file('FILE_STAT', _stats);
    file('FILE_RACE', 'Plainfolk\tSIZE:M\tMOVE:Walk,30\nSmallfolk\tSIZE:S\tMOVE:Walk,20');
    // FP-105: the 3.5e size line (rsrd__size.lst), where the size's AC,
    // attack and grapple come from; before, a table in the code.
    file('FILE_SIZE', 'Medium\tABB:M\tISDEFAULTSIZE:Y\nSmall\tABB:S\n'
        'S.MOD\tBONUS:COMBAT|AC|1|TYPE=Size\tBONUS:COMBAT|TOHIT|1|TYPE=SIZE\tBONUS:COMBAT|TOHIT.GRAPPLE|-5|TYPE=Size');
    final l = SourceFileLoader(_QuietDelegate(), [c], _mode);
    await l.run();
    ds = l.getDataSetFacade() as DataSet;
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  CharacterFacadeImpl make(int intScore, {String race = 'Plainfolk', String mode = _mode}) =>
      CharacterFacadeImpl({
        'name': 'T',
        'gameMode': mode,
        'raceKey': race,
        'statScores': {'INT': intScore},
      })
        ..restoreFromDataset(ds)
        ..rebuildBonuses(ds);

  test("review F2: Pathfinder's Intelligence line gives INT's modifier as skill points", () {
    expect(make(16).getVariable('STAT.3.MOD.NOEQUIP.NOTEMP'), 3);
    expect(make(16).getSkillPointBonus(), 3, reason: 'the term read 0');
    expect(make(8).getSkillPointBonus(), -1);
    expect(make(16).getVariable('STAT.3'), 16);
  });

  test("review N1: a Small 3.5e character's grapple takes the size line's TOHIT.GRAPPLE (-5)", () {
    final small = make(10, race: 'Smallfolk', mode: '35e');
    final t = PcgenTokenContext(small, ds);
    expect(t.pcstring('ATTACK.GRAPPLE.TOTAL'), '-4', reason: 'BAB 0, size +1, grapple -5; the port gave +1');
    expect(t.pcstring('ATTACK.GRAPPLE.SIZE'), '-4', reason: "Java's getSizeToken");
    expect(t.pcstring('ATTACK.GRAPPLE.MISC'), '+0');
    expect(t.pcstring('ATTACK.MELEE.SIZE'), '+1');
    expect(PcgenTokenContext(make(10, mode: '35e'), ds).pcstring('ATTACK.GRAPPLE.TOTAL'), '+0', reason: 'Medium');
    // FP-105: the size line decides, not the game mode's name: Pathfinder's
    // (no TOHIT.GRAPPLE) and Modern's are in test/size_lines_test.dart.
  });
}
