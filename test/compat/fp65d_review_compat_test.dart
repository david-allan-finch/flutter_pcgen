// FP-65 D1 review: checks on pcgen-java's own characters with the real data.
// - F1: a composite bow's STR counts once (the BOWSTR EQMOD's
//   BONUS:WEAPON|DAMAGE|min(%CHOICE,STR)); the export added STR again.
//   35e_L10 has a composite longbow (+4 Str) and STR 24: Java's sheet
//   (csheets/35e_L10(fighter-human-std).htm) prints 1d8+4.
//
// Opened from a temp copy, nothing saved.
// Run:  flutter test --tags compat --run-skipped test/compat/fp65d_review_compat_test.dart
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
  final f = File('${tmp.path}/fp65d.pcg')..writeAsStringSync(text);
  return (await CharacterFileIO.load(f.path, dataset: datasetRegistry[gameMode.toLowerCase()]))!;
}

void main() {
  late CharacterFacadeImpl l10;
  late Directory tmp;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp65d_compat_');
    expect(isForbiddenPath(tmp.path), isFalse);
    final printed = <String>[], refused = <String>[];
    await guardedZone(() async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();
      l10 = await _open('35e_L10(fighter-human).pcg', tmp);
    }, printed: printed, refused: refused);
    expect(refused, isEmpty, reason: 'the check touched a real user folder');
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  test("review F1: the composite longbow (+4 Str) at STR 24 does 1d8+4, as Java's sheet", () {
    // The port's export lists the equipped weapons only (Java lists the
    // carried ones too), so the bow goes in both hands, in memory.
    const name = 'composite longbow (+4 Str)';
    final gear = (l10.toJson()['gear'] as List).cast<Map>().firstWhere((g) => g['name'] == name);
    l10.equipItem('Both Hands', (gear['key'] ?? name) as String);
    final t = PcgenTokenContext(l10, l10.dataSet);
    expect(l10.getStatModByAbb('STR'), 7);
    var bow = -1;
    for (var i = 0; i < 40; i++) {
      if (t.pcstring('WEAPON.$i.NAME') == '*$name') {
        bow = i;
        break;
      }
    }
    expect(bow, isNot(-1), reason: [for (var i = 0; i < 12; i++) t.pcstring('WEAPON.$i.NAME')].join(' / '));
    expect(t.pcstring('WEAPON.$bow.DAMAGE'), '1d8+4', reason: 'the port gave 1d8+8: STR twice');
  });
}
