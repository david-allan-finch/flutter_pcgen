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

// FP-50 point 4: the CATEGORY: of an ability line, as Java's
// AbilityLoader.parseLine and plugin.lsttokens.ability.CategoryToken
// (pcgen-java 798dca368e):
// - the category must be loaded ("Cannot find Ability Category", and the
//   rest of the line is not read);
// - a second CATEGORY: on a line, or one on a .MOD line, is ignored;
// - an ability needs a category, and a parent one (CategoryToken.process,
//   an LST error; the ability is kept).
// The .lst files are written to a temp folder.

import 'dart:io';

import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/persistence/lst/ability_category_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/ability_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/load_drop_report.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';

late Directory tmp;
var fileNo = 0;

typedef Loaded = ({List<Ability> abilities, List<String> logs, List<String> drops});

Future<Loaded> load(String text) async {
  final f = File('${tmp.path}/c${fileNo++}.lst')..writeAsStringSync(text);
  final logs = <String>[], drops = <String>[];
  final sub = Logger.root.onRecord.where((r) => r.level >= Level.WARNING).listen((r) => logs.add(r.message));
  final before = LoadDropReport.listener;
  LoadDropReport.listener = (kind, detail) => drops.add('$kind: $detail');
  final ctx = RuntimeLoadContext();
  try {
    await AbilityLoader().loadLstFiles(ctx, [CampaignSourceEntry(Campaign(), Uri.file(f.path).toString())]);
  } finally {
    LoadDropReport.listener = before;
  }
  await Future<void>.delayed(Duration.zero);
  await sub.cancel();
  return (abilities: ctx.getReferenceContext().getAllConstructed<Ability>(Ability), logs: logs, drops: drops);
}

void main() {
  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('fp50_cat_test_');
    // As a game mode's category file: two parents and a child of FEAT.
    AbilityCategory('FEAT');
    AbilityCategory('Special Ability');
    AbilityCategoryLoader().parseLine(null, 'ABILITYCATEGORY:Fp50 Combat Feat\tCATEGORY:FEAT\tTYPE:Combat', Uri());
  });
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test('a line in a parent category loads with no message', () async {
    final r = await load('Power Attack\tCATEGORY:FEAT\tTYPE:Combat\n');
    expect(r.abilities.single.getCDOMCategory().toString(), isNotNull);
    expect(r.logs, isEmpty);
  });

  test('no CATEGORY: Java\'s LST error, the ability is kept', () async {
    final r = await load('Lonely\tTYPE:X\n');
    expect(r.logs, [
      contains('Ability Lonely did not have a Category specified.  A Category is required for an Ability.')
    ]);
    expect(r.abilities, hasLength(1));
  });

  test('a child category: Java\'s LST error', () async {
    final r = await load('Cleave\tCATEGORY:Fp50 Combat Feat\n');
    expect(r.logs, [contains("Ability Cleave did not refer to a 'parent' Category, used: ")]);
  });

  test('an unknown category: Java\'s error, and the tokens after it are not read', () async {
    final r = await load('Odd\tTYPE:Before\tCATEGORY:Nowhere\tKEY:Odd Key\n');
    expect(r.logs, contains('Ignoring Ability Odd, due to: Cannot find Ability Category: Nowhere'));
    expect(r.drops, ['Ability category not found: Nowhere']);
    final odd = r.abilities.single;
    expect(odd.getKeyName(), 'Odd', reason: 'KEY: came after the CATEGORY: and was not read');
    expect(odd.getCDOMCategory(), isNull);
    expect(r.logs.any((l) => l.contains('did not have a Category specified')), isTrue);
  });

  test('CATEGORY: twice: the first is kept, the second ignored with Java\'s message', () async {
    final r = await load('Twice\tCATEGORY:Special Ability\tCATEGORY:FEAT\n');
    expect(r.abilities.single.getCDOMCategory(), AbilityCategory.getCategory('Special Ability'));
    expect(r.logs, ['Ignoring CATEGORY which appeared twice on original line of an Ability (Twice)']);
  });

  test('CATEGORY: on a .MOD line is ignored with Java\'s message', () async {
    final r = await load('Moddy\tCATEGORY:FEAT\n'
        'CATEGORY=FEAT|Moddy.MOD\tCATEGORY:Special Ability\tTYPE:Late\n');
    expect(r.abilities.single.getCDOMCategory(), AbilityCategory.getCategory('FEAT'));
    expect(r.logs, ['Ignoring CATEGORY which is not on original line of an Ability (Moddy)']);
  });
}
