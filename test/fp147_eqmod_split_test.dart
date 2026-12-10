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

// FP-147: EQMOD and ALTEQMOD split as Java's EqmodToken ('.' between
// modifiers, '|' before a modifier's arguments), so an equipped ready-made
// magic item's modifiers count; QUALITY under its own key, so WIELD stays.
// Tiny data in a temp folder, no game mode, nothing saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:flutter_pcgen/src/cdom/enumeration/map_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/eq_mod_equipment.dart';

const _mode = 'FP147U';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

// Tiny data after the 3.5e RSRD (rsrd_equipmods.lst, rsrd_equip.lst): Java's
// EqmodToken splits EQMOD at '.' into modifiers, and a modifier at '|' into
// its key and arguments ("Flail of Tyrok ... EQMOD:BONE.PLUS1W").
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
CLASS:Fighter\tHD:10\tTYPE:Base.PC\tBAB:1
''',
  'FILE_EQUIP': '''
Flail\tTYPE:Weapon.Melee.Martial\tCOST:8\tWT:5\tDAMAGE:1d8\tCRITRANGE:1\tCRITMULT:x2\tEQMOD:STEEL\tWIELD:OneHanded
Flail +1\tTYPE:Magic.Weapon.Melee.Martial\tCOST:2308\tWT:5\tDAMAGE:1d8\tCRITRANGE:1\tCRITMULT:x2\tEQMOD:STEEL.PLUS1W\tWIELD:OneHanded\tQUALITY:Aura|Faint transmutation
Chainmail\tTYPE:Armor.Medium.Suit\tCOST:150\tWT:40\tACCHECK:-5\tMAXDEX:2\tEQMOD:STEEL\tBONUS:COMBAT|AC|5|TYPE=Armor
Chainmail +1\tTYPE:Magic.Armor.Medium.Suit\tCOST:1300\tWT:40\tACCHECK:-5\tMAXDEX:2\tEQMOD:STEEL.PLUS1A\tBONUS:COMBAT|AC|5|TYPE=Armor
Circlet of Charisma\tTYPE:Headgear.Magic\tCOST:4000\tWT:1\tEQMOD:BNS_ENHC_AB|CHA=+2
Flail +1 lc\tTYPE:Magic.Weapon.Melee.Martial\tCOST:8\tWT:5\tDAMAGE:1d8\tCRITRANGE:1\tCRITMULT:x2\tEQMOD:steel.plus1w\tWIELD:OneHanded
Circlet Spaced\tTYPE:Headgear.Magic\tCOST:4000\tWT:1\tEQMOD:BNS_ENHC_AB||CHA=+2|
''',
  'FILE_EQUIP_MOD': '''
