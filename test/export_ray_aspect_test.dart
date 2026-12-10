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

// FP-68 point 7: the PF sheets' natural attack block (base.xml.ftl:884,
// csheet_fantasy_generic_export) prints
// ABILITYALL.Natural Attack.<n>.TYPE=NaturalAttack.ASPECT.NaturalAttackThreatRange
// and ...NaturalAttackCritMult. Java fills each aspect's %1 from its
// variable (Aspect.getAspectText); the app showed the raw
// "%1|RayThreatRange / / x%1|RayCritMult". In memory and a temp folder
// only: nothing is saved.

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_test/flutter_test.dart';

late Directory tmp;
var fileNo = 0;

CampaignSourceEntry entry() {
  final f = File('${tmp.path}/f${fileNo++}.lst')..writeAsStringSync('');
  return CampaignSourceEntry(Campaign(), Uri.file(f.path).toString());
}

Ability ab(String name, List<String> toks) {
  final a = Ability()..setName(name);
  for (final t in toks) {
    GenericLoader<CDOMObject>(() => a).processToken(RuntimeLoadContext(), a, entry(), t);
  }
  return a;
}

void main() {
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp68_ray_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test('the Ray block fills %1 from RayThreatRange and RayCritMult', () {
    final ds = DataSet()
      ..addAbility(AbilityCategory('Natural Attack'), ab('Touch Attack (Ray)', [
        'TYPE:NaturalAttack',
        'DEFINE:RayThreatRange|0',
        'DEFINE:RayCritMult|0',
        'BONUS:VAR|RayThreatRange|20',
        'BONUS:VAR|RayCritMult|2',
        'ASPECT:NaturalAttackThreatRange|%1|RayThreatRange',
        'ASPECT:NaturalAttackCritMult|/x%1|RayCritMult',
      ]));
    final c = PCGCharacterIO.read([
      'PCGVERSION:2.0',
      'CHARACTERNAME:Ray Test',
      'ABILITY:Natural Attack|TYPE:NORMAL|CATEGORY:Natural Attack|KEY:Touch Attack (Ray)|TYPE:x',
    ].join('\n'), dataset: ds)
      ..restoreFromDataset(ds);
    final t = PcgenTokenContext(c, ds);
    const p = 'ABILITYALL.Natural Attack.0.TYPE=NaturalAttack.ASPECT';
    expect(t.pcstring('$p.NaturalAttackThreatRange') + t.pcstring('$p.NaturalAttackCritMult'), '20/x2');
  });
}
