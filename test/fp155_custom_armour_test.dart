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

// FP-155: customised magic armour from the PCG, and a shield worn beside an
// off-hand weapon, as Java (java-built p2-fighter, d01, d02). Tiny data in a
// temp folder, no game mode, nothing saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/equip_sets.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;


const _mode = 'FP155U';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

// Tiny data after the 3.5e RSRD (rsrd_equip.lst, rsrd_equipmods.lst): a
// masterwork +1 chainmail customised in the PCG, as Java saves it
// (CUSTOMIZATION:[BASEITEM:x|DATA:EQMOD=...]), and a buckler worn at Java's
// "Shield" location beside a dagger in the "Secondary Hand".
const _files = <String, String>{
  'FILE_STAT': '''
Strength\tSORTKEY:1\tABB:STR\tKEY:STR\tSTATMOD:floor(SCORE/2)-5\tBONUS:COMBAT|TOHIT.Melee|STR|TYPE=Ability\tBONUS:COMBAT|DAMAGE.Melee,DAMAGE.Thrown|STR\tBONUS:COMBAT|TOHIT.Grapple|STR|TYPE=Ability
Dexterity\tSORTKEY:2\tABB:DEX\tKEY:DEX\tSTATMOD:floor(SCORE/2)-5\tDEFINE:MXDXEN|0\tBONUS:VAR|MXDXEN|1000|PREVAREQ:ENCUMBERANCE,0\tBONUS:COMBAT|TOHIT.Ranged|DEX\tBONUS:COMBAT|AC|10|TYPE=Base\tBONUS:COMBAT|AC|min(DEX,min(MXDXEN,MODEQUIPMAXDEX))|TYPE=Ability
Constitution\tSORTKEY:3\tABB:CON\tKEY:CON\tSTATMOD:floor(SCORE/2)-5
Intelligence\tSORTKEY:4\tABB:INT\tKEY:INT\tSTATMOD:floor(SCORE/2)-5
Wisdom\tSORTKEY:5\tABB:WIS\tKEY:WIS\tSTATMOD:floor(SCORE/2)-5
Charisma\tSORTKEY:6\tABB:CHA\tKEY:CHA\tSTATMOD:floor(SCORE/2)-5
''',
  'FILE_RACE': '''
Stoutling\tSIZE:M\tMOVE:Walk,20
''',
  'FILE_CLASS': '''
CLASS:Rogue\tHD:6\tTYPE:Base.PC
''',
  'FILE_EQUIP': '''
Chainmail\tTYPE:Armor.Medium.Suit\tCOST:150\tWT:40\tACCHECK:-5\tMAXDEX:2\tEQMOD:STEEL\tBONUS:COMBAT|AC|5|TYPE=Armor
Buckler\tTYPE:Shield.Buckler\tCOST:15\tWT:5\tACCHECK:-1\tEQMOD:STEEL\tBONUS:COMBAT|AC|1|TYPE=Shield
Dagger\tTYPE:Weapon.Melee.Simple\tCOST:2\tWT:1\tDAMAGE:1d4\tCRITRANGE:2\tCRITMULT:x2\tEQMOD:STEEL
''',
  'FILE_EQUIP_MOD': '''
Steel\tKEY:STEEL\tTYPE:Weapon.Armor
Masterwork\tKEY:MWORKA\tTYPE:MasterworkQuality.Armor.Shield\tBONUS:EQMARMOR|ACCHECK|1|TYPE=Enhancement
+1 (Enhancement to Armor)\tKEY:PLUS1A\tTYPE:Armor\tPLUS:1\tBONUS:COMBAT|AC|1|TYPE=ArmorEnhancement
''',
};

