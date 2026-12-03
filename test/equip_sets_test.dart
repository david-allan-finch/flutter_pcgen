// FP-45: every equipment set of a Java .pcg is kept, written back, and can be
// made active; the equipped state comes from the active set.
//
// Uses upstream's real test character 35e_L10(fighter-human).pcg (pcgen-java
// code/testsuite/PCGfiles), copied to a temp folder, with a second top-level
// set added after its Default Set, as Java writes one.
import 'dart:io';

import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/facade/equipment_set_facade_impl.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _second = [
  'EQUIPSET:Unarmored|ID:0.2|USETEMPMODS:Y',
  'EQUIPSET:Primary Hand|ID:0.2.1|VALUE:+3 morningstar|QUANTITY:1.0|USETEMPMODS:Y',
  'EQUIPSET:Torso|ID:0.2.2|VALUE:Outfit (Cold Weather)|QUANTITY:1.0|NOTE:for the road|USETEMPMODS:Y',
];

List<String> _setLines(String text) => text
    .split(RegExp(r'\r\n?|\n'))
    .where((l) => l.startsWith('EQUIPSET:') || l.startsWith('CALCEQUIPSET:'))
    .toList();

void main() {
  late Directory tmp;
  late String original;
  setUp(() {
    final javaDir = Platform.environment['FP_PCGEN_JAVA'] ??
        'P:/projects/personal/teamPersonal/wt/pcgen-java';
    final src = File(p.join(javaDir, 'code', 'testsuite', 'PCGfiles', '35e_L10(fighter-human).pcg'));
    if (!src.existsSync()) fail('pcgen-java not found at $javaDir (set FP_PCGEN_JAVA)');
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

  test('a change to the active set\'s items rewrites only that set; the '
      'other set\'s lines stay as read', () async {
    final c = await load(original);
    equipped(c).remove('Armor'); // as the equip tab unequips
    final lines = _setLines(CharacterFileIO.saveText(c));
    expect(lines.where((l) => l.contains('ID:0.2')), _second);
    expect(lines.where((l) => l.contains('VALUE:+4 full plate')).single,
        startsWith('EQUIPSET:Equipped|ID:0.1.'), reason: 'no longer worn, as the writer did before');
    expect(lines.first, 'EQUIPSET:Default Set|ID:0.1');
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
}
