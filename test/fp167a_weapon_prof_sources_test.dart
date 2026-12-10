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

// FP-167a: the weapon proficiencies the character holds, worked out as Java
// (the WEAPONPROFS export: CharacterDisplay.getSortedWeaponProfs over
// WeaponProfModelFacet), not read from the PCG's full WEAPONPROF list:
// - NaturalWeaponProfFacet: NATURALATTACKS on any object the character has;
// - SourceFileLoader: an "Unarmed Strike" of TYPE Simple when the data has none;
// - DeityWeaponProfFacet, only with an AUTO:WEAPONPROF|DEITYWEAPONS;
// - ChangeProfFacet: CHANGEPROF moves proficiencies between TYPE grants;
// - BonusWeaponProfFacet: a PCG WEAPONPROF line with a SOURCE whose race,
//   template or class has WEAPONBONUS (a class's on its level-1 line);
// - AutoWeaponProfFacet: AUTO:WEAPONPROF on templates, %LIST picks (an old
//   FEAT line's APPLIEDTO too);
// - the order: WeaponProf.compareTo, the key with case ignored.
// In memory and a temp folder only.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/entity_encoder.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP167';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _files = <(String, String)>[
  ('FILE_ABILITY_CATEGORY', '''
ABILITYCATEGORY:FEAT\tVISIBLE:YES\tEDITABLE:YES\tEDITPOOL:YES\tCATEGORY:FEAT
'''),
  ('FILE_WEAPON_PROF', '''
Club\tTYPE:Simple
Longsword\tTYPE:Martial
Bow\tTYPE:Martial
aklys\tTYPE:Exotic
Bastard Sword\tKEY:Sword (Bastard)\tTYPE:Exotic
Jim Blade\tTYPE:Jim.Exotic
Jim Knife\tTYPE:Jim.Exotic
Whip\tTYPE:Exotic
Gore\tTYPE:Natural.Melee
Tusk [Ivory]\tTYPE:Natural.Melee
'''),
  ('FILE_FEAT', '''
Simple Prof\tCATEGORY:FEAT\tAUTO:WEAPONPROF|TYPE=Simple
Martial Prof\tCATEGORY:FEAT\tAUTO:WEAPONPROF|TYPE=Martial
Exotic Prof\tCATEGORY:FEAT\tMULT:YES\tCHOOSE:WEAPONPROFICIENCY|ANY[TYPE=Exotic]\tAUTO:WEAPONPROF|%LIST
Devout\tCATEGORY:FEAT\tAUTO:WEAPONPROF|DEITYWEAPONS
Tail\tCATEGORY:FEAT\tNATURALATTACKS:Tail Slap,Weapon.Natural.Melee,*1,1d8
'''),
  ('FILE_RACE', '''
Biter\tSIZE:M\tNATURALATTACKS:Bite,Weapon.Natural.Melee,*1,1d6
Changer\tSIZE:M\tCHANGEPROF:Longsword=Simple|TYPE.Jim=Simple
Bonus Folk\tSIZE:M\tWEAPONBONUS:Club|Bow
Plain\tSIZE:M
'''),
  ('FILE_TEMPLATE', '''
Clawed\tNATURALATTACKS:Claw,Weapon.Natural.Melee,*2,1d4
Lasher\tNATURALATTACKS:Lash,Weapon.Natural.Melee,*1,1d4
LOUD LASHER\tNATURALATTACKS:LASH,Weapon.Natural.Melee,*1,1d4
Hooked\tNATURALATTACKS:Hook [Iron],Weapon.Natural.Melee,*1,1d4
Martial Blood\tAUTO:WEAPONPROF|TYPE=Martial
Bonus Blood\tWEAPONBONUS:Whip
Bonus Tusk\tWEAPONBONUS:Tusk [Ivory]|Whip
'''),
  ('FILE_DEITY', '''
Godly\tDEITYWEAP:Bow|Jim Knife
Allgod\tDEITYWEAP:ALL
Horned\tDEITYWEAP:Gore|Bow
Pious\tDEITYWEAP:Bow\tABILITY:FEAT|AUTOMATIC|Devout|Simple Prof
'''),
  ('FILE_CLASS', '''
CLASS:Bardish\tHD:6
1\tWEAPONBONUS:Bow|Longsword
2\tWEAPONBONUS:Whip
CLASS:Plainer\tHD:6
'''),
];

