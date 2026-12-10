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

// FP-105 step 4: a character takes its current size line's bonuses, as
// Java, where the size (getSizeAdjustment) is one of the character's objects:
// AC, attack and grapple, LOADMULT for four legs (PRELEGSGTEQ:4), and the
// STR, DEX and CON of a size change. The lines are the data's (Modern's
// modernbasics__sizes.lst, Pathfinder's ce__sizes.lst), in non-3.5e d20 game
// modes. Before, a 3.5e table in the code gave AC and attack in every game
// mode and grapple in "35e" and "3e" only; LOADMULT and the stats were not
// counted, and LEGS was not read.
// Tiny data in a temp folder; nothing is saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/settings_handler.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/load_info_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _modern = 'Modern';
const _pf = 'FP105PF'; // Pathfinder-like: no TOHIT.GRAPPLE on the size lines

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _load = ['SIZEMULT:S|0.75', 'SIZEMULT:L|2', 'LOAD:10|100', 'LOADMULT:4'];

const _common = <String, String>{
  'FILE_STAT': '''
Strength\tSORTKEY:1\tABB:STR\tKEY:STR\tSTATMOD:floor(SCORE/2)-5\tDEFINE:LOADSCORE|0\tBONUS:VAR|LOADSCORE|STRSCORE
Dexterity\tSORTKEY:2\tABB:DEX\tKEY:DEX\tSTATMOD:floor(SCORE/2)-5
Constitution\tSORTKEY:3\tABB:CON\tKEY:CON\tSTATMOD:floor(SCORE/2)-5
''',
  'FILE_RACE': '''
Human\tSIZE:M\tMOVE:Walk,30
Halfling\tSIZE:S\tMOVE:Walk,20
Ogre\tSIZE:L\tMOVE:Walk,40
Pony\tSIZE:L\tMOVE:Walk,40\tLEGS:4
''',
  'FILE_TEMPLATE': '''
Four Legged\tLEGS:4
Grown\tBONUS:SIZEMOD|NUMBER|1
Grown Twice\tBONUS:SIZEMOD|NUMBER|2
Big Only\tBONUS:STAT|DEX|2|PRESIZEEQ:L
Fast Only\tBONUS:STAT|CON|2|PREMOVE:1,Walk=40
''',
  'FILE_CLASS': '''
CLASS:Fighter\tHD:10\tTYPE:Base.PC
CLASS:Brute\tHD:12\tTYPE:Base.PC\tBONUS:STAT|DEX|2|PRESIZEEQ:L\tBONUS:STAT|CON|2|PREMOVE:1,Walk=40
''',
};

// Modern's size lines (modernbasics__sizes.lst), Small to Large.
const _modernSizes = '''
Small\tABB:S\tDISPLAYNAME:Small
S.MOD\tBONUS:COMBAT|AC|1|TYPE=Size\tBONUS:COMBAT|TOHIT|1|TYPE=SIZE\tBONUS:COMBAT|TOHIT.GRAPPLE|-5|TYPE=Size
S.MOD\tBONUS:ITEMWEIGHT|TYPE=Goods|0.25
S.MOD\tBONUS:LOADMULT|TYPE=SIZE|0.25|PRELEGSGTEQ:4
Medium\tABB:M\tDISPLAYNAME:Medium\tISDEFAULTSIZE:Y
M.MOD\tBONUS:LOADMULT|TYPE=SIZE|0.5|PRELEGSGTEQ:4
M.MOD\tBONUS:STAT|STR|2|PREBASESIZELT:Tiny\tBONUS:STAT|STR|4|PREBASESIZELT:Small\tBONUS:STAT|STR|4|PREBASESIZELT:Medium
M.MOD\tBONUS:STAT|DEX|-2|PREBASESIZEEQ:Fine\tBONUS:STAT|DEX|-2|PREBASESIZELT:Tiny\tBONUS:STAT|DEX|-2|PREBASESIZELT:Small\tBONUS:STAT|DEX|-2|PREBASESIZELT:Medium
M.MOD\tBONUS:STAT|CON|2|PREBASESIZELT:Medium
Large\tABB:L\tDISPLAYNAME:Large
L.MOD\tBONUS:COMBAT|AC|-1|TYPE=Size\tBONUS:COMBAT|TOHIT|-1|TYPE=SIZE\tBONUS:COMBAT|TOHIT.GRAPPLE|5|TYPE=Size
L.MOD\tBONUS:LOADMULT|TYPE=SIZE|1|PRELEGSGTEQ:4
L.MOD\tBONUS:COMBAT|AC|2|PREBASESIZELTEQ:Medium|TYPE=NaturalArmor.STACK
L.MOD\tBONUS:STAT|STR|2|PREBASESIZELT:Tiny\tBONUS:STAT|STR|4|PREBASESIZELT:Small\tBONUS:STAT|STR|4|PREBASESIZELT:Medium\tBONUS:STAT|STR|8|PREBASESIZELT:Large
L.MOD\tBONUS:STAT|DEX|-2|PREBASESIZEEQ:Fine\tBONUS:STAT|DEX|-2|PREBASESIZELT:Tiny\tBONUS:STAT|DEX|-2|PREBASESIZELT:Small\tBONUS:STAT|DEX|-2|PREBASESIZELT:Medium\tBONUS:STAT|DEX|-2|PREBASESIZELT:Large
L.MOD\tBONUS:STAT|CON|2|PREBASESIZELT:Medium\tBONUS:STAT|CON|4|PREBASESIZELT:Large
''';

