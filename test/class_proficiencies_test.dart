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

// FP-85: weapon, armour and shield proficiencies from classes as Java's
// WeaponProfModelFacet / ArmorProfProvider. The 3.5e classes grant them
// through an ability chain: a level-1 ABILITY "Weapon and Armor
// Proficiency", which grants Internal abilities by TYPE=, which hold
// AUTO:WEAPONPROF|TYPE=Martial. Before, the proficiency files were read but
// not kept, TYPE= and %LIST were dropped, and abilities granted on a level
// line were not walked: "all martial" gave nothing.
// Loaded from LST text through the real loader; nothing is saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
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
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp85_');
    File lst(String name, List<String> lines) =>
        File(p.join(tmp.path, name))..writeAsStringSync(lines.join('\n'));
    final files = <String, File>{
      'FILE_ABILITY_CATEGORY': lst('cats.lst', [
        'ABILITYCATEGORY:FEAT\tCATEGORY:FEAT\tPLURAL:Feats',
        'ABILITYCATEGORY:Internal\tCATEGORY:Internal\tVISIBLE:NO',
        'ABILITYCATEGORY:Special Ability\tCATEGORY:Special Ability',
      ]),
      'FILE_CLASS': lst('classes.lst', [
        'CLASS:Fighter\tHD:10\tTYPE:Base.PC\tMAXLEVEL:20',
        '1\tABILITY:Special Ability|AUTOMATIC|Fighter ~ Weapon and Armor Proficiency',
        'CLASS:Sorcerer\tHD:4\tTYPE:Base.PC\tMAXLEVEL:20',
        '1\tAUTO:WEAPONPROF|TYPE=Simple',
        'CLASS:Netter\tHD:4\tTYPE:Base.PC\tMAXLEVEL:20\tAUTO:WEAPONPROF|TYPE=Exotic.Ranged',
        'CLASS:Hedge\tHD:4\tTYPE:Base.PC\tMAXLEVEL:20\tAUTO:WEAPONPROF|Club|PREHD:MAX=0',
        // FP-85 fix-forward: grants by key and by an item's proficiency name.
        'CLASS:Tanner\tHD:4\tTYPE:Base.PC\tMAXLEVEL:20\tAUTO:WEAPONPROF|Shortsword\tAUTO:ARMORPROF|Leather\tAUTO:SHIELDPROF|Buckler',
      ]),
      'FILE_RACE': lst('races.lst', ['Elf\tSIZE:M\tAUTO:WEAPONPROF|Longsword', 'Human\tSIZE:M']),
      'FILE_ABILITY': lst('abilities.lst', [
        'Weapon and Armor Proficiency\tKEY:Fighter ~ Weapon and Armor Proficiency\tCATEGORY:Special Ability'
            '\tABILITY:Internal|AUTOMATIC|TYPE=ArmorProfLight|TYPE=ShieldProf|TYPE=WeaponProfMartial',
        'Weapon Prof ~ Simple\tCATEGORY:Internal\tTYPE:WeaponProfSimple.WeaponProfMartial\tAUTO:WEAPONPROF|TYPE=Simple',
        'Weapon Prof ~ Martial\tCATEGORY:Internal\tTYPE:WeaponProfMartial\tAUTO:WEAPONPROF|TYPE=Martial',
        'Armor Prof ~ Light\tCATEGORY:Internal\tTYPE:ArmorProfLight\tAUTO:ARMORPROF|ARMORTYPE=Light',
        'Shield Prof\tCATEGORY:Internal\tTYPE:ShieldProf\tAUTO:SHIELDPROF|SHIELDTYPE=Buckler',
        'Exotic Weapon Proficiency\tCATEGORY:FEAT\tTYPE:General\tMULT:YES\tCHOOSE:WEAPONPROFICIENCY|TYPE=Exotic'
            '\tAUTO:WEAPONPROF|%LIST',
        'Everything\tCATEGORY:FEAT\tTYPE:General\tAUTO:WEAPONPROF|ALL',
        'Armor Choice\tCATEGORY:FEAT\tTYPE:General\tMULT:YES\tCHOOSE:ARMORPROFICIENCY|ALL\tAUTO:ARMORPROF|%LIST',
        'Shield Choice\tCATEGORY:FEAT\tTYPE:General\tMULT:YES\tCHOOSE:SHIELDPROFICIENCY|ALL\tAUTO:SHIELDPROF|%LIST',
      ]),
      'FILE_WEAPON_PROF': lst('wprofs.lst', [
        'Club\tTYPE:Simple.Melee',
        'Dagger\tTYPE:Simple.Melee',
        'Longsword\tTYPE:Martial.Melee',
        'Sword (Short)\tKEY:Shortsword\tTYPE:Martial.Melee',
        'Whip\tTYPE:Exotic.Melee',
        'Net\tTYPE:Exotic.Ranged',
      ]),
      'FILE_ARMOR_PROF': lst('aprofs.lst', ['Leather\tTYPE:Light', 'Full Plate\tTYPE:Heavy']),
      'FILE_SHIELD_PROF': lst('sprofs.lst', ['Buckler\tTYPE:Buckler', 'Shield (Tower)\tTYPE:Tower']),
    };
    final c = Campaign()..setName('FP85 Test');
    for (final e in files.entries) {
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, e.value.uri.toString()));
    }
    final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP85Mode');
    await loader.run();
    ds = loader.getDataSetFacade() as DataSet;
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  CharacterFacadeImpl pc(String cls, {Map<String, List<String>> feats = const {}, String race = 'Human'}) =>
      CharacterFacadeImpl({
        'name': 'P',
        'gameMode': 'FP85Mode',
        'raceKey': race,
        'classLevels': [{'classKey': cls}],
        'selectedAbilities': {for (final e in feats.entries) e.key: [...e.value]},
      })
        ..restoreFromDataset(ds)
        ..rebuildBonuses(ds);

  test('the proficiency files are kept in the data set', () {
    expect(ds.weaponProfs.map((w) => w.getKeyName()), containsAll(['Club', 'Longsword', 'Shortsword', 'Whip']));
    expect(ds.armorProfs.map((a) => a.getKeyName()), ['Leather', 'Full Plate']);
    expect(ds.shieldProfs.map((s) => s.getKeyName()), ['Buckler', 'Shield (Tower)']);
  });

  // FP-167a: with "Unarmed Strike", which Java's SourceFileLoader makes, of
  // TYPE Simple, when the data has none.
  test("a fighter's level-1 ability chain gives every simple and martial weapon, by name", () {
    expect(pc('Fighter').getWeaponProficiencies(),
        {'Club', 'Dagger', 'Unarmed Strike', 'Longsword', 'Sword (Short)'});
  });

  test('a level line AUTO:WEAPONPROF|TYPE=Simple gives the simple weapons', () {
    expect(pc('Sorcerer').getWeaponProficiencies(), {'Club', 'Dagger', 'Unarmed Strike'});
  });

  test('%LIST gives the chosen weapons; ALL every weapon', () {
    expect(pc('Sorcerer', feats: {'FEAT': ['Exotic Weapon Proficiency|Whip']}).getWeaponProficiencies(),
        {'Club', 'Dagger', 'Unarmed Strike', 'Whip'});
    expect(pc('Sorcerer', feats: {'FEAT': ['Everything']}).getWeaponProficiencies(),
        {'Club', 'Dagger', 'Unarmed Strike', 'Longsword', 'Sword (Short)', 'Whip', 'Net'});
  });

  test('TYPE=a.b gives the weapons of every one of those types', () {
    expect(pc('Netter').getWeaponProficiencies(), {'Net'});
  });

  test('a PRE part of AUTO:WEAPONPROF is not a proficiency', () {
    expect(pc('Hedge').getWeaponProficiencies(), {'Club'});
  });

  test('the armour and shield proficiencies granted, and the checks against an item', () {
    final f = pc('Fighter');
    expect(f.getArmorProficiencies(), {'ARMORTYPE=Light'});
    expect(f.getShieldProficiencies(), {'SHIELDTYPE=Buckler'});
    CDOMObject item(String name, String types) {
      final o = Equipment()..setName(name);
      for (final t in types.split('.')) {
        o.addToListFor(ListKey.getConstant<String>('TYPE'), t);
      }
      return o;
    }

    expect(f.isProficientWithArmorOrShield(item('Studded Leather', 'Armor.Light')), isTrue);
    expect(f.isProficientWithArmorOrShield(item('Full Plate', 'Armor.Heavy')), isFalse);
    expect(f.isProficientWithArmorOrShield(item('Buckler', 'Shield.Buckler')), isTrue);
    expect(f.isProficientWithArmorOrShield(item('Tower Shield', 'Shield.Tower')), isFalse);
    expect(pc('Sorcerer').isProficientWithArmorOrShield(item('Leather', 'Armor.Light')), isFalse);
  });

  group('FP-85 fix-forward (ac-check survivors)', () {
    CDOMObject item(String name, String types, {String? prof}) {
      final o = Equipment()..setName(name);
      for (final t in types.split('.')) {
        o.addToListFor(ListKey.getConstant<String>('TYPE'), t);
      }
      if (prof != null) o.putString(StringKey.targetArea, prof); // PROFICIENCY:ARMOR|x
      return o;
    }

    test("the race's AUTO:WEAPONPROF counts", () {
      expect(pc('Sorcerer', race: 'Elf').getWeaponProficiencies(), {'Club', 'Dagger', 'Unarmed Strike', 'Longsword'});
      expect(pc('Sorcerer').getWeaponProficiencies(), {'Club', 'Dagger', 'Unarmed Strike'});
    });

    test('%LIST of AUTO:ARMORPROF and AUTO:SHIELDPROF gives the chosen proficiencies', () {
      final f = pc('Sorcerer', feats: {
        'FEAT': ['Armor Choice|Full Plate', 'Shield Choice|Shield (Tower)'],
      });
      expect(f.getArmorProficiencies(), {'Full Plate'});
      expect(f.getShieldProficiencies(), {'Shield (Tower)'});
      expect(f.isProficientWithArmorOrShield(item('Full Plate', 'Armor.Heavy')), isTrue);
      expect(f.isProficientWithArmorOrShield(item('Shield (Tower)', 'Shield.Tower')), isTrue);
    });

    test("a grant matches the item's PROFICIENCY name, not only its key", () {
      final t = pc('Tanner');
      expect(t.isProficientWithArmorOrShield(item('Leather Armor +1', 'Armor.Light', prof: 'Leather')), isTrue);
      expect(t.isProficientWithArmorOrShield(item('Leather Armor +1', 'Armor.Light', prof: 'Full Plate')), isFalse);
      expect(t.isProficientWithArmorOrShield(item('Masterwork Buckler', 'Shield.Buckler', prof: 'Buckler')), isTrue);
    });

    test('a weapon granted by its key is listed by its name', () {
      expect(pc('Tanner').getWeaponProficiencies(), {'Sword (Short)'});
    });
  });

  test("the sheet's weapon check follows them", () {
    expect(pc('Fighter').isWeaponProficientByName(const ['Martial', 'Melee'], 'Longsword +1'), isTrue);
    expect(pc('Sorcerer').isWeaponProficientByName(const ['Martial', 'Melee'], 'Longsword'), isFalse);
  });

  // FP-140 after FP-85: Java's PreWeaponProfTester looks the PRE's text up
  // as a WeaponProf key, and FP-85 gives names. "Sword (Short)" has KEY
  // Shortsword here (Pathfinder: "Bastard Sword" is KEY "Sword (Bastard)").
  test('PREWEAPONPROF finds a proficiency whose name is not its key, by key and by TYPE', () {
    final c = pc('Tanner');
    expect(c.weaponProfsForPrereq(), ['Shortsword']); // one entry, the key
    expect(c.weaponProfIsType('Shortsword', 'Martial'), isTrue);
    expect(c.weaponProfIsType('Sword (Short)', 'Martial'), isTrue);
    final ctx = _Hooks(c);
    bool pass(String t) => ParsedPrereq.parse(t)!.evaluate(ctx);
    expect(pass('PREWEAPONPROF:1,Shortsword'), isTrue);
    expect(pass('PREWEAPONPROF:1,TYPE.Martial'), isTrue);
    expect(pass('PREWEAPONPROF:2,TYPE.Martial'), isFalse, reason: 'one proficiency, counted once');
    expect(pass('PREWEAPONPROF:1,Longsword'), isFalse);
  });
}

/// The facade's PREWEAPONPROF hooks as a rule context.
class _Hooks implements PrereqContext {
  _Hooks(this.c);
  final CharacterFacadeImpl c;
  @override
  List<String> get weaponProficiencies => c.weaponProfsForPrereq();
  @override
  bool weaponProfIsType(String prof, String type) => c.weaponProfIsType(prof, type);
  @override
  List<String>? deityWeapons() => null;
  @override
  dynamic noSuchMethod(Invocation i) => null;
}
