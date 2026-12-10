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

// FP-165b: SPELLLEVEL in a class file is Java's global SpelllevelLst on the
// object of its line: on the class line it belongs to the PCClass, on a
// level line to that PCClassLevel, so it counts from that level on. Its
// SPELLLEVEL:DOMAIN adds to the named domain's list. Before, a level line's
// entries were read nowhere (and a raw class-wide copy, SPELL_LEVEL_ADDS,
// was never read). Tiny data in a temp folder, nothing saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/spell/spell.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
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
    tmp = Directory.systemTemp.createTempSync('fp165b_');
    final classes = File(p.join(tmp.path, 'classes.lst'))
      ..writeAsStringSync([
        'CLASS:Mage\tHD:4\tTYPE:Base.PC\tFACT:SpellType|Arcane\tMEMORIZE:YES\tKNOWNSPELLS:LEVEL=0|LEVEL=1'
            '\tSPELLLEVEL:CLASS|Mage=1|Bless',
        '1\tCAST:3,1\tSPELLLEVEL:DOMAIN|Lore=1|Aid',
        '2\tCAST:3,2\tSPELLLEVEL:CLASS|Mage=1|Ward\tSPELLLEVEL:CLASS|Mage=1|Glow|PREALIGN:CE',
      ].join('\n'));
    final spells = File(p.join(tmp.path, 'spells.lst'))
      ..writeAsStringSync(['Light\tCLASSES:Mage=0', 'Bless', 'Ward', 'Glow', 'Aid'].join('\n'));
    final domains = File(p.join(tmp.path, 'domains.lst'))..writeAsStringSync('Lore');
    final c = Campaign()..setName('FP165b Test');
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_CLASS'),
        CampaignSourceEntry(c, classes.uri.toString()));
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_DOMAIN'),
        CampaignSourceEntry(c, domains.uri.toString()));
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_SPELL'),
        CampaignSourceEntry(c, spells.uri.toString()));
    final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP165bMode');
    await loader.run();
    ds = loader.getDataSetFacade() as DataSet;
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  CharacterFacadeImpl mage(int levels, {String align = 'LG', bool lore = false}) => CharacterFacadeImpl({
        'name': 'M',
        'gameMode': 'FP165bMode',
        'alignmentKey': align,
        'classLevels': [for (var i = 0; i < levels; i++) {'classKey': 'Mage'}],
        if (lore) 'selectedDomains': ['Lore'],
        if (lore) 'domainSources': {'Lore': 'Mage'},
      })..restoreFromDataset(ds);

  List<String> known(CharacterFacadeImpl c) => [
        for (final s in c.getKnownSpellEntries())
          '${s['level']}:${s['name']}${s['domain'] == null ? '' : ' (${s['domain']})'}',
      ]..sort();

  Spell spell(String name) => ds.spells.firstWhere((s) => s.getKeyName() == name);

  test("the class line's SPELLLEVEL counts from level 1; a level 2 line's only from level 2", () {
    expect(known(mage(1)), ['0:Light', '1:Bless']);
    expect(known(mage(2)), ['0:Light', '1:Bless', '1:Ward']);
  });

  test("a level line's PREs are judged (FP-165)", () {
    expect(known(mage(2, align: 'CE')), ['0:Light', '1:Bless', '1:Glow', '1:Ward']);
  });

  test('the export follows (SOURCELEVEL)', () {
    expect(mage(1).spellFields(spell('Ward'), classKey: 'Mage')['SOURCELEVEL'], '');
    expect(mage(2).spellFields(spell('Ward'), classKey: 'Mage')['SOURCELEVEL'], 'Mag1');
  });

  test("a level line's SPELLLEVEL:DOMAIN adds to that domain's list", () {
    expect(known(mage(1, lore: true)), ['0:Light', '1:Aid (Lore)', '1:Bless']);
    expect(mage(1, lore: true).spellFields(spell('Aid'), classKey: 'Mage')['SOURCELEVEL'], 'Lore1');
  });
}
