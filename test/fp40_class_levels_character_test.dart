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

// FP-40 (FP-12 drafts C1b): a character's class gives the class line plus
// the level objects up to the character's level in that class, as Java's
// PCClassLevels 1..n. Before, level-line BONUS sat on the class and counted
// from level 1 (35e_Charlie's level-3 BONUS:STAT|STR|22 at level 2; Elwood's
// SweepLvl 2 for 1), and a level line's CSKILL was dropped.
// Loaded from LST text through the real class loader; nothing is saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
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
  late dynamic ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp40_');
    final cls = File(p.join(tmp.path, 'classes.lst'))
      ..writeAsStringSync([
        'CLASS:Sweeper\tHD:8\tTYPE:Base.PC\tMAXLEVEL:9\tDEFINE:SweepLvl|0'
            '\tDEFINE:ThirdOnly|0\tDEFINE:Every4|0\tBONUS:VAR|SweepLvl|1',
        '2\tCSKILL:Climb\tAUTO:WEAPONPROF|Longsword',
        '3\tBONUS:VAR|SweepLvl|1\tBONUS:VAR|ThirdOnly|4',
        '1:REPEATLEVEL:4\tBONUS:VAR|Every4|1',
      ].join('\n'));
    final sk = File(p.join(tmp.path, 'skills.lst'))..writeAsStringSync('Climb\tKEYSTAT:STR\n');
    final c = Campaign()..setName('FP40 Test');
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_CLASS'), CampaignSourceEntry(c, cls.uri.toString()));
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_SKILL'), CampaignSourceEntry(c, sk.uri.toString()));
    final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP40Mode');
    await loader.run();
    ds = loader.getDataSetFacade();
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  CharacterFacadeImpl sweeper(int levels) => CharacterFacadeImpl({
        'name': 'S',
        'gameMode': 'FP40Mode',
        'classLevels': [for (var i = 0; i < levels; i++) {'classKey': 'Sweeper'}],
      })
        ..restoreFromDataset(ds)
        ..rebuildBonuses(ds);

  test('a level-3 VAR bonus counts from level 3, beside the class line', () {
    expect(sweeper(1).getVariable('SweepLvl'), 1, reason: 'class line only');
    expect(sweeper(2).getVariable('SweepLvl'), 1);
    expect(sweeper(3).getVariable('SweepLvl'), 2);
    expect(sweeper(2).getVariable('ThirdOnly'), 0);
    expect(sweeper(5).getVariable('ThirdOnly'), 4);
  });

  test('REPEATLEVEL lines count once for each repeat the character has', () {
    expect(sweeper(1).getVariable('Every4'), 1);
    expect(sweeper(4).getVariable('Every4'), 1);
    expect(sweeper(5).getVariable('Every4'), 2);
    expect(sweeper(9).getVariable('Every4'), 3);
  });

  test("a level line's CSKILL is a class skill from that level", () {
    expect(sweeper(1).isClassSkill('Climb'), isFalse);
    expect(sweeper(2).isClassSkill('Climb'), isTrue);
  });

  test("a level line's AUTO:WEAPONPROF is had from that level", () {
    expect(sweeper(1).getWeaponProficiencies(), isNot(contains('Longsword')));
    expect(sweeper(2).getWeaponProficiencies(), contains('Longsword'));
  });
}
