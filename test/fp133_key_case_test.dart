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
}
