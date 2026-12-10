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

// FP-87: combat numbers on pcgen-java's own characters with the real data,
// against Java's csheets/<file>.xml.
// - Step 1: 35e_Quasvin and 3e_CleElf were 1 low on melee and grapple. The
//   3.5e/3e line BONUS:COMBAT|TOHIT|-1|PREMULT:1,[PREEQUIPBOTH:1,TYPE=Melee],
//   [PREEQUIPSECONDARY:1,TYPE=Melee] passed: the port had no tester for
//   PREEQUIPBOTH or PREEQUIPSECONDARY. Both have one weapon, in the Primary
//   Hand, so Java does not give the -1.
// - Step 2: the attacks are the base attack bonus's cycle, each plus the
//   to-hit bonuses (Java WeaponToken.getToHit); the port counted a weapon's
//   down from its total while above 0. The sheet's BAB box and the text
//   export's BAB are the BAB's own cycle (ATTACK.MELEE).
// - Step 4: a weapon's to-hit takes each of its types' COMBAT|TOHIT.<type>
//   and, finesseable, TOHIT.Finesseable (Weapon Finesse), as Java's
//   getToHit; WEAPONH is Java's unarmed strike (it was the first weapon:
//   pf_Paladin's unarmed +10/+5 showed the Flail's +12/+7).
// - Step 4: a chosen ability's BONUS:SKILLRANK|LIST|1 counts for each
//   skill its choices name (Pathfinder's favored class "Bonus Skill Point";
//   LIST was not expanded for SKILLRANK), so pf_Cleric's and pf_Rogue's
//   Knowledge skills bought that way have their rank and are listed again.
//
// Opened from temp copies, nothing saved.
// Run:  flutter test --tags compat --run-skipped test/compat/fp87_combat_compat_test.dart
@Tags(['compat'])
library;

import 'dart:io';

import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/io/character_text_export.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/io/migration/migration_utils.dart';
import 'package:flutter_pcgen/src/system/campaign_match.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_pcgen/src/io/freemarker/character_export_action.dart';

import 'compat_support.dart';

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

