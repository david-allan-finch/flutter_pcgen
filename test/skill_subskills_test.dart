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

// FP-107: sub-skills and situation lines in the skill export, as Java
// (pcgen-java 798dca368e).
// - The 3.5e data has each sub-skill twice: the real "Craft (Alchemy)"
//   (VISIBLE:DISPLAY, holds the ranks) and a display skill of the same name,
//   KEY "Craft ~ Alchemy" (VISIBLE:EXPORT, CLASSES:ALL, a PREMULT), whose
//   rank and misc come from Craft (Untrained).MOD lines: BONUS:SKILLRANK
//   skillinfo("TOTALRANK", ...) and BONUS:SKILL var("SKILL.x.MISC").
// - Java exports the display skill under its name, only when it qualifies:
//   the real skill has ranks, or a misc of its own.
// - SKILLSIT lists, after each skill, its situations (SITUATION, sorted)
//   with a BONUS:SITUATION total that is not 0.
// Tiny data modelled on the public rsrd_skills.lst lines, in a temp folder.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/skill.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/level_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP107U';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

String _display(String x) =>
    'Craft ($x)\tKEY:Craft ~ $x\tKEYSTAT:INT\tUSEUNTRAINED:YES\tCLASSES:ALL\tTYPE:SkillDisplay\tVISIBLE:EXPORT'
    '\tPREMULT:1,[PREVARNEQ:var("SKILL.Craft ($x).MISC"),var("SKILL.Craft (Untrained).MISC")],'
    '[PREVARGTEQ:skillinfo("TOTALRANK","Craft ($x)"),1]';

String _mod(String x) =>
    'Craft (Untrained).MOD\tBONUS:SKILL|Craft ~ $x|var("SKILL.Craft ($x).MISC")'
    '\tBONUS:SKILLRANK|Craft ~ $x|skillinfo("TOTALRANK", "Craft ($x)")';

final _files = <String, String>{
  'FILE_STAT': '''
Strength\tSORTKEY:1\tABB:STR\tKEY:STR\tSTATMOD:floor(SCORE/2)-5
Dexterity\tSORTKEY:2\tABB:DEX\tKEY:DEX\tSTATMOD:floor(SCORE/2)-5
Constitution\tSORTKEY:3\tABB:CON\tKEY:CON\tSTATMOD:floor(SCORE/2)-5
Intelligence\tSORTKEY:4\tABB:INT\tKEY:INT\tSTATMOD:floor(SCORE/2)-5
Wisdom\tSORTKEY:5\tABB:WIS\tKEY:WIS\tSTATMOD:floor(SCORE/2)-5
Charisma\tSORTKEY:6\tABB:CHA\tKEY:CHA\tSTATMOD:floor(SCORE/2)-5
''',
  'FILE_SKILL': [
    for (final x in ['Alchemy', 'Bowmaking', 'Pottery'])
      'Craft ($x)\tKEYSTAT:INT\tUSEUNTRAINED:NO\tTYPE:Intelligence.Craft\tVISIBLE:DISPLAY',
    'Craft (Untrained)\tKEYSTAT:INT\tUSEUNTRAINED:YES\tTYPE:Intelligence.Craft\tVISIBLE:EXPORT',
    'Survival\tKEYSTAT:WIS\tUSEUNTRAINED:YES',
    for (final x in ['Alchemy', 'Bowmaking', 'Pottery']) _display(x),
    for (final x in ['Alchemy', 'Bowmaking', 'Pottery']) _mod(x),
    'Survival.MOD\tSITUATION:Underground|The Planes',
    '',
  ].join('\n'),
  'FILE_RACE': '''
Fletcher\tSIZE:M\tMOVE:Walk,30\tBONUS:SKILL|Craft (Bowmaking)|2\tBONUS:SITUATION|Survival=Underground|2
Potter\tSIZE:M\tMOVE:Walk,30\tBONUS:SKILL|Craft (Pottery)|1
''',
  'FILE_CLASS': '''
CLASS:Rogue\tHD:6\tTYPE:Base.PC\tSTARTSKILLPTS:8\tCSKILL:Survival
''',
};