// Pathfinder's (ce__sizes.lst): CMB in place of grapple.
const _pfSizes = '''
Small\tABB:S\tDISPLAYNAME:Small
S.MOD\tBONUS:COMBAT|AC|1|TYPE=Size\tBONUS:COMBAT|TOHIT|1|TYPE=SIZE
S.MOD\tBONUS:LOADMULT|TYPE=Size|0.25|PRELEGSGTEQ:4
Medium\tABB:M\tDISPLAYNAME:Medium\tISDEFAULTSIZE:Y
Large\tABB:L\tDISPLAYNAME:Large
L.MOD\tBONUS:COMBAT|AC|-1|TYPE=Size\tBONUS:COMBAT|TOHIT|-1|TYPE=SIZE
L.MOD\tBONUS:LOADMULT|TYPE=Size|1|PRELEGSGTEQ:4
''';

GameMode _gameMode(String name) {
  final l = LoadInfoLoader();
  for (final line in _load) {
    l.parseLine(null, line, Uri.parse('file:///load.lst'));
  }
  return GameMode(name)..loadInfo = l.info;
}

void main() {
  late Directory tmp;
  late DataSet modern, pf;

  Future<DataSet> loadSet(String mode, String sizes) async {
    final c = Campaign()
      ..setName('FP105 $mode')
      ..setKeyName('FP105 $mode');
    c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), mode);
    var n = 0;
    for (final e in {..._common, 'FILE_SIZE': sizes}.entries) {
      final f = File(p.join(tmp.path, '$mode${n++}.lst'))..writeAsStringSync(e.value);
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, f.uri.toString()));
    }
    final l = SourceFileLoader(_QuietDelegate(), [c], mode);
    await l.run();
    return l.getDataSetFacade() as DataSet;
  }

  setUpAll(() async {
    SettingsHandler.setRuleCheck('SYS_LDPACSK', true);
    SystemCollections.addToGameModeList(_gameMode(_modern));
    SystemCollections.addToGameModeList(_gameMode(_pf));
    tmp = Directory.systemTemp.createTempSync('fp105_size_');
    modern = await loadSet(_modern, _modernSizes);
    pf = await loadSet(_pf, _pfSizes);
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  CharacterFacadeImpl make(DataSet ds, String mode, String race,
      {List<String> templates = const [], String cls = 'Fighter'}) {
    final c = PCGCharacterIO.read([
      'PCGVERSION:2.0',
      'GAMEMODE:$mode',
      'CHARACTERNAME:Size Lines',
      'STAT:STR|SCORE:10',
      'STAT:DEX|SCORE:10',
      'STAT:CON|SCORE:10',
      'RACE:$race',
      'CLASS:$cls|LEVEL:1',
      'CLASSABILITIESLEVEL:$cls=1|HITPOINTS:10',
      for (final t in templates) 'TEMPLATESAPPLIED:[NAME:$t]',
    ].join('\n'), dataset: ds)
      ..restoreFromDataset(ds);
    return c..rebuildBonuses(ds);
  }

  String tok(CharacterFacadeImpl c, DataSet ds, String t) => PcgenTokenContext(c, ds).pcstring(t);

  test("Modern: a Small character's AC, attack and grapple from Modern's size line (grapple -5)", () {
    final c = make(modern, _modern, 'Halfling');
    expect(c.getSizeACModifier(), 1);
    expect(c.getSizeGrappleModifier(), -5);
    expect(tok(c, modern, 'ATTACK.MELEE.SIZE'), '+1');
    expect(tok(c, modern, 'ATTACK.GRAPPLE.SIZE'), '-4');
    final large = make(modern, _modern, 'Ogre');
    expect(large.getSizeACModifier(), -1);
    expect(tok(large, modern, 'ATTACK.GRAPPLE.SIZE'), '+4');
    expect(make(modern, _modern, 'Human').getSizeACModifier(), 0);
    // A size the data has no line for (Huge here) has no size bonus; the
    // old table gave Huge -2 whatever the data said.
    final huge = make(modern, _modern, 'Human', templates: ['Grown Twice']);
    expect(huge.getRaceSize(), 'H');
    expect([huge.getSizeACModifier(), huge.getSizeGrappleModifier()], [0, 0]);
  });

  test("Pathfinder-like: the size line has no grapple, so none (AC and attack as the line)", () {
    final c = make(pf, _pf, 'Halfling');
    expect(c.getSizeACModifier(), 1);
    expect(c.getSizeGrappleModifier(), 0);
    expect(tok(c, pf, 'ATTACK.GRAPPLE.SIZE'), '+1');
  });

  test('LEGS: the race\'s, 2 when it does not say, a template\'s in its place', () {
    expect(make(modern, _modern, 'Human').getLegs(), 2);
    expect(make(modern, _modern, 'Pony').getLegs(), 4);
    expect(make(modern, _modern, 'Human', templates: ['Four Legged']).getLegs(), 4);
  });

  test("capacity: four legs take the size line's LOADMULT (PRELEGSGTEQ:4), two do not", () {
    // STR 10: 100 lbs. times SIZEMULT (+ LOADMULT TYPE=SIZE for four legs).
    expect(make(modern, _modern, 'Human').getMaxLoad(), 100);
    expect(make(modern, _modern, 'Ogre').getMaxLoad(), 200);
    expect(make(modern, _modern, 'Pony').getMaxLoad(), 300);
    expect(make(modern, _modern, 'Human', templates: ['Four Legged']).getMaxLoad(), 150);
    expect(make(pf, _pf, 'Pony').getMaxLoad(), 300, reason: "Pathfinder's TYPE=Size");
  });

  test('a size change (Medium to Large) takes the size line\'s STR +8, DEX -2, CON +4 and natural armour +2', () {
    final c = make(modern, _modern, 'Human', templates: ['Grown']);
    expect(c.getRaceSize(), 'L');
    expect(c.getStatMiscBonus('STR'), 8);
    expect(c.getStatMiscBonus('DEX'), -2);
    expect(c.getStatMiscBonus('CON'), 4);
    expect(c.getSizeACModifier(), -1);
    // Born Large: no change, no stat bonuses.
    final ogre = make(modern, _modern, 'Ogre');
    expect([ogre.getStatMiscBonus('STR'), ogre.getStatMiscBonus('DEX'), ogre.getStatMiscBonus('CON')], [0, 0, 0]);
  });
  test("FP-105 ac-check: the size line's ITEM* bonuses size an item, not the character", () {
    // Modern's S.MOD has BONUS:ITEMWEIGHT|TYPE=Goods|0.25; Java's Equipment
    // reads it for an item's weight. The character's own total stays 0.
    final c = make(modern, _modern, 'Halfling');
    expect(c.bonusTotalForTest('ITEMWEIGHT', 'TYPE=GOODS'), 0);
    expect(c.getSizeACModifier(), 1, reason: 'the line itself is read');
  });

  test('FP-105 ac-check: PRESIZE in the bonus pass sees the real size, not Medium', () {
    expect(make(modern, _modern, 'Ogre', templates: ['Big Only']).getStatMiscBonus('DEX'), 2);
    expect(make(modern, _modern, 'Human', templates: ['Big Only']).getStatMiscBonus('DEX'), 0);
  });

  test("FP-105 ac-check: the bonus pass's PREs see the speeds (PREMOVE)", () {
    expect(make(modern, _modern, 'Ogre', templates: ['Fast Only']).getStatMiscBonus('CON'), 2);
    expect(make(modern, _modern, 'Human', templates: ['Fast Only']).getStatMiscBonus('CON'), 0,
        reason: 'Walk 30; with no speeds PREMOVE passes');
  });

  test("FP-105 ac-check: a class line's bonus PREs see the real size and the speeds", () {
    final ogre = make(modern, _modern, 'Ogre', cls: 'Brute');
    expect([ogre.getStatMiscBonus('DEX'), ogre.getStatMiscBonus('CON')], [2, 2]);
    final human = make(modern, _modern, 'Human', cls: 'Brute');
    expect([human.getStatMiscBonus('DEX'), human.getStatMiscBonus('CON')], [0, 0]);
  });

  test("FP-105 ac-check: a Large character's size AC (-1) is counted once", () {
    final ogre = make(modern, _modern, 'Ogre');
    final human = make(modern, _modern, 'Human');
    expect(ogre.getSizeACModifier(), -1);
    expect(ogre.getAC() - human.getAC(), -1);
  });
}
