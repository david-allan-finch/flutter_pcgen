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

// FP-65 D ac-check: breakages no test held (FP-65-D-ac-check.md).
// - The grant rounds' cap is Java's 31: a chain of grants, each gated on a
//   variable the one before sets, needs one round a link. Fifteen links come
//   in only with a cap above 3 (a cap of 3 passed every test; a character is
//   rebuilt a few times while it is made, each rebuild going on from the
//   last, so the chain is longer than 3 rounds times those rebuilds).
// - A PRESIZE grant is judged on the race's size.
// - The build history's modifier rounds down, as the data's STATMOD.
// A tiny data set made from LST text in a temp folder; nothing is saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/tabs/build_history_tab.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/system/character_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP65DHeld';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

/// Link1 to Link15: each sets Chain<n>; the next is granted on it.
const _chain = 15;

String _links() => [
      for (var i = 1; i <= _chain; i++)
        'Link$i\tCATEGORY:Special Ability\tDEFINE:Chain$i|0\tBONUS:VAR|Chain$i|1\n',
    ].join();

String _chainGrants() => [
      for (var i = 1; i <= _chain; i++)
        '\tABILITY:Special Ability|AUTOMATIC|Link$i${i == 1 ? '' : '|PREVARGTEQ:Chain${i - 1},1'}',
    ].join();

Map<String, String> _files() => {
      'FILE_STAT': 'Strength\tSORTKEY:1\tABB:STR\tKEY:STR\tSTATMOD:floor(SCORE/2)-5\n',
      'FILE_ABILITY_CATEGORY': 'ABILITYCATEGORY:Special Ability\tVISIBLE:YES\tEDITABLE:YES'
          '\tEDITPOOL:NO\tCATEGORY:Special Ability\n',
      'FILE_ABILITY': '${_links()}Big Grip\tCATEGORY:Special Ability\n',
      'FILE_RACE': 'Chainfolk\tSIZE:M\tMOVE:Walk,30${_chainGrants()}\n'
          'Bigfolk\tSIZE:L\tMOVE:Walk,30\tABILITY:Special Ability|AUTOMATIC|Big Grip|PRESIZEGTEQ:L\n'
          'Smallfolk\tSIZE:S\tMOVE:Walk,20\tABILITY:Special Ability|AUTOMATIC|Big Grip|PRESIZEGTEQ:L\n',
    };

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp65d_held_');
    final c = Campaign()
      ..setName('FP65DHeld')
      ..setKeyName('FP65DHeld');
    c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), _mode);
    var n = 0;
    for (final e in _files().entries) {
      final f = File(p.join(tmp.path, 'f${n++}.lst'))..writeAsStringSync(e.value);
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key),
          CampaignSourceEntry(c, f.uri.toString()));
    }
    final l = SourceFileLoader(_QuietDelegate(), [c], _mode);
    await l.run();
    ds = l.getDataSetFacade() as DataSet;
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  CharacterFacadeImpl make(String race) {
    final c = CharacterManager.createNewCharacter(null, ds) as CharacterFacadeImpl
      ..restoreFromDataset(ds);
    addTearDown(() => CharacterManager.closeCharacter(c));
    c.setRace(ds.findRace(race)!);
    c.rebuildBonuses(ds);
    return c;
  }

  List<String> granted(CharacterFacadeImpl c) => [for (final a in c.getShownGrantedAbilities()) a.getKeyName()];

  test("the grant rounds stop at Java's 31, not before: a 15-link chain all comes in", () {
    expect(CharacterFacadeImpl.maxGrantRounds, 31);
    final c = make('Chainfolk');
    expect(granted(c), containsAll([for (var i = 1; i <= _chain; i++) 'Link$i']));
    expect(c.grantRounds, lessThan(CharacterFacadeImpl.maxGrantRounds), reason: 'it settles');
  });

  test('a PRESIZE grant is judged on the size', () {
    expect(granted(make('Bigfolk')), contains('Big Grip'));
    expect(granted(make('Smallfolk')), isNot(contains('Big Grip')));
  });

  test("the build history's modifier rounds down, as STATMOD floor(SCORE/2)-5", () {
    expect([for (final s in [3, 7, 8, 9, 10, 11, 12, 18]) buildHistoryStatMod(s)],
        [-4, -2, -1, -1, 0, 0, 1, 4]);
  });
}
