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

// FP-170a: substitution class levels applied as Java. PCGVer2Parser reads
// `CLASSABILITIESLEVEL:C=n|SUBSTITUTIONLEVEL:<key>`;
// SubstitutionLevelSupport.applyLevelArrayModsToLevel then, when a
// SUBSTITUTIONLEVEL line of level n qualifies (its PREs),
// PlayerCharacter.setSubstitutionLevel puts the substitution class's level
// object n in place of the class's (classFacet.setClassLevel): the whole
// level is swapped. DONOTADD (Java DonotaddToken) on a level object: no hit
// die (HitPointFacet.getLevelHitDie), no skill points
// (PCClass.getSkillPointsForLevel). In memory and a temp folder only.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/tabs/skill_info_tab.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP170';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _files = <(String, String)>[
  ('FILE_ABILITY_CATEGORY', '''
ABILITYCATEGORY:FEAT\tVISIBLE:YES\tEDITABLE:YES\tEDITPOOL:YES\tCATEGORY:FEAT
'''),
  ('FILE_WEAPON_PROF', '''
Plain Sword\tTYPE:Martial
Sun Blade\tTYPE:Martial
Gate Blade\tTYPE:Martial
'''),
  ('FILE_FEAT', '''
Base Feat\tCATEGORY:FEAT
Sun Feat\tCATEGORY:FEAT
Sunlit Feat\tCATEGORY:FEAT
'''),
  ('FILE_SKILL', '''
Base Lore\tKEYSTAT:INT
Sun Lore\tKEYSTAT:INT
Sun Cross\tKEYSTAT:INT\tEXCLUSIVE:YES
'''),
  ('FILE_TEMPLATE', '''
Sunlit\tVISIBLE:YES\tABILITY:FEAT|AUTOMATIC|Sunlit Feat
Shaded\tVISIBLE:YES
'''),
  ('FILE_RACE', '''
Plain\tSIZE:M
'''),
  ('FILE_CLASS', '''
CLASS:Keeper\tHD:6\tTYPE:PC.Base\tSTARTSKILLPTS:4\tDEFINE:KeepBonus|0\tDEFINE:SunBonus|0\tBONUS:MISC|CasterGate|1|PRECLASS:1,SPELLCASTER=3
1\tAUTO:WEAPONPROF|Plain Sword\tABILITY:FEAT|AUTOMATIC|Base Feat\tSAB:Base Gift\tDEFINE:KeepVar|1\tCSKILL:Base Lore\tBONUS:VAR|KeepBonus|1\tTEMPLATE:Shaded\tSPELLLEVEL:CLASS|Mage=1|Plain Ray\tSPELLKNOWN:CLASS|Mage=2|Plain Ward
2\tSAB:Second Gift
SUBSTITUTIONCLASS:Keeper (Suns)
SUBSTITUTIONLEVEL:1\tAUTO:WEAPONPROF|Sun Blade\tABILITY:FEAT|AUTOMATIC|Sun Feat\tSAB:Sun Gift\tDEFINE:SunVar|3\tCSKILL:Sun Lore\tTEMPLATE:Sunlit\tBONUS:VAR|SunBonus|2\tBONUS:HP|ALTHP|2\tBONUS:HD|MAX|1\tUDAM:1d8\tADD:SPELLCASTER|ANY\tBONUS:CASTERLEVEL|Mage|3\tCCSKILL:Sun Cross\tFOLLOWERS:Familiar|1
SUBSTITUTIONCLASS:Keeper (Gated)
SUBSTITUTIONLEVEL:1\tAUTO:WEAPONPROF|Gate Blade\tPREVARGTEQ:KeepVar,5
SUBSTITUTIONCLASS:Keeper (Lazy)
SUBSTITUTIONLEVEL:2\tDONOTADD:HITDIE|SKILLPOINTS\tSAB:Lazy Gift
SUBSTITUTIONCLASS:Keeper (Odd)
SUBSTITUTIONLEVEL:2\tDONOTADD:HITDIE|FOO\tSAB:Odd Gift
SUBSTITUTIONCLASS:Keeper (Comma)
SUBSTITUTIONLEVEL:2\tDONOTADD:HITDIE,SKILLPOINTS
SUBSTITUTIONCLASS:Keeper (Low)
SUBSTITUTIONLEVEL:2\tDONOTADD:hitdie
SUBSTITUTIONCLASS:Keeper (Lone)
SUBSTITUTIONLEVEL:2\tDONOTADD:SKILLPOINTS
SUBSTITUTIONCLASS:Keeper (Lore)
SUBSTITUTIONLEVEL:1\tSPELLLEVEL:CLASS|Mage=1|Lore Ray\tSPELLKNOWN:CLASS|Mage=2|Lore Ward
SUBSTITUTIONCLASS:Keeper (Pipe)
SUBSTITUTIONLEVEL:2\tDONOTADD:HITDIE|
CLASS:Mage\tHD:4\tTYPE:Base.PC\tFACT:SpellType|Arcane\tSPELLSTAT:INT
1\tCAST:3,1
2\tCAST:4,2
'''),
];

