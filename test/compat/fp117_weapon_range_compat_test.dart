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

// FP-117: WEAPON.n.RANGE and RANGELIST as Java's WeaponToken, on
// pcgen-java's own characters with the real data, against
// csheets/<file>.xml's range blocks. In memory and a temp folder only.
@Tags(['compat'])
library;

import 'dart:io';

import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/io/migration/migration_utils.dart';
import 'package:flutter_pcgen/src/system/campaign_match.dart';
import 'package:flutter_test/flutter_test.dart';


import 'compat_support.dart';
import 'package:xml/xml.dart';

// The character's sources as the roundtrip harness finds them (by KEY,
// after the game mode's migration rules; missing ones left out).
Future<CharacterFacadeImpl> _open(String file, Directory tmp) async {
  final text = File('${pcgenJavaDir()}/code/testsuite/PCGfiles/$file').readAsStringSync();
  var gameMode = '', version = '';
  final names = <String>[];
  for (final l in text.split(RegExp(r'\r\n?|\n'))) {
    if (l.startsWith('GAMEMODE:')) gameMode = l.substring(9).trim();
    if (l.startsWith('VERSION:')) version = l.substring(8).trim();
    if (l.startsWith('CAMPAIGN:')) names.addAll(l.trim().substring(9).split('|CAMPAIGN:').map((s) => s.trim()));
  }
  final match = matchFileCampaigns(names, gameMode, Globals.getCampaignList(),
      pcgVersion: MigrationUtils.convertVersionToNumber(version));
  final loader = SourceFileLoader(NullDelegate(), match.found, gameMode);
  await loader.run();
  registerLoadedSources(gameMode, loader.getDataSetFacade()!, match.found.map((c) => c.getDisplayName()));
  final f = File('${tmp.path}/$file')..writeAsStringSync(text);
  return (await CharacterFileIO.load(f.path, dataset: datasetRegistry[gameMode.toLowerCase()]))!;
}

// FP-117: every range row (distance, to-hit, damage) of Java's sample sheets
// against the port's WEAPON.n.RANGELIST.i tokens: range increments from the
// item, thrown and projectile bonuses, the game mode's short range and range
// penalty, the damage types at a range.
void main() {
  const files = ['35e_Alice', '35e_Fran', '35e_Quasvin', '3e_BarJack', '3e_CleElf', 'msrd_Elwood', 'msrd_Ilyana',
      'pf_Cleric', 'pf_Paladin', 'pf_Rogue', 'sf_mechanic', 'sf_soldier'];
  final pcs = <String, CharacterFacadeImpl>{};
  late Directory tmp;
  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp117_compat_');
    expect(isForbiddenPath(tmp.path), isFalse);
    final printed = <String>[], refused = <String>[];
    await guardedZone(() async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();
      for (final f in files) {
        pcs[f] = await _open('$f.pcg', tmp);
      }
    }, printed: printed, refused: refused);
    expect(refused, isEmpty, reason: 'the check touched a real user folder');
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  String tok(CharacterFacadeImpl c, String t) => PcgenTokenContext(c, c.dataSet).pcstring(t);

  // Java: per weapon block with ranges, its name and rows (distance, to-hit, damage).
  List<(String, List<List<String>>)> java(String f) {
    final x = XmlDocument.parse(File('${pcgenJavaDir()}/code/testsuite/csheets/$f.xml').readAsStringSync());
    return [
      for (final w in x.findAllElements('weapons').first.findElements('weapon'))
        if (w.findElements('ranges').isNotEmpty)
          (
            w.findElements('common').first.findElements('name').first.findElements('short').first.innerText.trim(),
            [
              for (final r in w.findElements('ranges').first.findElements('range'))
                [for (final t in ['distance', 'to_hit', 'damage']) r.findElements(t).first.innerText.trim()],
            ],
          ),
    ];
  }

  // The port: the row a block's ranges come from (a Both weapon's thrown copy).
  List<(String, int)> port(CharacterFacadeImpl c) {
    final n = int.parse(tok(c, 'COUNT[EQTYPE.WEAPON]'));
    final out = <(String, int)>[];
    for (var i = 0; i < n; i++) {
      final cat = tok(c, 'WEAPON.$i.CATEGORY');
      if (cat.contains('Both (Ranged)')) continue;
      final from = cat.contains('Both (Melee)') && i + 1 < n ? i + 1 : i;
      if (tok(c, 'WEAPON.$from.RANGELIST.0').isEmpty) continue;
      out.add((tok(c, 'WEAPON.$i.NAME'), from));
    }
    return out;
  }

  // Not yet as Java: the cavitation pistol's TOTALHIT, +1 already outside
  // the range rows. (FP-120: Fran's natural Both weapon's 0 ft. rows are.)
  bool known(String f, String name, int col) =>
      f == 'sf_mechanic' && name.contains('Cavitation') && col == 1;

  test("each weapon with Java's range block has one, in the same order", () {
    for (final f in files) {
      expect([for (final r in port(pcs[f]!)) r.$1.replaceFirst(RegExp(r'^\*'), '')],
          [for (final r in java(f)) r.$1.replaceFirst(RegExp(r'^\*'), '')], reason: f);
    }
  });

  test("the range rows' distance, to-hit and damage are Java's", () {
    var checked = 0;
    final wrong = <String>[];
    for (final f in files) {
      final j = java(f), p = port(pcs[f]!);
      for (var b = 0; b < j.length && b < p.length; b++) {
        for (var i = 0; i < j[b].$2.length; i++) {
          for (final (col, sub) in [(0, ''), (1, '.TOTALHIT'), (2, '.DAMAGE')]) {
            if (known(f, j[b].$1, col)) continue;
            final got = tok(pcs[f]!, 'WEAPON.${p[b].$2}.RANGELIST.$i$sub');
            if (got != j[b].$2[i][col]) wrong.add('$f ${j[b].$1} row $i col $col: $got, Java ${j[b].$2[i][col]}');
            checked++;
          }
        }
      }
    }
    expect(wrong, isEmpty);
    expect(checked, greaterThan(150));
  });

  test('WEAPON.n.RANGE is the range with units, NOUNITS without; a melee weapon 0 ft.', () {
    final c = pcs['pf_Paladin']!;
    final n = int.parse(tok(c, 'COUNT[EQTYPE.WEAPON]'));
    final rows = {for (var i = 0; i < n; i++) tok(c, 'WEAPON.$i.NAME').replaceFirst('*', ''): i};
    expect(tok(c, 'WEAPON.${rows['Dagger (Thrown)']}.RANGE'), '10 ft.');
    expect(tok(c, 'WEAPON.${rows['Dagger (Thrown)']}.RANGE.NOUNITS'), '10');
    expect(tok(c, 'WEAPON.${rows['Dagger']}.RANGE'), '0 ft.');
  });
}
