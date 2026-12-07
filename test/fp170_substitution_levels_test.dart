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
'''),
  ('FILE_TEMPLATE', '''
Sunlit\tVISIBLE:YES
'''),
  ('FILE_RACE', '''
Plain\tSIZE:M
'''),
  ('FILE_CLASS', '''
CLASS:Keeper\tHD:6\tTYPE:PC.Base\tSTARTSKILLPTS:4
1\tAUTO:WEAPONPROF|Plain Sword\tABILITY:FEAT|AUTOMATIC|Base Feat\tSAB:Base Gift\tDEFINE:KeepVar|1\tCSKILL:Base Lore
2\tSAB:Second Gift
SUBSTITUTIONCLASS:Keeper (Suns)
SUBSTITUTIONLEVEL:1\tAUTO:WEAPONPROF|Sun Blade\tABILITY:FEAT|AUTOMATIC|Sun Feat\tSAB:Sun Gift\tDEFINE:SunVar|3\tCSKILL:Sun Lore\tTEMPLATE:Sunlit
SUBSTITUTIONCLASS:Keeper (Gated)
SUBSTITUTIONLEVEL:1\tAUTO:WEAPONPROF|Gate Blade\tPREVARGTEQ:KeepVar,5
SUBSTITUTIONCLASS:Keeper (Lazy)
SUBSTITUTIONLEVEL:2\tDONOTADD:HITDIE,SKILLPOINTS\tSAB:Lazy Gift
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
  CharacterFacadeImpl pc(int levels, [Map<int, String> subs = const {}]) => PCGCharacterIO.read([
        'NAME:T',
        'RACE:Plain',
        'CLASS:Keeper|LEVEL:$levels',
        for (var n = 1; n <= levels; n++)
          'CLASSABILITIESLEVEL:Keeper=$n${subs[n] == null ? '' : '|SUBSTITUTIONLEVEL:${subs[n]}'}|HITPOINTS:6',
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
    expect([for (final t in base.getGrantedTemplates()) t.getKeyName()], isNot(contains('Sunlit')));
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

  test('the SUBSTITUTIONLEVEL is written back on its level', () {
    final out = PCGCharacterIO.write(pc(2, {1: 'Keeper (Suns)'}));
    expect(out, contains('CLASSABILITIESLEVEL:Keeper=1|SUBSTITUTIONLEVEL:Keeper (Suns)|HITPOINTS:6'));
    expect(out, contains('CLASSABILITIESLEVEL:Keeper=2|HITPOINTS:6'));
  });
}
