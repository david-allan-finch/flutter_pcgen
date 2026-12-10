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

// FP-63 (G2, from FP-122's examples): a level's hit die as Java's
// HitPointFacet.getLevelHitDie (the class's HD, then the race's, each
// template's and the level line's HITDIE), and Java's load-time check
// (PCGIOHandler.sanityChecks): a level's HP read above its die is set to the
// die. Before, a familiar with "Half Hitdie" (HITDIE:%/2|CLASS.TYPE=Monster)
// kept its d8 roll of 8 where Java has 4.
// Loaded from LST text through the real loader; nothing is saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/hit_die_lock.dart';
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

const _sizes = [1, 2, 3, 4, 6, 8, 10, 12, 20, 100, 1000];

void main() {
  group('applyHitDieLock, every form of Java HitdieToken', () {
    int lock(String l, int die, {String cls = 'Animal', List<String> types = const ['Monster']}) =>
        applyHitDieLock(l, die, cls, types, _sizes);

    test('a fixed die; divide (integer), times, plus, minus', () {
      expect(lock('12', 8), 12);
      expect(lock('%/2', 8), 4);
      expect(lock('%/3', 8), 2);
      expect(lock('%*2', 8), 16);
      expect(lock('%+2', 8), 10);
      expect(lock('%-2', 8), 6);
    });

    test("steps on the game mode's die sizes: up to 12 at most, down to 4; H without a limit", () {
      expect(lock('%up1', 8), 10);
      expect(lock('%up3', 10), 12);
      expect(lock('%Hup2', 10), 20);
      expect(lock('%down1', 8), 6);
      expect(lock('%down3', 6), 4);
      expect(lock('%Hdown3', 6), 2);
    });

    test('|CLASS= and |CLASS.TYPE= limit it to that class (all the types)', () {
      expect(lock('%/2|CLASS.TYPE=Monster', 8), 4);
      expect(lock('%/2|CLASS.TYPE=Monster', 8, cls: 'Fighter', types: ['Base', 'PC']), 8);
      expect(lock('%/2|CLASS.TYPE=Monster.Base', 8), 8);
      expect(lock('6|CLASS=animal', 8), 6);
      expect(lock('6|CLASS=Fighter', 8), 8);
    });

    test('a value that does not parse changes nothing', () {
      expect(lock('%/0', 8), 8);
      expect(lock('%up5', 8), 8);
      expect(lock('x', 8), 8);
    });
  });

  group("the load-time cap, as Java's", () {
    late Directory tmp;
    late DataSet ds;

    setUpAll(() async {
      tmp = Directory.systemTemp.createTempSync('fp63hd_');
      File lst(String name, List<String> lines) =>
          File(p.join(tmp.path, name))..writeAsStringSync(lines.join('\n'));
      final files = <String, File>{
        'FILE_CLASS': lst('classes.lst', [
          'CLASS:Animal\tHD:8\tTYPE:Monster',
          'CLASS:Fighter\tHD:10\tTYPE:Base.PC',
          'CLASS:Brawler\tHD:8\tTYPE:Base.PC',
          '2\tHITDIE:12',
          'CLASS:Arcanist\tHD:6\tTYPE:Base.PC\tBONUS:HD|MAX|2',
          'CLASS:Bard\tHD:6\tTYPE:Base.PC',
          '1\tBONUS:HD|MAX|3',
          'CLASS:Brute\tHD:6\tTYPE:Base.PC\tBONUS:HD|MAX|5|PRERACE:1,Ogre',
        ]),
        'FILE_RACE': lst('races.lst', ['Lizard\tSIZE:T', 'Ogre\tSIZE:L\tHITDIE:%up1']),
        'FILE_TEMPLATE': lst('templates.lst', ['Half Hitdie\tHITDIE:%/2|CLASS.TYPE=Monster\tVISIBLE:NO']),
      };
      final c = Campaign()..setName('FP63 HD');
      for (final e in files.entries) {
        c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, e.value.uri.toString()));
      }
      final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP63HD');
      await loader.run();
      ds = loader.getDataSetFacade() as DataSet;
    });
    tearDownAll(() {
      try {
        tmp.deleteSync(recursive: true);
      } on FileSystemException {/* a load may still hold a file */}
    });

    CharacterFacadeImpl read(String race, List<String> lines) {
      final c = PCGCharacterIO.read([
        'PCGVERSION:2.0',
        'CHARACTERNAME:HD',
        'STAT:CON|SCORE:10',
        'RACE:$race',
        ...lines,
      ].join('\n'), dataset: ds);
      return c..rebuildBonuses(ds);
    }

    List<int> hps(CharacterFacadeImpl c) =>
        [for (final l in c.toJson()['classLevels'] as List) (l as Map)['hp'] as int];

    test('a familiar with Half Hitdie: d8 halved to d4, the read 8 set to 4', () {
      final c = read('Lizard', [
        'CLASS:Animal|LEVEL:1',
        'CLASSABILITIESLEVEL:Animal=1|HITPOINTS:8',
        'TEMPLATESAPPLIED:[NAME:Half Hitdie]',
      ]);
      expect(c.levelHitDie(ds, ds.classes.firstWhere((k) => k.getKeyName() == 'Animal'), 1), 4);
      expect(hps(c), [4]);
      expect(PCGCharacterIO.write(c), contains('CLASSABILITIESLEVEL:Animal=1|HITPOINTS:4'), reason: 'saved fixed, as Java');
    });

    test("the template's CLASS.TYPE limit: a Fighter level keeps its d10 roll", () {
      final c = read('Lizard', [
        'CLASS:Fighter|LEVEL:1',
        'CLASSABILITIESLEVEL:Fighter=1|HITPOINTS:10',
        'TEMPLATESAPPLIED:[NAME:Half Hitdie]',
      ]);
      expect(hps(c), [10]);
    });

    test("the race's HITDIE and a level line's: d8 up one step is d10; level 2 of Brawler is d12", () {
      final c = read('Ogre', [
        'CLASS:Brawler|LEVEL:2',
        'CLASSABILITIESLEVEL:Brawler=1|HITPOINTS:12',
        'CLASSABILITIESLEVEL:Brawler=2|HITPOINTS:12',
      ]);
      expect(hps(c), [10, 12]);
    });

    test('a roll at or under the die is kept', () {
      final c = read('Lizard', ['CLASS:Animal|LEVEL:2', 'CLASSABILITIESLEVEL:Animal=1|HITPOINTS:8',
          'CLASSABILITIESLEVEL:Animal=2|HITPOINTS:3']);
      expect(hps(c), [8, 3]);
    });

    test("review F1: the cap is the die plus the class's BONUS:HD|MAX (Java getBonusTo)", () {
      final c = read('Lizard', ['CLASS:Arcanist|LEVEL:2', 'CLASSABILITIESLEVEL:Arcanist=1|HITPOINTS:8',
          'CLASSABILITIESLEVEL:Arcanist=2|HITPOINTS:9']);
      expect(hps(c), [8, 8], reason: 'd6 + 2: 8 is legal, 9 is cut to 8');
    });

    test('review F1: a level line BONUS:HD|MAX counts only for the levels above it, as Java (lvl < asLevel)', () {
      final c = read('Lizard', ['CLASS:Bard|LEVEL:2', 'CLASSABILITIESLEVEL:Bard=1|HITPOINTS:9',
          'CLASSABILITIESLEVEL:Bard=2|HITPOINTS:9']);
      expect(hps(c), [6, 9]);
    });

    test("review F1: the bonus's PREs are judged", () {
      List<int> brute(String race) => hps(read(race, ['CLASS:Brute|LEVEL:1', 'CLASSABILITIESLEVEL:Brute=1|HITPOINTS:11']));
      expect(brute('Ogre'), [11]);
      expect(brute('Lizard'), [6]);
    });
  });
}
