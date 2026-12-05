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
//
// Opened from temp copies, nothing saved.
// Run:  flutter test --tags compat --run-skipped test/compat/fp87_combat_compat_test.dart
@Tags(['compat'])
library;

import 'dart:io';

import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/io/character_text_export.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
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
  final f = File('${tmp.path}/$file')..writeAsStringSync(text);
  return (await CharacterFileIO.load(f.path, dataset: datasetRegistry[gameMode.toLowerCase()]))!;
}

void main() {
  late CharacterFacadeImpl quasvin, cleElf, bob;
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
}