void main() {
  late Directory tmp;
  late DataSet ds;
  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp167a_');
    final c = Campaign()
      ..setName('FP167 Test')
      ..setKeyName('FP167 Test');
    c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), _mode);
    var n = 0;
    for (final e in _files) {
      final f = File(p.join(tmp.path, 'f${n++}.lst'))..writeAsStringSync(e.$2);
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.$1), CampaignSourceEntry(c, f.uri.toString()));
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

  // A character read from PCG lines (FP-167b: the read WEAPONPROF list adds
  // nothing).
  CharacterFacadeImpl pc(List<String> lines) {
    return PCGCharacterIO.read(['NAME:T', ...lines].join('\n'))..restoreFromDataset(ds);
  }

  String export(CharacterFacadeImpl c) => PcgenTokenContext(c, ds).pcstring('WEAPONPROFS');
  Set<String> held(CharacterFacadeImpl c) => c.getWeaponProficiencies();

  test('natural attacks of the race, a template and a granted ability are held (NaturalWeaponProfFacet)', () {
    expect(held(pc(['RACE:Biter'])), contains('Bite'));
    expect(held(pc(['RACE:Plain', 'TEMPLATESAPPLIED:[NAME:Clawed]'])), contains('Claw'));
    expect(held(pc(['RACE:Plain', 'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Tail'])), contains('Tail Slap'));
    expect(held(pc(['RACE:Plain'])), isNot(anyOf(contains('Bite'), contains('Claw'))));
  });

  test('with set lines, a natural attack counts only when the active set holds its item (Thrown Rock)', () {
    const items = [
      'RACE:Biter',
      'TEMPLATESAPPLIED:[NAME:Clawed]',
      'EQUIPNAME:Bite (Natural/Primary)|OUTPUTORDER:0|COST:0|WT:0.0|QUANTITY:1.0|CUSTOMIZATION:[BASEITEM:Bite|DATA:KEY=Bite]',
      'EQUIPNAME:Claw (Natural/Primary)|OUTPUTORDER:0|COST:0|WT:0.0|QUANTITY:1.0|CUSTOMIZATION:[BASEITEM:Claw|DATA:KEY=Claw]',
      'EQUIPSET:Default Set|ID:0.1',
      'EQUIPSET:Other Set|ID:0.2',
      'EQUIPSET:Natural-Primary|ID:0.2.1|VALUE:Claw (Natural/Primary)|QUANTITY:1.0',
    ];
    final carried = held(pc([...items, 'EQUIPSET:Carried|ID:0.1.3|VALUE:Bite (Natural/Primary)|QUANTITY:1.0', 'CALCEQUIPSET:0.1']));
    expect(carried, contains('Bite'), reason: 'Carried in the active set counts (Java: Slam)');
    expect(carried, isNot(contains('Claw')), reason: 'Claw is only in a set that is not active');
    expect(held(pc([...items, 'CALCEQUIPSET:0.2'])), allOf(contains('Claw'), isNot(contains('Bite'))));
  });

  test('review F1: with set lines but no natural item in the gear, the attack still counts (Java adds it)', () {
    final c = pc(['RACE:Biter', 'TEMPLATESAPPLIED:[NAME:Clawed]', 'EQUIPSET:Default Set|ID:0.1', 'CALCEQUIPSET:0.1']);
    expect(held(c), containsAll(['Bite', 'Claw']));
    // The item is known by its CUSTOMIZATION BASEITEM, whatever its name.
    final renamed = pc([
      'RACE:Biter',
      'EQUIPNAME:Big Chomp|OUTPUTORDER:0|COST:0|WT:0.0|QUANTITY:1.0|CUSTOMIZATION:[BASEITEM:Bite|DATA:KEY=Bite]',
      'EQUIPSET:Default Set|ID:0.1',
      'CALCEQUIPSET:0.1',
    ]);
    expect(held(renamed), isNot(contains('Bite')), reason: 'its item is in the gear, in no set');
  });

  test('"Unarmed Strike" is made, of TYPE Simple, when the data has none (SourceFileLoader)', () {
    final us = ds.weaponProfs.where((w) => w.getKeyName() == 'Unarmed Strike').toList();
    expect(us, hasLength(1));
    expect(us.single.getSafeListFor(ListKey.getConstant<String>('TYPE')), ['Simple']);
    expect(held(pc(['RACE:Plain', 'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Simple Prof'])),
        {'Club', 'Unarmed Strike'});
  });

  test("the deity's weapons only with AUTO:WEAPONPROF|DEITYWEAPONS; ALL is every one", () {
    expect(held(pc(['RACE:Plain', 'DEITY:Godly'])), isEmpty, reason: 'no DEITYWEAPONS grant');
    expect(held(pc(['RACE:Plain', 'DEITY:Godly', 'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Devout'])),
        {'Bow', 'Jim Knife'});
    expect(held(pc(['RACE:Plain', 'DEITY:Allgod', 'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Devout'])),
        containsAll(['Club', 'Longsword', 'Whip', 'Bastard Sword', 'Unarmed Strike']));
    expect(held(pc(['RACE:Plain', 'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Devout'])), isEmpty,
        reason: 'no deity');
  });

  test("the deity's weapons skip a proficiency of TYPE Natural, named or by ALL (DeityWeaponProfFacet)", () {
    expect(held(pc(['RACE:Plain', 'DEITY:Horned', 'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Devout'])), {'Bow'});
    expect(held(pc(['RACE:Plain', 'DEITY:Allgod', 'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Devout'])),
        allOf(contains('Club'), isNot(contains('Gore'))));
  });

  test('CHANGEPROF moves a proficiency, or a TYPE, between TYPE grants (ChangeProfFacet)', () {
    final simple = held(pc(['RACE:Changer', 'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Simple Prof']));
    expect(simple, {'Club', 'Unarmed Strike', 'Longsword', 'Jim Blade', 'Jim Knife'});
    final martial = held(pc(['RACE:Changer', 'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Martial Prof']));
    expect(martial, {'Bow'}, reason: 'Longsword now counts as Simple, not Martial');
    expect(held(pc(['RACE:Plain', 'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Martial Prof'])),
        {'Bow', 'Longsword'});
  });

  test('a sourced WEAPONPROF line restores the WEAPONBONUS pick of the race, a template or a class', () {
    expect(held(pc(['RACE:Bonus Folk', 'WEAPONPROF:[WEAPON:Bow]|SOURCE:[TYPE:RACE|NAME:Bonus Folk]'])), {'Bow'});
    expect(
        held(pc([
          'RACE:Plain',
          'TEMPLATESAPPLIED:[NAME:Bonus Blood]',
          'WEAPONPROF:[WEAPON:Whip]|SOURCE:[TYPE:PCTEMPLATE|NAME:Bonus Blood]',
        ])),
        {'Whip'});
    // A key with '[' ']' is written entity-encoded, and read back decoded
    // (TYPE Natural only so the deity's ALL in other tests skips it).
    final tusk = pc([
      'RACE:Plain',
      'TEMPLATESAPPLIED:[NAME:Bonus Tusk]',
      'WEAPONPROF:[WEAPON:${EntityEncoder.encode('Tusk [Ivory]')}]|SOURCE:[TYPE:PCTEMPLATE|NAME:Bonus Tusk]',
    ]);
    expect(held(tusk), {'Tusk [Ivory]'});
    expect(held(PCGCharacterIO.read(PCGCharacterIO.write(tusk))..restoreFromDataset(ds)), {'Tusk [Ivory]'});
    // A class's WEAPONBONUS on its level-1 line is the class's (Java
    // ClassWrappedToken); on level 2 it fails, so it is not there.
    final bard = ['RACE:Plain', 'CLASS:Bardish|LEVEL:2', 'CLASSABILITIESLEVEL:Bardish=1|HITPOINTS:6',
        'CLASSABILITIESLEVEL:Bardish=2|HITPOINTS:6'];
    expect(held(pc([...bard, 'WEAPONPROF:[WEAPON:Longsword]|SOURCE:[TYPE:PCCLASS|NAME:Bardish]'])), {'Longsword'});
    final bardish = ds.classes.firstWhere((c) => c.getKeyName() == 'Bardish');
    expect(bardish.getSafeListFor(ListKey.getConstant<String>('WEAPON_BONUS_LIST')), ['Bow', 'Longsword']);
    // Sources without WEAPONBONUS, or not the character's, give nothing;
    // the full list without a SOURCE gives nothing either.
    expect(held(pc(['RACE:Plain', 'WEAPONPROF:[WEAPON:Bow]|SOURCE:[TYPE:RACE|NAME:Plain]'])), isEmpty);
    expect(
        held(pc(['RACE:Plain', 'CLASS:Plainer|LEVEL:1', 'CLASSABILITIESLEVEL:Plainer=1|HITPOINTS:6',
            'WEAPONPROF:[WEAPON:Bow]|SOURCE:[TYPE:PCCLASS|NAME:Plainer]'])),
        isEmpty);
    expect(held(pc(['RACE:Plain', 'WEAPONPROF:[WEAPON:Whip]|SOURCE:[TYPE:PCTEMPLATE|NAME:Bonus Blood]'])), isEmpty,
        reason: 'the template is not applied');
    expect(held(pc(['RACE:Bonus Folk', 'WEAPONPROF:[WEAPON:Bow|WEAPON:Club]'])), isEmpty);
  });

  test('an ability the deity grants: its DEITYWEAPONS and its TYPE grant (with CHANGEPROF) count', () {
    expect(held(pc(['RACE:Changer', 'DEITY:Pious'])),
        {'Bow', 'Club', 'Unarmed Strike', 'Longsword', 'Jim Blade', 'Jim Knife'});
  });

  test('two names whose keys differ only in case are one proficiency (WeaponProf.compareTo)', () {
    final c = pc(['RACE:Plain', 'TEMPLATESAPPLIED:[NAME:Lasher]', 'TEMPLATESAPPLIED:[NAME:LOUD LASHER]']);
    expect(held(c), {'Lash', 'LASH'}, reason: 'the held names, before the export');
    expect(export(c), anyOf('Lash', 'LASH'));
  });

  test("a template's AUTO:WEAPONPROF counts (AutoWeaponProfFacet: every object)", () {
    expect(held(pc(['RACE:Plain', 'TEMPLATESAPPLIED:[NAME:Martial Blood]'])), {'Bow', 'Longsword'});
  });

  test("an old FEAT line's APPLIEDTO is the feat's %LIST pick", () {
    final c = pc(['RACE:Plain', 'FEAT:Exotic Prof|APPLIEDTO:Jim Blade']);
    expect(held(c), {'Jim Blade'});
    expect(held(pc(['RACE:Plain', 'FEAT:Exotic Prof'])), isEmpty);
  });

  test('the export is in key order, case ignored, by name (WeaponProf.compareTo)', () {
    final c = pc([
      'RACE:Plain',
      'DEITY:Allgod',
      'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Devout',
    ]);
    expect(export(c),
        'aklys, Bow, Club, Jim Blade, Jim Knife, Longsword, Bastard Sword, Unarmed Strike, Whip');
    expect(PcgenTokenContext(c, ds).pcstring('WEAPONPROFS.6'), 'Bastard Sword');
  });

  // FP-167b: the save, as Java's PCGVer2Creator.appendWeaponProficiencyLines.
  List<String> profLines(CharacterFacadeImpl c) =>
      PCGCharacterIO.write(c).split(RegExp(r'\r?\n')).where((l) => l.startsWith('WEAPONPROF:')).toList();
  const bonusPc = [
    'RACE:Bonus Folk',
    'TEMPLATESAPPLIED:[NAME:Bonus Blood]',
    'CLASS:Bardish|LEVEL:1',
    'CLASSABILITIESLEVEL:Bardish=1|HITPOINTS:6',
    'DEITY:Allgod',
    'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Devout',
    'WEAPONPROF:[WEAPON:Spells(Ray)|WEAPON:Bow]',
    'WEAPONPROF:[WEAPON:Longsword]|SOURCE:[TYPE:PCCLASS|NAME:Bardish]',
    'WEAPONPROF:[WEAPON:Whip]|SOURCE:[TYPE:PCTEMPLATE|NAME:Bonus Blood]',
    'WEAPONPROF:[WEAPON:Club|WEAPON:Nothing]|SOURCE:[TYPE:RACE|NAME:Bonus Folk]',
  ];

  test("the save writes the keys held, sorted; then each source's picks: race, templates, classes", () {
    expect(profLines(pc(bonusPc)), [
      'WEAPONPROF:[WEAPON:aklys|WEAPON:Bow|WEAPON:Club|WEAPON:Jim Blade|WEAPON:Jim Knife|WEAPON:Longsword'
          '|WEAPON:Sword (Bastard)|WEAPON:Unarmed Strike|WEAPON:Whip]',
      'WEAPONPROF:[WEAPON:Club]|SOURCE:[TYPE:RACE|NAME:Bonus Folk]',
      'WEAPONPROF:[WEAPON:Whip]|SOURCE:[TYPE:PCTEMPLATE|NAME:Bonus Blood]',
      'WEAPONPROF:[WEAPON:Longsword]|SOURCE:[TYPE:PCCLASS|NAME:Bardish]',
    ], reason: 'the stale Spells(Ray) and the unknown Nothing are not written; keys, not names');
  });

  test('read back, the save gives the same proficiencies and the same lines', () {
    final c = pc(bonusPc);
    final again = PCGCharacterIO.read(PCGCharacterIO.write(c))..restoreFromDataset(ds);
    expect(held(again), held(c));
    expect(profLines(again), profLines(c));
  });

  test('ten keys a line; a key is entity-encoded', () {
    final c = pc(['RACE:Plain', 'TEMPLATESAPPLIED:[NAME:Hooked]', 'DEITY:Allgod',
        'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Devout']);
    final lines = profLines(c);
    expect(EntityEncoder.encode('Hook [Iron]'), isNot('Hook [Iron]'));
    expect(lines, hasLength(1), reason: 'nine data proficiencies and the hook: ten');
    expect(lines.single, contains('WEAPON:${EntityEncoder.encode('Hook [Iron]')}|'));
    final c2 = pc(['RACE:Plain', 'TEMPLATESAPPLIED:[NAME:Hooked]', 'TEMPLATESAPPLIED:[NAME:Clawed]', 'DEITY:Allgod',
        'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Devout']);
    expect([for (final l in profLines(c2)) 'WEAPON:'.allMatches(l).length], [10, 1]);
  });

  test('a character with no data is saved with its WEAPONPROF lines as read', () {
    final c = PCGCharacterIO.read(['NAME:T', ...bonusPc].join('\n'));
    // The reader adds a sourced weapon to the full list when that list lacks
    // it (FP-150; Java's files always have it there).
    expect(profLines(c), [
      'WEAPONPROF:[WEAPON:Spells(Ray)|WEAPON:Bow|WEAPON:Longsword|WEAPON:Whip|WEAPON:Club|WEAPON:Nothing]',
      'WEAPONPROF:[WEAPON:Longsword]|SOURCE:[TYPE:PCCLASS|NAME:Bardish]',
      'WEAPONPROF:[WEAPON:Whip]|SOURCE:[TYPE:PCTEMPLATE|NAME:Bonus Blood]',
      'WEAPONPROF:[WEAPON:Club|WEAPON:Nothing]|SOURCE:[TYPE:RACE|NAME:Bonus Folk]',
    ]);
  });
}
