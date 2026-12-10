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

// FP-120: the weapon order and the natural attack rows as Java, on a small
// data set loaded from .lst text:
// - Java's output sub-index (NaturalattacksLst: a natural weapon's place in
//   its NATURALATTACKS list) sorts after the output order, before the name;
// - a "(Natural/Secondary)" weapon is a non-first definition of its list;
// - REACH is the game mode's WEAPONREACH formula (RACEREACH, the item's
//   REACH, REACHMULT);
// - a natural weapon has its source's size (SIZE, else the size its PRESIZE
//   names, else Medium), and EQSIZEPENALTY with its row's types;
// - PRESPELL counts the spells a class knows by KNOWNSPELLS (the Natural
//   Attack ability a cleric gets for knowing a spell).
// In memory and a temp folder only: nothing is saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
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
    SystemCollections.addToGameModeList(GameMode('FP120Mode')
      // FP-180 R1: the rule as the modes' rules.lst give it (Java checkRule: none is off).
      ..ruleDefaults['SYS_35WP'] = true
      ..setWeaponReachFormula('(RACEREACH+(max(0,REACH-5)))*REACHMULT')
      ..addEqSizePenaltyBonus('WEAPON|TOHIT|(PC.SIZE.INT-EQUIP.SIZE.INT)*-2|PREVARGT:PC.SIZE.INT,EQUIP.SIZE.INT|'
          'TYPE=DifferentEQSizePenalty|!PRETYPE:2,Melee,Natural')
      ..addEqSizePenaltyBonus('WEAPON|TOHIT|(EQUIP.SIZE.INT-PC.SIZE.INT)*-2|PREVARGT:EQUIP.SIZE.INT,PC.SIZE.INT|'
          'TYPE=DifferentEQSizePenalty|!PRETYPE:2,Melee,Natural'));
    // The game mode's ABILITYCATEGORY lines, which the ability loader needs.
    AbilityCategory('Natural Attack');
    AbilityCategory('Special Ability');
    tmp = Directory.systemTemp.createTempSync('fp120_order_');
    File write(String name, List<String> lines) =>
        File(p.join(tmp.path, name))..writeAsStringSync(lines.join('\n'));
    final files = {
      'FILE_CLASS': write('classes.lst', [
        'CLASS:Priest\tHD:8\tTYPE:Base.PC\tFACT:SpellType|Divine\tMEMORIZE:YES\tKNOWNSPELLS:LEVEL=0|LEVEL=1',
        '1\tCAST:3,1',
        'CLASS:Knight\tHD:10\tTYPE:Base.PC',
      ]),
      'FILE_SPELL': write('spells.lst', ['Light\tCLASSES:Priest=0', 'Bless\tCLASSES:Priest=1']),
      'FILE_RACE': write('races.lst', [
        'Shifter\tSIZE:M\tNATURALATTACKS:Slam,Weapon.Natural.Melee.Bludgeoning,*1,1d6'
            '\tABILITY:Natural Attack|AUTOMATIC|Spirit Blade|PRESPELL:1,Bless',
        'Titan\tSIZE:H\tREACH:15',
        'Sprite\tSIZE:T\tABILITY:Special Ability|AUTOMATIC|Tentacles',
      ]),
      'FILE_TEMPLATE': write('templates.lst', [
        'Clawed\tNATURALATTACKS:Claw,Weapon.Natural.Melee.Slashing,*2,1d4'
            '|Bite,Weapon.Natural.Melee.Piercing,*1,1d6|Claw,Weapon.Natural.Melee.Slashing,*1,1d3',
        'Huge Claws\tPRESIZEEQ:H\tNATURALATTACKS:Talon,Weapon.Natural.Melee.Slashing,*2,1d8',
        // FP-150: a template's REACH, a COMBAT|REACH bonus, a WEAPONPROF REACH bonus.
        'Long Limbed\tREACH:10',
        'Stretchy\tBONUS:COMBAT|REACH|5',
        'Spear Master\tBONUS:WEAPONPROF=Longspear|REACH|5',
      ]),
      'FILE_ABILITY': write('abilities.lst', [
        'Spirit Blade\tCATEGORY:Natural Attack\tTYPE:NaturalAttack',
        'Tentacles\tCATEGORY:Special Ability\tNATURALATTACKS:Tentacle,Weapon.Melee.Ranged.Natural.Bludgeoning,*1,1d3',
      ]),
      'FILE_EQUIP': write('equip.lst', [
        'Longspear\tTYPE:Weapon.Melee.Martial\tPROFICIENCY:WEAPON|Longspear\tDAMAGE:1d8\tREACH:10\tWIELD:TwoHanded',
        'Outfit\tTYPE:Clothing',
        'Pole Hook\tTYPE:Weapon.Melee.Martial\tPROFICIENCY:WEAPON|Pole Hook\tDAMAGE:1d4\tREACH:10\tREACHMULT:2\tWIELD:TwoHanded',
      ]),
    };
    final c = Campaign()..setName('FP120 Test');
    for (final e in files.entries) {
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, e.value.uri.toString()));
    }
    final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP120Mode');
    await loader.run();
    ds = loader.getDataSetFacade() as DataSet;
  });
  tearDownAll(() => tmp.deleteSync(recursive: true));

  String gear(String name, [String base = '']) =>
      'EQUIPNAME:$name|OUTPUTORDER:0|COST:0|WT:0.0|QUANTITY:1.0'
      '${base.isEmpty ? '' : '|CUSTOMIZATION:[BASEITEM:$base|DATA:KEY=$base]'}';

  CharacterFacadeImpl character({String race = 'Shifter', String cls = 'Knight', List<String> templates = const ['Clawed'],
      List<(String, String, String)> items = const []}) {
    return PCGCharacterIO.read([
      'PCGVERSION:2.0',
      'CHARACTERNAME:FP120',
      'GAMEMODE:FP120Mode',
      'RACE:$race',
      for (final t in templates) 'TEMPLATESAPPLIED:[NAME:$t]',
      'CLASS:$cls|LEVEL:1',
      'CLASSABILITIESLEVEL:$cls=1|HITPOINTS:8',
      for (final (name, base, _) in items) gear(name, base),
      'EQUIPSET:Default Set|ID:0.1',
      for (final (i, (name, _, slot)) in items.indexed) 'EQUIPSET:$slot|ID:0.1.${i + 1}|VALUE:$name|QUANTITY:1.0',
      'CALCEQUIPSET:0.1',
    ].join('\n'), dataset: ds)
      ..restoreFromDataset(ds)
      ..rebuildBonuses(ds);
  }

  // The natural weapons as Java's 35e_JimDop has them: the primary claw is
  // carried, the slam in Natural-Primary.
  const clawed = [
    ('Outfit', '', 'Torso'),
    ('Slam (Natural/Primary)', 'Slam', 'Natural-Primary'),
    ('Claw (Natural/Primary)', 'Claw', 'Carried'),
    ('Bite (Natural/Secondary)', 'Bite', 'Natural-Secondary'),
    ('Claw (Natural/Secondary)', 'Claw', 'Natural-Secondary'),
    ('Longspear', '', 'Carried'),
  ];

  List<String> rows(CharacterFacadeImpl c, String field) {
    final t = PcgenTokenContext(c, c.dataSet);
    final n = int.parse(t.pcstring('COUNT[EQTYPE.WEAPON]'));
    return [for (var i = 0; i < n; i++) t.pcstring('WEAPON.$i.$field').replaceFirst('*', '')];
  }

  test("natural weapons sort by Java's output sub-index (their place in NATURALATTACKS), after other items", () {
    final c = character(items: clawed);
    expect(rows(c, 'LONGNAME'), [
      'Longspear',
      'Claw (Natural/Primary)',
      'Slam (Natural/Primary)',
      'Bite (Natural/Secondary)',
      'Claw (Natural/Secondary)',
    ]);
    expect(c.naturalOutputSubindex('Claw (Natural/Secondary)'), 3);
    expect(c.naturalOutputSubindex('Bite (Natural/Secondary)'), 2);
    expect(c.naturalOutputSubindex('Longspear'), 0);
  });

  test('a secondary natural weapon is its own definition, not the primary one of the same name', () {
    final c = character(items: clawed);
    expect(rows(c, 'NUMATTACKS'), ['1', '2', '1', '1', '1']);
    expect(rows(c, 'DAMAGE').last, startsWith('1d3'));
  });

  test("REACH is the game mode's WEAPONREACH formula", () {
    expect(rows(character(items: clawed), 'REACH'), ['10', '5', '5', '5', '5']);
    final titan = character(race: 'Titan', items: clawed);
    expect(titan.characterReach(), 15);
    expect(rows(titan, 'REACH'), ['20', '15', '15', '15', '15']);
  });

  test("a natural weapon has its source's size: its PRESIZE, else Medium; EQSIZEPENALTY by the row's types", () {
    final huge = character(templates: ['Huge Claws'], items: [('Talon (Natural/Primary)', 'Talon', 'Natural-Primary')]);
    expect(rows(huge, 'SIZE'), ['H']);
    final sprite = character(race: 'Sprite', templates: [], items: [('Tentacle (Natural/Primary)', 'Tentacle', 'Natural-Primary')]);
    expect(rows(sprite, 'SIZE'), ['M', 'M'], reason: 'the melee row and the thrown copy');
    expect(sprite.naturalSizePenaltyToHit('M', ['Weapon', 'Ranged', 'Thrown', 'Natural']), -4, reason: 'Tiny with Medium');
    expect(sprite.naturalSizePenaltyToHit('M', ['Weapon', 'Melee', 'Natural']), 0, reason: '!PRETYPE:2,Melee,Natural');
    final hits = [for (final h in rows(sprite, 'TOTALHIT')) int.parse(h.split('/').first)];
    expect(hits[1], hits[0] - 4, reason: "the thrown copy takes it (35e_Fran's 0 ft. rows)");
  });

  test('PRESPELL counts the spells a class knows by KNOWNSPELLS (a Natural Attack ability)', () {
    String count(CharacterFacadeImpl c) => PcgenTokenContext(c, c.dataSet)
        .pcstring('countdistinct("ABILITIES","CATEGORY=Natural Attack","TYPE=NaturalAttack")');
    expect(count(character(cls: 'Priest')), '1', reason: 'a Priest 1 knows Bless');
    expect(count(character(cls: 'Knight')), '0');
  });

  // FP-150: the FP-120 reach behaviours its ac-check found no test for.
  group('REACH', () {
    const spear = [('Longspear', '', 'Carried')];
    test("a template's REACH is the character's reach", () {
      final c = character(templates: ['Long Limbed'], items: spear);
      expect(c.characterReach(), 10);
      expect(rows(c, 'REACH'), ['15'], reason: '(10 + (10 - 5)) x 1');
    });
    test('a COMBAT|REACH bonus adds to the character reach', () {
      final c = character(templates: ['Stretchy'], items: spear);
      expect(c.characterReach(), 10);
      expect(rows(c, 'REACH'), ['15']);
    });
    test("the item's REACHMULT multiplies the formula", () {
      expect(rows(character(templates: const [], items: [('Pole Hook', '', 'Carried')]), 'REACH'), ['20'],
          reason: '(5 + (10 - 5)) x 2');
    });
    test('a WEAPONPROF=<prof>|REACH bonus is added after the formula', () {
      expect(rows(character(templates: const [], items: spear), 'REACH'), ['10']);
      expect(rows(character(templates: ['Spear Master'], items: spear), 'REACH'), ['15']);
    });
  });
}
