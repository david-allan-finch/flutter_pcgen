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

// FP-39 (FP-12 drafts C1a): class level lines keep their level in the loader.
// Java's PCClassLoader.parseClassLevelLine puts every token of a level line
// on that level's PCClassLevel through the normal token path. The port put
// BONUS, DEFINE, AUTO, ... on the class (so they counted from level 1) and
// dropped SAB, SR, MOVE, CSKILL, KIT, ... on the floor ("ClassLevel token").
// Loaded from LST text through the real class loader; nothing is saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/inst/pc_class_level.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/special_ability.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/load_drop_report.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _classes = [
  'CLASS:Leveller\tHD:8\tTYPE:Base.PC\tMAXLEVEL:9\tBONUS:COMBAT|AC|7|TYPE=Insight',
  '3\tSAB:Third Sight\tSR:10+CL\tMOVE:Fly,30\tCSKILL:Climb\tKIT:1|Starter Kit'
      '\tABILITY:FEAT|VIRTUAL|Alertness|PREVAREQ:Watchful,1\tPREVARGTEQ:Gate,1',
  '5\tBONUS:COMBAT|AC|1\tDEFINE:FifthVar|2\tSPELLS:Innate|TIMES=1|Light\tDR:5/Magic',
  '1:REPEATLEVEL:3\tBONUS:ABILITYPOOL|Leveller Feat|1',
  '2\tCAST:1,1\tKNOWN:2,1',
];

void main() {
  late Directory tmp;
  late DataSet ds;
  final drops = <String>[];

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp39_');
    final f = File(p.join(tmp.path, 'classes.lst'))..writeAsStringSync(_classes.join('\n'));
    final c = Campaign()..setName('FP39 Test');
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_CLASS'), CampaignSourceEntry(c, f.uri.toString()));
    LoadDropReport.listener = (kind, detail) => drops.add('$kind: $detail');
    final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP39Mode');
    await loader.run();
    LoadDropReport.listener = null;
    ds = loader.getDataSetFacade() as DataSet;
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  PCClass cls() => ds.classes.firstWhere((c) => c.getKeyName() == 'Leveller');
  PCClassLevel level(int n) => cls().getOriginalClassLevel(n);
  List<String> bonuses(PCClassLevel l) => [
        for (final b in l.getSafeListFor(ListKey.getConstant<ParsedBonus>('PARSED_BONUS')))
          '${b.category}|${b.targets.join(',')}|${b.formula}',
      ];

  test('a level-5 BONUS is on level 5 only, not on the levels before', () {
    expect(bonuses(level(5)), contains('COMBAT|AC|1'));
    for (final n in [1, 2, 3, 4]) {
      expect(bonuses(level(n)), isNot(contains('COMBAT|AC|1')), reason: 'level $n');
    }
  });

  test('1:REPEATLEVEL:3 puts its tokens on levels 1, 4 and 7, up to MAXLEVEL 9', () {
    for (final n in [1, 4, 7]) {
      expect(bonuses(level(n)), contains('ABILITYPOOL|Leveller Feat|1'), reason: 'level $n');
    }
    for (final n in [2, 3, 5, 6, 8, 9]) {
      expect(bonuses(level(n)), isNot(contains('ABILITYPOOL|Leveller Feat|1')), reason: 'level $n');
    }
  });

  test('SAB, SR, MOVE, CSKILL, KIT and a level PRE are on the level object, '
      'and no level-line token is dropped', () {
    final l3 = level(3);
    expect(l3.getSafeListFor(ListKey.getConstant<SpecialAbility>('SAB')).map((s) => s.getKeyName()),
        contains('Third Sight'));
    expect(l3.getObject(CDOMObjectKey.getConstant<String>('SR_FORMULA')), '10+CL');
    expect(l3.getSafeListFor(ListKey.getConstant<String>('CLASS_SKILLS')), contains('Climb'));
    expect(l3.getSafeListFor(ListKey.getConstant<String>('KIT_LIST')), contains('1|Starter Kit'));
    expect(l3.getSafeListFor(ListKey.getConstant<ParsedPrereq>('PARSED_PREREQ')).map((p) => p.raw),
        contains('Gate,1'));
    expect(drops.where((d) => d.startsWith('ClassLevel')), isEmpty, reason: drops.join('\n'));
  });

  test('an ABILITY of any nature, with its PRE, is kept on its level', () {
    expect(level(3).getSafeListFor(ListKey.getConstant<String>('ABILITY_TOKEN_ENTRIES')).join(';'),
        allOf(contains('VIRTUAL'), contains('Alertness'), contains('PREVAREQ:Watchful,1')));
  });

  test('DEFINE, SPELLS and DR are on level 5', () {
    final l5 = level(5);
    expect(l5.getSafeListFor(ListKey.getConstant<String>('INNATE_SPELLS')), isNotEmpty);
    expect(l5.getSafeListFor(ListKey.getConstant<String>('DR_LIST')), isNotEmpty);
  });

  test("CAST and KNOWN stay the class's tables; the class line stays the class's; "
      'no class is made from a level line', () {
    expect(cls().getCastSlotsAt(2), [1, 1]);
    expect(cls().getKnownSlotsAt(2), [2, 1]);
    expect(bonuses(level(2)), isEmpty);
    expect(ds.classes.where((c) => RegExp(r'^\d').hasMatch(c.getKeyName())), isEmpty);
    expect(
        [for (final b in cls().getSafeListFor(ListKey.getConstant<ParsedBonus>('PARSED_BONUS'))) b.formula],
        contains('7'));
  });
}
