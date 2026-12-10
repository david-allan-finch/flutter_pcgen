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

// FP-63 ticket item 6 (from the FP-19 ac-check): FOLLOWER:<name>=<level>
// is a class level when <name> is a class and a variable otherwise, so the
// classes must be loaded before the companion mods (Java's loader order).
// The campaign here lists the companion mod file first; the loader still
// loads the classes first. The COPYMASTER* formulas are kept as written,
// under the keys MasterFacet reads.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/character/companion_mod.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp63lo_');
    File lst(String name, List<String> lines) =>
        File(p.join(tmp.path, name))..writeAsStringSync(lines.join('\n'));
    // Mods first, classes last, in the campaign's own order.
    final files = <String, File>{
      'FILE_COMPANION_MOD': lst('mods.lst', [
        'FOLLOWER:Wizard=1\tTYPE:Familiar\tCOPYMASTERBAB:MASTER\tCOPYMASTERCHECK:MASTER\tCOPYMASTERHP:max(1,MASTER/2)',
        'FOLLOWER:FamiliarLVL=1\tTYPE:Familiar',
      ]),
      'FILE_RACE': lst('races.lst', ['Human\tSIZE:M']),
      'FILE_CLASS': lst('classes.lst', ['CLASS:Wizard\tHD:4\tTYPE:Base.PC']),
    };
    final c = Campaign()..setName('FP63 LO');
    for (final e in files.entries) {
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, e.value.uri.toString()));
    }
    final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP63LO');
    await loader.run();
    ds = loader.getDataSetFacade() as DataSet;
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  CompanionMod mod(int i) => ds.companionMods.where((m) => m.getCompanionList() == 'Familiar').elementAt(i);

  test('a class named by FOLLOWER is a class level, though its file is listed after the mods', () {
    expect(mod(0).getMapFor(CompanionMod.appliedClassKey), {'Wizard': 1});
    expect(mod(0).getMapFor(CompanionMod.appliedVariableKey), isEmpty);
  });

  test('a name that is not a class is a variable', () {
    expect(mod(1).getMapFor(CompanionMod.appliedVariableKey), {'FamiliarLVL': 1});
    expect(mod(1).getMapFor(CompanionMod.appliedClassKey), isEmpty);
  });

  test("COPYMASTER* formulas as written, under MasterFacet's keys", () {
    expect(mod(0).getString(StringKey.masterBabFormula), 'MASTER');
    expect(mod(0).getString(StringKey.masterCheckFormula), 'MASTER');
    expect(mod(0).getString(StringKey.masterHpFormula), 'max(1,MASTER/2)');
  });
}
