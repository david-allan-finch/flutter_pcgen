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

// FP-17 ac-check follow-ups:
// 1. Through SourceFileLoader (not by calling loadSubLines directly), a
//    SUBCLASSLEVEL line ends up on the subclass: SourceFileLoader must call
//    PCClassLoader.loadSubLines, as Java's SourceFileLoader does.
// 2. A subclass gets copies of its class's level objects (Java
//    PCClass.copyLevelsFrom clones them), not shared ones.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/sub_class.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

List<String> list(dynamic o, String key) =>
    (o.getSafeListFor(ListKey.getConstant<String>(key)) as List).cast<String>();

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('fp17_sfl_'));
  tearDown(() => tmp.deleteSync(recursive: true));

  /// Loads a Wizard with an Abjurer subclass through SourceFileLoader.
  Future<(PCClass, SubClass)> wizardAndAbjurer() async {
    final f = File(p.join(tmp.path, 'classes.lst'))
      ..writeAsStringSync([
        'CLASS:Wizard\tHD:6\tMAXLEVEL:20',
        'SUBCLASS:Abjurer\t\tCOST:0\tCHOICE:SCHOOL|Abjuration',
        'SUBCLASSLEVEL:1\tABILITY:Wizard Class Feature|AUTOMATIC|Abjuration School',
        '1\tCAST:0,1',
        '2\tCAST:0,2',
      ].join('\n'));
    final c = Campaign()..setName('FP17 Test');
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_CLASS'),
        CampaignSourceEntry(c, f.uri.toString()));
    final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP17Mode');
    await loader.run();
    final ds = loader.getDataSetFacade() as DataSet;
    final wizard = ds.classes.firstWhere((k) => k.getKeyName() == 'Wizard');
    final subs = wizard.getSafeListFor<SubClass>(ListKey.getConstant<SubClass>('SUB_CLASS'));
    expect(subs.map((s) => s.getKeyName()), ['Abjurer']);
    return (wizard, subs.single);
  }

  test('through SourceFileLoader, the SUBCLASSLEVEL line is on the subclass and the class levels are copied', () async {
    final (wizard, abjurer) = await wizardAndAbjurer();
    expect(list(abjurer.getOriginalClassLevel(1), 'AUTO_ABILITIES'), ['Abjuration School']); // FP-39: on the level
    expect(abjurer.getCastSlotsAt(2), [0, 2]);
    expect(list(wizard.getOriginalClassLevel(1), 'AUTO_ABILITIES'), isEmpty);
  });

  test('a subclass gets its own copies of the per-level tables: changing one does not change the other', () async {
    // The port's level lines fill per-level tables (CAST, KNOWN, abilities)
    // beside the level objects; copyLevelsFrom copies them.
    final (wizard, abjurer) = await wizardAndAbjurer();
    abjurer.getCastSlotsAt(2).add(9);
    expect(wizard.getCastSlotsAt(2), [0, 2]);
    wizard.getCastSlotsAt(1).add(7);
    expect(abjurer.getCastSlotsAt(1), [0, 1]);
  });

  test("a subclass gets copies of its class's level objects, not shared ones", () {
    // The port's loader makes no level objects yet, so they are made here.
    final wizard = PCClass()..setName('Wizard');
    final theirs = wizard.getOriginalClassLevel(2);
    final abjurer = SubClass()..setName('Abjurer');
    abjurer.copyLevelsFrom(wizard);
    final mine = abjurer.getOriginalClassLevel(2);
    expect(identical(mine, theirs), isFalse);
    final probe = ListKey.getConstant<String>('TYPE');
    mine.addToListFor(probe, 'FP17Probe');
    expect(theirs.getSafeListFor<String>(probe), isNot(contains('FP17Probe')));
    theirs.addToListFor(probe, 'FP17Other');
    expect(mine.getSafeListFor<String>(probe), isNot(contains('FP17Other')));
  });
}
