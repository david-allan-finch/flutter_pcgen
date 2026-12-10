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

// FP-133: keys a PCG file names are matched without case, as Java's
// PCGVer2Parser does (the reference context's keys ignore case), and the
// character then holds the data's key: "CLASS:Monstrous humanoid" is the
// "Monstrous Humanoid" class, its levels count, and it is written back with
// the data's key. One test per PCG line type, on a data set loaded from .lst
// text. In memory and a temp folder only: nothing is saved.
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
    SystemCollections.addToGameModeList(GameMode('FP133Mode'));
    AbilityCategory('FEAT');
    tmp = Directory.systemTemp.createTempSync('fp133_case_');
    File write(String name, List<String> lines) =>
        File(p.join(tmp.path, name))..writeAsStringSync(lines.join('\n'));
    final files = {
      'FILE_CLASS': write('classes.lst', [
        'CLASS:Monstrous Humanoid\tHD:8\tTYPE:Monster\tBONUS:COMBAT|BASEAB|CL|TYPE=Base.REPLACE',
        'CLASS:Wizard\tHD:4\tTYPE:Base.PC',
      ]),
      'FILE_RACE': write('races.lst', ['Half-Orc\tSIZE:M\tBONUS:COMBAT|BASEAB|COUNT[EQTYPE.WEAPON]']),
      'FILE_TEMPLATE': write('templates.lst', ['Half-Dragon', 'Half-Dragon (Red)']),
      'FILE_DEITY': write('deities.lst', ['Storm Lord\tDOMAINS:Air']),
      'FILE_DOMAIN': write('domains.lst', ['Air']),
      'FILE_SKILL': write('skills.lst', ['Climb\tKEYSTAT:STR', 'Speak Language\tKEYSTAT:INT']),
      'FILE_EQUIP': write('equip.lst', ['Longsword\tTYPE:Weapon.Melee.Martial\tCOST:15\tWT:4']),
      'FILE_ABILITY': write('abilities.lst', ['Power Attack\tCATEGORY:FEAT\tTYPE:General']),
    };
    final c = Campaign()..setName('FP133 Test');
    for (final e in files.entries) {
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, e.value.uri.toString()));
    }
    final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP133Mode');
    await loader.run();
    ds = loader.getDataSetFacade() as DataSet;
  });
  tearDownAll(() => tmp.deleteSync(recursive: true));

  CharacterFacadeImpl character(List<String> lines) => PCGCharacterIO.read([
        'PCGVERSION:2.0',
        'CHARACTERNAME:FP133',
        'GAMEMODE:FP133Mode',
        ...lines,
      ].join('\n'), dataset: ds)
        ..restoreFromDataset(ds)
        ..rebuildBonuses(ds);

  List<String> written(CharacterFacadeImpl c, String tag) =>
      [for (final l in PCGCharacterIO.write(c).split('\n')) if (l.startsWith('$tag:')) l.trim()];

  test('CLASS: the levels of a class named in another case count (35e_JimDop), and it is written with the data key', () {
    final c = character([
      'RACE:Half-Orc',
      'CLASS:Monstrous humanoid|LEVEL:4',
      for (var i = 1; i <= 4; i++) 'CLASSABILITIESLEVEL:Monstrous humanoid=$i|HITPOINTS:8',
      'FAVOREDCLASS:monstrous HUMANOID',
    ]);
    expect(c.getBABInt(), 4);
    expect(written(c, 'CLASS').single, startsWith('CLASS:Monstrous Humanoid|'));
    expect(written(c, 'CLASSABILITIESLEVEL').first, startsWith('CLASSABILITIESLEVEL:Monstrous Humanoid=1'));
    expect(written(c, 'FAVOREDCLASS').single, 'FAVOREDCLASS:Monstrous Humanoid');
  });

  test('RACE, TEMPLATESAPPLIED, DEITY and DOMAIN: the data key', () {
    final c = character([
      'RACE:half-orc',
      'TEMPLATESAPPLIED:[NAME:half-dragon]',
      'CLASS:Wizard|LEVEL:1',
      'CLASSABILITIESLEVEL:Wizard=1|HITPOINTS:4',
      'DEITY:storm lord',
      'DOMAIN:AIR|SOURCE:[TYPE:PCClass|NAME:Wizard|LEVEL:1]',
    ]);
    expect(written(c, 'RACE').single, startsWith('RACE:Half-Orc'));
    expect(written(c, 'TEMPLATESAPPLIED').single, contains('Half-Dragon'));
    expect(written(c, 'DEITY').single, startsWith('DEITY:Storm Lord'));
    expect(written(c, 'DOMAIN').single, startsWith('DOMAIN:Air'));
  });

  test('SKILL: ranks of a skill named in another case are the skill\'s', () {
    final c = character([
      'RACE:Half-Orc',
      'CLASS:Wizard|LEVEL:1',
      'CLASSABILITIESLEVEL:Wizard=1|HITPOINTS:4',
      'SKILL:climb|OUTPUTORDER:0|CLASSBOUGHT:[CLASS:wizard|RANKS:2.0|COST:2|CLASSSKILL:N]',
    ]);
    expect(c.getSkillRanks('Climb'), 2);
    expect(written(c, 'SKILL').single, startsWith('SKILL:Climb|'));
  });

  test('ABILITY: an ability keyed in another case is the data\'s', () {
    final c = character([
      'RACE:Half-Orc',
      'CLASS:Wizard|LEVEL:1',
      'CLASSABILITIESLEVEL:Wizard=1|HITPOINTS:4',
      'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:power attack|TYPE:General',
    ]);
    expect(written(c, 'ABILITY').where((l) => l.contains('KEY:Power Attack')), hasLength(1));
  });

  // FP-133 R1 F1: what is kept beside a mis-cased key (the template's
  // CHOSENTEMPLATE, an ability's nature, saved bonus and repeat, the
  // domain's source, the skill's choices) is saved with it: the save is
  // the file with only the keys' case changed.
  test('a save keeps what goes with a mis-cased key: only the case changes', () {
    const read = [
      'TEMPLATESAPPLIED:[NAME:half-dragon|CHOSENTEMPLATE:[NAME:Half-Dragon (Red)]]',
      'ABILITY:FEAT|TYPE:VIRTUAL|CATEGORY:FEAT|KEY:power attack|TYPE:General|SAVE:BONUS&pipe;COMBAT&pipe;TOHIT&pipe;1',
      'DOMAIN:air|SOURCE:[TYPE:PCClass|NAME:wizard|LEVEL:1]',
      'SKILL:speak language|OUTPUTORDER:0|ASSOCIATEDDATA:Draconic|CLASSBOUGHT:[CLASS:wizard|RANKS:1.0|COST:2|CLASSSKILL:N]',
    ];
    final c = character([
      'RACE:Half-Orc',
      'CLASS:Wizard|LEVEL:1',
      'CLASSABILITIESLEVEL:Wizard=1|HITPOINTS:4',
      ...read,
    ]);
    final out = PCGCharacterIO.write(c).split('\n').map((l) => l.trim()).toList();
    expect(out, contains('TEMPLATESAPPLIED:[NAME:Half-Dragon|CHOSENTEMPLATE:[NAME:Half-Dragon (Red)]]'));
    expect(out.where((l) => l.startsWith('ABILITY:') && l.contains('KEY:Power Attack')).single,
        allOf(contains('|TYPE:VIRTUAL|'), contains('SAVE:BONUS&pipe;COMBAT&pipe;TOHIT&pipe;1')));
    expect(out.where((l) => l.startsWith('DOMAIN:')).single, 'DOMAIN:Air|SOURCE:[TYPE:PCClass|NAME:wizard|LEVEL:1]');
    // The skill's choices (not written back by the port; that is older) on the sheet.
    final t = PcgenTokenContext(c, c.dataSet);
    expect([for (var i = 0; i < 4; i++) t.pcstring('SKILL.$i.NAME')], contains('Speak Language(Draconic)'));
    expect(out.where((l) => l.startsWith('SKILL:')).single, startsWith('SKILL:Speak Language|'));
  });

  // Java's parseEquipmentLine: getEquipmentNamed (equalsIgnoreCase), then
  // the reference context; the port's dsKey lookup ignores case as well.
  test('EQUIPNAME: an item named in another case is the data item', () {
    final c = character([
      'RACE:Half-Orc',
      'CLASS:Wizard|LEVEL:1',
      'CLASSABILITIESLEVEL:Wizard=1|HITPOINTS:4',
      'EQUIPNAME:LONGSWORD|OUTPUTORDER:1|COST:15|WT:4.0|QUANTITY:1.0',
      'EQUIPSET:Default Set|ID:0.1',
      'EQUIPSET:Carried|ID:0.1.1|VALUE:LONGSWORD|QUANTITY:1.0',
      'CALCEQUIPSET:0.1',
    ]);
    // The item's types come from the data item, found without case.
    final t = PcgenTokenContext(c, c.dataSet);
    expect(t.pcstring('EQ.0.TYPE'), 'WEAPON.MELEE.MARTIAL');
  });

  // FP-133 ac-check: what the restore puts in the data's case besides the
  // written lines, one test each (each fails when its part is undone).
  // Java holds the data's PCClass object for each of these: CLASS
  // (PCGVer2Parser.parseClassLine, silentlyGetConstructedCDOMObject), and
  // through thePC.getClassKeyed (equalsIgnoreCase) the spells' class
  // (parseSpellLine), the domain's source (getDomainSource) and the class a
  // skill was bought with (parseSkillLine).
  const wizard = [
    'RACE:Half-Orc',
    'CLASS:wizard|SUBCLASS:Evoker|PROHIBITED:Necromancy|LEVEL:1|SKILLPOOL:3',
    'CLASSABILITIESLEVEL:wizard=1|HITPOINTS:4',
  ];
  List<Map> levels(CharacterFacadeImpl c) => [for (final l in c.toJson()['classLevels'] as List) l as Map];

  test('CLASS: the class name kept beside a mis-cased class key is the data key', () {
    final c = character(wizard);
    expect(levels(c).single['classKey'], 'Wizard');
    expect(levels(c).single['className'], 'Wizard');
  });

  test('CLASS: the per-class maps (subclass, prohibited, skill pool, spell part) move to the data key', () {
    final d = character(wizard).toJson();
    for (final f in ['classSubClass', 'classProhibited', 'classSkillPool', 'classSpellPart']) {
      expect((d[f] as Map).keys, ['Wizard'], reason: f);
    }
    expect((d['classSubClass'] as Map)['Wizard'], 'Evoker');
  });

  test("SPELLNAME: a spell's class is the data key", () {
    final c = character([
      ...wizard,
      'SPELLNAME:Magic Missile|TIMES:1|CLASS:wizard|BOOK:Known Spells|SPELLLEVEL:1|SOURCE:[TYPE:CLASS|NAME:wizard]',
    ]);
    expect([for (final s in c.toJson()['knownSpells'] as List) (s as Map)['class']], ['Wizard']);
  });

  test("DOMAIN: the domain's source class is the data key", () {
    final c = character([...wizard, 'DOMAIN:Air|SOURCE:[TYPE:PCClass|NAME:wizard|LEVEL:1]']);
    expect((c.toJson()['domainSources'] as Map)['Air'], 'Wizard');
  });

  test('SKILL: the class a skill was bought with is the data key', () {
    final c = character([...wizard, 'SKILL:Climb|OUTPUTORDER:0|CLASSBOUGHT:[CLASS:wizard|RANKS:2.0|COST:2|CLASSSKILL:N]']);
    expect((c.toJson()['skillClassBought'] as Map)['Climb'], 'Wizard');
  });

  test('a mis-cased key does not overwrite what its data key already holds', () {
    final c = character([
      ...wizard,
      'SKILL:Climb|OUTPUTORDER:0|CLASSBOUGHT:[CLASS:Wizard|RANKS:3.0|COST:1|CLASSSKILL:Y]',
      'SKILL:climb|OUTPUTORDER:1|CLASSBOUGHT:[CLASS:Wizard|RANKS:1.0|COST:2|CLASSSKILL:N]',
      'DOMAIN:Air|SOURCE:[TYPE:PCClass|NAME:Wizard|LEVEL:1]',
      'DOMAIN:air|SOURCE:[TYPE:PCClass|NAME:Cleric|LEVEL:2]',
    ]);
    final d = c.toJson();
    expect((d['skillRanks'] as Map)['Climb'], 3.0, reason: 'the in-place re-key of a map');
    expect((d['domainSources'] as Map)['Air'], 'Wizard', reason: 'move()');
    expect((d['domainLineRest'] as Map)['Air'], contains('LEVEL:1'), reason: 'move()');
  });
}
