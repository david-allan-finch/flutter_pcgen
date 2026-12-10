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

// FP-47 with real data: a 3.5e character (35e_Quasvin, 3.5 RSRD) and a
// Pathfinder one (the first pf_*.pcg of pcgen-java whose campaigns are all
// here), each read with its own sources. Selecting, opening and closing the
// other never changes what one computes, and each saves (as .pcgft in a temp
// folder) its own game mode and campaigns while the other is shown.
//
// Run:  flutter test --tags compat --run-skipped test/compat/per_character_dataset_compat_test.dart
@Tags(['compat'])
library;

import 'dart:io';

import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';

Campaign? _campaign(String name) {
  final k = Globals.getCampaignKeyed(name);
  if (k != null) return k;
  final lower = name.toLowerCase();
  for (final c in Globals.getCampaignList()) {
    if (c.getDisplayName().toLowerCase() == lower || c.getKeyName().toLowerCase() == lower) return c;
  }
  return null;
}

/// The GAMEMODE line and the CAMPAIGN line(s) of a .pcg text.
List<String> _header(String text) => text
    .split(RegExp(r'\r\n?|\n'))
    .where((l) => l.startsWith('GAMEMODE:') || l.startsWith('CAMPAIGN:'))
    .toList();

class _Pc {
  _Pc(this.file, this.text, this.gameMode, this.campaigns);
  final String file, text, gameMode;
  final List<Campaign> campaigns;
}

_Pc? _read(String file) {
  final text = File('${pcgenJavaDir()}/code/testsuite/PCGfiles/$file').readAsStringSync();
  var gameMode = '';
  final camps = <Campaign>[];
  for (final l in text.split(RegExp(r'\r\n?|\n'))) {
    if (l.startsWith('GAMEMODE:')) gameMode = l.substring(9).trim();
    if (l.startsWith('CAMPAIGN:')) {
      for (final n in l.trim().substring(9).split('|CAMPAIGN:')) {
        final c = _campaign(n.trim());
        if (c == null) return null;
        camps.add(c);
      }
    }
  }
  if (SystemCollections.getGameModeNamed(gameMode) == null || camps.isEmpty) return null;
  return _Pc(file, text, gameMode, camps);
}

void main() {
  test('a 3.5e and a Pathfinder character each keep their own data set, '
      'values and saved game mode', () async {
    final tmp = Directory.systemTemp.createTempSync('fp47_compat_');
    expect(isForbiddenPath(tmp.path), isFalse);
    final printed = <String>[], refused = <String>[];
    final r = <String, Object?>{};
    await guardedZone(() async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();
      final dnd = _read('35e_Quasvin.pcg')!;
      _Pc? pf;
      for (final f in ['pf_Cleric.pcg', 'pf_Paladin.pcg', 'pf_Rogue.pcg', 'pf_goldielocks.pcg']) {
        pf = _read(f);
        if (pf != null) break;
      }
      expect(pf, isNotNull, reason: 'no Pathfinder character with all its campaigns here');
      r['pf file'] = pf!.file;

      Future<CharacterFacadeImpl> open(_Pc pc) async {
        // As the app: load the character's sources, then open the file with
        // its own game mode's data set (PCGenFrame._loadCharacterWithSources).
        final loader = SourceFileLoader(NullDelegate(), pc.campaigns, pc.gameMode);
        await loader.run();
        registerLoadedSources(pc.gameMode, loader.getDataSetFacade()!,
            pc.campaigns.map((c) => c.getDisplayName()));
        final f = File('${tmp.path}/${pc.file}ft')..writeAsStringSync(pc.text);
        final c = (await CharacterFileIO.load(f.path,
            dataset: datasetRegistry[pc.gameMode.toLowerCase()]))!;
        showCharacter(c);
        return c;
      }

      String values(CharacterFacadeImpl c) =>
          'AC ${c.getAC()} BAB ${c.getBABInt()} Fort ${c.getFortSave()} Ref ${c.getRefSave()}';

      final a = await open(dnd);
      final aValues = values(a);
      final aSet = dataSetFor(a);
      r['3.5e'] = aValues;

      final b = await open(pf);
      final bValues = values(b);
      r['pf'] = bValues;
      expect(loadedDataSet.value, same(dataSetFor(b)));
      expect(dataSetFor(a), same(aSet), reason: 'opening the Pathfinder character leaves the 3.5e one alone');
      expect(values(a), aValues);

      // Each saved while the other is shown: its own game mode and campaigns.
      final savedA = CharacterFileIO.saveText(a);
      showCharacter(a);
      expect(loadedDataSet.value, same(aSet));
      final savedB = CharacterFileIO.saveText(b);
      r['3.5e header'] = _header(savedA);
      r['pf header'] = _header(savedB);
      File('${tmp.path}/A.pcgft').writeAsStringSync(savedA);
      File('${tmp.path}/B.pcgft').writeAsStringSync(savedB);

      // Close the Pathfinder character; the 3.5e one is unchanged.
      showCharacter(a);
      expect(values(a), aValues);
      expect(values(b), bValues, reason: 'and the closed one computed with its own');

      // Reopened from the .pcgft files, each with its own data set.
      final a2 = (await CharacterFileIO.load('${tmp.path}/A.pcgft',
          dataset: datasetRegistry[dnd.gameMode.toLowerCase()]))!;
      final b2 = (await CharacterFileIO.load('${tmp.path}/B.pcgft',
          dataset: datasetRegistry[pf.gameMode.toLowerCase()]))!;
      r['3.5e reopened'] = values(a2);
      r['pf reopened'] = values(b2);
      r['3.5e original header'] = _header(dnd.text);
      r['pf original header'] = _header(pf.text);
    }, printed: printed, refused: refused);
    tmp.deleteSync(recursive: true);
    expect(refused, isEmpty, reason: 'the check touched a real user folder');

    expect(r['3.5e header'] as List, contains('GAMEMODE:35e'), reason: '$r');
    expect(r['pf header'] as List, contains('GAMEMODE:Pathfinder_RPG'), reason: '$r');
    expect('${r['3.5e header']}', isNot(contains('Pathfinder')), reason: '$r');
    expect('${r['pf header']}', isNot(contains('3.5 RSRD')), reason: '$r');
    expect(r['3.5e reopened'], r['3.5e'], reason: '$r');
    expect(r['pf reopened'], r['pf'], reason: '$r');
    // ignore: avoid_print
    print('FP-47 compat: $r'); // the values, for the log
  });
}
