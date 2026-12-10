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

// FP-140 ac-check: the facade's PRE hooks, held by plain tests (before, only
// the tagged compat tests reached them, and three breakages went uncaught):
// - a natural attack is a weapon proficiency of TYPE Natural
//   (NaturalWeaponProfFacet; PreWeaponProfTester's type test);
// - the PREVAR export fallback BONUS.<cat>.<name>.TOTAL is the bonus total
//   (BonusToken);
// - PRETOTALAB's base attack total is BASEAB plus COMBAT|EPICAB
//   (PreTotalABTester).
// In memory only.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/system/character_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP140H';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _files = <(String, String)>[
  ('FILE_STAT', '''
Strength\tSORTKEY:1\tABB:STR\tKEY:STR\tSTATMOD:floor(SCORE/2)-5
'''),
  ('FILE_RACE', '''
Clawfolk\tSIZE:M\tMOVE:Walk,30\tNATURALATTACKS:Claw,Weapon.Natural.Melee.Slashing,*2,1d4
Plainfolk\tSIZE:M\tMOVE:Walk,30
'''),
  ('FILE_TEMPLATE', '''
Hide\tVISIBLE:YES\tBONUS:COMBAT|AC|2|TYPE=NaturalArmor\tBONUS:COMBAT|AC|1|TYPE=Deflection
Epic\tVISIBLE:YES\tBONUS:COMBAT|BASEAB|2\tBONUS:COMBAT|EPICAB|3
'''),
];

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp140h_');
    final c = Campaign()
      ..setName('FP140H Test')
      ..setKeyName('FP140H Test');
    c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), _mode);
    var n = 0;
    for (final e in _files) {
      final f = File(p.join(tmp.path, 'f${n++}.lst'))..writeAsStringSync(e.$2);
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.$1), CampaignSourceEntry(c, f.uri.toString()));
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

  CharacterFacadeImpl make({String race = 'Plainfolk', List<String> templates = const []}) {
    final c = CharacterManager.createNewCharacter(null, ds) as CharacterFacadeImpl
      ..restoreFromDataset(ds);
    addTearDown(() => CharacterManager.closeCharacter(c));
    c.setRace(ds.findRace(race)!);
    for (final t in templates) {
      c.applyTemplateKey(t);
    }
    c.rebuildBonuses(ds);
    return c;
  }

  test('a natural attack is a proficiency of TYPE Natural, and of no other type', () {
    final c = make(race: 'Clawfolk');
    expect(c.weaponProfsForPrereq(), contains('Claw'));
    expect(c.weaponProfIsType('Claw', 'Natural'), isTrue);
    expect(c.weaponProfIsType('claw', 'NATURAL'), isTrue, reason: 'any case');
    expect(c.weaponProfIsType('Claw', 'Simple'), isFalse);
    expect(make().weaponProfIsType('Claw', 'Natural'), isFalse, reason: 'no claws');
  });

  test('BONUS.<cat>.<name>.TOTAL is the total; a type is its own bonus', () {
    final c = make(templates: ['Hide']);
    expect(c.prereqExportVariable('BONUS.COMBAT.AC.TOTAL'), 3);
    expect(c.prereqExportVariable('BONUS.COMBAT.AC.NaturalArmor'), 2);
    expect(c.prereqExportVariable('BONUS.COMBAT.AC.TOTAL.!Deflection'), 2);
    expect(make().prereqExportVariable('BONUS.COMBAT.AC.TOTAL'), 0);
    expect(c.prereqExportVariable('NotABonus.X.Y'), isNull);
  });

  test("PRETOTALAB's base attack total adds COMBAT|EPICAB", () {
    expect(make(templates: ['Epic']).prereqHooks.baseAttackTotal!(), 5);
    expect(make().prereqHooks.baseAttackTotal!(), 0);
  });
}
