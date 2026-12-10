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

// FP-10: PCG writer basics. Each tag group is read, written and read again,
// and the written line is compared with the form Java's PCGVer2Creator uses.
// Everything here is in memory: no file is read or written.

import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/system/character_manager.dart';
import 'package:flutter_test/flutter_test.dart';

/// The lines of [text] that start with `TAG:` for one of [tags], in order.
List<String> linesFor(String text, Iterable<String> tags) => text
    .split('\n')
    .map((l) => l.endsWith('\r') ? l.substring(0, l.length - 1) : l)
    .where((l) => tags.any((t) => l.startsWith('$t:')))
    .toList();

String roundTrip(String pcg) => PCGCharacterIO.write(PCGCharacterIO.read(pcg));

/// [text] without the port's own FLUTTERPCG_* lines (save counter, time).
String withoutPortLines(String text) =>
    text.split('\n').where((l) => !l.startsWith('FLUTTERPCG_')).join('\n');

const header = 'PCGVERSION:2.0\n\n# System Information\nGAMEMODE:35e\n';

void main() {
  group('settings tags are written back as read', () {
    // Java form: PCGVer2Creator appendRollMethodLine, appendPurchasePointsLine,
    // appendCharacterTypeLine, appendPreviewSheetLine, appendPoolPointsLine,
    // appendAutoSpellsLine, appendUseHigherSpellSlotsLines,
    // appendLoadCompanionLine, appendUseTempModsLine, appendAutoSortLines,
    // appendSkillFilterLine, appendGearCostSizeLines, appendRegionLine,
    // appendFeatPoolLine (FEATPOOL), appendAgeSetLine (AGESET).
    const settings = [
      'ROLLMETHOD:0|EXPRESSION:0',
      'PURCHASEPOINTS:Y|TYPE:High Fantasy',
      'CHARACTERTYPE:NPC',
      'PREVIEWSHEET:Spells.htm.ftl',
      'POOLPOINTS:25',
      'POOLPOINTSAVAIL:3',
      'AUTOSPELLS:N',
      'USEHIGHERKNOWN:Y',
      'USEHIGHERPREPPED:Y',
      'LOADCOMPANIONS:Y',
      'USETEMPMODS:N',
      'SKILLSOUTPUTORDER:2',
      'SKILLFILTER:4',
      'IGNORECOST:Y',
      'ALLOWDEBT:Y',
      'AUTORESIZEGEAR:N',
      'REGION:Cormyr',
      'FEATPOOL:2.0',
      'AGESET:0:1:0:1:0:0:0:0:0:0',
    ];
    final tags = settings.map((s) => s.substring(0, s.indexOf(':')));

    test('every value survives a round trip', () {
      final out = roundTrip('$header${settings.join('\n')}\n');
      expect(linesFor(out, tags).toSet(), settings.toSet());
    });

    test('a second round trip changes nothing', () {
      final once = roundTrip('$header${settings.join('\n')}\n');
      expect(withoutPortLines(roundTrip(once)), withoutPortLines(once));
    });

    test('system settings come in Java order', () {
      final out = roundTrip('$header${settings.join('\n')}\n');
      const order = [
        'ROLLMETHOD', 'PURCHASEPOINTS', 'CHARACTERTYPE', 'PREVIEWSHEET',
        'POOLPOINTS', 'POOLPOINTSAVAIL', 'GAMEMODE', 'AUTOSPELLS',
        'USEHIGHERKNOWN', 'USEHIGHERPREPPED', 'LOADCOMPANIONS', 'USETEMPMODS',
        'SKILLSOUTPUTORDER', 'SKILLFILTER', 'IGNORECOST', 'ALLOWDEBT',
        'AUTORESIZEGEAR',
      ];
      final got = linesFor(out, order).map((l) => l.substring(0, l.indexOf(':'))).toList();
      expect(got, order);
    });

    test('a new character gets the old defaults', () {
      final out = roundTrip(header);
      for (final e in PCGCharacterIO.settingDefaults.entries) {
        expect(linesFor(out, [e.key]), ['${e.key}:${e.value}'], reason: e.key);
      }
    });
  });

  group('the read fall-through is fixed', () {
    test('VERSION, ROLLMETHOD, PURCHASEPOINTS and POOLPOINTS* do not set the game mode', () {
      const pcg = 'PCGVERSION:2.0\nGAMEMODE:Pathfinder\nVERSION:6.09.08.RC1\n'
          'ROLLMETHOD:0|EXPRESSION:0\nPURCHASEPOINTS:N\nPOOLPOINTS:0\nPOOLPOINTSAVAIL:0\n';
      final c = PCGCharacterIO.read(pcg);
      expect(c.toJson()['gameMode'], 'Pathfinder');
      expect(linesFor(PCGCharacterIO.write(c), ['GAMEMODE']), ['GAMEMODE:Pathfinder']);
    });

    test('settings after GAMEMODE do not overwrite it', () {
      const pcg = 'PCGVERSION:2.0\nVERSION:6.09.08.RC1\nGAMEMODE:Pathfinder\n'
          'ROLLMETHOD:0|EXPRESSION:0\nPOOLPOINTSAVAIL:0\n';
      expect(PCGCharacterIO.read(pcg).toJson()['gameMode'], 'Pathfinder');
    });

    test('settings no longer feed the equipment-set id', () {
      // Before FP-10 every settings line from TABLABEL to SKILLFILTER set
      // calcEquipSet, so the last of them (e.g. SKILLFILTER:4) became the
      // active equipment set id.
      const pcg = '${header}CALCEQUIPSET:0.1\nSKILLFILTER:4\nCHARACTERTYPE:PC\n';
      final c = PCGCharacterIO.read(pcg);
      expect(c.toJson()['pcgSettings'], {'SKILLFILTER': '4', 'CHARACTERTYPE': 'PC'});
    });
  });

  group('bio tags are decoded on read and encoded on write, as Java does', () {
    // Java: PCGVer2Parser parse*Line decodes with EntityEncoder.decode;
    // PCGVer2Creator append*Line writes EntityEncoder.encode(value).
    const bio = {
      'CHARACTERNAME': 'Tom &amp; Jerry',
      'TABNAME': 'TJ&colon; tab',
      'PLAYERNAME': 'Dave &lbracket;GM&rbracket;',
      'GENDER': 'Female',
      'HANDED': 'Left',
      'SKINCOLOR': 'Pale',
      'EYECOLOR': 'Green&pipe;Blue',
      'HAIRCOLOR': 'Red',
      'HAIRSTYLE': 'Braids',
      'LOCATION': 'Waterdeep',
      'CITY': 'Neverwinter',
      'BIRTHDAY': '1 Hammer 1350',
      'BIRTHPLACE': "Baldur's Gate",
      'PERSONALITYTRAIT1': 'Brave',
      'PERSONALITYTRAIT2': 'Rash',
      'SPEECHPATTERN': 'Loud',
      'PHOBIAS': 'Spiders',
      'INTERESTS': 'Ale&colon; lots',
      'CATCHPHRASE': 'For the&nl;king!',
      'PORTRAIT': r'C&colon;\pics\tj.png',
      'PORTRAITTHUMBNAILRECT': '1,2,30,40',
      'FAVOREDCLASS': 'Fighter',
      'CHARACTERBIO': 'Born&nl;raised',
      'CHARACTERDESC': 'Tall',
      'CHARACTERCOMP': 'A dog',
      'CHARACTERASSET': '100 gp',
      'CHARACTERMAGIC': 'A ring',
      'CHARACTERDMNOTES': 'Secret&colon; yes',
    };
    String pcg() => '$header${bio.entries.map((e) => '${e.key}:${e.value}').join('\n')}\n';

    test('every tag is written back exactly as read', () {
      final out = roundTrip(pcg());
      for (final e in bio.entries) {
        expect(linesFor(out, [e.key]), ['${e.key}:${e.value}'], reason: e.key);
      }
    });

    test('the model holds the decoded text', () {
      final d = PCGCharacterIO.read(pcg()).toJson();
      expect(d['name'], 'Tom & Jerry');
      expect(d['tabName'], 'TJ: tab');
      expect(d['playerName'], 'Dave [GM]');
      expect(d['eyeColor'], 'Green|Blue');
      expect(d['interests'], 'Ale: lots');
      expect(d['catchPhrase'], 'For the\nking!');
      expect(d['portraitPath'], r'C:\pics\tj.png');
      expect(d['biography'], 'Born\nraised');
      expect(d['characterDmNotes'], 'Secret: yes');
      expect(d['handed'], 'Left');
      expect(d['favoredClass'], 'Fighter');
    });

    test('an unknown entity is kept on read and its & encoded on write, as Java', () {
      final c = PCGCharacterIO.read('${header}BIRTHPLACE:Baldur&apos;s Gate\n');
      expect(c.toJson()['birthplace'], 'Baldur&apos;s Gate');
      expect(linesFor(PCGCharacterIO.write(c), ['BIRTHPLACE']),
          ['BIRTHPLACE:Baldur&amp;apos;s Gate']);
    });

    test('text the app sets is encoded', () {
      final c = PCGCharacterIO.read(header);
      final d = c.toJson();
      d['name'] = 'A|B';
      d['hairStyle'] = 'x:y';
      d['biography'] = 'line1\nline2 & [more]';
      final out = PCGCharacterIO.write(c);
      expect(linesFor(out, ['CHARACTERNAME']), ['CHARACTERNAME:A&pipe;B']);
      expect(linesFor(out, ['HAIRSTYLE']), ['HAIRSTYLE:x&colon;y']);
      expect(linesFor(out, ['CHARACTERBIO']),
          ['CHARACTERBIO:line1&nl;line2 &amp; &lbracket;more&rbracket;']);
    });

    test('files the port wrote before FP-10 (VERSION 8.00.00, newline as \\n) still read', () {
      final d = PCGCharacterIO.read('${header}VERSION:8.00.00\n'
              'CHARACTERNAME:A\\nB\nCHARACTERBIO:x\\ny\n'
              'NOTE:Character Sheet Notes|ID:1|PARENTID:-1|VALUE:n1\\nn2\n')
          .toJson();
      expect(d['name'], 'A\nB');
      expect(d['biography'], 'x\ny');
      expect(d['notes'], 'n1\nn2');
    });

    test('a Java text holding a backslash and n is kept (review F1)', () {
      // Java's encoder leaves a backslash alone, so Java writes C:\new raw.
      const pcg = '${header}VERSION:6.09.08.RC1\n'
          r'CHARACTERNAME:Bob\nemo' '\n'
          r'CHARACTERBIO:See C&colon;\notes\new.txt' '\n'
          r'CHARACTERDESC:a\nb' '\n'
          r'NOTE:Character Sheet Notes|ID:1|PARENTID:-1|VALUE:See C&colon;\notes\new.txt' '\n';
      final c = PCGCharacterIO.read(pcg);
      final d = c.toJson();
      expect(d['name'], r'Bob\nemo');
      expect(d['biography'], r'See C:\notes\new.txt');
      expect(d['appearance'], r'a\nb');
      expect(d['notes'], r'See C:\notes\new.txt');
      final out = PCGCharacterIO.write(c);
      for (final tag in ['CHARACTERNAME', 'CHARACTERBIO', 'CHARACTERDESC']) {
        expect(linesFor(out, [tag]), linesFor(pcg, [tag]), reason: tag);
      }
      expect(linesFor(out, ['NOTE']).single, endsWith(r'VALUE:See C&colon;\notes\new.txt'));
      expect(PCGCharacterIO.peekHeader(pcg)['name'], r'Bob\nemo');
    });

    test('trailing spaces are kept, only the CR of a CRLF line is removed (review N1)', () {
      const pcg = '${header}CHARACTERBIO:ends in two spaces  \r\n'
          'CITY:Waterdeep \r\nKIT:Rich Parents \r\n';
      final out = roundTrip(pcg);
      expect(linesFor(out, ['CHARACTERBIO']), ['CHARACTERBIO:ends in two spaces  ']);
      expect(linesFor(out, ['CITY']), ['CITY:Waterdeep ']);
      expect(linesFor(out, ['KIT']), ['KIT:Rich Parents ']);
      expect(PCGCharacterIO.read(pcg).toJson()['biography'], 'ends in two spaces  ');
    });

    test('an empty TABNAME is written back empty, not as the name', () {
      final c = PCGCharacterIO.read('${header}CHARACTERNAME:Alice\nTABNAME:\n');
      expect(linesFor(PCGCharacterIO.write(c), ['TABNAME']), ['TABNAME:']);
      expect(c.getTabName(), 'Alice'); // the UI still shows the name
    });

    test('a new character: HANDED Right, no thumbnail, no favoured class', () {
      final out = roundTrip(header);
      expect(linesFor(out, ['HANDED']), ['HANDED:Right']);
      expect(linesFor(out, ['PORTRAITTHUMBNAILRECT', 'FAVOREDCLASS']), isEmpty);
      expect(linesFor(out, ['CITY']), ['CITY:']);
    });

    test('bio lines come in Java order', () {
      final out = roundTrip(pcg());
      const order = [
        'CHARACTERNAME', 'TABNAME', 'PLAYERNAME', 'HEIGHT', 'WEIGHT', 'AGE',
        'GENDER', 'HANDED', 'SKINCOLOR', 'EYECOLOR', 'HAIRCOLOR', 'HAIRSTYLE',
        'LOCATION', 'CITY', 'BIRTHDAY', 'BIRTHPLACE', 'PERSONALITYTRAIT1',
        'PERSONALITYTRAIT2', 'SPEECHPATTERN', 'PHOBIAS', 'INTERESTS',
        'CATCHPHRASE', 'PORTRAIT', 'PORTRAITTHUMBNAILRECT',
      ];
      final got = linesFor(out, order).map((l) => l.substring(0, l.indexOf(':'))).toList();
      expect(got, order);
    });
  });

  group('VERSION', () {
    // Java: appendVersionLine writes PCGenPropBundle.getVersionNumber();
    // parseVersionLine sets pcgenVersion, which gates SourceMigration,
    // AbilityMigration, RaceMigration, SpellMigration, EquipmentMigration
    // and EquipSetMigration on load.
    test('written back as read', () {
      for (final v in ['5.16.4', '6.06.00', '6.08.00RC3', '6.09.08.RC1']) {
        expect(linesFor(roundTrip('${header}VERSION:$v\n'), ['VERSION']), ['VERSION:$v']);
      }
    });

    test('a new character gets Java 6.09.08.RC1, not the port version 8.00.00', () {
      final c = CharacterManager.createNewCharacter(null, null) as CharacterFacadeImpl;
      try {
        expect(linesFor(PCGCharacterIO.write(c), ['VERSION']), ['VERSION:6.09.08.RC1']);
      } finally {
        CharacterManager.closeCharacter(c);
      }
      expect(PCGCharacterIO.javaVersion, '6.09.08.RC1');
    });

    test('a file with no VERSION line keeps none (review N2)', () {
      // Java reads a missing VERSION as 0.0.0 (PCGVer2Parser pcgenVersion
      // default) and runs every migration; the port runs none, so it keeps
      // the file as it was and Java still migrates it later.
      final out = roundTrip(header);
      expect(linesFor(out, ['VERSION']), isEmpty);
      expect(withoutPortLines(roundTrip(out)), withoutPortLines(out));
    });

    test("the port's own old VERSION 8.00.00 becomes 6.09.08.RC1", () {
      expect(linesFor(roundTrip('${header}VERSION:8.00.00\n'), ['VERSION']),
          ['VERSION:6.09.08.RC1']);
      expect(PCGCharacterIO.isLegacyPortFile('${header}VERSION:8.00.00\r\n'), isTrue);
      expect(PCGCharacterIO.isLegacyPortFile('${header}VERSION:6.09.08.RC1\n'), isFalse);
    });

    test('PCGVERSION is always 2.0', () {
      expect(linesFor(roundTrip('PCGVERSION:2.0\nGAMEMODE:35e\n'), ['PCGVERSION']), ['PCGVERSION:2.0']);
    });
  });

  group('CAMPAIGN', () {
    // Java: appendCampaignLine writes CAMPAIGN:<key>|CAMPAIGN:<key>... on one
    // line; getCampaignList reads each element's text as a KEY
    // (Globals.getCampaignKeyed).
    test('one Java line gives every key', () {
      final d = PCGCharacterIO.read('${header}CAMPAIGN:CMP_A|CAMPAIGN:CMP_B|CAMPAIGN:CMP_C\n').toJson();
      expect(d['campaignNames'], ['CMP_A', 'CMP_B', 'CMP_C']);
      expect(d['campaignName'], 'CMP_A');
    });

    test('older files with one line per book give every key', () {
      final d = PCGCharacterIO.read('${header}CAMPAIGN:CMP_A\nCAMPAIGN:CMP_B\n').toJson();
      expect(d['campaignNames'], ['CMP_A', 'CMP_B']);
    });

    test('written back on one line, in Java form', () {
      final out = roundTrip('${header}CAMPAIGN:CMP_A|CAMPAIGN:CMP_B\n');
      expect(linesFor(out, ['CAMPAIGN']), ['CAMPAIGN:CMP_A|CAMPAIGN:CMP_B']);
      expect(PCGCharacterIO.peekHeader(out)['campaigns'], 'CMP_A|CMP_B');
    });

    test('campaignKeys', () {
      expect(PCGCharacterIO.campaignKeys('a|CAMPAIGN:b'), ['a', 'b']);
      expect(PCGCharacterIO.campaignKeys(''), isEmpty);
      expect(PCGCharacterIO.campaignKeys('Book: One|CAMPAIGN:x'), ['Book: One', 'x']);
    });

    test("a save writes the character's campaigns by KEY, not display name "
        '(FP-53: its own list, not every campaign of the loaded data set)', () {
      final ds = DataSet();
      ds.campaigns.add(Campaign()
        ..setKeyName('CMP_SRD35_BASICS')
        ..setDisplayName('3.5 RSRD Basics'));
      ds.campaigns.add(Campaign()
        ..setKeyName('CMP_SRD35_MONSTERS')
        ..setDisplayName('3.5 RSRD Monsters'));
      // FP-47: the character's own data set, not the shown one.
      final out = CharacterFileIO.saveText(
          PCGCharacterIO.read('${header}CAMPAIGN:3.5 RSRD Basics\n', dataset: ds));
      expect(linesFor(out, ['CAMPAIGN']), ['CAMPAIGN:CMP_SRD35_BASICS']);
    });
  });

  group('SKILLPOOL and SKILLSREMAINING', () {
    // Java: CLASS:<key>|LEVEL:n|SKILLPOOL:<thePC.getSkillPool(class)>;
    // CLASSABILITIESLEVEL:...|SKILLSGAINED:n|SKILLSREMAINING:<pcl.getSkillPointsRemaining()>.
    // The parser reads both with Integer.parseInt.
    const pcg = '${header}CLASS:Fighter|LEVEL:2|SKILLPOOL:3\n'
        'CLASS:Rogue|LEVEL:1|SKILLPOOL:0\n'
        'CLASSABILITIESLEVEL:Fighter=1|HITPOINTS:10|SKILLSGAINED:8|SKILLSREMAINING:1\n'
        'CLASSABILITIESLEVEL:Fighter=2|HITPOINTS:6|SKILLSGAINED:2|SKILLSREMAINING:2\n'
        'CLASSABILITIESLEVEL:Rogue=1|HITPOINTS:4|SKILLSGAINED:8|SKILLSREMAINING:0\n';

    test('read', () {
      final d = PCGCharacterIO.read(pcg).toJson();
      expect(d['classSkillPool'], {'Fighter': 3, 'Rogue': 0});
      expect([for (final l in d['classLevels'] as List) l['skillsRemaining']], [1, 2, 0]);
    });

    test('written back as read, not 0', () {
      final out = roundTrip(pcg);
      expect(linesFor(out, ['CLASS']).map((l) => RegExp(r'SKILLPOOL:\d+').stringMatch(l)),
          ['SKILLPOOL:3', 'SKILLPOOL:0']);
      expect(linesFor(out, ['CLASSABILITIESLEVEL'])
          .map((l) => RegExp(r'SKILLSGAINED:\d+\|SKILLSREMAINING:\d+').stringMatch(l)),
          ['SKILLSGAINED:8|SKILLSREMAINING:1', 'SKILLSGAINED:2|SKILLSREMAINING:2',
           'SKILLSGAINED:8|SKILLSREMAINING:0']);
    });

    test('a class added in the app: SKILLPOOL is its points left; a level added its own points', () {
      final c = PCGCharacterIO.read(pcg);
      (c.toJson()['classLevels'] as List).add({'classKey': 'Wizard', 'className': 'Wizard', 'hp': 4, 'skillsGained': 4});
      final out = PCGCharacterIO.write(c);
      // FP-109: Java adds a new level's points to the class's pool
      // (getSkillPool), so the pool is the level's 1 unspent, not 0. No data
      // loaded, so the Wizard is not known to cast: SPELLBASE:None, as Java
      // writes for a class that cannot.
      expect(linesFor(out, ['CLASS']).singleWhere((l) => l.startsWith('CLASS:Wizard')),
          'CLASS:Wizard|LEVEL:1|SKILLPOOL:1|SPELLBASE:None|CANCASTPERDAY:');
      // FP-84 (review F2): the added level's points as Java's
      // recalcSkillPointMod (no data loaded here: the minimum, 1), unspent.
      // The levels read keep their values.
      expect(linesFor(out, ['CLASSABILITIESLEVEL']).singleWhere((l) => l.startsWith('CLASSABILITIESLEVEL:Wizard')),
          endsWith('SKILLSGAINED:1|SKILLSREMAINING:1'));
      expect(linesFor(out, ['CLASSABILITIESLEVEL']).where((l) => !l.contains('Wizard'))
          .map((l) => RegExp(r'SKILLSGAINED:\d+\|SKILLSREMAINING:\d+').stringMatch(l)),
          ['SKILLSGAINED:8|SKILLSREMAINING:1', 'SKILLSGAINED:2|SKILLSREMAINING:2',
           'SKILLSGAINED:8|SKILLSREMAINING:0']);
    });
  });

  group('GAMEMODE comes from the loaded game mode', () {
    // Java: appendGameModeLine writes getGameMode().getName(). The
    // GAMEMODEKEY token (GamemodekeyToken) calls gameMode.setName(value), so
    // for Pathfinder (miscinfo.lst GAMEMODEKEY:Pathfinder_RPG) Java writes
    // GAMEMODE:Pathfinder_RPG, and parseGameMode refuses any other value.
    // The port's DataSet keeps the folder name in gameModeStr and the key in
    // gameModeKey (GameMode.getGameModeKey, source_file_loader).
    DataSet pathfinder() => DataSet()
      ..gameModeStr = 'Pathfinder'
      ..gameModeKey = 'Pathfinder_RPG';

    test('a new Pathfinder character is saved as Pathfinder_RPG, not 35e', () {
      final c = CharacterManager.createNewCharacter(null, pathfinder())
          as CharacterFacadeImpl;
      final before = loadedDataSet.value;
      try {
        loadedDataSet.value = null; // the character alone decides
        expect(linesFor(CharacterFileIO.saveText(c), ['GAMEMODE']), ['GAMEMODE:Pathfinder_RPG']);
        loadedDataSet.value = pathfinder();
        expect(linesFor(CharacterFileIO.saveText(c), ['GAMEMODE']), ['GAMEMODE:Pathfinder_RPG']);
      } finally {
        loadedDataSet.value = before;
        CharacterManager.closeCharacter(c);
      }
    });

    test('a save writes the game mode key of the character\'s own data set '
        '(FP-47)', () {
      final c = PCGCharacterIO.read('PCGVERSION:2.0\nGAMEMODE:Pathfinder_RPG\n',
          dataset: pathfinder());
      expect(linesFor(CharacterFileIO.saveText(c), ['GAMEMODE']), ['GAMEMODE:Pathfinder_RPG']);
      final fc = DataSet()
        ..gameModeStr = 'Fantasy_Craft'
        ..gameModeKey = 'FantasyCraft';
      expect(linesFor(CharacterFileIO.saveText(PCGCharacterIO.read('PCGVERSION:2.0\n', dataset: fc)),
          ['GAMEMODE']), ['GAMEMODE:FantasyCraft']);
    });

    test('a game mode with no key writes its name', () {
      final before = loadedDataSet.value;
      try {
        loadedDataSet.value = DataSet()..gameModeStr = '35e';
        expect(linesFor(CharacterFileIO.saveText(PCGCharacterIO.read('PCGVERSION:2.0\n')),
            ['GAMEMODE']), ['GAMEMODE:35e']);
        expect((DataSet()..gameModeStr = '35e').pcgGameMode, '35e');
      } finally {
        loadedDataSet.value = before;
      }
    });

    test('with no data set and no GAMEMODE read, the old default 35e stays', () {
      expect(linesFor(roundTrip('PCGVERSION:2.0\n'), ['GAMEMODE']), ['GAMEMODE:35e']);
    });
  });

  group('unmodelled tags are kept raw and written back in Java\'s place', () {
    // Lines taken from pcgen-java's own characters (798dca368e).
    const raw = {
      'OUTPUTSHEETHTML': [r'C&colon;\sheets\std.htm'],
      'OUTPUTSHEETPDF': ['std.pdf'],
      'EQSETBONUS': ['0.1|TEMPBONUS:Spell=Bless'],
      'SPELLLIST': [
        'Psion|CLASS.Telepath|CLASS.Psion|CLASS.Telepath|CLASS.Psion',
        'Sorcerer/Cleric (Arcane)|CLASS.Sorcerer|CLASS.Sorcerer/Cleric (Arcane)|CLASS.Cleric',
      ],
      'KIT': ['Rich Parents', 'Dragon Age 12 ~ Great Wyrm'],
      'MASTER': [r'Bob|TYPE:Companion Mod|HITDICE:0|FILE:\Bob.pcg|ADJUSTMENT:0'],
      'CHRONICLEENTRY': [
        'Y|CAMPAIGN:Entry 1|ADVENTURE:Long and thick of it|PARTY:Cras-donas'
            '|DATE:2019-05-19|EXPERIENCE:1000|GM:Dufus|CHRONICLE:We did stuff&colon; more',
        'N:|CAMPAIGN:Two|ADVENTURE:|PARTY:|DATE:|EXPERIENCE:0|GM:|CHRONICLE:',
      ],
    };
    String pcg() {
      final lines = [for (final e in raw.entries) for (final v in e.value) '${e.key}:$v'];
      return '$header${lines.join('\n')}\nFOLLOWER:Rex|TYPE:Animal Companion|HITDICE:2\n';
    }

    test('PCGCharacterIO.rawTags is this list', () {
      expect(PCGCharacterIO.rawTags.toSet(), raw.keys.toSet());
    });

    test('every line is written back unchanged and in its order', () {
      final out = roundTrip(pcg());
      for (final e in raw.entries) {
        expect(linesFor(out, [e.key]), [for (final v in e.value) '${e.key}:$v'], reason: e.key);
      }
    });

    test('each tag sits in the section Java writes it in', () {
      final lines = roundTrip(pcg()).split('\n').map((l) => l.trimRight()).toList();
      String sectionOf(String tag) {
        final i = lines.indexWhere((l) => l.startsWith('$tag:'));
        return lines.sublist(0, i).lastWhere((l) => l.startsWith('# '));
      }
      expect(sectionOf('OUTPUTSHEETHTML'), '# System Information');
      expect(sectionOf('EQSETBONUS'), '# EquipSet Temp Bonuses');
      expect(sectionOf('SPELLLIST'), '# Character Spells Information');
      expect(sectionOf('KIT'), '# Kits');
      expect(sectionOf('MASTER'), '# Character Master/Follower');
      expect(sectionOf('CHRONICLEENTRY'), '# Campaign History');
      // Java order inside System Information: USETEMPMODS, OUTPUTSHEET*, SKILLSOUTPUTORDER
      final i = lines.indexWhere((l) => l.startsWith('USETEMPMODS:'));
      expect(lines.sublist(i + 1, i + 4).map((l) => l.split(':').first),
          ['OUTPUTSHEETHTML', 'OUTPUTSHEETPDF', 'SKILLSOUTPUTORDER']);
      // MASTER comes before the FOLLOWER lines (appendFollowerLines)
      expect(lines.indexWhere((l) => l.startsWith('MASTER:')),
          lessThan(lines.indexWhere((l) => l.startsWith('FOLLOWER:'))));
    });

    test('a second round trip changes nothing', () {
      final once = roundTrip(pcg());
      expect(withoutPortLines(roundTrip(once)), withoutPortLines(once));
    });

    test('a character without them writes none', () {
      expect(linesFor(roundTrip(header), PCGCharacterIO.rawTags), isEmpty);
    });
  });

  group('tags Java 6.09 does not have', () {
    test('TABLABEL, AUTOSORTGEAR and SUPPRESSBIOFIELDS are read and not written', () {
      final out = roundTrip('${header}TABLABEL:0\nAUTOSORTGEAR:Y\nSUPPRESSBIOFIELDS:\n');
      expect(linesFor(out, ['TABLABEL', 'AUTOSORTGEAR', 'SUPPRESSBIOFIELDS']), isEmpty);
    });
  });
}