Steel\tKEY:STEEL\tTYPE:Weapon.Armor
+1 (Enhancement to Weapon or Ammunition)\tKEY:PLUS1W\tTYPE:Ammunition.Weapon\tPLUS:1\tBONUS:WEAPON|DAMAGE,TOHIT|1|TYPE=Enhancement
+1 (Enhancement to Armor)\tKEY:PLUS1A\tTYPE:Armor\tPLUS:1\tBONUS:COMBAT|AC|1|TYPE=ArmorEnhancement
Ability Bonus (Enhancement)\tKEY:BNS_ENHC_AB\tTYPE:Headgear\tBONUS:STAT|%CHOICE|TYPE=Enhancement\tCHOOSE:STATBONUS|MIN=-6|MAX=6
''',
};

const _pcg = [
  'PCGVERSION:2.0',
  'CHARACTERNAME:Eqmod Test',
  'STAT:STR|SCORE:10',
  'STAT:DEX|SCORE:12',
  'STAT:CHA|SCORE:10',
  'RACE:Stoutling',
  'CLASS:Fighter|LEVEL:1',
  'CLASSABILITIESLEVEL:Fighter=1|HITPOINTS:10|SKILLSGAINED:0|SKILLSREMAINING:0',
];

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp147_unit_');
    final c = Campaign()
      ..setName('FP147 Unit')
      ..setKeyName('FP147 Unit');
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

  dynamic item(String key) => ds.equipment.firstWhere((e) => e is! EqModEquipment && e.getKeyName() == key);
  CharacterFacadeImpl load(List<String> extra) =>
      PCGCharacterIO.read([..._pcg, ...extra].join('\n'), dataset: ds)..restoreFromDataset(ds);
  List<String> worn(String weapon, String armor) => [
        'EQUIPNAME:$weapon|OUTPUTORDER:1|COST:0.0|WT:5.0|QUANTITY:1.0|NOTE:',
        'EQUIPNAME:$armor|OUTPUTORDER:2|COST:0.0|WT:40.0|QUANTITY:1.0|NOTE:',
        'EQUIPSET:Main|ID:0.1|USETEMPMODS:Y',
        'EQUIPSET:Primary Hand|ID:0.1.1|VALUE:$weapon|QUANTITY:1.0|USETEMPMODS:Y',
        'EQUIPSET:Body|ID:0.1.2|VALUE:$armor|QUANTITY:1.0|USETEMPMODS:Y',
      ];

  test("EQMOD splits at '.' into modifiers and at '|' into a modifier's arguments", () {
    List<String> list(dynamic o, String k) => [for (final s in o.getSafeListFor(ListKey.getConstant<String>(k)) as List) '$s'];
    expect(list(item('Flail +1'), 'EQMOD_KEYS'), ['STEEL', 'PLUS1W']); // was ['STEEL.PLUS1W']
    expect(list(item('Flail +1'), 'EQMOD_INFO'), ['STEEL', 'PLUS1W']);
    expect(list(item('Circlet of Charisma'), 'EQMOD_KEYS'), ['BNS_ENHC_AB']); // was [BNS_ENHC_AB, CHA=+2]
    expect(list(item('Circlet of Charisma'), 'EQMOD_INFO'), ['BNS_ENHC_AB|CHA=+2']);
  });

  // FP-147 ac-check breakages 10 and 13: Java finds a modifier by its key
  // with the case ignored ("plus1w" is PLUS1W), and its StringTokenizer
  // drops empty arguments ("BNS_ENHC_AB||CHA=+2|").
  test('a modifier written in lower case is found; empty arguments are dropped', () {
    List<String> list(dynamic o, String k) => [for (final s in o.getSafeListFor(ListKey.getConstant<String>(k)) as List) '$s'];
    expect(list(item('Circlet Spaced'), 'EQMOD_INFO'), ['BNS_ENHC_AB|CHA=+2']);
    final c = load(worn('Flail +1 lc', 'Chainmail'));
    expect(c.getItemWeaponBonus('Flail +1 lc', 'TOHIT'), 1);
    expect(c.getItemWeaponBonus('Flail +1 lc', 'DAMAGE'), 1);
  });

  // Java: Flail +1 (EQMOD STEEL.PLUS1W) hits and deals +1 (PLUS1W's
  // BONUS:WEAPON|DAMAGE,TOHIT|1); Chainmail +1 (STEEL.PLUS1A) gives AC 5 + 1
  // (PLUS1A's BONUS:COMBAT|AC|1|TYPE=ArmorEnhancement). The port matched no
  // modifier "STEEL.PLUS1W", so the +1s were lost.
  test('an equipped ready-made +1 weapon and +1 armour give their +1, as Java', () {
    final plain = load(worn('Flail', 'Chainmail'));
    final magic = load(worn('Flail +1', 'Chainmail +1'));
    final tp = PcgenTokenContext(plain, ds), tm = PcgenTokenContext(magic, ds);
    expect(plain.getItemWeaponBonus('Flail', 'TOHIT'), 0);
    expect(magic.getItemWeaponBonus('Flail +1', 'TOHIT'), 1);
    expect(magic.getItemWeaponBonus('Flail +1', 'DAMAGE'), 1);
    // The same character and penalties (no proficiency: Java's -4, and the
    // armour's -5 on attacks), so the +1 flail hits 1 better.
    int firstHit(PcgenTokenContext t) => int.parse(t.pcstring('WEAPON.0.TOTALHIT').split('/').first);
    expect(firstHit(tm), firstHit(tp) + 1);
    expect(tp.pcstring('WEAPON.0.DAMAGE'), '1d8');
    expect(tm.pcstring('WEAPON.0.DAMAGE'), '1d8+1');
    // AC: 10 + armour 5 + DEX +1 = 16; the +1 armour 17.
    expect(plain.getAC(), 16);
    expect(magic.getAC(), 17);
  });

  // Java: EQMOD:BNS_ENHC_AB|CHA=+2 applies BNS_ENHC_AB with the choice
  // CHA=+2 (EqModRef.addChoice, "=" read as "|"): BONUS:STAT|CHA|+2.
  test("a data item's modifier arguments are applied (BNS_ENHC_AB|CHA=+2)", () {
    final c = load(const [
      'EQUIPNAME:Circlet of Charisma|OUTPUTORDER:1|COST:0.0|WT:1.0|QUANTITY:1.0|NOTE:',
      'EQUIPSET:Main|ID:0.1|USETEMPMODS:Y',
      'EQUIPSET:Head|ID:0.1.15|VALUE:Circlet of Charisma|QUANTITY:1.0|USETEMPMODS:Y',
    ]);
    expect(PcgenTokenContext(c, ds).pcstring('STAT.5'), '12');
  });

  // Java: QUALITY:name|value is MapKey QUALITY; WIELD is its own key. The
  // port wrote both to StringKey.nameText, so a later QUALITY replaced the
  // wield ("Aura" for "OneHanded").
  test('QUALITY is kept as name to value and leaves WIELD alone', () {
    final f = item('Flail +1');
    expect(f.getString(StringKey.nameText), 'OneHanded');
    expect(f.getMapFor(MapKey.named<String, String>('QUALITY')), {'Aura': 'Faint transmutation'});
  });
}
