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

// FP-45: every equipment set of a Java .pcg is kept, written back, and can be
// made active; the equipped state comes from the active set.
//
// Uses upstream's real test character 35e_L10(fighter-human).pcg (pcgen-java
// code/testsuite/PCGfiles, copied unchanged into test/fixtures/pcgen_java),
// copied to a temp folder, with a second top-level set added after its
// Default Set. Its Torso line has its fields in an unusual order and a
// QUANTITY without ".0", so a line made again instead of kept as read shows
// (review T2).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/facade/equipment_set_facade_impl.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/io/equip_sets.dart';
import 'package:flutter_pcgen/src/io/freemarker/ftl_engine.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _second = [
  'EQUIPSET:Unarmored|ID:0.2|USETEMPMODS:Y',
  'EQUIPSET:Primary Hand|ID:0.2.1|VALUE:+3 morningstar|QUANTITY:1.0|USETEMPMODS:Y',
  'EQUIPSET:Torso|ID:0.2.2|NOTE:for the road|QUANTITY:1|VALUE:Outfit (Cold Weather)|USETEMPMODS:Y',
];

List<String> _setLines(String text) => text
    .split(RegExp(r'\r\n?|\n'))
    .where((l) => l.startsWith('EQUIPSET:') || l.startsWith('CALCEQUIPSET:'))
    .toList();

