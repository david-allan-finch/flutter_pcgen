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

// FP-68: caster level, class save progression and PRECLASS as Java, on a
// tiny data set made from LST text in a temp folder (no game mode, no real
// data). The same on the 3.5 RSRD and Pathfinder data: the compat tests.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_pcgen/src/system/character_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP68U';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _files = <String, String>{
  'FILE_STAT': '''
Constitution\tSORTKEY:1\tABB:CON\tKEY:CON\tSTATMOD:floor(SCORE/2)-5
Wisdom\tSORTKEY:2\tABB:WIS\tKEY:WIS\tSTATMOD:floor(SCORE/2)-5
''',
  'FILE_RACE': '''
Plainfolk\tSIZE:M\tMOVE:Walk,30\tABILITY:Special Ability|AUTOMATIC|Ray Knack|PRECLASS:1,SPELLCASTER=1\tABILITY:Special Ability|AUTOMATIC|PC Knack|PRECLASS:1,TYPE.PC=1
''',
  'FILE_CLASS': '''
CLASS:Wizard\tHD:4\tTYPE:Base.PC\tFACT:SpellType|Arcane\tSPELLSTAT:WIS\tBONUS:CASTERLEVEL|Wizard|CL\tBONUS:SAVE|BASE.Will|CL/2+2\tBONUS:SAVE|BASE.Fortitude,BASE.Reflex|CL/3
CLASS:Cleric\tHD:8\tTYPE:Base.PC\tFACT:SpellType|Divine\tSPELLSTAT:WIS\tBONUS:CASTERLEVEL|Cleric|CL\tBONUS:SAVE|BASE.Fortitude,BASE.Will|CL/2+2\tBONUS:SAVE|BASE.Reflex|CL/3
CLASS:Sorcerer\tHD:4\tTYPE:Base.PC\tFACT:SpellType|Arcane\tSPELLSTAT:WIS
1\tCAST:5,3
CLASS:Fighter\tHD:10\tTYPE:Base.PC\tBONUS:SAVE|BASE.Fortitude|CL/2+2\tBONUS:SAVE|BASE.Reflex,BASE.Will|CL/3
CLASS:Warden\tHD:10\tTYPE:Base.PC\tFACT:SpellType|Divine\tSPELLSTAT:WIS\tBONUS:CASTERLEVEL|Warden|CL/2|PRECLASS:1,Warden=4
4\tCAST:0,1
''',
  'FILE_ABILITY_CATEGORY': '''
ABILITYCATEGORY:FEAT\tVISIBLE:YES\tEDITABLE:YES\tEDITPOOL:YES\tCATEGORY:FEAT
ABILITYCATEGORY:Special Ability\tVISIBLE:NO\tEDITABLE:NO\tEDITPOOL:NO\tCATEGORY:Special Ability
''',
  'FILE_ABILITY': '''
Ray Knack\tCATEGORY:Special Ability
PC Knack\tCATEGORY:Special Ability
''',
  'FILE_FEAT': '''
Arcane Boost\tCATEGORY:FEAT\tBONUS:CASTERLEVEL|TYPE.Arcane|1
Caster Echo\tCATEGORY:FEAT\tBONUS:VAR|CasterEcho|1|PRECLASS:1,SPELLCASTER.Arcane=2\tDEFINE:CasterEcho|0
First Circle\tCATEGORY:FEAT\tBONUS:VAR|FirstCircle|1|PRECLASS:1,SPELLCASTER=1\tDEFINE:FirstCircle|0
Third Circle\tCATEGORY:FEAT\tBONUS:VAR|ThirdCircle|1|PRECLASS:1,SPELLCASTER=3\tDEFINE:ThirdCircle|0
''',
};

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp68_unit_');
    final c = Campaign()
      ..setName('FP68 Unit')
      ..setKeyName('FP68 Unit');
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

  CharacterFacadeImpl make(Map<String, int> levels, {List<String> feats = const []}) {
    final c = CharacterManager.createNewCharacter(null, ds) as CharacterFacadeImpl
      ..restoreFromDataset(ds);
    addTearDown(() => CharacterManager.closeCharacter(c));
    for (final f in feats) {
      c.addSelectedAbility('FEAT', f);
    }
    for (final e in levels.entries) {
      final cls = ds.classes.firstWhere((x) => x.getKeyName() == e.key);
      c.addCharacterLevels(List<PCClass>.filled(e.value, cls));
    }
    c.setRace(ds.findRace('Plainfolk')!);
    c.rebuildBonuses(ds);
    return c;
  }

  double v(CharacterFacadeImpl c, String name) =>
      ((c.toJson()['charVariables'] as Map?)?[name] as num?)?.toDouble() ?? 0;

  group('point 1: caster level as Java', () {
    test('BONUS:CASTERLEVEL|Wizard|CL counts once: a Wizard 2 has CL 2', () {
      expect(make({'Wizard': 2}).getCasterLevel('Wizard'), 2);
      expect(make({'Cleric': 2}).getCasterLevel('Cleric'), 2);
    });
    test('no CASTERLEVEL bonus: the class level (Java\'s missing CASTERLEVEL rule)', () {
      expect(make({'Sorcerer': 3}).getCasterLevel('Sorcerer'), 3);
    });
    test('CL in a class bonus is the class level: a Wizard 2 / Cleric 1 has '
        'Wizard CL 2 and Cleric CL 1', () {
      final c = make({'Wizard': 2, 'Cleric': 1});
      expect([c.getCasterLevel('Wizard'), c.getCasterLevel('Cleric')], [2, 1]);
    });
    test('BONUS:CASTERLEVEL|TYPE.Arcane adds to arcane classes only', () {
      final c = make({'Wizard': 2, 'Cleric': 1}, feats: ['Arcane Boost']);
      expect(c.getCasterLevel('Wizard'), 3);
      expect(c.getCasterLevel('Cleric'), 1);
    });
  });

  test('the spell type is FACT:SpellType (was the CSKILL text), "None" without', () {
    String st(String k) => ds.classes.firstWhere((x) => x.getKeyName() == k).getSpellType();
    expect([st('Wizard'), st('Cleric'), st('Fighter')], ['Arcane', 'Divine', 'None']);
  });

  group('point 2: every save a BONUS:SAVE names', () {
    test('saveKeysOf', () {
      expect(saveKeysOf('BASE.Fortitude,BASE.Will'), ['Fortitude', 'Will']);
      expect(saveKeysOf('BASE.Fortitude,BASE.Reflex,BASE.Will'), ['Fortitude', 'Reflex', 'Will']);
      expect(saveKeysOf('Reflex'), ['Reflex']);
      expect(saveKeysOf('ALL'), isEmpty);
    });
    test('class progression: Cleric Fort and Will good, Wizard Will, Fighter Fort', () {
      PCClass cls(String k) => ds.classes.firstWhere((x) => x.getKeyName() == k);
      String prog(String k) => ['Fortitude', 'Reflex', 'Will']
          .map((s) => cls(k).isSaveGood(s) ? 'G' : 'P')
          .join();
      expect(prog('Cleric'), 'GPG');
      expect(prog('Wizard'), 'PPG');
      expect(prog('Fighter'), 'GPP');
    });
    test('save values from the bonuses (WIS and CON 10)', () {
      final c = make({'Cleric': 2});
      expect([c.getFortSave(), c.getRefSave(), c.getWillSave()], [3, 0, 3]);
    });
  });

  group('point 5: PRECLASS as Java', () {
    test('a granted ability on PRECLASS:1,SPELLCASTER=1 only for a caster', () {
      List<String> shown(CharacterFacadeImpl c) =>
          [for (final a in c.getShownGrantedAbilities()) a.getKeyName()];
      expect(shown(make({})), isNot(contains('Ray Knack')), reason: 'no levels');
      expect(shown(make({'Fighter': 3})), isNot(contains('Ray Knack')), reason: 'no spells');
      expect(shown(make({'Sorcerer': 1})), contains('Ray Knack'));
    });
    test('PRECLASS:1,TYPE.PC=1: a class of that TYPE (Pathfinder Weapon Prof ~ Auto)', () {
      List<String> shown(CharacterFacadeImpl c) =>
          [for (final a in c.getShownGrantedAbilities()) a.getKeyName()];
      expect(shown(make({})), isNot(contains('PC Knack')));
      expect(shown(make({'Fighter': 1})), contains('PC Knack'));
    });
    test('PRECLASS:1,SPELLCASTER.Arcane=2 in a BONUS:VAR gate', () {
      expect(v(make({'Wizard': 1}, feats: ['Caster Echo']), 'CasterEcho'), 0);
      expect(v(make({'Wizard': 2}, feats: ['Caster Echo']), 'CasterEcho'), 1);
      expect(v(make({'Cleric': 4}, feats: ['Caster Echo']), 'CasterEcho'), 0);
    });
    test('review F2: SPELLCASTER is the caster level, as Java isSpellCaster '
        '(a Paladin-like Warden, CASTERLEVEL CL/2 from level 4)', () {
      double first(Map<String, int> l) => v(make(l, feats: ['First Circle']), 'FirstCircle');
      double third(Map<String, int> l) => v(make(l, feats: ['Third Circle']), 'ThirdCircle');
      expect(first({'Warden': 2}), 0, reason: 'casts nothing yet: caster level 0');
      expect(first({'Warden': 4}), 1, reason: 'caster level 4/2 = 2');
      expect(third({'Warden': 4}), 0, reason: 'caster level 2, not the class level 4');
      expect(third({'Warden': 6}), 1);
      expect(third({'Wizard': 3}), 1);
      expect(first({'Sorcerer': 1}), 1, reason: 'no CASTERLEVEL bonus, casts level 0: the class level');
      expect(first({'Fighter': 5}), 0);
    });
    test('review F2: after the bonus pass too (the shown grants)', () {
      final c = make({'Warden': 4});
      expect(v(c, 'CL.SPELLCASTER'), 2);
      expect(v(c, 'CL.SPELLCASTER.DIVINE'), 2);
      expect(v(make({'Warden': 2}), 'CL.SPELLCASTER'), 0);
    });
  });

  group('review N3: prepared spells through the facade', () {
    test('prepare and unprepare mark the character changed', () {
      final c = make({'Sorcerer': 1})..setModified(false);
      c.prepareSpell(name: 'Sleep', cls: 'Sorcerer', level: 1);
      expect(c.isDirty(), isTrue);
      expect(c.getPreparedCount(cls: 'Sorcerer', level: 1), 1);
      c.setModified(false);
      c.unprepareSpell(name: 'Sleep', cls: 'Sorcerer', level: 1);
      expect(c.isDirty(), isTrue);
      expect(c.getPreparedTree(), isEmpty);
    });
    test('spells per day: the CAST row plus SPELLSTAT bonus spells (WIS 10 none; '
        'WIS 14, mod +2: one each at levels 1 and 2)', () {
      final c = make({'Sorcerer': 1});
      expect(c.getSpellsPerDay('Sorcerer'), [5, 3]);
      final wis = ds.stats.firstWhere((s) => s.getAbb() == 'WIS');
      c.setScoreBase(wis, 14);
      c.rebuildBonuses(ds);
      expect(c.getSpellsPerDay('Sorcerer'), [5, 4]);
      expect(c.getSpellsPerDay('Wizard'), isEmpty, reason: 'not taken');
    });
  });
}