const _pcg = [
  'PCGVERSION:2.0',
  'GAMEMODE:$_mode',
  'CHARACTERNAME:Sub-skill Test',
  'STAT:STR|SCORE:10',
  'STAT:DEX|SCORE:10',
  'STAT:INT|SCORE:14',
  'STAT:WIS|SCORE:10',
  'RACE:Fletcher',
  'CLASS:Rogue|LEVEL:1',
  'CLASSABILITIESLEVEL:Rogue=1|HITPOINTS:6|SKILLSGAINED:40|SKILLSREMAINING:32',
  // The real Craft (Alchemy): 4 ranks, cross-class (2 each).
  'SKILL:Craft (Alchemy)|OUTPUTORDER:1|CLASSBOUGHT:[CLASS:Rogue|RANKS:4.0|COST:2|CLASSSKILL:N]',
];

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    final gm = GameMode(_mode);
    gm.addSkillMultiplierLevel('4');
    LevelLoader.parseLine(gm, 'LEVEL:LEVEL\tMINXP:(LEVEL*LEVEL-LEVEL)*500\tCSKILLMAX:LEVEL+3\tCCSKILLMAX:(LEVEL+3)/2',
        1, Uri.parse('file:///level.lst'));
    SystemCollections.addToGameModeList(gm);
    tmp = Directory.systemTemp.createTempSync('fp107_unit_');
    final c = Campaign()
      ..setName('FP107 Unit')
      ..setKeyName('FP107 Unit');
    c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), _mode);
    var n = 0;
    for (final e in _files.entries) {
      final f = File(p.join(tmp.path, 'f${n++}.lst'))..writeAsStringSync(e.value);
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, f.uri.toString()));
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

  CharacterFacadeImpl load([List<String> extra = const []]) =>
      PCGCharacterIO.read([..._pcg, ...extra].join('\n'), dataset: ds)..restoreFromDataset(ds);
  Skill skill(String key) => ds.skills.firstWhere((s) => s.getKeyName() == key);

  List<String> sheet(CharacterFacadeImpl c, String part) {
    final t = PcgenTokenContext(c, ds);
    final n = t.pcvar('count("SKILLSIT", "VIEW=VISIBLE_EXPORT")').toInt();
    return [for (var i = 0; i < n; i++) t.pcstring(part.isEmpty ? 'SKILLSIT.$i' : 'SKILLSIT.$i.$part')];
  }

  test('the display skills are listed under their names, only those the character has', () {
    // Alchemy: ranks in the real skill. Bowmaking: a misc of its own (the
    // race's +2). Pottery: neither, so not listed. The real Craft (X) are
    // VISIBLE:DISPLAY, so not listed; no key "Craft ~ X" is printed.
    expect(sheet(load(), ''), [
      'Craft (Alchemy)',
      'Craft (Bowmaking)',
      'Craft (Untrained)',
      'Survival',
      'Survival (Underground)',
    ]);
  });

  test("a display skill's rank is the real skill's TOTALRANK, its misc the real skill's MISC", () {
    final c = load();
    expect(sheet(c, 'RANK'), ['4.0', '0.0', '0.0', '0.0', '0.0']);
    expect(sheet(c, 'MOD'), ['2', '4', '2', '0', '2']); // INT 14: +2; Bowmaking +2 more
    expect(sheet(c, 'TOTAL'), ['6', '4', '2', '0', '2']);
    expect(c.getSkillTotalRank(skill('Craft ~ Alchemy')), 4);
    // Its own ranks bought are 0: the PCG's 4 are the real skill's (by key).
    expect(c.getSkillBaseRank(skill('Craft ~ Alchemy')), 0);
    expect(c.getSkillBaseRank(skill('Craft (Alchemy)')), 4);
    expect(c.skillInfo('TOTALRANK', 'Craft (Alchemy)'), 4);
    expect(c.skillInfo('MISC', 'Craft (Bowmaking)', mustHave: false), 2);
    // The facade's total (the Skills tab) is the export's.
    expect(c.getSkillTotal(skill('Craft ~ Alchemy')), 6);
  });

  test('a bonus counts by the skill key only (the display skill does not take the real one\'s)', () {
    final c = load();
    expect(c.getSkillBonus('Craft (Bowmaking)', 'Craft (Bowmaking)'), 2);
    // The display skill's +2 is its own BONUS:SKILL (the real skill's MISC), once.
    expect(c.getSkillBonus('Craft (Bowmaking)', 'Craft ~ Bowmaking'), 2);
  });

  test('a skill with CLASSES:ALL is a class skill', () {
    final c = load();
    expect(c.isClassSkill('Craft ~ Pottery'), isTrue);
    expect(c.isClassSkill('Craft (Pottery)'), isFalse);
  });

  test('situations: only those with a bonus, after their skill, with the bonus', () {
    final c = load();
    expect(c.getSkillSituations(skill('Survival')), ['The Planes', 'Underground']);
    expect(c.getSituationBonus(skill('Survival'), 'Underground'), 2);
    final t = PcgenTokenContext(c, ds);
    expect(t.pcvar('count("SKILLSIT", "VIEW=VISIBLE_EXPORT")'), 5);
    expect(t.pcstring('SKILLSIT.4.MISC'), '2');
  });

  test('a race changed in the app: the display skill takes the new misc (the pass runs again)', () {
    // Same speed, so only the skill value used (var("SKILL.Craft
    // (Pottery).MISC"), 0 in the pass before) makes the pass run again.
    final c = load();
    c.setRace(ds.races.firstWhere((r) => r.getKeyName() == 'Potter'));
    expect(c.skillInfo('MISC', 'Craft (Pottery)', mustHave: false), 1);
    expect(c.getSkillModifier(skill('Craft ~ Pottery')), 2 + 1);
    expect(sheet(c, ''), contains('Craft (Pottery)'));
  });

  test('PREVARNEQ and PREVAR are judged', () {
    final c = load();
    // Pottery's display skill: misc 0 = Untrained's 0, and no ranks.
    expect(c.skillQualifies(skill('Craft ~ Pottery')), isFalse);
    expect(c.skillQualifies(skill('Craft ~ Bowmaking')), isTrue);
    expect(c.skillQualifies(skill('Craft ~ Alchemy')), isTrue);
  });
}
