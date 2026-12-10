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

// FP-65 C with real data: pcgen-java's pf_goldielocks (a Gold Dragon) has
// Darkvision 120 ft. in Java's sheet (testsuite/csheets/pf_goldielocks.xml).
// Her racial ability gives `BONUS:VAR|DarkvisionRange|120|TYPE=Base` and the
// dragon type another `60|TYPE=Base`; Java keeps the highest of a
// non-stacking type (BonusManager.setActiveBonusStack). The port added both
// (180) once FP-79 granted the racial ability.
// Opened from a temp copy, nothing saved.
//
// FP-65 C part 2: sf_mechanic (a Ysoki with the Fleet feat) walks 40 ft. in
// Java's sheet. Fleet gives `BONUS:VAR|Walk|Fleet_Speed_Base|PREVARLT:
// ENCUMBERANCE,1,var("COUNT[EQTYPE.ARMOR.IS.HEAVY_ARMOR]"),1` and the
// encumbered one with PREVARGTEQ; Java works out the COUNT operand, so only
// one applies. The port let both pass (45 ft.).
//
// Run:  flutter test --tags compat --run-skipped test/compat/fp65c_var_stacking_compat_test.dart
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
  test("pf_goldielocks' Darkvision is 120 ft., as Java's sheet: two TYPE=Base bonuses keep the highest", () async {
    final tmp = Directory.systemTemp.createTempSync('fp65c_compat_');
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
    expect(c.getVariable('DarkvisionRange'), 120, reason: 'Java: Darkvision (120 ft.)');
  }, timeout: const Timeout(Duration(minutes: 5)));

  test("sf_mechanic walks 40 ft., as Java's sheet: Fleet's PREVAR on var(\"COUNT[EQTYPE...]\") is judged", () async {
    final tmp = Directory.systemTemp.createTempSync('fp65c_compat_');
    expect(isForbiddenPath(tmp.path), isFalse);
    final printed = <String>[], refused = <String>[];
    late CharacterFacadeImpl c;
    await guardedZone(() async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();
      c = await _open('sf_mechanic.pcg', tmp);
    }, printed: printed, refused: refused);
    tmp.deleteSync(recursive: true);
    expect(refused, isEmpty, reason: 'the check touched a real user folder');
    expect(c.getVariable('Walk'), 40, reason: "Java: Walk 40'");
  }, timeout: const Timeout(Duration(minutes: 5)));
}
