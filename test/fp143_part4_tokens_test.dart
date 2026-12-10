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

// FP-143 part 4: token gaps from FP-123 A1, each as the Java token, beyond
// what the ported integration cases (test/token_it) check. In memory and a
// temp folder only.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/integer_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/eq_mod_equipment.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/core/equipment_modifier.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/pc_template.dart';
import 'package:flutter_pcgen/src/core/sub_class.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  late Directory tmp;
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp143p4t_'));
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* still held */}
  });

  T load<T extends CDOMObject>(T obj, List<String> toks) {
    final f = File('${tmp.path}/s.lst')..writeAsStringSync('');
    final src = CampaignSourceEntry(Campaign(), Uri.file(f.path).toString());
    for (final t in toks) {
      GenericLoader<CDOMObject>(() => obj).processToken(RuntimeLoadContext(), obj, src, t);
    }
    return obj;
  }

  var loads = 0;
  Future<DataSet> loadFiles(Map<String, List<String>> files) async {
    final n = ++loads;
    final c = Campaign()..setName('FP143P4T $n');
    for (final e in files.entries) {
      final f = File(p.join(tmp.path, '$n-${e.key}.lst'))..writeAsStringSync(e.value.join('\n'));
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, f.uri.toString()));
    }
    final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP143P4T');
    await loader.run();
    return loader.getDataSetFacade() as DataSet;
  }

  List<String> list(CDOMObject o, String key) => [...o.getSafeListFor(ListKey.getConstant<String>(key))];

  group('FACT (FactParser)', () {
    test('one value per fact, the last wins; other facts stay', () {
      final t = load(PCTemplate()..setName('T'), ['FACT:Property|A', 'FACT:Other|X', 'FACT:Property|B']);
      expect(list(t, 'FACT_PAIRS'), ['OTHER|X', 'PROPERTY|B']);
    });
    test(".CLEAR removes the fact and its own store (BASESIZE's size formula)", () {
      final t = load(PCTemplate()..setName('T'), ['FACT:BaseSize|L', 'FACT:Other|X', 'FACT:BaseSize|.CLEAR']);
      expect(list(t, 'FACT_PAIRS'), ['OTHER|X']);
      expect(t.getString(StringKey.sizeformula), isNull);
    });
  });

  group('FACTSET (FactSetParser)', () {
    test('a set: a repeat is not added again', () {
      expect(list(load(PCTemplate()..setName('T'), ['FACTSET:P|A|B|A', 'FACTSET:P|B|C']), 'FACTSET_P'), ['A', 'B', 'C']);
    });
    test('.CLEARALL first empties the set; not first, the token fails', () {
      expect(list(load(PCTemplate()..setName('T'), ['FACTSET:P|A', 'FACTSET:P|.CLEARALL|B']), 'FACTSET_P'), ['B']);
      expect(list(load(PCTemplate()..setName('T'), ['FACTSET:P|A', 'FACTSET:P|B|.CLEARALL']), 'FACTSET_P'), ['A']);
    });
  });

  group('UDAM (UdamLst)', () {
    test('an empty part fails the token', () {
      for (final bad in [',1d4', '1d4,', '1d4,,1d6']) {
        expect(load(Ability()..setName('A'), ['UDAM:1d3', 'UDAM:$bad']).getString(StringKey.damage), '1d3', reason: bad);
      }
    });
    test(".CLEAR on a class removes the class's and its levels' damage", () {
      final c = load(PCClass()..setName('Monk'), ['UDAM:1d6,1d8'])
        ..addToListFor(ListKey.getConstant<String>('UDAM_TABLE'), '1d8,1d10');
      load(c, ['UDAM:.CLEAR']);
      expect(c.getString(StringKey.damage), isNull);
      expect(list(c, 'UDAM_TABLE'), isEmpty);
    });
    test('.CLEAR on a level line removes the class line\'s damage too', () async {
      final ds = await loadFiles({
        'FILE_CLASS': ['CLASS:Monk\tTYPE:Base.PC\tUDAM:1d6,1d8', '1\tUDAM:1d8,1d10', '2\tUDAM:.CLEAR'],
      });
      final c = ds.findClass('Monk')!;
      expect(c.getString(StringKey.damage), isNull);
      expect(list(c, 'UDAM_TABLE'), isEmpty);
    });
  });

  group('ITYPE and REPLACES (eqmod ItypeToken, ReplacesToken)', () {
    EquipmentModifier mod(List<String> t) => load(EquipmentModifier()..setName('M'), t);
    test('ITYPE: the last token wins; "double" in any case fails the token; DoubleBarrel is a type', () {
      expect(list(mod(['ITYPE:Ranged.Thrown', 'ITYPE:Melee']), 'ITYPE_LIST'), ['MELEE']);
      expect(list(mod(['ITYPE:Melee', 'ITYPE:Ranged.dOuBlE']), 'ITYPE_LIST'), ['MELEE']);
      expect(list(mod(['ITYPE:DoubleBarrel']), 'ITYPE_LIST'), ['DOUBLEBARREL']);
      for (final bad in ['.Melee', 'Melee.', 'Melee..Ranged']) {
        expect(list(mod(['ITYPE:Thrown', 'ITYPE:$bad']), 'ITYPE_LIST'), ['THROWN'], reason: bad);
      }
    });
    test('REPLACES: comma-separated keys, the last token wins; an empty part fails the token', () {
      expect(list(mod(['REPLACES:STEEL', 'REPLACES:MWORKA,MWORKW']), 'REPLACES_LIST'), ['MWORKA', 'MWORKW']);
      for (final bad in [',A', 'A,', 'A,,B']) {
        expect(list(mod(['REPLACES:STEEL', 'REPLACES:$bad']), 'REPLACES_LIST'), ['STEEL'], reason: bad);
      }
    });
  });

  group('ARMORTYPE and CHARGES (eqmod ArmortypeToken, ChargesToken)', () {
    EqModEquipment mod(List<String> t) => load(EqModEquipment()..setName('M'), t);
    test('ARMORTYPE: each old|new added; not exactly one | (or an empty side) fails the token', () {
      final m = mod(['ARMORTYPE:Medium|Light', 'ARMORTYPE:Heavy|Medium']);
      expect(list(m, 'ARMORTYPE_CHANGES'), ['Medium|Light', 'Heavy|Medium']);
      for (final bad in ['Light', 'A|B|C', '|Light', 'Light|']) {
        expect(list(mod(['ARMORTYPE:$bad']), 'ARMORTYPE_CHANGES'), isEmpty, reason: bad);
      }
      expect(m.getSafeObject(CDOMObjectKey.getConstant<dynamic>('ARMOR_TYPE')), isNull, reason: 'an EQMOD token only');
    });
    test('CHARGES: min|max whole numbers, 0 <= min <= max, else the token fails; the last wins', () {
      String charges(List<String> t) {
        final m = mod(t);
        return '${m.getInt(IntegerKey.minCharges)}|${m.getInt(IntegerKey.maxCharges)}';
      }
      expect(charges(['CHARGES:1|50', 'CHARGES:0|10']), '0|10');
      for (final bad in ['5', '1|2|3', '-1|5', '6|5', 'x|5', '1|y', ' 1|5', '1.5|5']) {
        expect(charges(['CHARGES:1|50', 'CHARGES:$bad']), '1|50', reason: bad);
      }
    });
  });

  group('CONTAINS and PROFICIENCY (equipment ContainsToken, ProficiencyToken)', () {
    Equipment eq(List<String> t) => load(Equipment()..setName('E'), t);
    test("CONTAINS: the last token wins; Java's refused values change nothing", () {
      expect(list(eq(['CONTAINS:50|Cookies', 'CONTAINS:*15|Any=2']), 'CONTAINS_LIST'), ['*15|Any=2']);
      for (final ok in ['UNLIM', '50%30|Any=25', '2.5|Scroll=UNLIM', '0|Paper']) {
        expect(containsValid(ok), isTrue, reason: ok);
      }
      for (final bad in ['|5', '5|', '5||A', '5%5%5', '*50%5', 'x%5', '-1', 'ten', '5|A==1', '5|A=0', '5|A=x', '5|A=-2']) {
        expect(list(eq(['CONTAINS:50|Cookies', 'CONTAINS:$bad']), 'CONTAINS_LIST'), ['50|Cookies'], reason: bad);
      }
    });
    test('PROFICIENCY: one name per kind, the last of a kind wins; a bad token changes nothing', () {
      String? prof(Equipment e, String kind) => e.getSafeObject(CDOMObjectKey.getConstant<String>('${kind}_PROF'));
      final e = eq(['PROFICIENCY:WEAPON|Dagger', 'PROFICIENCY:ARMOR|Light', 'PROFICIENCY:WEAPON|Club']);
      expect([prof(e, 'WEAPON'), prof(e, 'ARMOR'), prof(e, 'SHIELD')], ['Club', 'Light', null]);
      expect(e.getString(StringKey.targetArea), 'Club', reason: "the readers' one text: the last good token");
      for (final bad in ['Dagger', 'WEAPON|A|B', 'WEAPON|', 'TOOL|Hammer', 'weapon|Club']) {
        final b = eq(['PROFICIENCY:SHIELD|Buckler', 'PROFICIENCY:$bad']);
        expect([prof(b, 'WEAPON'), prof(b, 'SHIELD'), b.getString(StringKey.targetArea)], [null, 'Buckler', 'Buckler'], reason: bad);
      }
    });
  });

  group('STARTSKILLPTS, MONSKILL, MONNONSKILLHD (pcclass tokens)', () {
    test("a STARTSKILLPTS formula is worked out for the character (was 2)", () async {
      final ds = await loadFiles({
        'FILE_CLASS': [
          'CLASS:Sum\tTYPE:Base.PC\tSTARTSKILLPTS:3+3',
          'CLASS:Six\tTYPE:Base.PC\tSTARTSKILLPTS:6',
          'CLASS:Two\tTYPE:Base.PC\tSTARTSKILLPTS:2',
        ],
      });
      int sp(String cls) => (CharacterFacadeImpl({'name': 'P', 'classLevels': <dynamic>[]})..restoreFromDataset(ds))
          .skillPointsForNewLevel(cls, 1, 1);
      expect(ds.findClass('Sum')!.getSafeObject(CDOMObjectKey.getConstant<String>('START_SKILL_PTS_FORMULA')), '3+3');
      expect(sp('Sum'), sp('Six'));
      expect(sp('Sum'), isNot(sp('Two')));
    });
    test('an empty STARTSKILLPTS fails the token (Java parseNonEmptyToken)', () {
      final c = load(PCClass()..setName('C'), ['STARTSKILLPTS:4', 'STARTSKILLPTS:']);
      expect(c.getSafeObject(CDOMObjectKey.getConstant<String>('START_SKILL_PTS_FORMULA')), '4');
    });
    test('MONSKILL and MONNONSKILLHD add stacking bonuses with their prerequisites', () async {
      final ds = await loadFiles({
        'FILE_CLASS': ['CLASS:Beast\tTYPE:Monster\tMONSKILL:2*INTSCORE\tMONNONSKILLHD:4|PRESIZEEQ:H\tMONNONSKILLHD:2'],
      });
      final b = [
        for (final x in ds.findClass('Beast')!.getSafeListFor(ListKey.getConstant<ParsedBonus>('PARSED_BONUS')))
          if (x.category.startsWith('MON')) '${x.category}|${x.formula}|${[for (final p in x.prereqs) '${p.type}:${p.raw}'].join(',')}'
      ];
      expect(b, ['MONSKILLPTS|2*INTSCORE|PRELEVELMAX:1', 'MONNONSKILLHD|4|PRESIZEEQ:H', 'MONNONSKILLHD|2|']);
    });
  });

  group('ATTACKCYCLE (AttackcycleToken)', () {
    Future<String?> cyc(List<String> toks) async {
      final ds = await loadFiles({'FILE_CLASS': ['CLASS:C\tTYPE:Base.PC${[for (final t in toks) '\t$t'].join()}']});
      return ds.findClass('C')!.getString(StringKey.attackCycle);
    }

    test('pairs per type: a later token replaces its own types only', () async {
      expect(await cyc(['ATTACKCYCLE:BAB|5|UAB|3', 'ATTACKCYCLE:UAB|4|RAB|2']), 'BAB|5|UAB|4|RAB|2');
    });
    test('a bad token fails whole and changes nothing', () async {
      for (final bad in ['BAB|5|UAB', 'GAB|5', 'bab|5', 'GRAPPLE|5', 'XAB|5', 'BAB|0', 'BAB|-1', 'BAB|x', 'BAB|2.5', 'BAB||UAB|3', '|BAB|5',
        'BAB|5|']) {
        expect(await cyc(['ATTACKCYCLE:BAB|4', 'ATTACKCYCLE:$bad']), 'BAB|4', reason: bad);
      }
      expect(await cyc(['ATTACKCYCLE:BAB|+6']), 'BAB|+6', reason: 'Integer.parseInt takes a sign');
    });
  });

  group('subclass CHOICE (subclass ChoiceToken)', () {
    List<String> ch(List<String> toks) => list(load(SubClass()..setName('S'), toks), 'CHOICE_LIST');
    test('one choice, the last good token wins', () {
      expect(ch(['CHOICE:SCHOOL|Evocation', 'CHOICE:DESCRIPTOR|Fire']), ['DESCRIPTOR|Fire']);
      expect(ch(['CHOICE:SUBSCHOOL|Summoning']), ['SUBSCHOOL|Summoning']);
    });
    test('a bad type or pipe count fails the token', () {
      for (final bad in ['school|Evocation', 'SPELL|Fireball', 'SCHOOL', 'SCHOOL|A|B', '|SCHOOL|A', 'SCHOOL|', 'SCHOOL||A']) {
        expect(ch(['CHOICE:SCHOOL|Evocation', 'CHOICE:$bad']), ['SCHOOL|Evocation'], reason: bad);
      }
    });
  });

  group('SPECIALTYKNOWN (SpecialtyknownToken)', () {
    Future<PCClass> cls(List<String> lines) async {
      final ds = await loadFiles({'FILE_CLASS': ['CLASS:C\tTYPE:Base.PC', ...lines]});
      return ds.findClass('C')!;
    }

    test('on its own level; a later token on the level replaces it', () async {
      final c = await cls(['CLASS:C\tSPECIALTYKNOWN:1,2', '2\tSPECIALTYKNOWN:1,(2,3)', '2\tSPECIALTYKNOWN:0,1,1', '4\tSPECIALTYKNOWN:2']);
      expect([for (var l = 1; l <= 5; l++) c.getSpecialtyKnownAt(l)], [null, ['0', '1', '1'], null, ['2'], null]);
      expect(c.specialtyKnownFor(3), ['0', '1', '1'], reason: 'SpellProgressionCache: the highest level set below');
      expect(c.specialtyKnownFor(1), isNull);
    });
    test('a bad token fails and keeps the level as it was', () async {
      for (final bad in ['1,-1', '-2', '1,,2', ',1', '1,']) {
        final c = await cls(['2\tSPECIALTYKNOWN:3', '2\tSPECIALTYKNOWN:$bad']);
        expect(c.getSpecialtyKnownAt(2), ['3'], reason: bad);
      }
      expect((await cls(['2\tSPECIALTYKNOWN:(1,2),max(0,-1)'])).getSpecialtyKnownAt(2), ['(1,2)', 'max(0,-1)']);
    });
    test("a specialist's \"+n\" adds the row at its class level (SpellSupportForPCClass.getSpecialtyKnownForLevel)", () async {
      final ds = await loadFiles({
        'FILE_CLASS': [
          'CLASS:Mage\tHD:4\tTYPE:Base.PC\tFACT:SpellType|Arcane\tMEMORIZE:YES',
          '1\tCAST:3,1,1\tSPECIALTYKNOWN:0,1+1',
          '2\tCAST:4,2,1',
          '3\tCAST:4,2,1\tSPECIALTYKNOWN:1',
          'SUBCLASS:Evoker\tCOST:4\tCHOICE:SCHOOL|Evocation\tKNOWNSPELLSFROMSPECIALTY:1',
        ],
      });
      List<String> casts(int levels) {
        final c = CharacterFacadeImpl({
          'name': 'E',
          'gameMode': 'FP143P4T',
          'classLevels': [for (var i = 0; i < levels; i++) {'classKey': 'Mage'}],
          'classSubClass': {'Mage': 'Evoker'},
        })..restoreFromDataset(ds);
        return [for (var l = 0; l < 3; l++) c.getCastString('Mage', l)];
      }

      expect(casts(1), ['3+1', '1+3', '1+1'], reason: 'row 0,1+1 and KNOWNSPELLSFROMSPECIALTY 1');
      expect(casts(2), ['4+1', '2+3', '1+1'], reason: 'level 2 has no row: level 1 row');
      expect(casts(3), ['4+2', '2+1', '1+1'], reason: "level 3's row");
    });
    test("above the spell stat's MAXLEVELSTAT only the SPECIALTYSPELLKNOWN bonuses count, as Java", () async {
      final ds = await loadFiles({
        'FILE_STAT': ['Intelligence\tSORTKEY:1\tABB:INT\tKEY:INT\tSTATMOD:floor(SCORE/2)-5\tDEFINE:MAXLEVELSTAT=INT|INTSCORE-10'],
        'FILE_CLASS': [
          'CLASS:Mage\tHD:4\tTYPE:Base.PC\tFACT:SpellType|Arcane\tMEMORIZE:YES\tSPELLSTAT:INT\tBONUS:SPELLCAST|CLASS=Mage;LEVEL=2|1',
          '1\tCAST:3,1,0\tSPECIALTYKNOWN:0,1,1',
          'SUBCLASS:Evoker\tCOST:4\tCHOICE:SCHOOL|Evocation\tKNOWNSPELLSFROMSPECIALTY:1',
        ],
      });
      final c = CharacterFacadeImpl({
        'name': 'E',
        'gameMode': 'FP143P4T',
        'classLevels': [{'classKey': 'Mage'}],
        'classSubClass': {'Mage': 'Evoker'},
      })..restoreFromDataset(ds);
      // Level 2 has a slot only from BONUS:SPELLCAST (above the stat's
      // limit), so its "+" is the bonuses alone: no row, no KNOWNSPELLSFROMSPECIALTY.
      expect([c.getCastString('Mage', 0), c.getCastString('Mage', 2)], ['3+1', '1+0']);
    });
  });

  group('SPELLLEVEL (SpelllevelLst)', () {
    List<String> sl(List<String> toks) {
      final a = load(Ability()..setName('A'), toks);
      return [...list(a, 'SPELLLEVEL_CLASS'), for (final d in list(a, 'SPELLLEVEL_DOMAIN')) 'DOMAIN $d', ...list(a, 'DOMAIN_SPELLS')];
    }

    test('names and spells split at commas, one entry each; PREs come off the end', () {
      // FP-165: and every entry keeps them (after a tab, SpellLevelEntry).
      const pres = '\tPRECLASS:1,Fighter=2\t!PRERACE:1,Elf';
      expect(sl(['SPELLLEVEL:CLASS|Wizard,Sorcerer=3|Bless,Haste|Cleric=0x2|Aid|PRECLASS:1,Fighter=2|!PRERACE:1,Elf']), [
        for (final e in ['Wizard|3|Bless', 'Wizard|3|Haste', 'Sorcerer|3|Bless', 'Sorcerer|3|Haste', 'Cleric|2|Aid']) '$e$pres',
      ]);
      expect(sl(['SPELLLEVEL:domain|Fire=2|Fireball,Lightning Bolt']),
          ['DOMAIN Fire|2|Fireball', 'DOMAIN Fire|2|Lightning Bolt', '2:Fireball', '2:Lightning Bolt']);
    });
    test('a bad token fails whole: nothing is added', () {
      for (final bad in [
        'CLASS|Wizard=3|Bless|Cleric=x|Aid', 'CLASS|Wizard=3|Bless|Cleric|Aid', 'CLASS|Wizard=3|Bless|Cleric=1', 'CLASS|Wizard=3',
        'SPELL|Wizard=3|Bless', 'Wizard=3|Sorcerer=3', 'CLASS|Wizard=3|Bless,', 'CLASS|Wizard,,Cleric=3|Bless', 'CLASS|=3|Bless',
        'CLASS||Wizard=3|Bless', 'CLASS|Wizard=3|Bless|', 'CLASS|Wizard=3.0|Bless', 'CLASS|Wizard=99999999999|Bless',
        'CLASS|PRECLASS:1,Fighter=2', 'CLASS|Wizard=3||Cleric=2|Aid',
      ]) {
        expect(sl(['SPELLLEVEL:$bad']), isEmpty, reason: bad);
      }
    });
    test("Integer.decode's forms", () {
      expect([for (final l in ['+3', '-1', '010', '#A', '0X1f', '0']) sl(['SPELLLEVEL:CLASS|W=$l|S']).single],
          ['W|3|S', 'W|-1|S', 'W|8|S', 'W|10|S', 'W|31|S', 'W|0|S']);
    });
  });
}
