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

// FP-186 step 5: the sheet's FACE, HEIGHT, REACH, WEIGHT and weapon REACH
// tokens through the game mode's unit set, as Java's FaceToken, HeightToken,
// ReachToken, WeightToken and WeaponToken. A game mode with 3.5e's Imperial
// and Metric lines; tiny data in a temp folder; nothing saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/game_mode_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/system/legacy_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP186T';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

// 3.5e miscinfo.lst's two lines.
const _unitSets = [
  'UNITSET:Imperial\tHEIGHTUNIT:ftin\tHEIGHTFACTOR:1\t\tHEIGHTPATTERN:#\t\tDISTANCEUNIT:ft.\tDISTANCEFACTOR:1\tDISTANCEPATTERN:#.##\tWEIGHTUNIT:lbs.\tWEIGHTFACTOR:1\tWEIGHTPATTERN:#.##',
  'UNITSET:Metric\t\tHEIGHTUNIT:cm\tHEIGHTFACTOR:2.54\tHEIGHTPATTERN:#\t\tDISTANCEUNIT:m\t\tDISTANCEFACTOR:0.3\tDISTANCEPATTERN:#.##\tWEIGHTUNIT:kg\t\tWEIGHTFACTOR:0.5\tWEIGHTPATTERN:#.###',
];

const _files = <String, String>{
  'FILE_RACE': '''
Human\tSIZE:M\tMOVE:Walk,30\tFACE:5\tREACH:5
Ogre\tSIZE:M\tMOVE:Walk,40\tFACE:10,15\tREACH:10
''',
  'FILE_TEMPLATE': '''
Wide\tFACE:20
''',
  'FILE_CLASS': '''
CLASS:Fighter\tHD:10\tTYPE:Base.PC
''',
  'FILE_SIZE': '''
Medium\tABB:M\tDISPLAYNAME:Medium\tISDEFAULTSIZE:Y
''',
  'FILE_EQUIP': '''
Longspear\tTYPE:Weapon.Melee.Martial.Piercing\tPROFICIENCY:WEAPON|Longspear\tWIELD:TwoHanded\tCOST:5\tWT:9\tDAMAGE:1d8\tCRITRANGE:1\tCRITMULT:x3\tREACH:10
''',
  'FILE_WEAPON_PROF': '''
Longspear\tTYPE:Martial
''',
};

const _pcg = [
  'PCGVERSION:2.0',
  'GAMEMODE:$_mode',
  'CHARACTERNAME:Unit Test',
  'RACE:Human',
  'HEIGHT:65',
  'WEIGHT:145',
  'CLASS:Fighter|LEVEL:1',
  'CLASSABILITIESLEVEL:Fighter=1|HITPOINTS:10',
  'EQUIPNAME:Longspear|OUTPUTORDER:1|COST:5.0|WT:9.0|QUANTITY:1.0',
  'EQUIPSET:Main|ID:0.1|USETEMPMODS:Y',
  'EQUIPSET:Both Hands|ID:0.1.1|VALUE:Longspear|QUANTITY:1.0|USETEMPMODS:Y',
  'CALCEQUIPSET:0.1',
];

