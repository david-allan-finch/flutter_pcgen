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
      'FILE_RACE': write('races.lst', ['Half-Orc\tSIZE:M']),
      'FILE_TEMPLATE': write('templates.lst', ['Half-Dragon']),
      'FILE_DEITY': write('deities.lst', ['Storm Lord\tDOMAINS:Air']),
      'FILE_DOMAIN': write('domains.lst', ['Air']),
      'FILE_SKILL': write('skills.lst', ['Climb\tKEYSTAT:STR']),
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
}
