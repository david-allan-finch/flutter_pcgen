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

// FP-136: the 3.5e Barbarian's Fast Movement,
// `BONUS:MOVEADD|TYPE=Walk|10|TYPE=FastMove|PREVARLT:ENCUMBERANCE,2,var("COUNT[EQTYPE.ARMOR.IS.HEAVY]"),1`,
// and the Jump bonus its speed gives (rsrd Jump:
// `BONUS:SKILL|Jump|max(floor((var("MOVE[Walk]")-30)/10)*4,0)`).
// Loaded from LST text through the real loader; nothing is saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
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
    tmp = Directory.systemTemp.createTempSync('fp136_');
    File lst(String name, List<String> lines) =>
        File(p.join(tmp.path, name))..writeAsStringSync(lines.join('\n'));
    final files = <String, File>{
      'FILE_ABILITY_CATEGORY': lst('cats.lst', [
        'ABILITYCATEGORY:Special Ability\tCATEGORY:Special Ability',
      ]),
      'FILE_ABILITY': lst('abilities.lst', [
        'Fast Both\tCATEGORY:Special Ability\tBONUS:MOVEADD|TYPE=Walk|10|TYPE=FastMove|PREVARLT:ENCUMBERANCE,2,var("COUNT[EQTYPE.ARMOR.IS.HEAVY]"),1',
        'Fast Load\tCATEGORY:Special Ability\tBONUS:MOVEADD|TYPE=Walk|10|TYPE=FastMove|PREVARLT:ENCUMBERANCE,2',
        'Fast Plain\tCATEGORY:Special Ability\tBONUS:MOVEADD|TYPE=Walk|10|TYPE=FastMove',
      ]),
      'FILE_SKILL': lst('skills.lst', [
        'Jump\tKEYSTAT:STR\tBONUS:SKILL|Jump|max(floor((var("MOVE[Walk]")-30)/10)*4,0)|TYPE=Speed.STACK',
      ]),
      'FILE_TEMPLATE': lst('templates.lst', [
        'Both\tABILITY:Special Ability|AUTOMATIC|Fast Both',
        'Load\tABILITY:Special Ability|AUTOMATIC|Fast Load',
        'Plain\tABILITY:Special Ability|AUTOMATIC|Fast Plain',
      ]),
      'FILE_RACE': lst('races.lst', ['Human\tSIZE:M\tMOVE:Walk,30']),
      'FILE_CLASS': lst('classes.lst', [
        'CLASS:Raider\tHD:12',
        '1\tABILITY:Special Ability|AUTOMATIC|Fast Both|!PREABILITY:1,CATEGORY=ACF,TYPE.RaiderFastMovement',
      ]),
    };
    final c = Campaign()..setName('FP136 Test');
    for (final e in files.entries) {
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, e.value.uri.toString()));
    }
    final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP136Mode');
    await loader.run();
    ds = loader.getDataSetFacade() as DataSet;
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  CharacterFacadeImpl read(String template) => PCGCharacterIO.read([
        'PCGVERSION:2.0',
        'CHARACTERNAME:B',
        'RACE:Human',
        'TEMPLATESAPPLIED:[NAME:$template]',
      ].join('\n'), dataset: ds)
    ..rebuildBonuses(ds);

  test('granted by a class level line (as the 3.5e Barbarian): Walk 40, Jump +4', () {
    final c = PCGCharacterIO.read([
      'PCGVERSION:2.0',
      'CHARACTERNAME:B',
      'RACE:Human',
      'CLASS:Raider|LEVEL:1',
      'CLASSABILITIESLEVEL:Raider=1|HITPOINTS:12',
    ].join('\n'), dataset: ds)
      ..rebuildBonuses(ds);
    expect(c.getShownGrantedAbilities().map((a) => a.getKeyName()), contains('Fast Both'));
    expect(c.getMovementValues()['Walk'], 40);
    expect(c.getSkillBonus('Jump', 'Jump'), 4);
  });

  for (final t in ['Plain', 'Load', 'Both']) {
    test('$t: light load, no heavy armour: Walk 40, Jump +4', () {
      final c = read(t);
      expect(c.getMovementValues()['Walk'], 40);
      expect(c.getSkillBonus('Jump', 'Jump'), 4);
    });
  }
}