void main() {
  late Directory tmp;
  late DataSet ds;
  late GameMode gm;
  late Campaign campaign;

  setUpAll(() async {
    gm = GameMode(_mode);
    for (final l in _unitSets) {
      GameModeLoader.parseMiscGameInfoLine(gm, l, Uri.parse('file:///miscinfo.lst'), 1);
    }
    GameModeFileLoader.addDefaultUnitSet(gm);
    SystemCollections.addToGameModeList(gm);
    tmp = Directory.systemTemp.createTempSync('fp186_unit_');
    final c = Campaign()
      ..setName('FP186 Unit')
      ..setKeyName('FP186 Unit');
    c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), _mode);
    var n = 0;
    for (final e in _files.entries) {
      final f = File(p.join(tmp.path, 'f${n++}.lst'))..writeAsStringSync(e.value);
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, f.uri.toString()));
    }
    campaign = c;
    final l = SourceFileLoader(_QuietDelegate(), [c], _mode);
    await l.run();
    ds = l.getDataSetFacade() as DataSet;
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  CharacterFacadeImpl load({List<String> extra = const [], String race = 'Human'}) =>
      PCGCharacterIO.read([for (final l in _pcg) l == 'RACE:Human' ? 'RACE:$race' : l, ...extra].join('\n'), dataset: ds)
        ..restoreFromDataset(ds);

  Map<String, String> tokens(CharacterFacadeImpl c, List<String> names) =>
      {for (final t in names) t: PcgenTokenContext(c, ds).pcstring(t)};

  const sheet = ['FACE', 'FACE.SHORT', 'FACE.SQUARES', 'FACE.1', 'FACE.2', 'HEIGHT', 'HEIGHT.FOOTPART',
      'HEIGHT.INCHPART', 'REACH', 'REACH.VAL', 'REACH.SQUARES', 'WEIGHT', 'WEIGHT.NOUNIT', 'MOVEMENT'];

  group('Imperial (the default)', () {
    test('as Java 798 exports 35e_Alice: 5 ft., 5\' 5", 145 lbs.', () {
      expect(gm.selectUnitSet('Imperial'), isTrue);
      expect(tokens(load(), sheet), {
        'FACE': '5 ft.',
        'FACE.SHORT': '5 ft.',
        'FACE.SQUARES': '1',
        'FACE.1': '5',
        'FACE.2': '0',
        'HEIGHT': '5\' 5"',
        'HEIGHT.FOOTPART': '5',
        'HEIGHT.INCHPART': '5',
        'REACH': '5 ft.',
        'REACH.VAL': '5',
        'REACH.SQUARES': '1',
        'WEIGHT': '145 lbs.',
        'WEIGHT.NOUNIT': '145',
        'MOVEMENT': 'Walk 30 ft.',
      });
    });
  });

  group('Metric', () {
    test('as Java 798 exports 35e_Alice with Metric: 1.5 m, 165  cm, 72.5 kg', () {
      expect(gm.selectUnitSet('Metric'), isTrue);
      addTearDown(() => gm.selectUnitSet('Imperial'));
      expect(tokens(load(), sheet), {
        'FACE': '1.5 m',
        'FACE.SHORT': '1.5 m',
        'FACE.SQUARES': '1',
        'FACE.1': '1.5',
        'FACE.2': '0',
        'HEIGHT': '165  cm', // Java: the number, ' ', then getHeightUnit (" cm")
        'HEIGHT.FOOTPART': '5',
        'HEIGHT.INCHPART': '5',
        'REACH': '1.5 m',
        'REACH.VAL': '5',
        'REACH.SQUARES': '1',
        'WEIGHT': '72.5 kg',
        'WEIGHT.NOUNIT': '72.5',
        'MOVEMENT': 'Walk 9 m',
      });
    });

    test('a weapon\'s REACH is the number in the unit set, REACHUNIT the unit', () {
      final c = load();
      final ctx = PcgenTokenContext(c, ds);
      expect(ctx.pcstring('WEAPON.0.REACH'), '10');
      expect(ctx.pcstring('WEAPON.0.REACHUNIT'), ' ft.');
      expect(gm.selectUnitSet('Metric'), isTrue);
      addTearDown(() => gm.selectUnitSet('Imperial'));
      expect(ctx.pcstring('WEAPON.0.REACH'), '3');
      expect(ctx.pcstring('WEAPON.0.REACHUNIT'), ' m');
    });
  });

  group('face from the race, then a template (Java FACE token: MODIFY Face)', () {
    test('x,y on the race', () {
      expect(gm.selectUnitSet('Imperial'), isTrue);
      expect(tokens(load(race: 'Ogre'), ['FACE', 'FACE.SHORT', 'FACE.SQUARES', 'FACE.2', 'REACH', 'REACH.SQUARES']), {
        'FACE': '10 ft. by 15 ft.',
        'FACE.SHORT': '10 ft. x 15 ft.',
        'FACE.SQUARES': '2 x 3',
        'FACE.2': '15',
        'REACH': '10 ft.',
        'REACH.SQUARES': '2',
      });
    });

    test("a template's FACE replaces the race's", () {
      expect(gm.selectUnitSet('Imperial'), isTrue);
      final c = load(race: 'Ogre', extra: ['TEMPLATESAPPLIED:[NAME:Wide]']);
      expect(c.getAppliedTemplateKeys(), contains('Wide'));
      expect(tokens(c, ['FACE']), {'FACE': '20 ft.'});
    });
  });

  group('loading sources (Java SourceFileLoader.run calls SettingsHandler.setGame)', () {
    test("selects the unit set the settings name for the mode", () async {
      LegacySettings.getInstance().setProperty('pcgen.options.gameMode.$_mode.unitSetName', 'Metric');
      addTearDown(() {
        LegacySettings.reset();
        gm.selectUnitSet('Imperial');
      });
      expect(gm.selectUnitSet('Imperial'), isTrue);
      await SourceFileLoader(_QuietDelegate(), [campaign], _mode).run();
      expect(gm.getSelectedUnitSet()!.name, 'Metric');
    });
  });

  group('UnitSet.formatPattern (java.text.DecimalFormat)', () {
    test('decimals as the pattern allows, zeros dropped, half-even', () {
      expect(UnitSet.formatPattern(6.0, '#.##'), '6');
      expect(UnitSet.formatPattern(7.5, '#.##'), '7.5');
      expect(UnitSet.formatPattern(72.5, '#.###'), '72.5');
      expect(UnitSet.formatPattern(1.234567, '#.###'), '1.235');
      expect(UnitSet.formatPattern(165.1, '#'), '165');
      expect(UnitSet.formatPattern(2.5, '#'), '2', reason: 'half-even');
      expect(UnitSet.formatPattern(3.5, '#'), '4', reason: 'half-even');
      expect(UnitSet.formatPattern(0.375, '#.##'), '0.38', reason: 'half-even on an exact tie');
      expect(UnitSet.formatPattern(2.0, '#.00'), '2.00', reason: "'0' digits stay");
      expect(UnitSet.formatPattern(0.0, '#.#'), '0');
    });

    // R1 F2: the tie is decided on the double's exact value, as Java (JDK 24
    // DecimalFormat printed each of these): 0.075 is 0.07499999...
    test('a near tie rounds by the exact binary value (Java DecimalFormat)', () {
      expect(UnitSet.formatPattern(0.075, '#.##'), '0.07', reason: 'WT:0.075 in the data');
      expect(UnitSet.formatPattern(1.015, '#.##'), '1.01');
      expect(UnitSet.formatPattern(0.125, '#.##'), '0.12', reason: 'an exact tie: half-even');
      expect(UnitSet.formatPattern(0.5, '#.##'), '0.5');
      expect(UnitSet.formatPattern(0.4, '#'), '0');
      expect(UnitSet.formatPattern(-0.001, '#.##'), '-0', reason: 'Java keeps the sign');
    });
  });
}
