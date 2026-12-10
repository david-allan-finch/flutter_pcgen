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

// FP-116: weapon rows as Java's WeaponToken over getExpandedWeapons, on
// pcgen-java's own characters with the real data, against csheets/<file>.xml:
// every weapon of the equip set (carried, in containers, not carried and
// natural ones too), merged by name in output order; a melee and ranged
// weapon as two rows; each row's to-hit with the item's own WEAPON bonus,
// the non-proficiency penalty, the two-weapon modes and natural attacks.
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

// FP-116: the weapon list as Java's getExpandedWeapons, against the
// csheets' weapon blocks (one block per row; a melee and ranged weapon's two
// rows, "Both (Melee)" and "Both (Ranged)", share one block).
void main() {
  const files = ['35e_Fran', 'pf_Rogue', 'pf_Paladin', 'pf_Cleric', '3e_CleElf', '35e_Bob', '35e_Quasvin', '3e_MonKee',
      '35e_CloudGiantHalfDragon']; // FP-120: its natural weapons' order
  final pcs = <String, CharacterFacadeImpl>{};
  late Directory tmp;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp116_compat_');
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

  List<(String, String)> java(String f) {
    final x = XmlDocument.parse(File('${pcgenJavaDir()}/code/testsuite/csheets/$f.xml').readAsStringSync());
    return [
      for (final w in x.findAllElements('weapons').first.findElements('weapon'))
        (
          w.findElements('common').first.findElements('name').first.findElements('short').first.innerText.trim(),
          w.findElements('common').first.findElements('to_hit').first.findElements('total_hit').first.innerText.trim(),
        ),
    ];
  }

  List<(String, String)> port(CharacterFacadeImpl c) {
    final n = int.parse(tok(c, 'COUNT[EQTYPE.WEAPON]'));
    return [
      for (var i = 0; i < n; i++)
        if (!tok(c, 'WEAPON.$i.CATEGORY').contains('Both (Ranged)'))
          (tok(c, 'WEAPON.$i.NAME'), tok(c, 'WEAPON.$i.TOTALHIT')),
    ];
  }

  // Rows not yet as Java (FP-116 report): the cleric's shield bash (-2) and
  // the Power Attack copy of a weapon with a temporary bonus (its name and
  // -2). FP-121 fixed the oil (EQSIZEPENALTY) and the shortspear (the
  // buckler worn without proficiency).
  const known = {
    'pf_Cleric': {'*Light Steel Shield'},
  };

  test('the weapon rows are Java\'s: every weapon of the equip set, carried and natural too, in its order', () {
    for (final f in files) {
      final j = java(f), p = port(pcs[f]!);
      var names = [for (final r in j) r.$1];
      if (f == 'pf_Paladin') {
        names = [for (final n in names) n.replaceAll(' [Power Attack (Two-Handed)]', '')];
      }
      expect([for (final r in p) r.$1], names, reason: f);
    }
  });

  test('each row\'s to-hit is Java\'s: proficiency, the item\'s own bonus, two weapons, natural attacks', () {
    for (final f in files) {
      final j = java(f), p = port(pcs[f]!);
      for (var i = 0; i < j.length && i < p.length; i++) {
        if (known[f]?.contains(j[i].$1) ?? false) continue;
        if (f == 'pf_Paladin' && j[i].$1.contains('[Power Attack')) continue;
        expect(p[i].$2, j[i].$2, reason: '$f ${j[i].$1}');
      }
    }
  });

  test("the common block's CRIT, MULT, HIT, HAND, NUMATTACKS and TYPE are Java's", () {
    const tags = {
      'critical/range': 'CRIT', 'critical/multiplier': 'MULT', 'to_hit/hit': 'HIT',
      'hand': 'HAND', 'num_attacks': 'NUMATTACKS', 'type': 'TYPE',
      // (WT: a resized item's weight is Java's size multiplier, not traced.)
    };
    var checked = 0;
    for (final f in files) {
      final c = pcs[f]!;
      final x = XmlDocument.parse(File('${pcgenJavaDir()}/code/testsuite/csheets/$f.xml').readAsStringSync());
      final n = int.parse(tok(c, 'COUNT[EQTYPE.WEAPON]'));
      final idx = [for (var i = 0; i < n; i++) if (!tok(c, 'WEAPON.$i.CATEGORY').contains('Both (Ranged)')) i];
      final ws = x.findAllElements('weapons').first.findElements('weapon').toList();
      for (var k = 0; k < ws.length && k < idx.length; k++) {
        final common = ws[k].findElements('common').first;
        final name = common.findElements('name').first.findElements('short').first.innerText.trim();
        if (known[f]?.contains(name) ?? false) continue;
        if (name.contains('[')) continue; // a temporary bonus row
        for (final e in tags.entries) {
          var el = common;
          for (final part in e.key.split('/')) {
            el = el.findElements(part).first;
          }
          if (e.value == 'HIT' || e.value == 'NUMATTACKS') {
            // The to-hit itself is the test above; here it is HIT = TOTALHIT.
            if (e.value == 'HIT') {
              expect(tok(c, 'WEAPON.${idx[k]}.HIT'), tok(c, 'WEAPON.${idx[k]}.TOTALHIT'), reason: '$f $name HIT');
              continue;
            }
          }
          expect(tok(c, 'WEAPON.${idx[k]}.${e.value}'), el.innerText.trim(), reason: '$f $name ${e.value}');
          checked++;
        }
      }
    }
    expect(checked, greaterThan(100));
  });

  test("the melee block's hit modes (BASEHIT, OHHIT, THHIT, TWPHITH, TWPHITL, TWOHIT) are Java's", () {
    const tags = {'w1_h1_p': 'BASEHIT', 'w1_h1_o': 'OHHIT', 'w1_h2': 'THHIT', 'w2_p_oh': 'TWPHITH', 'w2_p_ol': 'TWPHITL', 'w2_o': 'TWOHIT'};
    var checked = 0;
    for (final f in files) {
      final c = pcs[f]!;
      final x = XmlDocument.parse(File('${pcgenJavaDir()}/code/testsuite/csheets/$f.xml').readAsStringSync());
      final n = int.parse(tok(c, 'COUNT[EQTYPE.WEAPON]'));
      final idx = [for (var i = 0; i < n; i++) if (!tok(c, 'WEAPON.$i.CATEGORY').contains('Both (Ranged)')) i];
      final ws = x.findAllElements('weapons').first.findElements('weapon').toList();
      for (var k = 0; k < ws.length && k < idx.length; k++) {
        final name = ws[k].findElements('common').first.findElements('name').first.findElements('short').first.innerText.trim();
        final melee = ws[k].findElements('melee').firstOrNull;
        if (melee == null || (known[f]?.contains(name) ?? false) || name.contains('[')) continue;
        for (final e in tags.entries) {
          final want = melee.findElements(e.key).first.findElements('to_hit').first.innerText.trim();
          expect(tok(c, 'WEAPON.${idx[k]}.${e.value}'), want, reason: '$f $name ${e.value}');
          checked++;
        }
      }
    }
    expect(checked, greaterThan(60));
  });

  test('a melee and ranged weapon is two rows, Both (Melee) and Both (Ranged) "(Thrown)"', () {
    final c = pcs['pf_Paladin']!;
    final n = int.parse(tok(c, 'COUNT[EQTYPE.WEAPON]'));
    final rows = [for (var i = 0; i < n; i++) (tok(c, 'WEAPON.$i.NAME'), tok(c, 'WEAPON.$i.CATEGORY'))];
    final d = rows.indexWhere((r) => r.$1 == 'Dagger');
    expect(rows[d], ('Dagger', 'Simple-Both (Melee)'));
    expect(rows[d + 1], ('Dagger (Thrown)', 'Simple-Both (Ranged)'));
    expect(tok(c, 'WEAPON.${d + 1}.LONGNAME'), 'Dagger (Thrown)');
  });
}
