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

// FP-186 R1 F1: with the FACE code control (Pathfinder and Starfinder
// codeControl.lst `FACE:Face`), Java's FaceToken reads the Face variable,
// which only MODIFY:Face|SET sets: the global modifier (ce__globalmodifiers
// `MODIFY:Face|SET|5,0|PRIORITY=5`), then the size line (ce__sizes
// `M.MOD MODIFY:Face|SET|5,5|PRIORITY=100`). Java's pf_Cleric sheet:
// "5 ft. by 5 ft." / "5 ft." / "1 x 1". Tiny data in a temp folder.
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
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP186F';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

// Pathfinder's miscinfo.lst Imperial line.
const _imperial =
    'UNITSET:Imperial\tHEIGHTUNIT:ftin\tHEIGHTFACTOR:1\tHEIGHTPATTERN:#\tDISTANCEUNIT:ft.\tDISTANCEFACTOR:1\tDISTANCEPATTERN:#.##\tWEIGHTUNIT:lbs.\tWEIGHTFACTOR:1\tWEIGHTPATTERN:#.##';

const _files = <String, String>{
  'FILE_GLOBALMOD': 'MODIFY:Face|SET|5,0|PRIORITY=5\n',
  // As ce__sizes.lst: the size lines, then their .MOD lines.
  'FILE_SIZE': '''
Medium\tABB:M\tDISPLAYNAME:Medium\tISDEFAULTSIZE:Y
Large\tABB:L\tDISPLAYNAME:Large
Huge\tABB:H\tDISPLAYNAME:Huge
M.MOD\tMODIFY:Face|SET|5,5|PRIORITY=100
L.MOD\tMODIFY:Face|SET|10,10|PRIORITY=100
''',
  // A race's own SET at the default priority (0) loses to the size's.
  'FILE_RACE': '''
Human\tSIZE:M\tMOVE:Walk,30
Ogre\tSIZE:L\tMOVE:Walk,40\tMODIFY:Face|SET|15,15
Giant\tSIZE:H\tMOVE:Walk,40
''',
  'FILE_TEMPLATE': '''
Wide\tMODIFY:Face|SET|20,10|PRIORITY=200
''',
  'FILE_CLASS': '''
CLASS:Fighter\tHD:10\tTYPE:Base.PC
''',
};

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    final gm = GameMode(_mode);
    GameModeLoader.parseMiscGameInfoLine(gm, _imperial, Uri.parse('file:///miscinfo.lst'), 1);
    GameModeFileLoader.addDefaultUnitSet(gm);
    gm.selectUnitSet('Imperial');
    // codeControl.lst `FACE:Face`, as GameModeFileLoader reads it.
    gm
      ..setFaceLabel('Face')
      ..setCodeControl('FACE', 'Face');
    SystemCollections.addToGameModeList(gm);
    tmp = Directory.systemTemp.createTempSync('fp186_face_');
    final c = Campaign()
      ..setName('FP186 Face')
      ..setKeyName('FP186 Face');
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
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  CharacterFacadeImpl load(String race, {List<String> extra = const []}) => PCGCharacterIO.read([
        'PCGVERSION:2.0',
        'GAMEMODE:$_mode',
        'CHARACTERNAME:Face Test',
        'RACE:$race',
        'CLASS:Fighter|LEVEL:1',
        'CLASSABILITIESLEVEL:Fighter=1|HITPOINTS:10',
        ...extra,
      ].join('\n'), dataset: ds)
        ..restoreFromDataset(ds);

  Map<String, String> face(CharacterFacadeImpl c) => {
        for (final t in ['FACE', 'FACE.SHORT', 'FACE.SQUARES', 'FACE.1', 'FACE.2'])
          t: PcgenTokenContext(c, ds).pcstring(t)
      };

  test('the global modifier is kept', () {
    expect(ds.globalModifies, ['Face|SET|5,0|PRIORITY=5']);
  });

  test('a Medium character: the size line, as Java pf_Cleric', () {
    expect(face(load('Human')), {
      'FACE': '5 ft. by 5 ft.',
      'FACE.SHORT': '5 ft.',
      'FACE.SQUARES': '1 x 1',
      'FACE.1': '5',
      'FACE.2': '5',
    });
  });

  test("a Large race: the size line's priority beats the race's own SET", () {
    expect(face(load('Ogre')), {
      'FACE': '10 ft. by 10 ft.',
      'FACE.SHORT': '10 ft.',
      'FACE.SQUARES': '2 x 2',
      'FACE.1': '10',
      'FACE.2': '10',
    });
  });

  test('a size with no SET: the global modifier', () {
    expect(face(load('Giant'))['FACE'], '5 ft.');
  });

  test('a template with a higher priority wins; x and y differ, so SHORT has both', () {
    final c = load('Human', extra: ['TEMPLATESAPPLIED:[NAME:Wide]']);
    expect(face(c), {
      'FACE': '20 ft. by 10 ft.',
      'FACE.SHORT': '20 ft. x 10 ft.',
      'FACE.SQUARES': '4 x 2',
      'FACE.1': '20',
      'FACE.2': '10',
    });
  });
}
