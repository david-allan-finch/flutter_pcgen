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

// FP-143 part 3 (part 2 report: the PROHIBITEDLIST export): Java's
// ProhibitedListToken. For each class the character has a level in, the
// values of the class's PROHIBITED SpellProhibitors and of the schools chosen
// for it (the PCG's CLASS PROHIBITED), sorted and joined with the text after
// the token's last ',' (else ","). Tiny data in a temp folder, nothing saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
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
    tmp = Directory.systemTemp.createTempSync('fp143_prohib_');
    final classes = File(p.join(tmp.path, 'classes.lst'))
      ..writeAsStringSync([
        'CLASS:Mage\tHD:4\tTYPE:Base.PC\tFACT:SpellType|Arcane\tMEMORIZE:YES',
        '1\tCAST:3,1',
        'CLASS:Warpriest\tHD:8\tTYPE:Base.PC\tPROHIBITED:Necromancy,None,Abjuration',
        '1\tBONUS:HP|CURRENTMAX|1',
        'CLASS:Unused\tHD:8\tTYPE:Base.PC\tPROHIBITED:Enchantment',
        '1\tBONUS:HP|CURRENTMAX|1',
      ].join('\n'));
    final c = Campaign()..setName('FP143 Prohibited');
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_CLASS'),
        CampaignSourceEntry(c, classes.uri.toString()));
    final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP143Mode');
    await loader.run();
    ds = loader.getDataSetFacade() as DataSet;
  });
  tearDownAll(() => tmp.deleteSync(recursive: true));

  CharacterFacadeImpl character(List<String> classes, Map<String, String> prohibited) => CharacterFacadeImpl({
        'name': 'P',
        'gameMode': 'FP143Mode',
        'classLevels': [for (final k in classes) {'classKey': k}],
        'classProhibited': prohibited,
      })..restoreFromDataset(ds);

  String tok(CharacterFacadeImpl c, String t) => PcgenTokenContext(c, ds).pcstring(t);

  test("the classes' PROHIBITED and the chosen schools, sorted, joined with ','", () {
    final c = character(['Mage', 'Warpriest'], {'Mage': 'Illusion,Conjuration', 'Unused': 'Evocation'});
    expect(tok(c, 'PROHIBITEDLIST'), 'Abjuration,Conjuration,Illusion,Necromancy',
        reason: 'not Unused (no level in it), not None; each value once');
  });

  test("the join text is what follows the token's last ','", () {
    final c = character(['Mage', 'Warpriest'], {'Mage': 'Illusion'});
    expect(tok(c, 'PROHIBITEDLIST,/'), 'Abjuration/Illusion/Necromancy');
  });

  test('nothing prohibited gives nothing', () {
    expect(tok(character(['Mage'], {'Mage': 'None'}), 'PROHIBITEDLIST'), '');
  });
}