void main() {
  late Directory tmp;
  late String original;
  setUp(() {
    final src = File(p.join('test', 'fixtures', 'pcgen_java', '35e_L10(fighter-human).pcg'));
    if (!src.existsSync()) fail('fixture missing: ${src.path}');
    tmp = Directory.systemTemp.createTempSync('fp45_');
    // The second set goes after the first set's lines, before CALCEQUIPSET.
    original = src.readAsStringSync().replaceFirst(
        RegExp(r'\r?\nCALCEQUIPSET:0\.1'), '\n${_second.join('\n')}\nCALCEQUIPSET:0.1');
    expect(original, contains('ID:0.2.2'));
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  Future<CharacterFacadeImpl> load(String text, [String name = 'Two.pcg']) async {
    final f = File(p.join(tmp.path, name))..writeAsStringSync(text);
    return (await CharacterFileIO.load(f.path))!;
  }

  EquipmentSetFacadeImpl setNamed(CharacterFacadeImpl c, String name) =>
      c.getEquipmentSets().cast<EquipmentSetFacadeImpl>().firstWhere((s) => s.getName() == name);

  Map equipped(CharacterFacadeImpl c) => c.toJson()['equippedSlots'] as Map;

  test('every EQUIPSET line of a Java file with two sets is written back '
      'unchanged, in order, with CALCEQUIPSET', () async {
    final c = await load(original);
    expect(c.getEquipmentSets().map((s) => s.toString()), ['Default Set', 'Unarmored']);
    expect(c.getEquippedItems().toString(), 'Default Set');
    expect(_setLines(CharacterFileIO.saveText(c)), _setLines(original));
  });

  test('the active set gives the equipped items; switching rebuilds them, '
      'and the other set is still saved unchanged', () async {
    final c = await load(original);
    expect(equipped(c).keys, containsAll(['Armor', 'Off Hand', 'Primary Hand']));
    final armor = equipped(c)['Armor'];

    c.setActiveEquipmentSet(setNamed(c, 'Unarmored'));
    expect(c.getEquippedItems().toString(), 'Unarmored');
    expect(equipped(c).containsKey('Armor'), isFalse);
    expect(equipped(c).containsKey('Off Hand'), isFalse);
    expect(equipped(c)['Torso'], isNotNull);
    expect(equipped(c)['Primary Hand'], isNotNull);

    final saved = CharacterFileIO.saveText(c);
    final lines = _setLines(saved);
    expect(lines.last, 'CALCEQUIPSET:0.2');
    expect(lines.sublist(0, lines.length - 1),
        _setLines(original).sublist(0, _setLines(original).length - 1));

    // Reopened, the saved file has the second set active; back again works.
    final again = await load(saved, 'Again.pcg');
    expect(again.getEquippedItems().toString(), 'Unarmored');
    again.setActiveEquipmentSet(setNamed(again, 'Default Set'));
    expect(equipped(again)['Armor'], armor);
  });

  test('taking an item off the active set drops only its line: the other '
      'lines keep their ids, notes, quantities and slot names, and the '
      'other set stays as read (review W2)', () async {
    final c = await load(original);
    equipped(c).remove('Armor'); // as the equip tab's red X (_unequipSlot)
    final lines = _setLines(CharacterFileIO.saveText(c));
    expect(lines, [
      for (final l in _setLines(original))
        if (!l.contains('VALUE:+4 full plate')) l
    ]);
  });

  test('putting an item on adds one line with the next free id, as Java '
      'getNewChildId; the rest stay as read (review W2)', () async {
    final c = await load(original);
    final dagger = (c.toJson()['carriedItems'] as List).firstWhere((k) => '$k'.contains('Dagger'));
    (c.toJson()['carriedItems'] as List).remove(dagger);
    equipped(c)['Off Hand'] = dagger; // in place of the shield
    final lines = _setLines(CharacterFileIO.saveText(c));
    final old = _setLines(original);
    final i = old.indexWhere((l) => l.contains('VALUE:+3 heavy steel shield'));
    expect(lines.where((l) => l.contains('VALUE:Dagger')).single,
        'EQUIPSET:Secondary Hand|ID:0.1.26|VALUE:Dagger|QUANTITY:1.0|USETEMPMODS:Y');
    expect([for (final l in lines) if (!l.contains('Dagger')) l],
        [for (final (n, l) in old.indexed) if (!l.contains('Dagger') && n != i) l]);
    // It reads back as it was edited.
    final again = await load(CharacterFileIO.saveText(c), 'Again.pcg');
    expect(equipped(again)['Off Hand'], dagger);
  });

  test('a line kept as read keeps its own field order, NOTE and quantity '
      'through a switch, an edit of its set and a save (review T2)', () async {
    final c = await load(original);
    c.setActiveEquipmentSet(setNamed(c, 'Unarmored'));
    equipped(c).remove('Primary Hand');
    final lines = _setLines(CharacterFileIO.saveText(c));
    expect(lines, contains(_second[2]));
    expect(lines.where((l) => l.contains('ID:0.2.1')), isEmpty);
  });

  test('a new set is saved as Java writes one, and a removed set loses its '
      'lines; renaming keeps the set', () async {
    final c = await load(original);
    c.addEquipmentSet('Swim');
    expect(c.getEquipmentSets().map((s) => s.toString()), ['Default Set', 'Unarmored', 'Swim']);
    setNamed(c, 'Unarmored').setName('Light');
    c.removeEquipmentSet(setNamed(c, 'Default Set'));
    expect(c.getEquippedItems().toString(), 'Light', reason: 'the active set was removed');
    final lines = _setLines(CharacterFileIO.saveText(c));
    expect(lines, [
      'EQUIPSET:Light|ID:0.2|USETEMPMODS:Y',
      ..._second.skip(1),
      'EQUIPSET:Swim|ID:0.3|USETEMPMODS:Y',
      'CALCEQUIPSET:0.2',
    ]);
    c.removeEquipmentSet(setNamed(c, 'Swim'));
    c.removeEquipmentSet(setNamed(c, 'Light'));
    expect(c.getEquipmentSets(), hasLength(1), reason: 'the last set stays');
  });

  test('a character with no set lines saves one default set, as before', () async {
    final noSets = original
        .split(RegExp(r'\r\n?|\n'))
        .where((l) => !l.startsWith('EQUIPSET:') && !l.startsWith('CALCEQUIPSET:'))
        .join('\n');
    final c = await load(noSets, 'None.pcg');
    expect(c.getEquipmentSets().map((s) => s.toString()), ['Default Set']);
    final lines = _setLines(CharacterFileIO.saveText(c));
    expect(lines.first, 'EQUIPSET:Default Set|ID:0.1|USETEMPMODS:Y');
    expect(lines.last, 'CALCEQUIPSET:0.1');
  });

  Map<String, dynamic> stateOf(CharacterFacadeImpl c) => jsonDecode(jsonEncode({
        for (final k in ['equippedSlots', 'carriedItems', 'containerContents', 'equipSets', 'calcEquipSet'])
          k: c.toJson()[k],
      })) as Map<String, dynamic>;

  test('an edit survives switching away and back exactly (review F1), and '
      'is saved for its own set', () async {
    final c = await load(original);
    equipped(c).remove('Armor');
    equipped(c)['Natural-Primary'] = equipped(c)['Primary Hand'];
    final edited = jsonEncode([c.toJson()['equippedSlots'], c.toJson()['carriedItems'],
        c.toJson()['containerContents']]);

    c.setActiveEquipmentSet(setNamed(c, 'Unarmored'));
    expect(equipped(c).containsKey('Natural-Primary'), isFalse);
    // The edited set's lines are brought in line on save; the other set's stay.
    final lines = _setLines(CharacterFileIO.saveText(c));
    expect(lines.where((l) => l.contains('ID:0.2')), _second);
    expect(lines.where((l) => l.contains('VALUE:+4 full plate')), isEmpty);
    expect(lines, contains('EQUIPSET:Natural-Primary|ID:0.1.26|VALUE:+3 morningstar|QUANTITY:1.0|USETEMPMODS:Y'));

    c.setActiveEquipmentSet(setNamed(c, 'Default Set'));
    expect(jsonEncode([c.toJson()['equippedSlots'], c.toJson()['carriedItems'],
        c.toJson()['containerContents']]), edited);
  });

  test('an equipsetloop pass leaves the open character exactly as it was, '
      'unsaved edits included (review F1)', () async {
    final c = await load(original);
    equipped(c).remove('Armor');
    final before = stateOf(c);
    final saved = CharacterFileIO.saveText(c).replaceAll(RegExp(r'FLUTTERPCG_\w+:.*'), '');
    final seen = <String>[];
    c.forEachEquipmentSet(() => seen.add(c.getEquippedItems().toString()));
    expect(seen, ['Default Set', 'Unarmored']);
    expect(stateOf(c), before);
    expect(c.getEquippedItems().toString(), 'Default Set');
    expect(CharacterFileIO.saveText(c).replaceAll(RegExp(r'FLUTTERPCG_\w+:.*'), ''), saved);
  });

  test('buying an item or changing a quantity does not rewrite the active '
      'set (review F2)', () async {
    final c = await load(original);
    final gear = c.toJson()['gear'] as List;
    (gear.first as Map)['qty'] = 9;
    gear.add({'name': 'Bought Thing', 'key': 'Bought Thing', 'qty': 1, 'cost': 1.0, 'weight': 1.0});
    expect(_setLines(CharacterFileIO.saveText(c)), _setLines(original));
  });

  test('a set name with "|" is written encoded, as Java does, and read back '
      '(review N1)', () async {
    final c = await load(original);
    setNamed(c, 'Unarmored').setName('A|B');
    c.addEquipmentSet('C:D');
    final saved = CharacterFileIO.saveText(c);
    final names = _setLines(saved).where((l) => l.contains('|ID:0.2|') || l.contains('|ID:0.3|'));
    expect(names.every((l) => RegExp(r'^EQUIPSET:[^|]*\|ID:').hasMatch(l)), isTrue, reason: '$names');
    final again = await load(saved, 'Again.pcg');
    expect(again.getEquipmentSets().map((s) => s.toString()), ['Default Set', 'A|B', 'C:D']);
  });

  test('two "Fingers" lines give both rings, left then right', () async {
    final c = await load(original);
    expect(equipped(c)['Ring (Left)'], contains('Freedom of Movement'));
    expect(equipped(c)['Ring (Right)'], contains('Elemental Command'));
  });

  double unit(CharacterFacadeImpl c, String name) => ((c.toJson()['gear'] as List)
      .cast<Map>()
      .firstWhere((g) => g['name'] == name)['weight'] as num)
      .toDouble();
  String totalWeight(CharacterFacadeImpl c) =>
      FtlEngine().render('<@pcstring tag="TOTAL.WEIGHT"/>', PcgenTokenContext(c, null));

  test('weight follows the active set, at each line\'s QUANTITY, without what '
      'is under "Not Carried", as Java TotalWeightFacet (review W1)', () async {
    // In Unarmored: three outfits, and a dagger left at home.
    final text = original
        .replaceFirst('QUANTITY:1|VALUE:Outfit (Cold Weather)', 'QUANTITY:3.0|VALUE:Outfit (Cold Weather)')
        .replaceFirst(RegExp(r'\r?\nCALCEQUIPSET:0\.1'),
            '\nEQUIPSET:Not Carried|ID:0.2.3|VALUE:Dagger|QUANTITY:1.0\nCALCEQUIPSET:0.1');
    final c = await load(text);
    final morningstar = unit(c, '+3 morningstar'), outfit = unit(c, 'Outfit (Cold Weather)');
    expect(unit(c, 'Dagger'), greaterThan(0));
    expect(outfit, greaterThan(0));

    final inDefault = c.getCarriedWeight();
    // FP-105: as Java's TotalToken, "#.##" and the unit ("120 lbs.").
    expect(totalWeight(c), c.weightText(inDefault, unit: true));
    expect(totalWeight(c), endsWith(' lbs.'));
    // The 14829 coins of the Default Set are "Not Carried".
    final coins = unit(c, 'Coin (Gold)') * 14829;
    expect(coins, greaterThan(0));
    expect(inDefault, lessThan(coins));

    c.setActiveEquipmentSet(setNamed(c, 'Unarmored'));
    expect(c.getCarriedWeight(), closeTo(morningstar + 3 * outfit, 1e-9));
    expect(totalWeight(c), c.weightText(morningstar + 3 * outfit, unit: true));

    // An unsaved edit counts too: the morningstar taken off.
    equipped(c).remove('Primary Hand');
    expect(c.getCarriedWeight(), closeTo(3 * outfit, 1e-9));

    c.setActiveEquipmentSet(setNamed(c, 'Default Set'));
    expect(c.getCarriedWeight(), inDefault);
  });

  test('a switch rebuilds the bonuses, with no sources but a tiny data set '
      '(review T1)', () async {
    final f = File(p.join(tmp.path, 'equip.lst'))
      ..writeAsStringSync('Test Bracers\tTYPE:Magic.Armwear\tBONUS:COMBAT|TOHIT|2|TYPE=Insight\n');
    final camp = Campaign()..setName('FP45 Test');
    camp.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_EQUIP'),
        CampaignSourceEntry(camp, f.uri.toString()));
    final loader = SourceFileLoader(_QuietDelegate(), [camp], 'FP45Mode');
    await loader.run();
    final ds = loader.getDataSetFacade();

    final data = <String, dynamic>{
      'name': 'T',
      'gameMode': 'FP45Mode',
      'gear': [
        {'name': 'Test Bracers', 'key': 'Test Bracers', 'qty': 1, 'weight': 1.0, 'cost': 1.0},
      ],
    };
    EquipSets.afterRead(data, [
      EquipSets.parseLine('Default Set|ID:0.1|USETEMPMODS:Y'),
      EquipSets.parseLine('Arms|ID:0.1.1|VALUE:Test Bracers|QUANTITY:1.0|USETEMPMODS:Y'),
      EquipSets.parseLine('Bare|ID:0.2|USETEMPMODS:Y'),
    ], '0.1');
    EquipSets.markBaseline(data);
    final c = CharacterFacadeImpl(data)..restoreFromDataset(ds);
    expect(equipped(c)['Arms'], 'Test Bracers');
    expect(c.getBonusTo('COMBAT', 'TOHIT'), 2);

    c.setActiveEquipmentSet(setNamed(c, 'Bare'));
    expect(c.getBonusTo('COMBAT', 'TOHIT'), 0);
    c.setActiveEquipmentSet(setNamed(c, 'Default Set'));
    expect(c.getBonusTo('COMBAT', 'TOHIT'), 2);
  });
}

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}
