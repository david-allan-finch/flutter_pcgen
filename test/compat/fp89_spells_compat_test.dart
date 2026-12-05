// FP-89: spells as Java's sheets, on pcgen-java's own sample characters.
// - Domain "+1" slots (Java SpellSupportForPCClass.getBonusCastForLevelString):
//   3e_CleElf (Cleric 2, domains Law and Protection from the Cleric) has
//   cast="4", "3+1", "0" at levels 0, 1, 2 (csheets/3e_CleElf.xml).
//
// Opened from a temp copy; nothing saved (PCGCharacterIO.write in memory).
// Run:  flutter test --tags compat --run-skipped test/compat/fp89_spells_compat_test.dart
@Tags(['compat'])
library;

import 'dart:io';

import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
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

final _loaded = <String>{};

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
  final key = '$gameMode|${camps.map((c) => c.getKeyName()).join(',')}';
  if (_loaded.add(key)) {
    final loader = SourceFileLoader(NullDelegate(), camps, gameMode);
    await loader.run();
    registerLoadedSources(gameMode, loader.getDataSetFacade()!, camps.map((c) => c.getDisplayName()));
  }
  final f = File('${tmp.path}/$file')..writeAsStringSync(text);
  return (await CharacterFileIO.load(f.path, dataset: datasetRegistry[gameMode.toLowerCase()]))!;
}

void main() {
  late CharacterFacadeImpl cleElf;
  late Directory tmp;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp89_compat_');
    expect(isForbiddenPath(tmp.path), isFalse);
    final printed = <String>[], refused = <String>[];
    await guardedZone(() async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();
      cleElf = await _open('3e_CleElf.pcg', tmp);
    }, printed: printed, refused: refused);
    expect(refused, isEmpty, reason: 'the check touched a real user folder');
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  test('3e_CleElf: the domain slot prints "3+1" at level 1, as Java', () {
    expect([for (var l = 0; l < 3; l++) cleElf.getCastString('Cleric', l)], ['4', '3+1', '0']);
    expect(cleElf.domainSourceClass('Law')?.getKeyName(), 'Cleric');
  });

  test("3e_CleElf: a DOMAIN line's DOMAINGRANTS and SOURCE are saved back as read", () {
    final out = PCGCharacterIO.write(cleElf);
    expect(out, contains('DOMAIN:Law|DOMAINGRANTS:You cast law spells at +1 caster level.'
        '|SOURCE:[TYPE:PCCLASS|NAME:CLERIC|LEVEL:1]'));
  });
}
