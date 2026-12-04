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
Plainfolk\tSIZE:M\tMOVE:Walk,30\tABILITY:Special Ability|AUTOMATIC|Ray Knack\tABILITY:Special Ability|AUTOMATIC|PC Knack|PRECLASS:1,TYPE.PC=1
''',
  'FILE_CLASS': '''
CLASS:Wizard\tHD:4\tTYPE:Base.PC\tFACT:SpellType|Arcane\tSPELLSTAT:WIS\tBONUS:CASTERLEVEL|Wizard|CL\tBONUS:SAVE|BASE.Will|CL/2+2\tBONUS:SAVE|BASE.Fortitude,BASE.Reflex|CL/3
CLASS:Cleric\tHD:8\tTYPE:Base.PC\tFACT:SpellType|Divine\tSPELLSTAT:WIS\tBONUS:CASTERLEVEL|Cleric|CL\tBONUS:SAVE|BASE.Fortitude,BASE.Will|CL/2+2\tBONUS:SAVE|BASE.Reflex|CL/3
CLASS:Sorcerer\tHD:4\tTYPE:Base.PC\tFACT:SpellType|Arcane\tSPELLSTAT:WIS
CLASS:Fighter\tHD:10\tTYPE:Base.PC\tBONUS:SAVE|BASE.Fortitude|CL/2+2\tBONUS:SAVE|BASE.Reflex,BASE.Will|CL/3
''',
  'FILE_ABILITY_CATEGORY': '''
ABILITYCATEGORY:FEAT\tVISIBLE:YES\tEDITABLE:YES\tEDITPOOL:YES\tCATEGORY:FEAT
ABILITYCATEGORY:Special Ability\tVISIBLE:NO\tEDITABLE:NO\tEDITPOOL:NO\tCATEGORY:Special Ability
''',
  'FILE_ABILITY': '''
Ray Knack\tCATEGORY:Special Ability\tPRECLASS:1,SPELLCASTER=1
PC Knack\tCATEGORY:Special Ability
''',
  'FILE_FEAT': '''
Arcane Boost\tCATEGORY:FEAT\tBONUS:CASTERLEVEL|TYPE.Arcane|1
Caster Echo\tCATEGORY:FEAT\tBONUS:VAR|CasterEcho|1|PRECLASS:1,SPELLCASTER.Arcane=2\tDEFINE:CasterEcho|0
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
  });
}
