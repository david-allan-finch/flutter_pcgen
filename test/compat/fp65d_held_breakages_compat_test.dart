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

// FP-65 D ac-check: breakages no test held (FP-65-D-ac-check.md), on a real
// 3.5 RSRD character: pcgen-java's 35e_L10(fighter-human) (Human Fighter 10
// in +4 full plate, max DEX +1), opened from temp copies with one stat
// changed, nothing saved. Each check compares two copies, so it does not
// depend on the rest of the character:
// - HP: each level adds the Constitution line's BONUS:HP|BONUS (CON 20
//   against CON 10 is 5 a level, 50 over ten levels); with it not counted
//   the two are the same.
// - Fortitude: CON counts once (5); the port's own CON added again gave 10.
// - AC: DEX over the armour's max DEX adds nothing (DEX 18 against 12);
//   without the cap it added 3.
// - STAT.<n> terms (n the stat's place, from 0) are among the variables.
//
// Run:  flutter test --tags compat --run-skipped test/compat/fp65d_held_breakages_compat_test.dart
@Tags(['compat'])
library;

import 'dart:io';

import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';

const _file = '35e_L10(fighter-human).pcg';

void main() {
  late Directory tmp;
  final chars = <String, CharacterFacadeImpl>{};

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp65d_held_compat_');
    expect(isForbiddenPath(tmp.path), isFalse);
    final printed = <String>[], refused = <String>[];
    await guardedZone(() async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();
      final text = File('${pcgenJavaDir()}/code/testsuite/PCGfiles/$_file').readAsStringSync();
      final Campaign camp = Globals.getCampaignList().firstWhere((c) => c.getKeyName() == '3.5 RSRD');
      final loader = SourceFileLoader(NullDelegate(), [camp], '35e');
      await loader.run();
      registerLoadedSources('35e', loader.getDataSetFacade()!, [camp.getDisplayName()]);
      Future<CharacterFacadeImpl> open(String name, Map<String, int> stats) async {
        var t = text;
        for (final e in stats.entries) {
          t = t.replaceFirst(RegExp('STAT:${e.key}\\|SCORE:\\d+'), 'STAT:${e.key}|SCORE:${e.value}');
        }
        final f = File('${tmp.path}/$name.pcg')..writeAsStringSync(t);
        return (await CharacterFileIO.load(f.path, dataset: datasetRegistry['35e']))!;
      }

      chars['as is'] = await open('asis', const {});
      chars['CON 10'] = await open('con10', const {'CON': 10});
      chars['DEX 12'] = await open('dex12', const {'DEX': 12});
    }, printed: printed, refused: refused);
    expect(refused, isEmpty, reason: 'the check touched a real user folder');
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  int tok(CharacterFacadeImpl c, String t) =>
      int.parse(PcgenTokenContext(c, c.dataSet).pcstring(t).replaceAll('+', ''));

  test('the file is as these checks expect: CON 20, DEX 18, Fighter 10 in +4 full plate', () {
    final c = chars['as is']!;
    expect(c.getVariable('STAT.2'), 20);
    expect(c.getVariable('STAT.1'), 18);
    expect(c.getMaxDexCapFromArmor(), 1, reason: "the armour's max DEX");
  });

  test("HP: each level adds CON's 5 (CON 20 against 10: 50 over ten levels)", () {
    expect(chars['as is']!.getMaxHP() - chars['CON 10']!.getMaxHP(), 50);
  });

  test('Fortitude counts CON once (CON 20 against 10: 5)', () {
    expect(tok(chars['as is']!, 'CHECK.0.TOTAL') - tok(chars['CON 10']!, 'CHECK.0.TOTAL'), 5);
  });

  test("AC: DEX over the armour's max DEX adds nothing (DEX 18 against 12)", () {
    expect(tok(chars['as is']!, 'AC.Total'), tok(chars['DEX 12']!, 'AC.Total'));
  });

  test('STAT.<n> terms are among the variables (score, .MOD, .NOEQUIP.NOTEMP)', () {
    final c = chars['as is']!;
    expect(c.getVariable('STAT.0'), 24, reason: 'STR');
    expect(c.getVariable('STAT.3.MOD'), 2, reason: 'INT 14');
    expect(c.getVariable('STAT.3.MOD.NOEQUIP.NOTEMP'), 2);
    expect(chars['CON 10']!.getVariable('STAT.2.MOD'), 0);
  });
}
