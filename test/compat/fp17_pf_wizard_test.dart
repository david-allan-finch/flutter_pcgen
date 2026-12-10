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

// FP-17 and FP-38: after loading Pathfinder Core, no class is named after a
// SUBCLASS/SUBSTITUTION or REPEATLEVEL line, and the Wizard has its CAST
// table and its school subclasses. Loads the port's own data/ and system/
// (tagged compat: run with `flutter test --tags compat --run-skipped`). Runs
// inside guardedZone, which refuses any file under the user profile.
@Tags(['compat'])
library;

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/sub_class.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';

void main() {
  test('PF Core: no SUBCLASS or REPEATLEVEL "class"; the Wizard casts and has its schools', () async {
    final printed = <String>[], refused = <String>[];
    await guardedZone(printed: printed, refused: refused, () async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();
      final core = Globals.getCampaignList()
          .firstWhere((c) => c.getKeyName() == 'Pathfinder RPG Core Supplements');
      final loader = SourceFileLoader(NullDelegate(), [core], 'Pathfinder');
      await loader.run();
      final ds = loader.getDataSetFacade() as DataSet;

      final names = ds.classes.map((c) => c.getKeyName()).toList();
      expect(names.where((n) => n.startsWith('SUBCLASS') || n.startsWith('SUBSTITUTION') || n.contains('REPEATLEVEL')),
          isEmpty);
      expect(names.where((n) => int.tryParse(n.split(':').first) != null), isEmpty);
      final wizard = ds.classes.firstWhere((c) => c.getKeyName() == 'Wizard');
      expect(wizard.hasSpells, isTrue);
      expect(wizard.getCastSlotsAt(1), [3, 1]);
      final schools = wizard.getSafeListFor<SubClass>(ListKey.getConstant<SubClass>('SUB_CLASS'))
          .map((s) => s.getKeyName());
      expect(schools, containsAll(['Abjurer', 'Conjurer', 'Diviner', 'Enchanter', 'Evoker']));
      final cleric = ds.classes.cast<PCClass?>().firstWhere((c) => c!.getKeyName() == 'Cleric', orElse: () => null);
      expect(cleric?.hasSpells, isTrue);
    });
    expect(refused, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
