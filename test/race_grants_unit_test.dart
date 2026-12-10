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

// FP-64 (review F1, F2, F3, N2; ac-check points 3 and 4): the race and
// grant rules on a tiny data set made from LST text in a temp folder, with
// no game mode and no real data. The same rules on the real 3.5 RSRD and
// Pathfinder data are in test/compat/race_leftovers_compat_test.dart.
//
// The data set: three stats, a Dwarf-like race (size, speed, vision, a
// racial stat change, languages, granted abilities), a Halfling-like race,
// a stat that grants an Internal `Default` chain (as the RSRD stats do),
// a subrace chosen as an Internal ability, a Wizard class, and feats whose
// BONUS:VAR carry the PRE kinds the review named. Each BONUS:VAR's variable
// is DEFINEd on its object, as Java adds a BONUS:VAR only to a defined one
// (FP-74, the pf_Rogue leadership check).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/settings_handler.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/tabs/abilities_info_tab.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/system/character_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP64U';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _files = <String, String>{
  'FILE_STAT': '''
Strength\tSORTKEY:1\tABB:STR\tKEY:STR\tSTATMOD:floor(SCORE/2)-5
Constitution\tSORTKEY:2\tABB:CON\tKEY:CON\tSTATMOD:floor(SCORE/2)-5\tABILITY:Internal|AUTOMATIC|Default
Charisma\tSORTKEY:3\tABB:CHA\tKEY:CHA\tSTATMOD:floor(SCORE/2)-5
''',
  'FILE_LANGUAGE': '''
Common\tTYPE:Spoken
Dwarven\tTYPE:Spoken
Halfling\tTYPE:Spoken
''',
  'FILE_RACE': '''
Stoutling\tSIZE:M\tMOVE:Walk,20\tVISION:Darkvision (60')\tBONUS:STAT|CON|2\tBONUS:STAT|CHA|-2\tAUTO:LANG|Common|Dwarven\tABILITY:Internal|AUTOMATIC|Stout Traits\tABILITY:Special Ability|AUTOMATIC|Stonesense\tABILITY:Special Ability|AUTOMATIC|Deep Sight|PREVARGTEQ:DeepSightOn,1\tABILITY:FEAT|AUTOMATIC|Stout Endurance
Smallfolk\tSIZE:S\tMOVE:Walk,20\tAUTO:LANG|Common|Halfling
Plainfolk\tSIZE:M\tMOVE:Walk,30\tAUTO:LANG|Common
Stillfolk\tSIZE:M\tAUTO:LANG|Common
''',
  'FILE_CLASS': '''
CLASS:Wizard\tHD:4\tTYPE:Base.PC\tSPELLTYPE:Arcane\tBONUS:VAR|WizLvl|CL	DEFINE:WizLvl|0
''',
  // No game mode is loaded, so the categories are defined here.
  'FILE_ABILITY_CATEGORY': '''
ABILITYCATEGORY:FEAT	VISIBLE:YES	EDITABLE:YES	EDITPOOL:YES	CATEGORY:FEAT
ABILITYCATEGORY:Internal	VISIBLE:NO	EDITABLE:NO	EDITPOOL:NO	CATEGORY:Internal
ABILITYCATEGORY:Special Ability	VISIBLE:NO	EDITABLE:NO	EDITPOOL:NO	CATEGORY:Special Ability
ABILITYCATEGORY:Theme	VISIBLE:YES	EDITABLE:YES	EDITPOOL:NO	CATEGORY:Theme
ABILITYCATEGORY:Pilot Benefit	VISIBLE:QUALIFY	EDITABLE:YES	EDITPOOL:NO	CATEGORY:Theme	TYPE:Pilot Benefit
''',
  'FILE_ABILITY': '''
Default\tCATEGORY:Internal\tVISIBLE:NO\tABILITY:Special Ability|AUTOMATIC|Keen Eyes\tBONUS:VAR|DefaultSeen|1	DEFINE:DefaultSeen|0\tABILITY:Special Ability|AUTOMATIC|Wing Drag|PREMOVE:1,Fly=1\tABILITY:Special Ability|AUTOMATIC|Sprinter|PREMOVE:1,Walk=40
Wing Drag\tCATEGORY:Special Ability\tBONUS:VAR|WingDrag|1\tDEFINE:WingDrag|0
Sprinter\tCATEGORY:Special Ability\tBONUS:VAR|Sprinter|1\tDEFINE:Sprinter|0
Keen Eyes\tCATEGORY:Special Ability\tBONUS:VAR|KeenEyes|1	DEFINE:KeenEyes|0
Stout Traits\tCATEGORY:Internal\tBONUS:VAR|StoutTraits|1\tDEFINE:SizeUp|0\tBONUS:VAR|NatArmor|2|PREVARGTEQ:SizeUp,1\tBONUS:VAR|TraitEcho|1|PREVARGTEQ:StoutTraits,1	DEFINE:StoutTraits|0	DEFINE:NatArmor|0	DEFINE:TraitEcho|0
Stonesense\tCATEGORY:Special Ability\tBONUS:VAR|Stonesense|1	DEFINE:Stonesense|0
Deep Sight\tCATEGORY:Special Ability\tBONUS:VAR|DeepSight|1	DEFINE:DeepSight|0
Stoutling ~ Hill\tCATEGORY:Internal\tABILITY:Special Ability|AUTOMATIC|Hill Hardiness
Hill Hardiness\tCATEGORY:Special Ability\tVISION:Low-Light|Blindsense (30')|Darkvision (30')\tBONUS:VAR|HillHardiness|1	DEFINE:HillHardiness|0
Pilot Theme\tCATEGORY:Theme\tTYPE:Theme Selection\tABILITY:Pilot Benefit|AUTOMATIC|TYPE=Pilot Benefit Lvl 1
Pilot Knowledge\tCATEGORY:Theme\tTYPE:Theme Benefit.Pilot Benefit.Pilot Benefit Lvl 1\tBONUS:VAR|PilotKnow|1	DEFINE:PilotKnow|0
Pilot Mastery\tCATEGORY:Theme\tTYPE:Theme Benefit.Pilot Benefit.Pilot Benefit Lvl 18\tBONUS:VAR|PilotMaster|1	DEFINE:PilotMaster|0
''',
  'FILE_EQUIP': '''
Test Shirt\tTYPE:Armor.Medium
Test Plate\tTYPE:Armor.Heavy
Test Buckler\tTYPE:Shield.Armor.Medium
''',
  'FILE_FEAT': '''
Stout Endurance\tCATEGORY:FEAT
Night Eyes\tCATEGORY:FEAT\tVISION:Darkvision (120')
Fleet Foot\tCATEGORY:FEAT\tBONUS:MOVEADD|TYPE.Walk|10
Wings\tCATEGORY:FEAT\tBONUS:MOVEADD|TYPE.Fly|30
Swim Pack\tCATEGORY:FEAT\tABILITY:FEAT|AUTOMATIC|TYPE=SwimPack
Swim Clone\tCATEGORY:FEAT\tTYPE:SwimPack\tMOVECLONE:Walk,Swim,/2
Swim Add\tCATEGORY:FEAT\tTYPE:SwimPack\tBONUS:MOVEADD|TYPE.Swim|1
Swim Mult\tCATEGORY:FEAT\tTYPE:SwimPack\tBONUS:MOVEMULT|TYPE.Swim|2
Swim Post\tCATEGORY:FEAT\tTYPE:SwimPack\tBONUS:POSTMOVEADD|TYPE.Swim|3
Crawl Add\tCATEGORY:FEAT\tBONUS:MOVEADD|TYPE.Crawl|5
Stride Up\tCATEGORY:FEAT\tBONUS:MOVEADD|TYPE.Walk|10|PREMOVE:1,Walk=40
Stride More\tCATEGORY:FEAT\tBONUS:MOVEADD|TYPE.Walk|10|PREMOVE:1,Walk=50
Restless\tCATEGORY:FEAT\tBONUS:MOVEADD|TYPE.Walk|10|!PREMOVE:1,Walk=40
Swift Sense\tCATEGORY:FEAT\tBONUS:VAR|SwiftSense|1|PREMOVE:1,Walk=40\tDEFINE:SwiftSense|0
Arcane Knack\tCATEGORY:FEAT\tBONUS:VAR|ArcaneKnack|1|PRECLASS:1,Wizard=1	DEFINE:ArcaneKnack|0
Wizard Focus\tCATEGORY:FEAT\tBONUS:VAR|WizFocus|1|PREVARGTEQ:WizLvl,2	DEFINE:WizFocus|0
Stout Echo\tCATEGORY:FEAT\tBONUS:VAR|StoutEcho|1|PREABILITY:1,CATEGORY=Internal,Stout Traits	DEFINE:StoutEcho|0
Stone Echo\tCATEGORY:FEAT\tBONUS:VAR|StoneEcho|1|PREABILITY:1,CATEGORY=Special Ability,Stonesense	DEFINE:StoneEcho|0
''',
};

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    // FP-105: armour slows movement only with the "Apply Load Penalty to AC
    // and Skills" rule (Java movementOfType); every game mode's rules.lst
    // turns it on (DEFAULT:Yes). FP-200: so the test's mode is registered
    // with it (Java's checkRule is false for a rule the mode lacks).
    // Its Imperial unit set as the d20 miscinfo.lst files define it (ft.).
    SystemCollections.addToGameModeList(GameMode(_mode)
      ..ruleDefaults['SYS_LDPACSK'] = true
      ..addUnitSet(const UnitSet(name: 'Imperial')));
    SettingsHandler.setRuleCheck('SYS_LDPACSK', true);
    tmp = Directory.systemTemp.createTempSync('fp64_unit_');
    final c = Campaign()
      ..setName('FP64 Unit')
      ..setKeyName('FP64 Unit');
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

  CharacterFacadeImpl make(String race,
      {List<(String, String)> chosen = const [], int wizardLevels = 0}) {
    final c = CharacterManager.createNewCharacter(null, ds) as CharacterFacadeImpl
      ..restoreFromDataset(ds);
    addTearDown(() => CharacterManager.closeCharacter(c));
    for (final (cat, key) in chosen) {
      c.addSelectedAbility(cat, key);
    }
    if (wizardLevels > 0) {
      final wiz = ds.classes.firstWhere((x) => x.getKeyName() == 'Wizard');
      c.addCharacterLevels(List<PCClass>.filled(wizardLevels, wiz));
    }
    c.setRace(ds.findRace(race)!);
    c.rebuildBonuses(ds);
    return c;
  }

  double v(CharacterFacadeImpl c, String name) =>
      ((c.toJson()['charVariables'] as Map?)?[name] as num?)?.toDouble() ?? 0;
  Set<String> keys(Iterable<Ability> l) => {for (final a in l) '${a.getCategory()}|${a.getKeyName()}'};

  test('the data set loaded', () {
    expect(ds.stats.map((s) => s.getAbb()), ['STR', 'CON', 'CHA']);
    expect(ds.findRace('Stoutling'), isNotNull);
    expect(ds.classes.map((x) => x.getKeyName()), contains('Wizard'));
  });

  // FP-115: PREMOVE in the grant walk is judged on the character's speeds,
  // as Java's PreMoveTester. Before, it passed there: every Pathfinder
  // character took Core Essentials' "Flight Maneuverability" (Fly -8).
  group('FP-115: PREMOVE in the grant walk', () {
    test('a grant gated by a speed the character lacks is not granted', () {
      final c = make('Plainfolk'); // Walk 30, no Fly
      expect(v(c, 'WingDrag'), 0);
      expect(v(c, 'Sprinter'), 0);
      expect(keys(c.bonusGrantedAbilitiesForTest), isNot(contains('Special Ability|Wing Drag')));
    });

    test('a speed from a MOVEADD grants it: Walk 30 + 10, a Fly 30 added', () {
      expect(v(make('Plainfolk', chosen: [('FEAT', 'Fleet Foot')]), 'Sprinter'), 1);
      expect(v(make('Plainfolk', chosen: [('FEAT', 'Wings')]), 'WingDrag'), 1);
    });

    test('the grants are walked again when a pass changes the speeds (one rebuild)', () {
      final c = make('Plainfolk');
      final sel = (c.toJson()['selectedAbilities'] ??= <String, dynamic>{}) as Map;
      ((sel['FEAT'] ??= <String>[]) as List).add('Wings');
      c.rebuildBonuses(ds);
      expect(c.getMovementValues()['Fly'], 30);
      expect(v(c, 'WingDrag'), 1);
    });
  });

  // FP-115 ac-check: breakages no test held.
  group('FP-115 ac-check: speeds in the bonus pass, and its repeats', () {
    test("a bonus's PREMOVE in the bonus pass is judged on the speeds", () {
      expect(v(make('Plainfolk', chosen: [('FEAT', 'Swift Sense')]), 'SwiftSense'), 0); // Walk 30
      expect(v(make('Plainfolk', chosen: [('FEAT', 'Swift Sense'), ('FEAT', 'Fleet Foot')]), 'SwiftSense'), 1);
    });

    // The feats are added, then one rebuild: make()'s own rebuilds would
    // move the chain along first.
    CharacterFacadeImpl oneRebuild(List<String> feats) {
      final c = make('Plainfolk'); // Walk 30
      final sel = (c.toJson()['selectedAbilities'] ??= <String, dynamic>{}) as Map;
      ((sel['FEAT'] ??= <String>[]) as List).addAll(feats);
      c.rebuildBonuses(ds);
      return c;
    }

    test('a chain of speed-gated MOVEADDs, in one rebuild, needs a second repeat: '
        '30 + 10, then at 40 + 10, then at 50 + 10', () {
      expect(oneRebuild(['Fleet Foot', 'Stride Up', 'Stride More']).getMovementValues()['Walk'], 60);
    });

    test('a MOVEADD that turns itself off (!PREMOVE on the speed it gives) ends: the repeats are capped',
        () {
      // 30 -> 40 (applies at 30) -> 30 (not at 40) -> 40 ... Without the
      // cap the rebuild would never end: the pass limit makes that a
      // failure, not a hang.
      CharacterFacadeImpl.passLimitForTest = 50;
      try {
        final c = oneRebuild(['Restless']);
        expect(c.repeatPasses, 3);
        expect([30, 40], contains(c.getMovementValues()['Walk']));
      } finally {
        CharacterFacadeImpl.passLimitForTest = null;
      }
    });
  });

  group('review F1: BONUS:VAR PREs judged only where the context knows them', () {
    test('review R1: a BONUS:VAR on a chosen feat, gated by PREVAR on a class-set '
        'variable applies at the level, not below it', () {
      expect(v(make('Plainfolk', chosen: [('FEAT', 'Wizard Focus')], wizardLevels: 1), 'WizLvl'), 1);
      expect(v(make('Plainfolk', chosen: [('FEAT', 'Wizard Focus')], wizardLevels: 1), 'WizFocus'), 0);
      expect(v(make('Plainfolk', chosen: [('FEAT', 'Wizard Focus')], wizardLevels: 2), 'WizFocus'), 1);
      expect(v(make('Plainfolk', chosen: [('FEAT', 'Wizard Focus')], wizardLevels: 3), 'WizFocus'), 1);
    });
    test('a level-1 Wizard keeps a PRECLASS-gated VAR', () {
      expect(v(make('Plainfolk', chosen: [('FEAT', 'Arcane Knack')], wizardLevels: 1), 'ArcaneKnack'), 1);
    });
    test('PREABILITY on an ability the race grants applies (Internal and shown)', () {
      final c = make('Stoutling', chosen: [('FEAT', 'Stout Echo'), ('FEAT', 'Stone Echo')]);
      expect(v(c, 'StoutEcho'), 1);
      expect(v(c, 'StoneEcho'), 1);
    });
    test('PREVAR on a BONUS:VAR judged against the variables (Pathfinder Base Size: '
        'no natural armour at SizeIncrease 0), to a fixed point', () {
      final c = make('Stoutling');
      expect(v(c, 'NatArmor'), 0);
      expect(v(c, 'TraitEcho'), 1, reason: 'StoutTraits is 1 from another BONUS:VAR');
    });
    test('PREABILITY still fails without the ability', () {
      final c = make('Plainfolk', chosen: [('FEAT', 'Stout Echo')]);
      expect(v(c, 'StoutEcho'), 0);
    });
  });

  group('review F2: one walk for the bonuses and every reader', () {
    test('the list the bonuses came from is the shown list', () {
      final c = make('Stoutling', chosen: [('Internal', 'Stoutling ~ Hill')]);
      expect(keys(c.bonusGrantedAbilitiesForTest), keys(c.getShownGrantedAbilities()));
      expect(keys(c.getShownGrantedAbilities()),
          containsAll(['Internal|Default', 'Special Ability|Keen Eyes', 'Internal|Stout Traits',
              'Special Ability|Stonesense', 'Special Ability|Hill Hardiness']));
    });
    test("a stat's Default chain gives its bonuses (the RSRD stats grant Default)", () {
      final c = make('Plainfolk');
      expect(v(c, 'DefaultSeen'), 1);
      expect(v(c, 'KeenEyes'), 1);
    });
    test('a grant its PREVAR hides is neither shown nor bonusing', () {
      final c = make('Stoutling');
      expect(keys(c.getShownGrantedAbilities()), isNot(contains('Special Ability|Deep Sight')));
      expect(v(c, 'DeepSight'), 0);
    });
  });

  test("ac-check 3: a chosen ability's grants give their bonuses (subrace)", () {
    final c = make('Stoutling', chosen: [('Internal', 'Stoutling ~ Hill')]);
    expect(v(c, 'HillHardiness'), 1);
    expect(make('Stoutling').getShownGrantedAbilities().map((a) => a.getKeyName()),
        isNot(contains('Hill Hardiness')));
  });

  group('FP-68 point 9: movement as Java (MovementResultFacet)', () {
    test('ac-check 2: medium and heavy armour slow movement as Java '
        'Load.calcEncumberedMove (30 → 20, 20 → 15); a shield does not', () {
      Map<String, int> wearing(String race, String item) {
        final c = make(race);
        c.toJson()['equippedSlots'] = {'body': item};
        return c.getMovementValues();
      }
      expect(wearing('Plainfolk', 'Test Shirt'), {'Walk': 20});
      expect(wearing('Plainfolk', 'Test Plate'), {'Walk': 20});
      expect(wearing('Smallfolk', 'Test Shirt'), {'Walk': 15});
      expect(wearing('Plainfolk', 'Test Buckler'), {'Walk': 30});
      expect(make('Plainfolk').getMovementValues(), {'Walk': 30});
    });
    test('ac-check 3: a character with no race has no movement (Java base movement)', () {
      final c = CharacterManager.createNewCharacter(null, ds) as CharacterFacadeImpl
        ..restoreFromDataset(ds);
      addTearDown(() => CharacterManager.closeCharacter(c));
      c.toJson()['raceSpeeds'] = {'Walk': 30};
      c.rebuildBonuses(ds);
      expect(c.getMovementValues(), isEmpty);
    });
    test('BONUS:MOVEADD is added to the race speed', () {
      expect(make('Stoutling').getMovementValues(), {'Walk': 20});
      expect(make('Stoutling', chosen: [('FEAT', 'Fleet Foot')]).getMovementValues(), {'Walk': 30});
    });
    test('MOVECLONE, MOVEADD, MOVEMULT, POSTMOVEADD (granted by TYPE=): '
        'Swim = max((30/2 + 1) * 2, that + 3) = 35', () {
      final c = make('Plainfolk', chosen: [('FEAT', 'Swim Pack')]);
      expect(c.getMovementValues(), {'Walk': 30, 'Swim': 35});
    });
    test('a BONUS:MOVEADD to a kind with no rate makes that kind; Walk first, then by name', () {
      final c = make('Plainfolk', chosen: [('FEAT', 'Crawl Add'), ('FEAT', 'Swim Pack')]);
      expect(c.getMovementValues().keys.toList(), ['Walk', 'Crawl', 'Swim']);
      expect(c.getMovementValues()['Crawl'], 5);
    });
    test('a race with no MOVE has no movement, even with a MOVEADD (Java base movement)', () {
      expect(make('Stillfolk', chosen: [('FEAT', 'Crawl Add')]).getMovementValues(), isEmpty);
    });
    test('an ABILITY:...|TYPE=x grant gives every ability of that TYPE', () {
      final c = make('Plainfolk', chosen: [('FEAT', 'Swim Pack')]);
      expect(c.getShownGrantedAbilities().map((a) => a.getKeyName()),
          containsAll(['Swim Clone', 'Swim Add', 'Swim Mult', 'Swim Post']));
    });
  });

  // FP-94 (sf_soldier DEX 20, Java 21): Starfinder's theme grants its
  // benefits with ABILITY:<child category>|AUTOMATIC|TYPE=..., the child
  // category (CATEGORY:Theme on its ABILITYCATEGORY line) taking the Theme
  // abilities of its TYPE, as Java's manufacturer for it holds them. The
  // port looked only for abilities made in a category of the child's name.
  test('an AUTOMATIC TYPE= grant through a child category finds the parent\'s abilities', () {
    final c = make('Plainfolk', chosen: [('Theme', 'Pilot Theme')]);
    expect(v(c, 'PilotKnow'), 1);
    expect(v(c, 'PilotMaster'), 0);
  });

  test('FP-68 point 10: an ability both chosen and granted is AUTOMATIC as well as NORMAL', () {
    final c = make('Stoutling', chosen: [('FEAT', 'Stout Endurance')]);
    final tok = PcgenTokenContext(c, ds);
    expect(tok.pcvar('count("ABILITIES","CATEGORY=FEAT","NATURE=AUTOMATIC","KEY=Stout Endurance")').toInt(), 1);
    expect(tok.pcvar('count("ABILITIES","CATEGORY=FEAT","NATURE=NORMAL","KEY=Stout Endurance")').toInt(), 1);
  });

  test('review N2, as Java: Internal AUTOMATIC abilities are listed, filtered by '
      "their own VISIBLE only (Java's AbilityToken, pf_goldielocks.xml)", () {
    final c = make('Stoutling');
    final tok = PcgenTokenContext(c, ds);
    List<String> rows(String what) {
      final names = <String>[];
      for (var i = 0; i < 40; i++) {
        final s = tok.pcstring('$what.$i');
        if (s.isEmpty) break;
        names.add(s);
      }
      return names;
    }
    expect(rows('ABILITYALL.ANY.ALL'), containsAll(['Stonesense', 'Keen Eyes', 'Stout Traits', 'Default']));
    expect(rows('ABILITYALL.Internal.VISIBLE'), contains('Stout Traits'));
    expect(rows('ABILITYALL.Internal.VISIBLE'), isNot(contains('Default')), reason: 'Default is VISIBLE:NO');
  });

  testWidgets('auditor 10: the Feats tab lists a FEAT the race grants as Granted '
      '(Java lists AUTOMATIC abilities with the chosen ones; racial traits are '
      'Special Ability, a category Java does not show on this tab)', (tester) async {
    final c = make('Stoutling', chosen: [('FEAT', 'Arcane Knack')]);
    loadedDataSet.value = ds;
    currentCharacter.value = c;
    addTearDown(() {
      currentCharacter.value = null;
      loadedDataSet.value = null;
    });
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: AbilitiesInfoTab())));
    await tester.pump();
    expect(find.byKey(const Key('granted_Stout Endurance')), findsOneWidget);
    expect(find.text('Selected (2)'), findsOneWidget);
    expect(find.byKey(const Key('granted_Stonesense')), findsNothing,
        reason: 'Special Ability has no tab here, as in Java');
  });

  group('ac-check 4: size, speed, vision, NOTEMP, languages', () {
    test('size and speed come from the race', () {
      final j = make('Smallfolk').toJson();
      expect(j['raceSize'], 'S');
      expect(j['raceSpeeds'], {'Walk': 20});
      expect(make('Plainfolk').toJson()['raceSpeeds'], {'Walk': 30});
    });
    test('export: MOVE, MOVEMENT and COUNT[MOVE] as Java (Walk 20 ft.)', () {
      final tok = PcgenTokenContext(make('Stoutling'), ds);
      expect(tok.pcvar('COUNT[MOVE]').toInt(), 1);
      expect(tok.pcstring('MOVE.0.NAME'), 'Walk');
      expect(tok.pcstring('MOVE.0.RATE'), '20 ft.');
      expect(tok.pcstring('MOVE.0.SQUARES'), '4');
      expect(tok.pcstring('MOVE.0'), 'Walk 20 ft.');
      expect(tok.pcstring('MOVEMENT'), 'Walk 20 ft.');
      expect(tok.pcstring('MOVE.1.NAME'), '');
    });
    test('FP-68 point 10: the longest range of one sense wins, whichever comes first', () {
      // Hill Hardiness (granted) has Darkvision (30'), the race 60.
      final hill = make('Stoutling', chosen: [('Internal', 'Stoutling ~ Hill')]);
      expect(hill.getVisionTypes(), contains("Darkvision (60')"));
      expect(hill.getVisionTypes(), isNot(contains("Darkvision (30')")));
      final night = make('Stoutling', chosen: [('Internal', 'Stoutling ~ Hill'), ('FEAT', 'Night Eyes')]);
      expect(night.getVisionTypes().where((v) => v.startsWith('Darkvision')), ["Darkvision (120')"]);
    });
    test('export: VISION and VISION.N as Java (sorted, "60 ft.")', () {
      final tok = PcgenTokenContext(make('Stoutling', chosen: [('Internal', 'Stoutling ~ Hill')]), ds);
      expect(tok.pcvar('COUNT[VISION]').toInt(), 3);
      // Sorted as Java's TreeSet<Vision>: the ability's Blindsense comes
      // after the race's Darkvision in the walk, but first here.
      expect(tok.pcstring('VISION.0'), 'Blindsense (30 ft.)');
      expect(tok.pcstring('VISION.1'), 'Darkvision (60 ft.)');
      expect(tok.pcstring('VISION.2'), 'Low-Light');
      expect(tok.pcstring('VISION'), 'Blindsense (30 ft.), Darkvision (60 ft.), Low-Light');
      expect(tok.pcstring('VISION.3'), '');
      expect(PcgenTokenContext(make('Plainfolk'), ds).pcstring('VISION'), '');
    });
    test("vision: the race's and a granted ability's", () {
      expect(make('Stoutling').getVisionTypes(), contains("Darkvision (60')"));
      expect(make('Stoutling', chosen: [('Internal', 'Stoutling ~ Hill')]).getVisionTypes(),
          containsAll(["Darkvision (60')", 'Low-Light']));
      expect(make('Plainfolk').getVisionTypes(), isEmpty);
    });
    test('NOTEMP carries the racial stat change', () {
      final c = make('Stoutling');
      final tok = PcgenTokenContext(c, ds);
      String stat(String abb, String suffix) {
        for (var i = 0; i < 8; i++) {
          if (tok.pcstring('STAT.$i.NAME') == abb) return tok.pcstring('STAT.$i$suffix');
        }
        return '?';
      }
      // Base 10 each: the race gives CON +2 and CHA -2, and no temporary
      // bonus, so NOTEMP is the total.
      expect(stat('CON', '.NOTEMP'), '12');
      expect(stat('CON', ''), '12');
      expect(stat('CHA', '.NOTEMP'), '8');
      expect(stat('STR', '.NOTEMP'), '10');
    });
    test("a new race drops the old race's languages", () {
      final c = make('Stoutling');
      expect(c.toJson()['languageKeys'], containsAll(['Common', 'Dwarven']));
      c.setRace(ds.findRace('Smallfolk')!);
      c.rebuildBonuses(ds);
      final after = c.toJson()['languageKeys'] as List;
      expect(after, isNot(contains('Dwarven')));
      expect(after, containsAll(['Common', 'Halfling']));
    });
  });
}
