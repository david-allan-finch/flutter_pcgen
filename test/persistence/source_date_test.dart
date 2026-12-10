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

// FP-50 point 6: SOURCEDATE, as Java (pcgen-java 798dca368e):
// - SourcedateLst: the value is a date, `yyyy-MM` parsed leniently;
// - SourceLoader / LoadContext stateful information: a file's SOURCE line
//   gives its SOURCEDATE to every new object of the file (KitLoader clears
//   it at a REGION line);
// - LstObjectFileLoader.storeObject: a later object with a key that is taken
//   replaces the first when it has a SOURCEDATE and the first has none or an
//   earlier one; otherwise it is forgotten.
// The .lst files are written to a temp folder.

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/base/loadable.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/core/kit.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/persistence/lst/ability_loader.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/kit_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/load_drop_report.dart';
import 'package:flutter_pcgen/src/persistence/lst/lst_object_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/p_c_class_loader.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_test/flutter_test.dart';

late Directory tmp;
var fileNo = 0;

typedef Loaded = ({RuntimeLoadContext ctx, List<String> files, List<String> made});

Future<Loaded> load(LstObjectFileLoader loader, List<String> texts) async {
  final entries = <CampaignSourceEntry>[];
  final names = <String>[];
  for (final text in texts) {
    final fl = File('${tmp.path}/d${fileNo++}.lst')..writeAsStringSync(text);
    names.add(fl.uri.pathSegments.last);
    entries.add(CampaignSourceEntry(Campaign(), Uri.file(fl.path).toString()));
  }
  final made = <String>[];
  final before = LoadDropReport.madeListener;
  LoadDropReport.madeListener = (kind, detail) => made.add('$kind: $detail');
  final ctx = RuntimeLoadContext();
  try {
    await loader.loadLstFiles(ctx, entries);
  } finally {
    LoadDropReport.madeListener = before;
  }
  return (ctx: ctx, files: names, made: made);
}

String fileOf(Loadable o) => Uri.parse((o as CDOMObject).getSourceURI()!).pathSegments.last;
Object? dateOf(Loadable o) => (o as CDOMObject).getObject<dynamic>(CDOMObjectKey.sourceDate);

