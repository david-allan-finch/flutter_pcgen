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

// FP-63: a follower's companion mods apply to its master, as Java's
// PlayerCharacter.setCalcFollowerBonus: every mod of the follower's type
// whose MASTERBONUSRACE names the follower's race. Before, the mods were read
// but not kept, and nothing applied them (25 Dragon's Delve masters have a
// cat familiar, whose mod grants "Master Granted / Companion ~ Cat").
// Loaded from LST text through the real loader; nothing is saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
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
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp63_');
    File lst(String name, List<String> lines) =>
        File(p.join(tmp.path, name))..writeAsStringSync(lines.join('\n'));
    final files = <String, File>{
      'FILE_ABILITY_CATEGORY': lst('cats.lst', [
        'ABILITYCATEGORY:Internal\tCATEGORY:Internal\tVISIBLE:NO',
      ]),
      'FILE_ABILITY': lst('abilities.lst', [
        'Master Granted / Companion ~ Cat\tCATEGORY:Internal\tTYPE:Familiar\tBONUS:SKILL|Move Silently|3',
      ]),
      'FILE_SKILL': lst('skills.lst', ['Move Silently\tKEYSTAT:DEX', 'Listen\tKEYSTAT:WIS']),
      'FILE_COMPANION_MOD': lst('mods.lst', [
        'MASTERBONUSRACE:Companion ~ Cat\tTYPE:Familiar\tABILITY:Internal|AUTOMATIC|Master Granted / Companion ~ Cat',
        'MASTERBONUSRACE:Companion ~ Owl\tTYPE:Familiar\tBONUS:SKILL|Listen|3',
        'MASTERBONUSRACE:Companion ~ Cat\tTYPE:Animal Companion\tBONUS:SKILL|Listen|5',
      ]),
    };
    final c = Campaign()..setName('FP63 Test');
    for (final e in files.entries) {
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, e.value.uri.toString()));
    }
    final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP63Mode');
    await loader.run();
    ds = loader.getDataSetFacade() as DataSet;
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  // Followers whose file was found (as PCGCharacterIO.read marks them).
  CharacterFacadeImpl master(List<Map<String, String>> companions) => CharacterFacadeImpl({
        'name': 'M',
        'gameMode': 'FP63Mode',
        'companions': [for (final c in companions) {...c, 'found': true}],
      })
        ..restoreFromDataset(ds)
        ..rebuildBonuses(ds);

  test('the companion mods are kept in the data set', () {
    expect(ds.companionMods.length, 3);
  });

  test("a cat familiar's mod grants its master the ability and its bonus (race key case ignored)", () {
    final m = master([{'name': 'Tibbs', 'type': 'Familiar', 'race': 'COMPANION ~ CAT'}]);
    expect(m.followerCompanionMods(ds).length, 1);
    expect(m.getShownGrantedAbilities().map((a) => a.getKeyName()), contains('Master Granted / Companion ~ Cat'));
    expect(m.getSkillBonus('Move Silently', 'Move Silently'), 3);
    expect(m.getSkillBonus('Listen', 'Listen'), 0, reason: "the owl's and the animal companion's mods do not apply");
  });

  test("a mod's own BONUS applies to the master; type and race must both match", () {
    expect(master([{'name': 'Hoot', 'type': 'familiar', 'race': 'Companion ~ Owl'}]).getSkillBonus('Listen', 'Listen'), 3);
    expect(master([{'name': 'Rex', 'type': 'Follower', 'race': 'Companion ~ Cat'}]).followerCompanionMods(ds), isEmpty);
    expect(master(const []).getSkillBonus('Move Silently', 'Move Silently'), 0);
  });

  group("as Java, a follower counts only when its FILE is found (makeFilenameAbsolute)", () {
    late Directory dir;
    setUp(() => dir = Directory(p.join(tmp.path, 'chars'))..createSync(recursive: true));

    CharacterFacadeImpl read(String file, {String? path, String? pcgDir}) {
      final c = PCGCharacterIO.read([
        'PCGVERSION:2.0',
        'CHARACTERNAME:M',
        'FOLLOWER:Tibbs|TYPE:Familiar|RACE:COMPANION ~ CAT|HITDICE:0|FILE:$file',
      ].join('\n'), dataset: ds, path: path, pcgDir: pcgDir);
      return c..rebuildBonuses(ds);
    }

    test('next to the character file', () {
      File(p.join(dir.path, 'Tibbs.pcg')).writeAsStringSync('x');
      final m = read('Tibbs.pcg', path: p.join(dir.path, 'Master.pcg'));
      expect(m.getSkillBonus('Move Silently', 'Move Silently'), 3);
    });

    test('in the characters folder, or as an absolute path', () {
      final other = Directory(p.join(tmp.path, 'pcgdir'))..createSync();
      File(p.join(other.path, 'Puss.pcg')).writeAsStringSync('x');
      expect(read('Puss.pcg', path: p.join(dir.path, 'Master.pcg'), pcgDir: other.path)
          .getSkillBonus('Move Silently', 'Move Silently'), 3);
      expect(read(p.join(other.path, 'Puss.pcg')).getSkillBonus('Move Silently', 'Move Silently'), 3);
    });

    test('not found (or read with no path): no follower, no mods; the line is still written back', () {
      final m = read('Gone.pcg', path: p.join(dir.path, 'Master.pcg'));
      expect(m.getSkillBonus('Move Silently', 'Move Silently'), 0);
      expect(read('Tibbs.pcg').getSkillBonus('Move Silently', 'Move Silently'), 0);
      expect(PCGCharacterIO.write(m), contains('FOLLOWER:Tibbs|TYPE:Familiar'));
    });
  });

  group("the FOLLOWER line as Java's appendFollowerLines / parseFollowerLine", () {
    List<String> saved(String line) => [
          for (final l in PCGCharacterIO.write(PCGCharacterIO.read(['PCGVERSION:2.0', 'CHARACTERNAME:M', line].join('\n')))
              .split(RegExp(r'\r?\n')))
            if (l.startsWith('FOLLOWER:')) l,
        ];

    test("read and written back unchanged: encoded texts, the race in capitals, HITDICE as read", () {
      const l = 'FOLLOWER:Mr&pipe; Whiskers|TYPE:Animal Companion|RACE:COMPANION ~ CAT|HITDICE:4|FILE:pets&pipe;cat.pcg';
      expect(saved(l), [l]);
    });

    test('the texts are decoded when read', () {
      final c = PCGCharacterIO.read(['PCGVERSION:2.0', 'CHARACTERNAME:M',
          'FOLLOWER:Mr&pipe; Whiskers|TYPE:Familiar|RACE:Companion ~ Cat|HITDICE:2|FILE:a&colon;b.pcg'].join('\n'));
      final f = (c.toJson()['companions'] as List).single as Map;
      expect([f['name'], f['file'], f['hitDice']], ['Mr| Whiskers', 'a:b.pcg', 2]);
    });

    test('FILE: is written even when empty; a race key is written in capitals', () {
      expect(saved('FOLLOWER:Rex|TYPE:Follower|RACE:Companion ~ Dog|HITDICE:0|FILE:'),
          ['FOLLOWER:Rex|TYPE:Follower|RACE:COMPANION ~ DOG|HITDICE:0|FILE:']);
    });
  });
}
