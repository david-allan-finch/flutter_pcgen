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

// FP-128: age sets from the bio sets, as Java. The data's BIOSET files are
// merged into the game mode's bio set (BioSetLoader), the AGESET lines keep
// their BONUS tokens, the character's age set comes from the race's BASEAGE
// list and the age (AgeSetFacet), and its bonuses count (Java adds the age
// set to getBonusContainerList). Before, the BIOSET files were not loaded
// and the age set index was always 0, so a Human of 67 had no -3 physical
// and +2 mental.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/bio_set.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/bio_set_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _mode = 'FP128Mode';

// As the 3.5e data's biosettings (rsrd): four sets, the bonuses on 1 to 3.
const _bio = '''
AGESET:0|Adulthood
RACENAME:Human%\tBASEAGE:15\tMAXAGE:34
RACENAME:Elf%\tBASEAGE:110\tMAXAGE:174
AGESET:1|Middle Age\tBONUS:STAT|STR,CON,DEX|-1\tBONUS:STAT|INT,WIS,CHA|1
RACENAME:Human%\tBASEAGE:35\tMAXAGE:52
RACENAME:Elf%\tBASEAGE:175\tMAXAGE:262
AGESET:2|Old\tBONUS:STAT|STR,CON,DEX|-3\tBONUS:STAT|INT,WIS,CHA|2
RACENAME:Human%\tBASEAGE:53\tMAXAGE:69
RACENAME:Elf%\tBASEAGE:263\tMAXAGE:349
AGESET:3|Venerable\tBONUS:STAT|STR,CON,DEX|-6\tBONUS:STAT|INT,WIS,CHA|3
RACENAME:Human%\tBASEAGE:70\tMAXAGE:110
RACENAME:Elf%\tBASEAGE:350\tMAXAGE:500
''';

// A second file, loaded after: its AGESET:1 is not the first, so it stays
// out (Java keeps the first set per region and index).
const _bio2 = '''
AGESET:1|Middle Age\tBONUS:STAT|STR|-5
RACENAME:Dwarf%\tBASEAGE:40
''';

const _stats = '''
Strength\tSORTKEY:1\tABB:STR\tKEY:STR\tSTATMOD:floor(SCORE/2)-5
Dexterity\tSORTKEY:2\tABB:DEX\tKEY:DEX\tSTATMOD:floor(SCORE/2)-5
Constitution\tSORTKEY:3\tABB:CON\tKEY:CON\tSTATMOD:floor(SCORE/2)-5
Intelligence\tSORTKEY:4\tABB:INT\tKEY:INT\tSTATMOD:floor(SCORE/2)-5
Wisdom\tSORTKEY:5\tABB:WIS\tKEY:WIS\tSTATMOD:floor(SCORE/2)-5
Charisma\tSORTKEY:6\tABB:CHA\tKEY:CHA\tSTATMOD:floor(SCORE/2)-5
''';

const _races = '''
Human\tSIZE:M\tMOVE:Walk,30
Human (Lowlander)\tSIZE:M\tMOVE:Walk,30
Elf\tSIZE:M\tMOVE:Walk,30
Goblin\tSIZE:S\tMOVE:Walk,30
''';

const _templates = '''
Grey Temples\tBONUS:STAT|WIS|1|PREAGESET:1,Middle Age
''';

BioSet _parse(List<String> files) {
  final bio = BioSet();
  final l = BioSetLoader(bio);
  var n = 0;
  for (final f in files) {
    l.loadText(f, Uri.parse('file:///bio${n++}.lst'));
  }
  return bio;
}