void main() {
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp50_date_test_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  // First in the file: the SOURCE_DATE key must not be touched before the
  // .pcc is read, as in the app, where campaigns are read first. Before the
  // fix the campaign loader made the key String-typed, and every object
  // line with a date then failed ("DateTime is not a subtype of String?").
  test('a .pcc SOURCEDATE is a date, and objects loaded after it keep theirs', () async {
    final pcc = File('${tmp.path}/book.pcc')..writeAsStringSync('CAMPAIGN:Book\nSOURCEDATE:2009-08\n');
    await CampaignLoader().loadCampaignLstFile(pcc.uri);
    final campaign = Globals.getCampaignByUri(pcc.uri)!;
    expect(campaign.getObject<dynamic>(CDOMObjectKey.sourceDate), DateTime(2009, 8));
    final r = await load(GenericLoader<Equipment>(() => Equipment()), ['SOURCEDATE:2010-01\nRope\tCOST:1\n']);
    final rope = r.ctx.getReferenceContext().getConstructed<Equipment>(Equipment, 'Rope');
    expect(rope, isNotNull, reason: 'the line loaded');
    expect(dateOf(rope!), DateTime(2010, 1));
  });

  test('dates parse as Java\'s lenient yyyy-MM', () {
    expect(LstObjectFileLoader.parseSourceDate('2009-05'), DateTime(2009, 5));
    expect(LstObjectFileLoader.parseSourceDate('2005-3'), DateTime(2005, 3));
    expect(LstObjectFileLoader.parseSourceDate('2009-05-12'), DateTime(2009, 5), reason: 'the rest is ignored');
    expect(LstObjectFileLoader.parseSourceDate('05-2009'), DateTime(5, 2009), reason: 'year 5 plus 2009 months, as lenient Java');
    expect(LstObjectFileLoader.parseSourceDate('May 2009'), isNull);
  });

  test('a SOURCE line gives its SOURCEDATE to the objects of its file only; a line\'s own SOURCEDATE wins', () async {
    final r = await load(GenericLoader<Equipment>(() => Equipment()), [
      'SOURCELONG:Book\tSOURCEDATE:2008-01\nRope\nLadder\tSOURCEDATE:2010-07\n',
      'Torch\n',
    ]);
    final ref = r.ctx.getReferenceContext();
    expect(dateOf(ref.getConstructed<Equipment>(Equipment, 'Rope')!), DateTime(2008, 1));
    expect(dateOf(ref.getConstructed<Equipment>(Equipment, 'Ladder')!), DateTime(2010, 7));
    expect(dateOf(ref.getConstructed<Equipment>(Equipment, 'Torch')!), isNull, reason: 'cleared for a new file');
  });

  group('a later duplicate with a later SOURCEDATE replaces the first (Java storeObject)', () {
    test('equipment: later date wins; same, earlier or no date keeps the first', () async {
      final r = await load(GenericLoader<Equipment>(() => Equipment()), [
        'SOURCE\tSOURCEDATE:2005-01\nRope\nLadder\nTorch\nSack\n',
        'SOURCEDATE:2006-01\nRope\n',
        'SOURCEDATE:2005-01\nLadder\n',
        'SOURCEDATE:2004-12\nTorch\n',
        'Sack\n',
      ]);
      final ref = r.ctx.getReferenceContext();
      expect(fileOf(ref.getConstructed<Equipment>(Equipment, 'Rope')!), r.files[1]);
      for (final k in ['Ladder', 'Torch', 'Sack']) {
        expect(fileOf(ref.getConstructed<Equipment>(Equipment, k)!), r.files[0], reason: k);
      }
      expect(ref.getAllConstructed<Equipment>(Equipment), hasLength(4));
      expect(r.made, [
        'Duplicate key forgotten (later SOURCEDATE kept): Equipment',
        'Duplicate key forgotten: Equipment',
        'Duplicate key forgotten: Equipment',
        'Duplicate key forgotten: Equipment',
      ]);
    });

    test('a dated duplicate replaces an undated first', () async {
      final r = await load(GenericLoader<Equipment>(() => Equipment()), ['Rope\n', 'Rope\tSOURCEDATE:2001-01\n']);
      expect(fileOf(r.ctx.getReferenceContext().getConstructed<Equipment>(Equipment, 'Rope')!), r.files[1]);
    });

    test('ability (same category and key)', () async {
      final r = await load(AbilityLoader(), [
        'SOURCEDATE:2009-08\nPower Attack\tCATEGORY:FEAT\n',
        'SOURCEDATE:2011-02\nPower Attack\tCATEGORY:FEAT\n',
      ]);
      final all = r.ctx.getReferenceContext().getAllConstructed<Ability>(Ability);
      expect(all, hasLength(1));
      expect(fileOf(all.single), r.files[1]);
      expect(r.made, ['Duplicate key forgotten (later SOURCEDATE kept): Ability']);
    });

    test('class', () async {
      final r = await load(PCClassLoader(), [
        'SOURCEDATE:2003-07\nCLASS:Bard\tHD:6\n',
        'SOURCEDATE:2009-08\nCLASS:Bard\tHD:8\n',
      ]);
      final bard = r.ctx.getReferenceContext().getAllConstructed<PCClass>(PCClass).single;
      expect(fileOf(bard), r.files[1]);
      expect(dateOf(bard), DateTime(2009, 8));
    });

    test('kit; a REGION line clears the file\'s date for the kits after it', () async {
      final r = await load(KitLoader(), [
        'SOURCEDATE:2003-07\nSTARTPACK:Thug\nSTARTPACK:Guard\n',
        'SOURCEDATE:2009-08\nSTARTPACK:Thug\nREGION:Gondor\nSTARTPACK:Guard\n',
      ]);
      final ref = r.ctx.getReferenceContext();
      expect(fileOf(ref.getConstructed<Kit>(Kit, 'Thug')!), r.files[1]);
      expect(fileOf(ref.getConstructed<Kit>(Kit, 'Guard')!), r.files[0], reason: 'no date after the REGION');
    });
  });
}
