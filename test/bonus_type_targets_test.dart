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

// FP-126: a bonus target `TYPE=x` is stored as Java stores it, `TYPE.x`, in
// every category where Java does that (MultiTagBonusObj.parseToken and the
// BonusObj tokens that replace '=' themselves), so the lookups that ask for
// `TYPE.x` find it. Before, the target was kept as written and never found:
// the 3.5e hill dwarf's `BONUS:SKILL|TYPE=Craft...` (13 example files).
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  List<String> targets(String bonus) => ParsedBonus.parse(bonus)!.targets;

  group('targets as Java stores them', () {
    test('TYPE= becomes TYPE. in the categories Java changes', () {
      expect(targets('SKILL|TYPE=Craft,Appraise|2'), ['TYPE.Craft', 'Appraise']);
      expect(targets('SKILLRANK|TYPE=Knowledge|1'), ['TYPE.Knowledge']);
      expect(targets('MOVEADD|TYPE=Walk|10'), ['TYPE.Walk']);
      expect(targets('PCLEVEL|TYPE=Arcane|1'), ['TYPE.Arcane']);
      expect(targets('ITEMCOST|TYPE=Armor|150'), ['TYPE.Armor']);
      expect(targets('COMBAT|TYPE=Melee|1'), ['TYPE.Melee'], reason: 'a MultiTag token');
      expect(targets('WEAPONPROF=Longsword|TYPE=Slashing|1'), ['TYPE.Slashing'], reason: 'WEAPONPROF= is MultiTag');
      expect(targets('ITEMWEIGHT|TYPE=Armor=Light|0.5'), ['TYPE.Armor.Light'], reason: "Java replaces every '='");
    });

    test("SKILL's STAT= too; SKILLPOOL's CLASS and LEVEL targets", () {
      expect(targets('SKILL|STAT=DEX|1'), ['STAT.DEX']);
      expect(targets('SKILLPOOL|CLASS=Rogue;LEVEL=1|2'), ['CLASS.Rogue;LEVEL.1']);
      expect(targets('SKILLPOOL|LEVEL=3|1'), ['LEVEL.3']);
    });

    test('kept as written: other categories, and the LOADMULT tags', () {
      expect(targets('VAR|TYPE=X|1'), ['TYPE=X']);
      expect(targets('STAT|TYPE=X|1'), ['TYPE=X']);
      expect(targets('LOADMULT|TYPE=SIZE|1'), ['TYPE=SIZE']);
      expect(targets('LOADMULT|TYPE=Size|1'), ['TYPE=Size'], reason: 'upper-cased by Java, then the tag');
      expect(targets('MOVEADD|Walk|10'), ['Walk']);
    });

    // SKILL's case is FP-149's (on master), not tested here.
    test('case: the targets other than SKILL are upper-cased first (Bonus.newBonus)', () {
      expect(targets('MOVEADD|type=Walk|10'), ['type.Walk']);
    });
  });

  group('through the facade (real loader)', () {
    late Directory tmp;
    late DataSet ds;

    setUpAll(() async {
      tmp = Directory.systemTemp.createTempSync('fp126_');
      File lst(String name, List<String> lines) =>
          File(p.join(tmp.path, name))..writeAsStringSync(lines.join('\n'));
      final files = <String, File>{
        'FILE_SKILL': lst('skills.lst', [
          'Craft\tKEYSTAT:INT\tTYPE:Craft',
          'Craft (Stonemasonry)\tKEYSTAT:INT\tTYPE:Craft',
          'Appraise\tKEYSTAT:INT',
        ]),
        'FILE_RACE': lst('races.lst', [
          'Hill Folk\tSIZE:M\tMOVE:Walk,20\tBONUS:SKILL|TYPE=Craft|2|TYPE=Racial',
          'Plain Folk\tSIZE:M\tMOVE:Walk,30',
        ]),
      };
      final c = Campaign()..setName('FP126 Test');
      for (final e in files.entries) {
        c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, e.value.uri.toString()));
      }
      final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP126Mode');
      await loader.run();
      ds = loader.getDataSetFacade() as DataSet;
    });
    tearDownAll(() {
      try {
        tmp.deleteSync(recursive: true);
      } on FileSystemException {/* a load may still hold a file */}
    });

    CharacterFacadeImpl read(String race) =>
        PCGCharacterIO.read(['PCGVERSION:2.0', 'CHARACTERNAME:D', 'RACE:$race'].join('\n'), dataset: ds)
          ..rebuildBonuses(ds);

    test('a race\'s BONUS:SKILL|TYPE=Craft counts on every Craft skill, not on others', () {
      final c = read('Hill Folk');
      expect(c.getSkillBonus('Craft (Stonemasonry)', 'Craft (Stonemasonry)'), 2);
      expect(c.getSkillBonus('Craft', 'Craft'), 2);
      expect(c.getSkillBonus('Appraise', 'Appraise'), 0);
      expect(read('Plain Folk').getSkillBonus('Craft', 'Craft'), 0);
    });
  });
}
