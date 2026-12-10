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

// FP-65 step D2: grants as Java's ConditionallyGrantedAbilityFacet and
// calcActiveBonuses.
// - Every PRE kind on a grant is judged, against the character as the last
//   round left it: class levels, stat totals, templates, deity, variables.
//   Before, the grant context knew abilities, race, alignment, skill ranks,
//   size and age set only, and every other kind (PRECLASS, PRESTAT,
//   PRETEMPLATE, PREDEITY, PREVAR...) passed (FP-21's list).
// - Grants and bonuses are worked out again, round by round, until the
//   granted list is stable: a grant gated on a variable that another grant
//   sets comes in on the next round. At most 31 rounds, as Java; a negated
//   PRE that flips each round stops there.
// A tiny data set made from LST text in a temp folder; nothing is saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/system/character_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP65D2';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _files = <String, String>{
  'FILE_STAT': '''
Strength\tSORTKEY:1\tABB:STR\tKEY:STR\tSTATMOD:floor(SCORE/2)-5
''',
  'FILE_ABILITY_CATEGORY': '''
ABILITYCATEGORY:Special Ability\tVISIBLE:YES\tEDITABLE:YES\tEDITPOOL:NO\tCATEGORY:Special Ability
''',
  'FILE_ABILITY': '''
Drilled\tCATEGORY:Special Ability
Mighty\tCATEGORY:Special Ability
Marked\tCATEGORY:Special Ability
Devout\tCATEGORY:Special Ability
Seer\tCATEGORY:Special Ability\tDEFINE:SightRange|0\tBONUS:VAR|SightRange|2
Far Sight\tCATEGORY:Special Ability\tBONUS:VAR|SightRange|3
Flicker\tCATEGORY:Special Ability\tDEFINE:FlickerOn|0\tBONUS:VAR|FlickerOn|1
Night Sight\tCATEGORY:Special Ability
Far Night\tCATEGORY:Special Ability
Any Night\tCATEGORY:Special Ability
Climber\tCATEGORY:Special Ability
Typed\tCATEGORY:Special Ability
Mistyped\tCATEGORY:Special Ability
''',
  'FILE_CLASS': '''
CLASS:Fighter\tHD:10\tTYPE:Base.PC\tCSKILL:Climb
''',
  'FILE_SKILL': '''
Climb\tKEYSTAT:STR
''',
  'FILE_TEMPLATE': '''
Marked Blood\tVISIBLE:YES
Flickering\tVISIBLE:YES\tABILITY:Special Ability|AUTOMATIC|Flicker|!PREVARGTEQ:FlickerOn,1
''',
  'FILE_DEITY': '''
Sun God\tALIGN:LG
''',
  'FILE_RACE': '''
Nightfolk\tSIZE:M\tMOVE:Walk,30\tTYPE:Humanoid\tVISION:Darkvision (60')\tABILITY:Special Ability|AUTOMATIC|Night Sight|PREVISION:1,Darkvision=60\tABILITY:Special Ability|AUTOMATIC|Far Night|PREVISION:1,Darkvision=90\tABILITY:Special Ability|AUTOMATIC|Any Night|PREVISION:1,Darkvision=ANY\tABILITY:Special Ability|AUTOMATIC|Climber|PRECSKILL:1,Climb\tABILITY:Special Ability|AUTOMATIC|Typed|PRETYPE:1,Humanoid\tABILITY:Special Ability|AUTOMATIC|Mistyped|PRETYPE:1,Undead
Plainfolk\tSIZE:M\tMOVE:Walk,30\tABILITY:Special Ability|AUTOMATIC|Drilled|PRECLASS:1,Fighter=1\tABILITY:Special Ability|AUTOMATIC|Mighty|PRESTAT:1,STR=16\tABILITY:Special Ability|AUTOMATIC|Marked|PRETEMPLATE:1,Marked Blood\tABILITY:Special Ability|AUTOMATIC|Devout|PREDEITY:1,Sun God\tABILITY:Special Ability|AUTOMATIC|Seer\tABILITY:Special Ability|AUTOMATIC|Far Sight|PREVARGTEQ:SightRange,2
''',
};

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp65d2_');
    final c = Campaign()
      ..setName('FP65D2')
      ..setKeyName('FP65D2');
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

  CharacterFacadeImpl make(
      {int fighter = 0, int str = 10, List<String> templates = const [], bool deity = false, String race = 'Plainfolk'}) {
    final c = CharacterManager.createNewCharacter(null, ds) as CharacterFacadeImpl
      ..restoreFromDataset(ds);
    addTearDown(() => CharacterManager.closeCharacter(c));
    if (fighter > 0) {
      c.addCharacterLevels(List<PCClass>.filled(fighter, ds.classes.firstWhere((x) => x.getKeyName() == 'Fighter')));
    }
    c.setRace(ds.findRace(race)!);
    c.setScoreBase(ds.stats.first, str);
    for (final t in templates) {
      c.applyTemplateKey(t);
    }
    if (deity) c.setDeity(ds.deities.first);
    c.rebuildBonuses(ds);
    return c;
  }

  List<String> granted(CharacterFacadeImpl c) => [for (final a in c.getShownGrantedAbilities()) a.getKeyName()];

  test('PRECLASS on a grant is judged on the class levels (it passed for anyone)', () {
    expect(granted(make()), isNot(contains('Drilled')));
    expect(granted(make(fighter: 1)), contains('Drilled'));
  });

  test('PRESTAT on a grant is judged on the stat total (it passed for anyone)', () {
    expect(granted(make(str: 15)), isNot(contains('Mighty')));
    expect(granted(make(str: 16)), contains('Mighty'));
  });

  test('PRETEMPLATE and PREDEITY on a grant are judged (they passed for anyone)', () {
    final plain = granted(make());
    expect(plain, isNot(contains('Marked')));
    expect(plain, isNot(contains('Devout')));
    expect(granted(make(templates: ['Marked Blood'])), contains('Marked'));
    expect(granted(make(deity: true)), contains('Devout'));
  });

  test('a grant gated on a variable another grant sets comes in on the next round', () {
    final c = make();
    expect(granted(c), containsAll(['Seer', 'Far Sight']));
    expect(c.getVariable('SightRange'), 5, reason: "Seer's 2, then Far Sight's 3");
    expect(c.bonusGrantedAbilitiesForTest.map((a) => a.getKeyName()), contains('Far Sight'),
        reason: 'the bonuses come from the list the readers see');
  });

  test("a negated PRE that flips each round stops at Java's cap", () {
    final c = make(templates: ['Flickering']);
    expect(c.grantRounds, CharacterFacadeImpl.maxGrantRounds);
    expect(make().grantRounds, lessThan(CharacterFacadeImpl.maxGrantRounds));
  });

  // Review F1: kinds the full context gave empty lists for, so they always
  // failed once D2 judged them.
  test('PREVISION on a grant is judged on the vision and its range, as Java', () {
    final g = granted(make(race: 'Nightfolk'));
    expect(g, containsAll(['Night Sight', 'Any Night']));
    expect(g, isNot(contains('Far Night')), reason: 'Darkvision 60 < 90');
    expect(granted(make()), isNot(contains('Any Night')));
  });

  test('PRECSKILL and PRETYPE on a grant are judged', () {
    expect(granted(make(race: 'Nightfolk')), isNot(contains('Climber')), reason: 'no class: no class skill');
    final f = granted(make(race: 'Nightfolk', fighter: 1));
    expect(f, contains('Climber'), reason: "Climb is a Fighter's class skill");
    expect(f, contains('Typed'));
    expect(f, isNot(contains('Mistyped')));
  });
}
