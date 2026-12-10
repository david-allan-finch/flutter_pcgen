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

// FP-90 with real data: pcgen-java's pf_goldielocks (a Gold Dragon, Great
// Wyrm) is Colossal in Java's sheet (testsuite/csheets/pf_goldielocks.xml:
// size Colossal / C, AC size_mod -8). Her race is Huge (SIZE:H); the size
// comes from the template "Dragon Size Tracker" (SIZE:DragonSizeTracker),
// a variable her age templates add to, as Java's SizeFacet works it out.
// Before FP-90 the port took the race's SIZE only.
// Opened from a temp copy, nothing saved.
//
// Run:  flutter test --tags compat --run-skipped test/compat/fp90_size_compat_test.dart
@Tags(['compat'])
library;

import 'dart:io';

import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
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

Future<CharacterFacadeImpl> _open(String file, Directory tmp) async {
  final text = File('${pcgenJavaDir()}/code/testsuite/PCGfiles/$file').readAsStringSync();
  var gameMode = '';
  final camps = <Campaign>[];
  for (final l in text.split(RegExp(r'\r\n?|\n'))) {
    if (l.startsWith('GAMEMODE:')) gameMode = l.substring(9).trim();
    if (l.startsWith('CAMPAIGN:')) {
      for (final n in l.trim().substring(9).split('|CAMPAIGN:')) {
        camps.add(_campaign(n.trim())!);
      }
    }
  }
  final loader = SourceFileLoader(NullDelegate(), camps, gameMode);
  await loader.run();
  registerLoadedSources(gameMode, loader.getDataSetFacade()!, camps.map((c) => c.getDisplayName()));
  final f = File('${tmp.path}/${file}ft')..writeAsStringSync(text);
  return (await CharacterFileIO.load(f.path, dataset: datasetRegistry[gameMode.toLowerCase()]))!;
}

void main() {
  test("pf_goldielocks is Colossal, as Java's sheet: the template's SIZE formula", () async {
    final tmp = Directory.systemTemp.createTempSync('fp90_compat_');
    expect(isForbiddenPath(tmp.path), isFalse);
    final printed = <String>[], refused = <String>[];
    late CharacterFacadeImpl c;
    await guardedZone(() async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();
      c = await _open('pf_goldielocks.pcg', tmp);
    }, printed: printed, refused: refused);
    tmp.deleteSync(recursive: true);
    expect(refused, isEmpty, reason: 'the check touched a real user folder');
    expect(c.getRaceSize(), 'C', reason: 'Java: <size><long>Colossal</long><short>C</short>');
    expect(c.getSizeACModifier(), -8, reason: 'Java: AC size_mod -8');
  }, timeout: const Timeout(Duration(minutes: 5)));
}
