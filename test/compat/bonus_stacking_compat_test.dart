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

// FP-20: typed bonuses stack as Java's BonusManager, checked on upstream's
// real test characters with their data loaded, against Java's own sheets
// (pcgen-java code/testsuite/csheets). The character model is read directly,
// not through the export, so the test does not depend on FP-9's FTL engine.
//
// 35e_Alice (Basic Fighter 1 / Alice Class 3) and msrd_Elwood (Fast 3 /
// Infiltrator 3) are the two characters whose export moved with FP-20: each
// class's save bonus is cut to an integer before the classes add, so their
// Fortitude and Reflex fell by 1, to Java's value. BAB is checked too.
//
// Run:  flutter test --tags compat --run-skipped test/compat/bonus_stacking_compat_test.dart
@Tags(['compat'])
library;

import 'dart:io';

import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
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

/// [pcg] read with its own sources loaded.
Future<CharacterFacadeImpl> _load(String pcg) async {
  final content = File('${pcgenJavaDir()}/code/testsuite/PCGfiles/$pcg').readAsStringSync();
  var gameMode = '';
  final camps = <Campaign>[];
  for (final l in content.split(RegExp(r'\r\n?|\n'))) {
    if (l.startsWith('GAMEMODE:')) gameMode = l.substring(9).trim();
    if (l.startsWith('CAMPAIGN:')) {
      for (final n in l.trim().substring(9).split('|CAMPAIGN:')) {
        final c = _campaign(n.trim());
        expect(c, isNotNull, reason: 'campaign $n of $pcg not found');
        camps.add(c!);
      }
    }
  }
  expect(SystemCollections.getGameModeNamed(gameMode), isNotNull);
  final loader = SourceFileLoader(NullDelegate(), camps, gameMode);
  await loader.run();
  loadedDataSet.value = loader.getDataSetFacade();
  return PCGCharacterIO.read(content, dataset: loadedDataSet.value);
}

/// The total of the named save in Java's sheet ("+5" gives 5).
int _save(String xml, String longName) {
  final m = RegExp('<long>$longName</long>.*?<total>([^<]*)</total>', dotAll: true)
      .firstMatch(xml);
  expect(m, isNotNull, reason: 'no $longName save in the sheet');
  return int.parse(m!.group(1)!.replaceFirst('+', ''));
}

/// The first number of the first `<bab>` element ("+7/+2" gives 7).
int _bab(String xml) => int.parse(
    RegExp(r'<bab>([^<]*)</bab>').firstMatch(xml)!.group(1)!.split('/').first.replaceFirst('+', ''));

void main() {
  test('class saves and BAB of two real multi-class characters are Java\'s', () async {
    final java = '${pcgenJavaDir()}/code/testsuite/csheets';
    expect(Directory(java).existsSync(), isTrue,
        reason: 'pcgen-java not found (set FP_PCGEN_JAVA)');
    final printed = <String>[], refused = <String>[];
    final got = <String, int>{}, want = <String, int>{};
    await guardedZone(() async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();
      for (final (pcg, save) in [('35e_Alice.pcg', 'fortitude'), ('msrd_Elwood.pcg', 'reflex')]) {
        final expected = File('$java/${pcg.replaceAll('.pcg', '.xml')}').readAsStringSync();
        final c = await _load(pcg);
        got['$pcg $save'] = save == 'fortitude' ? c.getFortSave() : c.getRefSave();
        want['$pcg $save'] = _save(expected, save);
        got['$pcg bab'] = c.getBABInt();
        want['$pcg bab'] = _bab(expected);
      }
    }, printed: printed, refused: refused);
    expect(refused, isEmpty, reason: 'the check touched a real user folder');
    // Java's values, written out so a change in the sheets shows.
    expect(want, {
      '35e_Alice.pcg fortitude': 5,
      '35e_Alice.pcg bab': 7,
      'msrd_Elwood.pcg reflex': 11,
      'msrd_Elwood.pcg bab': 3,
    });
    expect(got, want);
  });
}
