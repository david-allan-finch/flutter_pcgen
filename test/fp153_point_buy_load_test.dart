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

// FP-153 app check A2: a game mode's point-buy methods are loaded, as Java's
// PointBuyMethodReader: pointbuymethods.lst if the game mode has one (Fantasy
// Craft), otherwise pointbuymethods_system.lst (3.5e: "Standard Campaign
// (80)"). Before, the file was parsed after the methods were read (the load
// was not awaited), so no game mode had a method, and the Summary tab listed
// none. A tiny system folder in a temp folder; nothing is saved.
import 'dart:io';

import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/system/user_folders.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tmp;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp153pb_');
    UserFolders.documentsForTest = Directory(p.join(tmp.path, 'docs')).path;
    void file(String mode, String name, List<String> lines) {
      final f = File(p.join(tmp.path, 'system', 'gameModes', mode, name));
      f.parent.createSync(recursive: true);
      f.writeAsStringSync(lines.join('\n'));
    }

    for (final m in ['SysMode', 'OwnMode']) {
      file(m, 'miscinfo.lst', ['# ']);
      file(m, 'statsandchecks.lst', ['STATNAME:Strength\tABB:STR\tSTATMOD:floor(SCORE/2)-5']);
    }
    file('SysMode', 'pointbuymethods_system.lst', [
      '# a comment',
      'STAT:3\t\tCOST:-6',
      'STAT:8\t\tCOST:0',
      'STAT:18\t\tCOST:16',
      'METHOD:Standard Campaign\tPOINTS:80',
    ]);
    file('OwnMode', 'pointbuymethods.lst', [
      'STAT:8\t\tCOST:0',
      'METHOD:Fantasy Craft Standard\tPOINTS:36',
      'METHOD:Larger-Than-Life Heroes\tPOINTS:40',
    ]);
    file('OwnMode', 'pointbuymethods_system.lst', ['METHOD:Not Used\tPOINTS:1']);
    ConfigurationSettings.setDataRoot(tmp.path);
    await GameModeFileLoader().run();
  });
  tearDownAll(() {
    SystemCollections.clearGameModeList();
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  test('pointbuymethods_system.lst: the method and the stat costs (3.5e)', () {
    final g = SystemCollections.getGameModeNamed('SysMode')!;
    expect(g.getPurchaseMethods(), [(name: 'Standard Campaign', points: '80')]);
    expect(g.getPointBuyStatCosts().length, 3);
  });

  test("the game mode's own pointbuymethods.lst first (Fantasy Craft), not the _system one", () {
    final g = SystemCollections.getGameModeNamed('OwnMode')!;
    expect(g.getPurchaseMethods(), [
      (name: 'Fantasy Craft Standard', points: '36'),
      (name: 'Larger-Than-Life Heroes', points: '40'),
    ]);
    expect(g.getPointBuyStatCosts().length, 1);
  });
}