void main() {
  group('BioSet and BioSetLoader as Java', () {
    test('the age set index from BASEAGE and the age, per bracket (AgeSetFacet)', () {
      final bio = _parse([_bio]);
      int at(int age, [String race = 'Human']) => bio.ageSetIndexFor(null, race, age);
      expect([at(0), at(14), at(15), at(34)], [0, 0, 0, 0], reason: 'below or in the first set');
      expect([at(35), at(52)], [1, 1]);
      expect([at(53), at(67), at(69)], [2, 2, 2]);
      expect([at(70), at(500)], [3, 3]);
      expect([at(174, 'Elf'), at(175, 'Elf'), at(263, 'Elf'), at(350, 'Elf')], [0, 1, 2, 3]);
      expect(at(67, 'Human (Lowlander)'), 2, reason: "Java's alternative name: before '(' with %");
      expect(at(80, 'Goblin'), 0, reason: 'no BASEAGE for the race: 0');
    });

    test('AGESET keeps its BONUS tokens; the first set per index stays; names', () {
      final bio = _parse([_bio, _bio2]);
      final old = bio.getAgeSet(null, 2)!;
      expect(old.getDisplayName(), 'Old');
      expect([for (final b in old.parsedBonuses) '${b.category}|${b.targets.join(',')}|${b.formula}'],
          ['STAT|STR,CON,DEX|-3', 'STAT|INT,WIS,CHA|2']);
      expect(bio.getAgeSet(null, 1)!.parsedBonuses.first.formula, '-1', reason: 'the second file\'s set 1 stays out');
      expect(bio.getAgeSetNamed('Venerable'), 3);
      expect(bio.getAgeSetNamed('Ancient'), -1);
      expect(bio.ageSetIndexFor(null, 'Dwarf', 45), 1, reason: 'the second file starts at set 0 and adds its races');
    });

    test('regions: a region keeps the file after it; lookups fall back to no region', () {
      final bio = _parse([
        'AGESET:0|Adulthood\nRACENAME:Human%\tBASEAGE:15\nREGION:North\nAGESET:1|Middle Age\nRACENAME:Human%\tBASEAGE:20',
        'AGESET:1|Middle Age\tBONUS:STAT|STR|-1\nRACENAME:Orc%\tBASEAGE:30',
      ]);
      expect(bio.ageSetIndexFor('north', 'Human', 25), 1, reason: 'region names match in any case');
      expect(bio.ageSetIndexFor(null, 'Human', 25), 0, reason: 'no region: only the first BASEAGE');
      expect(bio.ageSetIndexFor('None', 'Human', 25), 0, reason: 'PCG REGION:None: no entries, so no region');
      expect(bio.ageSetIndexFor(null, 'Orc', 40), 0, reason: "the second file's line is in region North");
      expect(bio.ageSetIndexFor('North', 'Orc', 40), 1);
      expect(bio.getAgeSet('North', 0)!.getDisplayName(), 'Adulthood',
          reason: 'no set 0 in North: the one with no region (Java getAgeSet)');
      expect(bio.getAgeSet('North', 1), isNull,
          reason: "North's set 1 is the first file's, with no bonus, so Java takes set 1 with no region: none");
    });

    test("a region's set with BONUS tokens is the region's own, not the one with no region", () {
      // The loader keeps BONUS tokens as parsed bonuses only: they must count
      // as bonuses for Java's getAgeSet, or the region's set is passed over.
      final bio = _parse([
        'AGESET:1|Middle Age\tBONUS:STAT|STR|-1\nRACENAME:Human%\tBASEAGE:20\n'
            'REGION:North\nAGESET:1|Middle Age\tBONUS:STAT|STR|-2\nRACENAME:Human%\tBASEAGE:20',
      ]);
      final north = bio.getAgeSet('North', 1)!;
      expect(north.hasBonuses(), isTrue);
      expect([for (final b in north.parsedBonuses) b.formula], ['-2']);
      expect([for (final b in bio.getAgeSet(null, 1)!.parsedBonuses) b.formula], ['-1']);
    });

    test('the index stops at the first higher base age; "0" fills a set the race skips', () {
      // Gnome: BASEAGE in sets 0 and 3 only, so its list is 40, 0, 0, 200.
      final bio = _parse(['AGESET:0|A\nRACENAME:Gnome%\tBASEAGE:40\nAGESET:3|D\nRACENAME:Gnome%\tBASEAGE:200']);
      expect(bio.getValueInMaps(null, 'Gnome', 'BASEAGE'), ['40', '0', '0', '200']);
      expect(bio.ageSetIndexFor(null, 'Gnome', 10), 0, reason: 'Java breaks at 40, the 0s after it do not count');
      expect(bio.ageSetIndexFor(null, 'Gnome', 50), 2);
      expect(bio.ageSetIndexFor(null, 'Gnome', 250), 3);
    });

    test('each file starts at age set 0', () {
      // The second file has no AGESET line: its RACENAME is in set 0, not in
      // the first file's last set (2).
      final bio = _parse(['AGESET:0|A\nAGESET:2|C', 'RACENAME:Orc%\tBASEAGE:14']);
      expect(bio.getValueInMaps(null, 'Orc', 'BASEAGE'), ['14']);
      expect(bio.ageSetIndexFor(null, 'Orc', 20), 0);
    });

    test('RACENAME PREs are put after the values that follow them', () {
      final bio = _parse(['AGESET:0|A\nRACENAME:Kobold%\tPRESIZEEQ:S\tBASEAGE:6\tMAXAGE:12']);
      expect(bio.getValueInMaps(null, 'Kobold', 'BASEAGE'), ['6[PRESIZEEQ:S]']);
    });
  });

  group('through the facade (real loader)', () {
    late Directory tmp;
    late DataSet ds;

    setUpAll(() async {
      SystemCollections.addToGameModeList(GameMode(_mode));
      tmp = Directory.systemTemp.createTempSync('fp128_');
      final c = Campaign()
        ..setName('FP128 Test')
        ..setKeyName('FP128 Test');
      c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), _mode);
      var n = 0;
      for (final e in [
        ('FILE_STAT', _stats),
        ('FILE_RACE', _races),
        ('FILE_TEMPLATE', _templates),
        ('FILE_BIO_SET', _bio),
        ('FILE_BIO_SET', _bio2),
      ]) {
        final f = File(p.join(tmp.path, 'f${n++}.lst'))..writeAsStringSync(e.$2);
        c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.$1), CampaignSourceEntry(c, f.uri.toString()));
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

    String pcg(String race, int age, {List<String> templates = const []}) => [
          'PCGVERSION:2.0',
          'GAMEMODE:$_mode',
          'CHARACTERNAME:Aged',
          for (final s in ['STR', 'DEX', 'CON', 'INT', 'WIS', 'CHA']) 'STAT:$s|SCORE:10',
          'RACE:$race',
          'AGE:$age',
          'REGION:None',
          for (final t in templates) 'TEMPLATESAPPLIED:[NAME:$t]',
        ].join('\n');

    CharacterFacadeImpl read(String text) =>
        PCGCharacterIO.read(text, dataset: ds)..restoreFromDataset(ds)..rebuildBonuses(ds);

    List<int> mods(CharacterFacadeImpl c) =>
        [for (final s in ['STR', 'DEX', 'CON', 'INT', 'WIS', 'CHA']) c.getStatMiscBonus(s)];

    test('a Human per bracket: the age set\'s stat bonuses', () {
      expect(mods(read(pcg('Human', 20))), [0, 0, 0, 0, 0, 0]);
      expect(mods(read(pcg('Human', 40))), [-1, -1, -1, 1, 1, 1]);
      expect(mods(read(pcg('Human', 67))), [-3, -3, -3, 2, 2, 2], reason: "the example file's Human of 67");
      expect(mods(read(pcg('Human', 90))), [-6, -6, -6, 3, 3, 3]);
      expect(mods(read(pcg('Human (Lowlander)', 67))), [-3, -3, -3, 2, 2, 2]);
      expect(mods(read(pcg('Elf', 200))), [-1, -1, -1, 1, 1, 1]);
      expect(mods(read(pcg('Goblin', 90))), [0, 0, 0, 0, 0, 0], reason: 'no BASEAGE: set 0, no bonus');
    });

    test('PREAGESET sees the age set', () {
      expect(read(pcg('Human', 20, templates: ['Grey Temples'])).getStatMiscBonus('WIS'), 0);
      expect(read(pcg('Human', 40, templates: ['Grey Temples'])).getStatMiscBonus('WIS'), 2);
    });

    test('save and reload keep the age set\'s bonuses (the age is saved)', () {
      final saved = PCGCharacterIO.write(read(pcg('Human', 67)));
      expect(saved, contains('AGE:67'));
      expect(mods(read(saved)), [-3, -3, -3, 2, 2, 2]);
    });

    test("the game mode's own bio set is not changed by a source load", () {
      expect(SystemCollections.getGameModeNamed(_mode)!.getBioSet().ageSetIndexFor(null, 'Human', 67), 0);
      expect(ds.bioSet!.ageSetIndexFor(null, 'Human', 67), 2);
    });
  });
}