void main() {
  late Directory tmp;
  late DataSet ds;
  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp170_');
    final c = Campaign()
      ..setName('FP170 Test')
      ..setKeyName('FP170 Test');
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

  PCClass keeper() => ds.classes.firstWhere((c) => c.getKeyName() == 'Keeper');

  // A Keeper of [levels] levels; [subs] maps a level to its
  // SUBSTITUTIONLEVEL key.
  CharacterFacadeImpl pc(int levels, [Map<int, String> subs = const {}, int mage = 0]) => PCGCharacterIO.read([
        'NAME:T',
        'RACE:Plain',
        'CLASS:Keeper|LEVEL:$levels',
        if (mage > 0) 'CLASS:Mage|LEVEL:$mage',
        for (var n = 1; n <= levels; n++)
          'CLASSABILITIESLEVEL:Keeper=$n${subs[n] == null ? '' : '|SUBSTITUTIONLEVEL:${subs[n]}'}|HITPOINTS:6',
        for (var n = 1; n <= mage; n++) 'CLASSABILITIESLEVEL:Mage=$n|HITPOINTS:4',
      ].join('\n'))
        ..restoreFromDataset(ds);

  Set<String> grants(CharacterFacadeImpl c) => {for (final a in c.getShownGrantedAbilities()) a.getKeyName()};

  test('the substitution classes and their levels are loaded', () {
    final suns = keeper().getSubstitutionClassKeyed('Keeper (Suns)');
    expect(suns, isNotNull);
    expect(suns!.hasOriginalClassLevel(1), isTrue);
    expect(suns.hasOriginalClassLevel(2), isFalse);
  });

  test("a chosen substitution level replaces the class's level: weapon proficiencies", () {
    final base = pc(1);
    expect(base.getWeaponProficiencies(), contains('Plain Sword'));
    expect(base.getWeaponProficiencies(), isNot(contains('Sun Blade')));
    final suns = pc(1, {1: 'Keeper (Suns)'});
    expect(suns.getWeaponProficiencies(), contains('Sun Blade'));
    expect(suns.getWeaponProficiencies(), isNot(contains('Plain Sword')), reason: 'the whole level is swapped');
    expect(suns.levelOwner(keeper(), 1).getKeyName(), 'Keeper (Suns)');
    expect(suns.levelOwner(keeper(), 2), same(keeper()));
  });

  test('abilities, SABs, DEFINEs, class skills and templates of the level come from the substitution', () {
    final base = pc(2), suns = pc(2, {1: 'Keeper (Suns)'});
    expect(grants(base), contains('Base Feat'));
    expect(grants(suns), allOf(contains('Sun Feat'), isNot(contains('Base Feat'))));
    expect(base.getSpecialAbilityTimesList(), containsAll(['Base Gift', 'Second Gift']));
    expect(suns.getSpecialAbilityTimesList(), containsAll(['Sun Gift', 'Second Gift']), reason: 'level 2 is the class\'s');
    expect(suns.getSpecialAbilityTimesList(), isNot(contains('Base Gift')));
    expect(base.getVariable('KeepVar'), 1);
    expect(suns.getVariable('SunVar'), 3);
    expect(suns.getVariable('KeepVar'), 0, reason: "level 1's DEFINE is the substitution's");
    final skills = ListKey.getConstant<String>('CLASS_SKILLS');
    expect(base.classListUpTo(keeper(), skills, 2), contains('Base Lore'));
    expect(suns.classListUpTo(keeper(), skills, 2), allOf(contains('Sun Lore'), isNot(contains('Base Lore'))));
    expect([for (final t in suns.getGrantedTemplates()) t.getKeyName()], contains('Sunlit'));
    expect([for (final t in base.getGrantedTemplates()) t.getKeyName()], allOf(contains('Shaded'), isNot(contains('Sunlit'))));
    expect([for (final t in suns.getGrantedTemplates()) t.getKeyName()], isNot(contains('Shaded')),
        reason: "level 1's template is the substitution's");
    expect(grants(suns), contains('Sunlit Feat'), reason: "the swapped level's template grants its ability");
    expect(grants(base), isNot(contains('Sunlit Feat')));
  });

  test('a level that does not qualify, an unknown key or a level the substitution lacks keeps the class level', () {
    final gated = pc(1, {1: 'Keeper (Gated)'});
    expect(gated.getWeaponProficiencies(), allOf(contains('Plain Sword'), isNot(contains('Gate Blade'))),
        reason: 'PREVARGTEQ:KeepVar,5 fails (Java levelArrayQualifies)');
    expect(pc(1, {1: 'No Such Keeper'}).getWeaponProficiencies(), contains('Plain Sword'));
    expect(pc(2, {2: 'Keeper (Suns)'}).getSpecialAbilityTimesList(), contains('Second Gift'),
        reason: 'Suns has no level 2');
  });

  test('DONOTADD on the level object: no hit die, no skill points (Java)', () {
    final lazy = pc(2, {2: 'Keeper (Lazy)'});
    expect(lazy.getSpecialAbilityTimesList(), allOf(contains('Lazy Gift'), isNot(contains('Second Gift'))));
    expect(lazy.levelHitDie(ds, keeper(), 2), 0);
    expect(lazy.levelHitDie(ds, keeper(), 1), 6);
    expect(pc(2).levelHitDie(ds, keeper(), 2), 6);
    expect(lazy.skillPointsForNewLevel('Keeper', 2, 2), 0);
    expect(pc(2).skillPointsForNewLevel('Keeper', 2, 2), greaterThan(0));
  });

  test("the level's bonuses, unarmed damage and spellcaster advancement come from its level object", () {
    final base = pc(2, {}, 1), suns = pc(2, {1: 'Keeper (Suns)'}, 1);
    expect(base.getVariable('KeepBonus'), 1);
    expect(suns.getVariable('KeepBonus'), 0);
    expect(suns.getVariable('SunBonus'), 2, reason: 'a VAR bonus of the swapped level');
    expect(base.bonusTotalForTest('HP', 'ALTHP'), 0);
    expect(suns.bonusTotalForTest('HP', 'ALTHP'), 2, reason: 'another bonus of the swapped level');
    expect(base.classHdMaxBonus(ds, keeper(), 2), 0);
    expect(suns.classHdMaxBonus(ds, keeper(), 2), 1);
    expect(base.unarmedDamageDice(adjustForPCSize: false), '1d3');
    expect(suns.unarmedDamageDice(adjustForPCSize: false), '1d8');
    expect(base.bonusTotalForTest('PCLEVEL', 'Mage'), 0);
    expect(suns.bonusTotalForTest('PCLEVEL', 'Mage'), 1, reason: 'ADD:SPELLCASTER of the swapped level');
    expect(base.getVariable('CL.SPELLCASTER'), 1);
    expect(suns.getVariable('CL.SPELLCASTER'), 4, reason: 'BONUS:CASTERLEVEL|Mage|3 of the swapped level, plus its ADD:SPELLCASTER');
    expect(base.bonusTotalForTest('MISC', 'CasterGate'), 0);
    expect(suns.bonusTotalForTest('MISC', 'CasterGate'), 1,
        reason: "PRECLASS:1,SPELLCASTER=3 in the bonus pass sees the swapped level's CASTERLEVEL bonus");
    expect(base.getMaxFollowers('Familiar'), 0);
    expect(suns.getMaxFollowers('Familiar'), 1, reason: 'FOLLOWERS of the swapped level');
  });

  test("the level's SPELLLEVEL and SPELLKNOWN come from its level object (merge trap M2)", () {
    Set<String> entries(CharacterFacadeImpl c, String key) =>
        {for (final e in c.objectSpellEntries(key)) '${e.owner}=${e.level}|${e.spell}'};
    final base = pc(1), lore = pc(1, {1: 'Keeper (Lore)'});
    expect(entries(base, 'SPELLLEVEL_CLASS'), contains('Mage=1|Plain Ray'));
    expect(entries(base, 'SPELLKNOWN_CLASS'), contains('Mage=2|Plain Ward'));
    expect(entries(base, 'SPELLLEVEL_CLASS'), isNot(contains('Mage=1|Lore Ray')));
    expect(entries(lore, 'SPELLLEVEL_CLASS'), contains('Mage=1|Lore Ray'), reason: "the swapped level's SPELLLEVEL");
    expect(entries(lore, 'SPELLKNOWN_CLASS'), contains('Mage=2|Lore Ward'), reason: "the swapped level's SPELLKNOWN");
    expect(entries(lore, 'SPELLLEVEL_CLASS'), isNot(contains('Mage=1|Plain Ray')), reason: "not the class's own level 1");
    expect(entries(lore, 'SPELLKNOWN_CLASS'), isNot(contains('Mage=2|Plain Ward')));
  });

  test("the level's class and cross-class skills: facade and skill tab", () {
    final base = pc(1), suns = pc(1, {1: 'Keeper (Suns)'});
    expect(base.isClassSkill('Base Lore'), isTrue);
    expect(suns.isClassSkill('Base Lore'), isFalse);
    expect(suns.isClassSkill('Sun Lore'), isTrue);
    expect(base.isCrossClassSkill('Sun Cross'), isFalse);
    expect(suns.isCrossClassSkill('Sun Cross'), isTrue);
    expect(SkillInfoTabState.classSkillNamesFor(suns, [keeper()], ds.skills),
        allOf(contains('Sun Lore'), isNot(contains('Base Lore'))));
  });

  test('a DONOTADD with an unknown value fails the token: hit die and skill points stay (Java DonotaddToken)', () {
    final odd = pc(2, {2: 'Keeper (Odd)'});
    expect(odd.getSpecialAbilityTimesList(), contains('Odd Gift'));
    expect(odd.levelHitDie(ds, keeper(), 2), 6);
    expect(odd.skillPointsForNewLevel('Keeper', 2, 2), pc(2).skillPointsForNewLevel('Keeper', 2, 2));
    // R1: the separator is '|' and the values are compared as written
    // (DonotaddToken.separator(), "HITDIE".equals): a comma list, a lower
    // case value and a trailing '|' each fail the whole token.
    final sp = pc(2).skillPointsForNewLevel('Keeper', 2, 2);
    for (final k in ['Keeper (Comma)', 'Keeper (Low)', 'Keeper (Pipe)']) {
      final c = pc(2, {2: k});
      expect(c.levelHitDie(ds, keeper(), 2), 6, reason: k);
      expect(c.skillPointsForNewLevel('Keeper', 2, 2), sp, reason: k);
    }
  });

  test('DONOTADD with one value: only that one (Java DonotaddToken)', () {
    final lone = pc(2, {2: 'Keeper (Lone)'});
    expect(lone.levelHitDie(ds, keeper(), 2), 6, reason: 'SKILLPOINTS alone keeps the hit die');
    expect(lone.skillPointsForNewLevel('Keeper', 2, 2), 0);
  });

  test('the SUBSTITUTIONLEVEL is written back on its level', () {
    final out = PCGCharacterIO.write(pc(2, {1: 'Keeper (Suns)'}));
    expect(out, contains('CLASSABILITIESLEVEL:Keeper=1|SUBSTITUTIONLEVEL:Keeper (Suns)|HITPOINTS:6'));
    expect(out, contains('CLASSABILITIESLEVEL:Keeper=2|HITPOINTS:6'));
  });
}