const _pcg = [
  'PCGVERSION:2.0',
  'CHARACTERNAME:Armour Test',
  'STAT:STR|SCORE:10',
  'STAT:DEX|SCORE:12',
  'RACE:Stoutling',
  'CLASS:Rogue|LEVEL:1',
  'CLASSABILITIESLEVEL:Rogue=1|HITPOINTS:6|SKILLSGAINED:0|SKILLSREMAINING:0',
];

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp155_unit_');
    final c = Campaign()
      ..setName('FP155 Unit')
      ..setKeyName('FP155 Unit');
    c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), _mode);
    var n = 0;
    for (final e in _files.entries) {
      final f = File(p.join(tmp.path, 'f${n++}.lst'))..writeAsStringSync(e.value);
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key),
          CampaignSourceEntry(c, f.uri.toString()));
    }
    final l = SourceFileLoader(_QuietDelegate(), [c], _mode);
    await l.run();
    ds = l.getDataSetFacade() as DataSet;
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  CharacterFacadeImpl load(List<String> extra) =>
      PCGCharacterIO.read([..._pcg, ...extra].join('\n'), dataset: ds)..restoreFromDataset(ds);

  List<String> body(String equipName) => [
        equipName,
        'EQUIPSET:Default Set|ID:0.1|USETEMPMODS:Y',
        'EQUIPSET:Body|ID:0.1.01|VALUE:${equipName.split('|').first.substring(10)}|QUANTITY:1.0|USETEMPMODS:Y',
      ];

  // Java's Equipment.load reads DATA as key=value pairs split at '$'; the
  // first follows "DATA:" with no '$' (Java's own saves:
  // DATA:EQMOD=MAGIC_COST&pipe;22000.MWORKA.PLUS1A.STEEL). The port looked
  // for "$EQMOD=" only, so such an item kept no modifier: PLUS1A's AC +1 and
  // MWORKA's armour check +1 were lost (java-built p2-fighter: AC 21 for 22,
  // check -8 for -7).
  test('a customised armour whose DATA starts with EQMOD keeps its modifiers, as Java', () {
    final plain = load(body('EQUIPNAME:Chainmail|OUTPUTORDER:1|COST:150.0|WT:40.0|QUANTITY:1.0|NOTE:'));
    final magic = load(body(r'EQUIPNAME:Chainmail +1|OUTPUTORDER:1|COST:1300.0|WT:40.0|QUANTITY:1.0|NOTE:'
        r'|CUSTOMIZATION:[BASEITEM:Chainmail|DATA:EQMOD=MWORKA.PLUS1A.STEEL]'));
    final gear = (magic.toJson()['gear'] as List).cast<Map>().firstWhere((g) => g['baseItem'] == 'Chainmail');
    expect(gear['eqmods'], ['MWORKA', 'PLUS1A', 'STEEL']); // was null
    expect(magic.getAC(), plain.getAC() + 1);
    expect(plain.getArmorCheckPenalty(), -5);
    expect(magic.getArmorCheckPenalty(), -4);
  });

  test("a customised item's DATA:SIZE= is read, as a later SIZE= is", () {
    final c = load([
      r'EQUIPNAME:Dagger (Small)|OUTPUTORDER:1|COST:2.0|WT:0.5|QUANTITY:1.0|NOTE:|CUSTOMIZATION:[BASEITEM:Dagger|DATA:SIZE=S$EQMOD=STEEL]',
    ]);
    final gear = (c.toJson()['gear'] as List).cast<Map>().single;
    expect(gear['eqmods'], ['STEEL']);
    expect(gear['customSize'], 'S');
  });

  // Java's "Shield" and "Secondary Hand" are two locations, and
  // EquipSet.equipItem wears both (java-built d02: a buckler and an off-hand
  // dagger, AC 20, check -1). The port put both in its one Off Hand, so the
  // dagger replaced the buckler (AC 19, check 0).
  const both = [
    'EQUIPNAME:Buckler|OUTPUTORDER:1|COST:15.0|WT:5.0|QUANTITY:1.0|NOTE:',
    'EQUIPNAME:Dagger|OUTPUTORDER:2|COST:2.0|WT:1.0|QUANTITY:1.0|NOTE:',
    'EQUIPSET:Default Set|ID:0.1|USETEMPMODS:Y',
    'EQUIPSET:Shield|ID:0.1.01|VALUE:Buckler|QUANTITY:1.0|USETEMPMODS:Y',
    'EQUIPSET:Secondary Hand|ID:0.1.02|VALUE:Dagger|QUANTITY:1.0|USETEMPMODS:Y',
  ];

  test('a buckler at "Shield" and a dagger in the "Secondary Hand" are both worn', () {
    final none = load(const []);
    final c = load(both);
    final slots = c.toJson()['equippedSlots'] as Map;
    expect(slots['Off Hand'], 'Buckler');
    expect(slots['Secondary Hand'], 'Dagger');
    expect(c.getAC(), none.getAC() + 1);
    expect(c.getArmorCheckPenalty(), -1);
  });

  test('both are written back and read again (Shield and Secondary Hand)', () {
    final out = PCGCharacterIO.write(load(both)).split(RegExp(r'\r?\n'));
    final sets = out.where((l) => l.startsWith('EQUIPSET:')).toList();
    expect(sets.where((l) => l.contains('VALUE:Buckler')).single, startsWith('EQUIPSET:Shield|'));
    expect(sets.where((l) => l.contains('VALUE:Dagger')).single, startsWith('EQUIPSET:Secondary Hand|'));
    final again = PCGCharacterIO.read(out.join('\n'), dataset: ds)..restoreFromDataset(ds);
    final slots = again.toJson()['equippedSlots'] as Map;
    expect([slots['Off Hand'], slots['Secondary Hand']], ['Buckler', 'Dagger']);
  });

  // The same two lines the other way round (Java keeps the file's order): the
  // dagger takes the Off Hand first, then the buckler from "Shield" takes it
  // and the dagger moves to the Secondary Hand.
  test('a shield read after an off-hand weapon: the weapon goes to the Secondary Hand', () {
    final c = load([
      both[0],
      both[1],
      both[2],
      'EQUIPSET:Secondary Hand|ID:0.1.01|VALUE:Dagger|QUANTITY:1.0|USETEMPMODS:Y',
      'EQUIPSET:Shield|ID:0.1.02|VALUE:Buckler|QUANTITY:1.0|USETEMPMODS:Y',
    ]);
    final slots = c.toJson()['equippedSlots'] as Map;
    expect([slots['Off Hand'], slots['Secondary Hand']], ['Buckler', 'Dagger']);
    expect(c.getArmorCheckPenalty(), -1);
  });

  // The set lines made again from the equipped state. Plain maps, the form
  // the character's data has (gear, equippedSlots, equipSets).
  group('equip-set lines with a second hand', () {
    List<Map<String, dynamic>> gear() => [
          {'name': 'Buckler', 'key': 'Buckler', 'qty': 1},
          {'name': 'Dagger', 'key': 'Dagger', 'qty': 1},
        ];
    Map<String, String> slotsOf(List<String> lines) => {
          for (final l in lines.skip(1))
            (EquipSets.parseLine(l)['value'] as String): EquipSets.parseLine(l)['slot'] as String
        };

    test('new lines: the shield at "Shield", the weapon at "Secondary Hand"', () {
      final data = <String, dynamic>{
        'gear': gear(),
        'equippedSlots': {'Off Hand': 'Buckler', 'Secondary Hand': 'Dagger'},
      };
      final (lines, _) = EquipSets.linesForSave(data);
      expect(slotsOf(lines), {'Buckler': 'Shield', 'Dagger': 'Secondary Hand'});
    });

    test('Off Hand alone is still written as "Secondary Hand"', () {
      final data = <String, dynamic>{
        'gear': gear(),
        'equippedSlots': {'Off Hand': 'Dagger'},
      };
      final (lines, _) = EquipSets.linesForSave(data);
      expect(slotsOf(lines), {'Dagger': 'Secondary Hand', 'Buckler': 'Equipped'});
    });

    test('kept lines: a shield added beside a worn off-hand weapon is written at "Shield"', () {
      final data = <String, dynamic>{
        'gear': gear(),
        'equippedSlots': {'Off Hand': 'Dagger'},
        'carriedItems': <String>['Buckler'],
        'containerContents': <String, List<String>>{},
        'equipSets': [
          EquipSets.parseLine('Default Set|ID:0.1|USETEMPMODS:Y'),
          EquipSets.parseLine('Secondary Hand|ID:0.1.01|VALUE:Dagger|QUANTITY:1.0|USETEMPMODS:Y'),
          EquipSets.parseLine('Carried|ID:0.1.02|VALUE:Buckler|QUANTITY:1.0|USETEMPMODS:Y'),
        ],
        'calcEquipSet': '0.1',
      };
      EquipSets.markBaseline(data);
      // The edit: the buckler worn, the dagger kept in the other hand.
      data['equippedSlots'] = {'Off Hand': 'Buckler', 'Secondary Hand': 'Dagger'};
      data['carriedItems'] = <String>[];
      final (lines, _) = EquipSets.linesForSave(data);
      // Both old lines no longer hold (the dagger's location is read as the
      // Off Hand, now the buckler's), so both get new lines with the next
      // free ids (0.1.1, not the fresh set's 0.1.01): the kept-lines path.
      expect(lines.skip(1).map((l) => EquipSets.parseLine(l)['id']), ['0.1.1', '0.1.2']);
      expect(slotsOf(lines), {'Buckler': 'Shield', 'Dagger': 'Secondary Hand'});
    });
  });
}
