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

// FP-20 follow-ups from review, and FP-40:
// - A class whose level lines carry .REPLACE bonuses (as Bull Lord in
//   mazeminotaur_classes.lst:74-78), loaded from real LST text through the
//   class loader. FP-20 kept an interim per-class max; since FP-40 each
//   level line counts from its level and they add, as in Java.
// - N1: the game-mode STUB line is printed, once per character.
import 'dart:async';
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
  setUp(() => tmp = Directory.systemTemp.createTempSync('fp20_class_'));
  tearDown(() => tmp.deleteSync(recursive: true));

  /// A dataset with one class, Bull Lord as mazeminotaur_classes.lst has it:
  /// no class-line BAB, and +1 Base.REPLACE on levels 2, 3, 5, 6 and 8.
  Future<dynamic> bullLordData() async {
    final f = File(p.join(tmp.path, 'classes.lst'))
      ..writeAsStringSync([
        'CLASS:Bull Lord Test\tHD:8\tTYPE:PC.Prestige\tMAXLEVEL:9',
        for (final l in [2, 3, 5, 6, 8]) '$l\tBONUS:COMBAT|BASEAB|1|TYPE=Base.REPLACE',
        // As Ruffian (ahb_classes_npc.lst:19): two Base.REPLACE on the class
        // line, which add in Java; plus one level-line bonus.
        'CLASS:Ruffian Test\tHD:6\tTYPE:Base.NPC\tMAXLEVEL:20'
            '\tBONUS:COMBAT|BASEAB|1|TYPE=Base.REPLACE\tBONUS:COMBAT|BASEAB|2|TYPE=Base.REPLACE',
        '3\tBONUS:COMBAT|BASEAB|1|TYPE=Base.REPLACE',
      ].join('\n'));
    final c = Campaign()..setName('FP20 Test');
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_CLASS'),
        CampaignSourceEntry(c, f.uri.toString()));
    final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP20Mode');
    await loader.run();
    return loader.getDataSetFacade();
  }

  CharacterFacadeImpl character(String cls, int levels) => CharacterFacadeImpl({
        'name': 'B',
        'gameMode': 'FP20Mode',
        'classLevels': [for (var i = 0; i < levels; i++) {'classKey': cls}],
      });
  CharacterFacadeImpl bullLord(int levels) => character('Bull Lord Test', levels);

  test('class-line .REPLACE bonuses add; the level-3 line adds from level 3 '
      '(Ruffian-like class)', () async {
    final ds = await bullLordData();
    expect((character('Ruffian Test', 1)..restoreFromDataset(ds)).getBABInt(), 3,
        reason: 'class line 1 + 2; the level-3 line not yet');
    expect((character('Ruffian Test', 3)..restoreFromDataset(ds)).getBABInt(), 4,
        reason: 'class line 1 + 2, level line 1');
  });

  // FP-40: Java's values. Bull Lord has +1 Base.REPLACE on levels 2, 3, 5, 6
  // and 8; a character has the levels up to its own, and they add.
  test('level-line .REPLACE BAB counts each line from its level, as Java', () async {
    final ds = await bullLordData();
    const java = {1: 0, 2: 1, 3: 2, 4: 2, 5: 3, 6: 4, 7: 4, 8: 5};
    for (final e in java.entries) {
      final c = bullLord(e.key)..restoreFromDataset(ds);
      expect(c.getBABInt(), e.value, reason: 'Bull Lord ${e.key}');
    }
  });

  test('a character whose game mode is not loaded prints the BONUSSTACKS '
      'STUB once (review N1)', () async {
    final ds = await bullLordData();
    final printed = <String>[];
    final c = bullLord(2);
    runZoned(() {
      c.restoreFromDataset(ds);
      c.rebuildBonuses(ds);
    }, zoneSpecification: ZoneSpecification(print: (_, _, _, line) => printed.add(line)));
    final stubs = printed.where((l) => l.contains('BONUSSTACKS')).toList();
    expect(stubs, ['PCGen STUB: game mode "FP20Mode" not loaded; '
        'BONUSSTACKS unknown, so no typed bonus stacks by type']);
  });
}
