// FP-132: classlevel("APPLIEDAS=NONEPIC") in a class's BAB counts the
// class's levels among the character's first MAXNONEPICLEVEL + 1 levels, in
// the order they were taken (Java ClassLevelCommand: BEFORELEVEL = max + 1,
// PlayerCharacter.getLevelBefore). A Sorcerer 19 / Rogue 4 who took the
// Rogue levels early has 16 non-epic Sorcerer levels: BAB 8 + 3 = 11, not
// 9 + 3. Java 798's exports keep the saves on all the levels. A game mode
// without MAXNONEPICLEVEL has no limit. In memory and a temp folder only.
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

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  late Directory tmp;
  final sets = <String, DataSet>{};

  setUpAll(() async {
    SystemCollections.addToGameModeList(GameMode('FP132Epic')..setMaxNonEpicLevel(19));
    SystemCollections.addToGameModeList(GameMode('FP132NoEpic'));
    tmp = Directory.systemTemp.createTempSync('fp132_bab_');
    File write(String name, List<String> lines) =>
        File(p.join(tmp.path, name))..writeAsStringSync(lines.join('\n'));
    final files = {
      'FILE_CLASS': write('classes.lst', [
        'CLASS:Sorcerer\tHD:4\tTYPE:Base.PC\tMAXLEVEL:20'
            '\tBONUS:COMBAT|BASEAB|classlevel("APPLIEDAS=NONEPIC")/2|TYPE=Base.REPLACE'
            '\tBONUS:SAVE|BASE.Will|classlevel("APPLIEDAS=NONEPIC")/2+2',
        'CLASS:Rogue\tHD:6\tTYPE:Base.PC\tMAXLEVEL:20'
            '\tBONUS:COMBAT|BASEAB|classlevel("APPLIEDAS=NONEPIC")*3/4|TYPE=Base.REPLACE'
            '\tBONUS:SAVE|BASE.Will|classlevel("APPLIEDAS=NONEPIC")/3',
      ]),
      'FILE_RACE': write('races.lst', ['Gnome\tSIZE:S']),
    };
    for (final gm in ['FP132Epic', 'FP132NoEpic']) {
      final c = Campaign()..setName('FP132 $gm');
      for (final e in files.entries) {
        c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, e.value.uri.toString()));
      }
      final loader = SourceFileLoader(_QuietDelegate(), [c], gm);
      await loader.run();
      sets[gm] = loader.getDataSetFacade() as DataSet;
    }
  });
  tearDownAll(() => tmp.deleteSync(recursive: true));

  // Sorcerer 1, Rogue 1-2, Sorcerer 2-5, Rogue 3, Sorcerer 6-11, Rogue 4,
  // Sorcerer 12-19: the first 20 levels are 16 Sorcerer and 4 Rogue.
  const order = [
    'Sorcerer', 'Rogue', 'Rogue', 'Sorcerer', 'Sorcerer', 'Sorcerer', 'Sorcerer', 'Rogue',
    'Sorcerer', 'Sorcerer', 'Sorcerer', 'Sorcerer', 'Sorcerer', 'Sorcerer', 'Rogue',
    'Sorcerer', 'Sorcerer', 'Sorcerer', 'Sorcerer', 'Sorcerer', 'Sorcerer', 'Sorcerer', 'Sorcerer',
  ];

  CharacterFacadeImpl character(String gm, List<String> levels) {
    final ds = sets[gm]!;
    final n = <String, int>{};
    final lines = [
      for (final c in levels) 'CLASSABILITIESLEVEL:$c=${n[c] = (n[c] ?? 0) + 1}|HITPOINTS:4',
    ];
    return PCGCharacterIO.read([
      'PCGVERSION:2.0',
      'CHARACTERNAME:FP132',
      'GAMEMODE:$gm',
      'RACE:Gnome',
      for (final e in n.entries) 'CLASS:${e.key}|LEVEL:${e.value}',
      ...lines,
    ].join('\n'), dataset: ds)
      ..restoreFromDataset(ds)
      ..rebuildBonuses(ds);
  }

  int will(CharacterFacadeImpl c) => c.savePart('Will', 'BASE')!;

  test('BAB counts each class in the first MAXNONEPICLEVEL + 1 levels, in the order taken', () {
    final c = character('FP132Epic', order);
    expect(c.nonEpicClassLevels(), {'Sorcerer': 16, 'Rogue': 4});
    expect(c.getBABInt(), 8 + 3);
  });

  test('the order matters: the same classes with the Rogue levels last', () {
    final c = character('FP132Epic', [for (var i = 0; i < 19; i++) 'Sorcerer', for (var i = 0; i < 4; i++) 'Rogue']);
    expect(c.nonEpicClassLevels(), {'Sorcerer': 19, 'Rogue': 1});
    expect(c.getBABInt(), 9 + 0);
  });

  test("the saves keep all the levels (Java 798's exports)", () {
    expect(will(character('FP132Epic', order)), 19 ~/ 2 + 2 + 4 ~/ 3);
  });

  test('no MAXNONEPICLEVEL: no limit', () {
    final c = character('FP132NoEpic', order);
    expect(c.nonEpicClassLevels(), isEmpty);
    expect(c.getBABInt(), 9 + 3);
  });
}
