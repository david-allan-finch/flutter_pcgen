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

// FP-15: after loading the PF2e Core Rulebook, the `.COPY` lines of
// c_equip_magic.lst have made their items ("Breastplate.COPY=Breastplate of
// Command ... COST:1000"). Loads the port's own data/ and system/ (tagged
// compat: run with `flutter test --tags compat --run-skipped`). Runs inside
// guardedZone, which refuses any file under the user profile.
@Tags(['compat'])
library;

import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';

void main() {
  test('PF2e Core: Breastplate of Command is made by .COPY, with COST 1000', () async {
    final printed = <String>[], refused = <String>[];
    await guardedZone(printed: printed, refused: refused, () async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();
      final core = Globals.getCampaignList().firstWhere((c) => c.getKeyName() == 'PF2 - Core Rulebook');
      final loader = SourceFileLoader(NullDelegate(), [core], 'Pathfinder_2');
      await loader.run();
      final ds = loader.getDataSetFacade() as DataSet;
      Equipment? item(String key) =>
          ds.equipment.cast<Equipment?>().firstWhere((e) => e!.getKeyName() == key, orElse: () => null);
      final copy = item('Breastplate of Command');
      expect(copy, isNotNull);
      expect(copy!.getString(StringKey.cost), '1000');
      expect(copy.isType('Magical'), isTrue);
      expect(item('Greater Breastplate of Command')!.getString(StringKey.cost), '22000');
      final base = item('Breastplate')!;
      expect(base.getString(StringKey.cost), isNot('1000'));
      expect(base.isType('Magical'), isFalse);
    });
    expect(refused, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
