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

// FP-158 review N1: PREPROFWITHARMOR / PREPROFWITHSHIELD with a named key
// (Shield, Buckler, Shield (Light)). Java's PreArmorProfTester /
// PreShieldProfTester look up the item of equipment with that key and count
// each grant that provides its proficiency (PROFICIENCY:ARMOR|x /
// SHIELD|x) or its type; a grant merely named like the key, with no item of
// that key, does not count. In memory and a temp folder only.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP158N';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _files = <(String, String)>[
  ('FILE_ABILITY_CATEGORY', '''
ABILITYCATEGORY:FEAT\tVISIBLE:YES\tEDITABLE:YES\tEDITPOOL:YES\tCATEGORY:FEAT
'''),
  ('FILE_EQUIP', '''
Buckler\tTYPE:Shield.Buckler\tPROFICIENCY:SHIELD|Buckler
Shield (Light)\tTYPE:Shield.Light\tPROFICIENCY:SHIELD|Light Shield
Odd Shield\tTYPE:Shield.Heavy
Chain Shirt\tTYPE:Armor.Light\tPROFICIENCY:ARMOR|Chain Shirt
'''),
  ('FILE_TEMPLATE', '''
Buckler Trained\tAUTO:SHIELDPROF|Buckler
Light Typed\tAUTO:SHIELDPROF|SHIELDTYPE=Light
Named Only\tAUTO:SHIELDPROF|Tower
Odd Trained\tAUTO:SHIELDPROF|Odd Shield
Light Armored\tAUTO:ARMORPROF|ARMORTYPE=Light
'''),
  ('FILE_FEAT', '''
Need Buckler\tCATEGORY:FEAT\tPREPROFWITHSHIELD:1,Buckler
Need Light Shield\tCATEGORY:FEAT\tPREPROFWITHSHIELD:1,Shield (Light)
Need Tower\tCATEGORY:FEAT\tPREPROFWITHSHIELD:1,Tower
Need Odd\tCATEGORY:FEAT\tPREPROFWITHSHIELD:1,Odd Shield
Need Two\tCATEGORY:FEAT\tPREPROFWITHSHIELD:2,Buckler,Shield (Light)
Need Chain\tCATEGORY:FEAT\tPREPROFWITHARMOR:1,Chain Shirt
Need Light Type\tCATEGORY:FEAT\tPREPROFWITHSHIELD:1,TYPE.Light
'''),
];

void main() {
  late Directory tmp;
  late DataSet ds;
  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp158n_');
    final c = Campaign()
      ..setName('FP158N Test')
      ..setKeyName('FP158N Test');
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

  bool qualifies(List<String> templates, String feat) {
    final c = CharacterFacadeImpl({'name': 'T', 'appliedTemplates': templates})..restoreFromDataset(ds);
    return c.isQualifiedForAbility(ds.findAbility('FEAT', feat)!);
  }

  test("a named key counts a grant of the item's proficiency", () {
    expect(qualifies(['Buckler Trained'], 'Need Buckler'), isTrue);
    expect(qualifies([], 'Need Buckler'), isFalse);
    expect(qualifies(['Buckler Trained'], 'Need Light Shield'), isFalse,
        reason: "Shield (Light)'s proficiency is Light Shield");
    expect(qualifies(['Odd Trained'], 'Need Odd'), isTrue, reason: 'no PROFICIENCY: the item key');
    expect(qualifies(['Light Armored'], 'Need Chain'), isTrue, reason: 'armour: by type Light');
    expect(qualifies([], 'Need Chain'), isFalse);
  });

  test("a named key counts a grant of one of the item's types", () {
    expect(qualifies(['Light Typed'], 'Need Light Shield'), isTrue, reason: 'SHIELDTYPE=Light, the item is Shield.Light');
    expect(qualifies(['Light Typed'], 'Need Buckler'), isFalse, reason: 'a Buckler is not Light');
    expect(qualifies(['Light Typed'], 'Need Light Type'), isTrue);
  });

  test('a grant named like the key, with no item of that key, does not count (Java)', () {
    expect(qualifies(['Named Only'], 'Need Tower'), isFalse);
  });

  test('a count of keys: each must be provided', () {
    expect(qualifies(['Buckler Trained', 'Light Typed'], 'Need Two'), isTrue);
    expect(qualifies(['Buckler Trained'], 'Need Two'), isFalse);
  });
}
