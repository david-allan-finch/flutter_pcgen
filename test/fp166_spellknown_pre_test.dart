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

// FP-166: SPELLKNOWN parsed as Java's SpellknownLst: the same parse as
// SPELLLEVEL but CLASS only, and every spell keeps the token's PREs
// (tpr.addAllPrerequisites), judged for the character (FP-165). Before, the
// parse stopped at the PRE and dropped it. Tiny data in a temp folder.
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

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp166_');
    final classes = File(p.join(tmp.path, 'classes.lst'))
      ..writeAsStringSync([
        'CLASS:Mage\tHD:4\tTYPE:Base.PC\tFACT:SpellType|Arcane\tMEMORIZE:YES\tKNOWNSPELLS:LEVEL=0',
        '1\tCAST:3,1',
        '2\tCAST:3,2\tSPELLKNOWN:CLASS|Mage=1|Ward',
      ].join('\n'));
    final spells = File(p.join(tmp.path, 'spells.lst'))
      ..writeAsStringSync(['Light\tCLASSES:Mage=0', 'Glow', 'Flare', 'Spark', 'Ward', 'Aid'].join('\n'));
    final domains = File(p.join(tmp.path, 'domains.lst'))
      ..writeAsStringSync('Lore'
          '\tSPELLKNOWN:CLASS|Mage=1|Glow|PREALIGN:LG'
          '\tSPELLKNOWN:CLASS|Mage=1|Flare,Spark|PREALIGN:LG,CE|PREALIGN:CE'
          // Java fails these whole: a DOMAIN list, a bad level.
          '\tSPELLKNOWN:DOMAIN|Lore=1|Aid'
          '\tSPELLKNOWN:CLASS|Mage=1|Aid|Mage=x|Aid');
    final c = Campaign()..setName('FP166 Test');
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_CLASS'),
        CampaignSourceEntry(c, classes.uri.toString()));
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_DOMAIN'),
        CampaignSourceEntry(c, domains.uri.toString()));
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_SPELL'),
        CampaignSourceEntry(c, spells.uri.toString()));
    final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP166Mode');
    await loader.run();
    ds = loader.getDataSetFacade() as DataSet;
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  CharacterFacadeImpl mage(String align, [int levels = 1]) => CharacterFacadeImpl({
        'name': 'M',
        'gameMode': 'FP166Mode',
        'alignmentKey': align,
        'classLevels': [for (var i = 0; i < levels; i++) {'classKey': 'Mage'}],
        'selectedDomains': ['Lore'],
        'domainSources': {'Lore': 'Mage'},
      })..restoreFromDataset(ds);

  List<String> known(CharacterFacadeImpl c) =>
      [for (final s in c.getKnownSpellEntries()) '${s['level']}:${s['name']}']..sort();

  test('every spell keeps the PREs; a DOMAIN list or a bad level fails the whole token', () {
    final lore = ds.domains.firstWhere((d) => d.getKeyName() == 'Lore');
    expect([...lore.getSafeListFor(ListKey.getConstant<String>('SPELLKNOWN_CLASS'))], [
      'Mage|1|Glow\tPREALIGN:LG',
      'Mage|1|Flare\tPREALIGN:LG,CE\tPREALIGN:CE',
      'Mage|1|Spark\tPREALIGN:LG,CE\tPREALIGN:CE',
    ]);
  });

  test('a lawful good mage knows the spell whose PRE passes, not the others', () {
    expect(known(mage('LG')), ['0:Light', '1:Glow']);
  });

  test('a chaotic evil mage knows the others (two PREs, both passing)', () {
    expect(known(mage('CE')), ['0:Light', '1:Flare', '1:Spark']);
  });

  test("a class level line's SPELLKNOWN counts from that level on (FP-165b)", () {
    expect(known(mage('LG', 2)), ['0:Light', '1:Glow', '1:Ward']);
  });
}
