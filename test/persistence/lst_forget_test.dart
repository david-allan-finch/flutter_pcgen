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

// FP-16: `.FORGET` removes the object, as Java's
// LstObjectFileLoader.processForgets and performForget (pcgen-java
// 798dca368e): after all copies and .MODs, the key is looked up with
// getObjectKeyed (so an ability needs the CATEGORY= form), an excluded key is
// skipped, and a key that finds nothing is skipped without a message.
// The .lst files are written to a temp folder.

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/loadable.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/persistence/lst/ability_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/load_drop_report.dart';
import 'package:flutter_pcgen/src/persistence/lst/lst_object_file_loader.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';

late Directory tmp;
var fileNo = 0;

/// One .lst file: its text and the INCLUDE/EXCLUDE items of its .pcc line.
typedef LstFile = ({String text, List<String> include, List<String> exclude});

LstFile f(String text, {List<String> include = const [], List<String> exclude = const []}) =>
    (text: text, include: include, exclude: exclude);

typedef Loaded = ({List<String> keys, List<LogRecord> logs, List<String> made});

/// Loads [files] with [loader]; returns the keys constructed (abilities as
/// `<category>|<key>`), the log records at WARNING or above, and the things
/// made ('.FORGET made: <key>').
Future<Loaded> load(LstObjectFileLoader loader, Type type, List<LstFile> files) async {
  final entries = <CampaignSourceEntry>[];
  for (final file in files) {
    final fl = File('${tmp.path}/f${fileNo++}.lst')..writeAsStringSync(file.text);
    final e = CampaignSourceEntry(Campaign(), Uri.file(fl.path).toString());
    e.getIncludeItems().addAll(file.include);
    e.getExcludeItems().addAll(file.exclude);
    entries.add(e);
  }
  final logs = <LogRecord>[], made = <String>[];
  final sub = Logger.root.onRecord.where((r) => r.level >= Level.WARNING).listen(logs.add);
  final beforeMade = LoadDropReport.madeListener;
  LoadDropReport.madeListener = (kind, detail) => made.add('$kind: $detail');
  final ctx = RuntimeLoadContext();
  try {
    await loader.loadLstFiles(ctx, entries);
  } finally {
    LoadDropReport.madeListener = beforeMade;
  }
  await Future<void>.delayed(Duration.zero);
  await sub.cancel();
  final keys = ctx.getReferenceContext().getAllConstructed<Loadable>(type).map((o) {
    final k = (o as dynamic).getKeyName() as String;
    return o is Ability ? '${o.getCDOMCategory()}|$k' : k;
  }).toSet().toList()
    ..sort();
  return (keys: keys, logs: logs, made: made);
}

GenericLoader<Equipment> equipLoader() => GenericLoader<Equipment>(() => Equipment());

void main() {
  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('fp16_test_');
    // The categories the lines use, as the game mode's category file defines
    // them (FP-50: an ability line with an unknown category is refused, as Java).
    for (final c in ['FEAT', 'Class', 'Special Ability']) {
      AbilityCategory(c);
    }
  });
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test('a .FORGET removes the object, also when it comes before the object', () async {
    final r = await load(equipLoader(), Equipment, [
      f('Holy Smite.FORGET\n'),
      f('Holy Smite\tCOST:5\nChaos Hammer\tCOST:6\n'),
    ]);
    expect(r.keys, ['Chaos Hammer']);
    expect(r.made, ['.FORGET made: Holy Smite']);
    expect(r.logs, isEmpty);
  });

  test('a .FORGET of an unknown key does nothing and logs nothing', () async {
    final r = await load(equipLoader(), Equipment, [f('Holy Smite\tCOST:5\nNo Such Thing.FORGET\n')]);
    expect(r.keys, ['Holy Smite']);
    expect(r.made, isEmpty);
    expect(r.logs, isEmpty);
  });

  test('a .FORGET of an excluded key is skipped, as Java', () async {
    // Java: excludedObjects.contains(key) -> continue. The Holy Smite of the
    // second file, which is not excluded, stays.
    final r = await load(equipLoader(), Equipment, [
      f('Holy Smite\tCOST:5\nChaos Hammer\tCOST:6\n', exclude: ['Holy Smite']),
      f('Holy Smite\tCOST:7\nHoly Smite.FORGET\n'),
    ]);
    expect(r.keys, ['Chaos Hammer', 'Holy Smite']);
    expect(r.made, isEmpty);
  });

  test('an ability .FORGET in the CATEGORY= form removes only that category\'s ability', () async {
    final r = await load(AbilityLoader(), Ability, [
      f('Familiar\tKEY:Wizard ~ Familiar\tCATEGORY:Special Ability\n'
          'Familiar\tKEY:Wizard ~ Familiar\tCATEGORY:FEAT\n'
          'CATEGORY=Special Ability|Wizard ~ Familiar.FORGET\n'),
    ]);
    // FP-158: the built-in FEAT category prints as Java's, "Feat".
    expect(r.keys, ['Feat|Wizard ~ Familiar']);
    expect(r.made, ['.FORGET made: Wizard ~ Familiar']);
  });

  test('a .FORGET runs after the .COPY and .MOD lines', () async {
    // The copy is made from the base before the base is forgotten; a .MOD
    // on the base still finds it.
    final r = await load(equipLoader(), Equipment, [
      f('Holy Smite.FORGET\nHoly Smite.MOD\tCOST:9\n'
          'Holy Smite\tCOST:5\nHoly Smite.COPY=Holy Smite II\n'),
    ]);
    expect(r.keys, ['Holy Smite II']);
    expect(r.made, ['.COPY made: Holy Smite', '.FORGET made: Holy Smite']);
    expect(r.logs, isEmpty);
  });

  test('an equipment .MOD keeps the item\'s name and key, so a later .MOD and .FORGET find it', () async {
    // Java PObject.setName ignores `X.MOD`; the port's Equipment.setName did
    // not, and renamed the item `Holy Smite.MOD`.
    final r = await load(equipLoader(), Equipment, [
      f('Holy Smite\tCOST:5\nChaos Hammer\tCOST:6\nChaos Hammer.MOD\tCOST:8\n'),
      f('Chaos Hammer.MOD\tWT:2\nHoly Smite.MOD\tCOST:9\nHoly Smite.FORGET\n'),
    ]);
    expect(r.keys, ['Chaos Hammer']);
    expect(r.made, ['.FORGET made: Holy Smite']);
    expect(r.logs, isEmpty);
  });

  // FP-54: Java's storeObject forgets a later object whose key is taken
  // (PObject.equals compares keys, case ignored; no later SOURCEDATE), so
  // when the .FORGET runs the first object is the only one left, and
  // nothing survives it.
  for (final n in [2, 3]) {
    test('a .FORGET of a key loaded $n times leaves nothing, as Java', () async {
      final r = await load(equipLoader(), Equipment, [
        for (var i = 1; i < n; i++) f('Holy Smite\tCOST:$i\n'),
        f('holy smite\tCOST:9\nHoly Smite.FORGET\n'),
      ]);
      expect(r.keys, isEmpty);
      expect(r.made, [
        for (var i = 1; i < n; i++) 'Duplicate key forgotten: Equipment',
        '.FORGET made: Holy Smite',
      ]);
    });
  }
}