void main() {
  late CharacterFacadeImpl quasvin, cleElf, bob, paladin, rogue, cleric, monKee;
  late Directory tmp;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp87_compat_');
    expect(isForbiddenPath(tmp.path), isFalse);
    final printed = <String>[], refused = <String>[];
    await guardedZone(() async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();
      quasvin = await _open('35e_Quasvin.pcg', tmp);
      cleElf = await _open('3e_CleElf.pcg', tmp);
      bob = await _open('35e_Bob.pcg', tmp);
      paladin = await _open('pf_Paladin.pcg', tmp);
      monKee = await _open('3e_MonKee.pcg', tmp);
      rogue = await _open('pf_Rogue.pcg', tmp);
      cleric = await _open('pf_Cleric.pcg', tmp);
    }, printed: printed, refused: refused);
    expect(refused, isEmpty, reason: 'the check touched a real user folder');
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  String tok(CharacterFacadeImpl c, String t) => PcgenTokenContext(c, c.dataSet).pcstring(t);

  test('step 1: one weapon in the Primary Hand: no two-weapon -1 on melee or grapple, as Java', () {
    expect([tok(quasvin, 'ATTACK.MELEE.TOTAL'), tok(quasvin, 'ATTACK.GRAPPLE.TOTAL')], ['+3', '+3'],
        reason: 'csheets/35e_Quasvin.xml');
    expect([tok(cleElf, 'ATTACK.MELEE.TOTAL'), tok(cleElf, 'ATTACK.GRAPPLE.TOTAL')], ['+1', '+1'],
        reason: 'csheets/3e_CleElf.xml');
  });

  test('step 1: a melee weapon in Both Hands does give the -1 (PREEQUIPBOTH:1,TYPE=Melee)', () {
    final slots = quasvin.toJson()['equippedSlots'] as Map;
    final spear = slots['Primary Hand'] as String;
    quasvin
      ..unequipSlot('Primary Hand')
      ..equipItem('Both Hands', spear);
    try {
      expect(tok(quasvin, 'ATTACK.MELEE.TOTAL'), '+2');
    } finally {
      quasvin
        ..unequipSlot('Both Hands')
        ..equipItem('Primary Hand', spear);
    }
    expect(tok(quasvin, 'ATTACK.MELEE.TOTAL'), '+3');
  });

  test("step 2: a weapon's attacks are the BAB's (12: three), each plus the to-hit, as Java", () {
    // csheets/35e_Bob.xml: BAB +12, the weapon +16/+11/+6. Counted down
    // from the total while above 0, the port had a fourth, +1.
    expect(tok(bob, 'ATTACK.MELEE.BASE'), '+12');
    expect(tok(bob, 'WEAPON.0.TOTALHIT'), '+16/+11/+6');
    expect(bob.attackCycle(), [12, 7, 2]);
    expect(bob.attackCycle(babBonus: 4), [16, 11, 6, 1], reason: 'a BAB bonus adds attacks, up to BABMAXATT 4');
  });

  test('step 2: the BASE ATTACK box and the text export show the BAB, not the STR in it', () {
    // Quasvin: BAB +2, STR 12; the melee total is +3.
    expect(tok(quasvin, 'ATTACK.MELEE'), '+2');
    expect(quasvin.getAttackString('MELEE'), '+2');
    expect(CharacterTextExport.export(quasvin), contains('BAB:        +2\n'));
    expect(CharacterTextExport.export(bob), contains('BAB:        +12/+7/+2\n'));
  });

  test("step 4: WEAPONH is the unarmed strike, with Weapon Finesse, as Java's sheets", () {
    // csheets/pf_Paladin.xml and pf_Rogue.xml, <unarmed><total>.
    expect(tok(paladin, 'WEAPONH.TOTALHIT'), '+10/+5');
    expect(tok(rogue, 'WEAPONH.TOTALHIT'), '+16/+11', reason: 'melee +11/+6 plus Finesseable');
    expect(tok(paladin, 'WEAPON.0.TOTALHIT'), '+12/+7', reason: 'the Flail, Weapon Focus counted');
    expect([tok(paladin, 'ATTACK.MELEE.TOTAL'), tok(paladin, 'ATTACK.GRAPPLE.TOTAL')], ['+10/+5', '+6/+1']);
  });

  test("step 4: the favored class Bonus Skill Point's SKILLRANK|LIST counts per skill chosen, as Java", () {
    // csheets/pf_Cleric.xml and pf_Rogue.xml: each listed with ranks 1.0;
    // the PCGs have no ranks bought in them.
    double rank(CharacterFacadeImpl c, String s) => c.skillInfo('TOTALRANK', s, mustHave: false);
    expect([rank(cleric, 'Knowledge (Planes)'), rank(cleric, 'Knowledge (Religion)')], [1, 1]);
    expect([rank(rogue, 'Knowledge (Dungeoneering)'), rank(rogue, 'Knowledge (Engineering)')], [1, 1]);
    expect([rank(rogue, 'Knowledge (Local)'), rank(rogue, 'Sense Motive')], [4, 3], reason: '3 and 2 bought, +1 each');
    final sheet = CharacterExportAction(cleric, dataset: cleric.dataSet)
        .executeFromTemplate('${pcgenJavaDir()}/code/testsuite/base-xml.ftl');
    expect(sheet, contains('<name>Knowledge (Planes)</name>'));
    expect(sheet, contains('<name>Knowledge (Religion)</name>'));
  });

  test("part 2 R1: a class's ATTACKCYCLE, as Java's getAttackString (3e Monk UAB|3)", () {
    // csheets/3e_MonKee.xml: unarmed +7/+4 (cycle 3), melee +7/+2 (standard).
    expect(monKee.attackCycle(type: 'UNARMED'), [6, 3]);
    expect(monKee.attackCycle(), [6, 1]);
    expect(monKee.attackCycle(type: 'GRAPPLE'), [6, 1]);
    expect(tok(monKee, 'WEAPONH.TOTALHIT'), '+7/+4');
    expect(tok(monKee, 'ATTACK.MELEE'), '+6/+1');
    // Java's token: BAB and GAB share the cycle, a missing pair is the standard.
    expect(CharacterFacadeImpl.classAttackCycle('UAB|3', 'UNARMED', 5), 3);
    expect(CharacterFacadeImpl.classAttackCycle('UAB|3', 'MELEE', 5), 5);
    expect(CharacterFacadeImpl.classAttackCycle('BAB|4|RAB|2', 'GRAPPLE', 5), 4);
    expect(CharacterFacadeImpl.classAttackCycle('BAB|4|RAB|2', 'RANGED', 5), 2);
    // the standard cycles are unchanged
    expect(bob.attackCycle(), [12, 7, 2]);
    expect(tok(paladin, 'WEAPONH.TOTALHIT'), '+10/+5');
  });

  test("part 2: an armour's MAXDEX takes its EQMARMOR|MAXDEX (Mithral +2), and MAXDEX is Java's", () {
    // csheets/*.xml <max_dex>: pf_Rogue's Mithral chain shirt 4 + 2.
    expect(tok(rogue, 'MAXDEX'), '+6');
    expect(tok(quasvin, 'MAXDEX'), '+6');
    expect(tok(cleElf, 'MAXDEX'), '+1');
    expect(tok(paladin, 'MAXDEX'), '+1');
    expect(tok(cleric, 'MAXDEX'), '+3');
    expect(tok(bob, 'MAXDEX'), '', reason: 'no cap: Java prints nothing (the port had +99)');
    expect(rogue.getAC(), int.parse(tok(rogue, 'AC.Total')));
  });

  test('part 2 W1: ATTACK.<type>.TOTAL is COMBAT and TOHIT only, as the csheets', () {
    String javaTotal(String sheet, String block) {
      final x = File('${pcgenJavaDir()}/code/testsuite/csheets/$sheet.xml').readAsStringSync();
      final b = RegExp('<attack>.*?<$block' r'>\s*<total>([^<]*)</total>', dotAll: true).firstMatch(x)!;
      return b.group(1)!;
    }
    final chars = {
      '35e_Quasvin': quasvin, '3e_CleElf': cleElf, '35e_Bob': bob, 'pf_Paladin': paladin,
      'pf_Rogue': rogue, 'pf_Cleric': cleric, '3e_MonKee': monKee,
    };
    for (final e in chars.entries) {
      for (final t in ['melee', 'ranged', 'grapple']) {
        expect(tok(e.value, 'ATTACK.${t.toUpperCase()}.TOTAL'), javaTotal(e.key, t), reason: '${e.key} $t');
      }
    }
  });

  test("part 2: the save parts are Java's calculateSaveBonus parts, as the csheets", () {
    const tags = {
      'total': 'TOTAL', 'base': 'BASE', 'feats': 'FEATS', 'magic_mod': 'MAGIC',
      'misc_mod': 'MISC.NOMAGIC.NOSTAT', 'race': 'RACE', 'epic_mod': 'EPIC',
    };
    final chars = {
      '35e_Quasvin': quasvin, '3e_CleElf': cleElf, '35e_Bob': bob, 'pf_Paladin': paladin,
      'pf_Rogue': rogue, 'pf_Cleric': cleric, '3e_MonKee': monKee,
    };
    for (final e in chars.entries) {
      final x = File('${pcgenJavaDir()}/code/testsuite/csheets/${e.key}.xml').readAsStringSync();
      final saves = RegExp(r'<saving_throw>(.*?)</saving_throw>', dotAll: true).allMatches(x).toList();
      expect(saves, hasLength(3));
      for (var i = 0; i < 3; i++) {
        for (final t in tags.entries) {
          final java = RegExp('<${t.key}>([^<]*)</${t.key}>').firstMatch(saves[i].group(1)!)!.group(1)!;
          expect(tok(e.value, 'CHECK.$i.${t.value}'), java, reason: '${e.key} save $i ${t.key}');
        }
      }
    }
    expect(tok(rogue, 'CHECK.1.NOSIGN'), '18');
  });

  test("part 2 W3: FEATHIT / TEMPLATEHIT are the feats' and templates' weapon bonuses, as the csheets", () {
    // Every csheet weapon has +0 in all four (no test character has a feat's
    // or template's WEAPON bonus); the port printed nothing.
    var rows = 0;
    for (final c in [cleElf, quasvin, bob, paladin, rogue, cleric, monKee]) {
      for (var i = 0; i < 10; i++) {
        if (tok(c, 'WEAPON.$i.NAME').isEmpty) break;
        rows++;
        expect([for (final t in ['FEATHIT', 'FEATDAMAGE', 'TEMPLATEHIT', 'TEMPLATEDAMAGE']) tok(c, 'WEAPON.$i.$t')],
            ['+0', '+0', '+0', '+0']);
      }
    }
    expect(rows, greaterThan(5));
  });

  test("part 2: WEAPONH's damage is Java's unarmed damage (UDAM), as the csheets", () {
    // csheets/*.xml <unarmed><damage>: 3e Monk 8 UDAM 1d10; Small 1d2.
    final java = {
      '35e_Quasvin': (quasvin, '1d3+1'), '3e_CleElf': (cleElf, '1d3'), '35e_Bob': (bob, '1d3+3'),
      'pf_Paladin': (paladin, '1d3+4'), 'pf_Rogue': (rogue, '1d2+1'), 'pf_Cleric': (cleric, '1d3'),
      '3e_MonKee': (monKee, '1d10+1'),
    };
    final got = {for (final e in java.entries) e.key: tok(e.value.$1, 'WEAPONH.DAMAGE')};
    expect(got, {for (final e in java.entries) e.key: e.value.$2});
    expect(monKee.adjustDamage('1d3', 1), '1d4');
    expect(monKee.adjustDamage('2d4', 1), '2d6', reason: 'its own BASEDICE line');
    expect(monKee.adjustDamage('3d4', 1), '3d6', reason: 'by 1d4 (UP 1d6) times 3');
    expect(monKee.adjustDamage('1d6', -2), '1d3');
  });

  test('review F1: ATTACK.UNARMED.TOTAL is the melee total on the melee cycle, as Java', () {
    // Java AttackInfo: getAttackString(MELEE, getTotalToken(MELEE)). The 3e
    // Monk's own UAB cycle (+7/+4) is WEAPONH's, not this token's.
    expect(tok(monKee, 'ATTACK.UNARMED.TOTAL'), tok(monKee, 'ATTACK.MELEE.TOTAL'));
    expect(tok(monKee, 'ATTACK.UNARMED.TOTAL'), '+7/+2');
    expect(tok(monKee, 'WEAPONH.TOTALHIT'), '+7/+4');
    expect(monKee.getAttackString('UNARMED', total: true), '+7/+2');
  });
}
