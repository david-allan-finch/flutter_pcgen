// FP-197: FP-185's follow-ups, as Java 798.
//   a. The equipped items and their EQMODs give innate spells too (Java
//      FacetInitialization 173-177: active equipment, heads and EQMODs feed
//      CDOMObjectFacet, which SpellsFacet reads); a carried item does not.
//   f. A class's caster level is at least 1 (tallyCasterlevelBonuses,
//      PlayerCharacter 4067-4070), as the innate ones were.
//   g. Innate spells sort as CharacterSpell.compareTo: past the caster
//      level to the SpellInfo (book, times, time unit, fixed DC).
//   h. A .MOD keeps the object's source unless it sets SOURCEPAGE
//      (LstObjectFileLoader.performMod 563-575).
// Tiny data in a temp folder; nothing is saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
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
  late Campaign core, extra;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp197_');
    File lst(String name, List<String> lines) =>
        File(p.join(tmp.path, name))..writeAsStringSync(lines.join('\n'));
    final coreFiles = <String, File>{
      'FILE_STAT': lst('stats.lst', ['Charisma\tSORTKEY:1\tABB:CHA\tKEY:CHA\tSTATMOD:floor(SCORE/2)-5']),
      'FILE_CLASS': lst('classes.lst', [
        'CLASS:Fighter\tHD:10\tTYPE:Base.PC\tMAXLEVEL:20',
        'CLASS:Paladin\tHD:10\tTYPE:Base.PC\tFACT:SpellType|Divine\tSPELLSTAT:CHA\tBONUS:CASTERLEVEL|Paladin|CL-3',
      ]),
      'FILE_RACE': lst('races.lst', [
        'Human\tSIZE:M',
        // g: the same spell twice at the same caster level, as 35e_Jango
        // (TIMES 3 before 2 in the data) and 35e_Mallory (DC 20 before 19).
        'Gnome\tSIZE:M\tSPELLS:Innate|TIMES=3|Magic Missile\tSPELLS:Innate|TIMES=2|Magic Missile'
            '\tSPELLS:Innate|Light,20\tSPELLS:Innate|Light,19\tSPELLS:Arcane|Mage Hand\tSPELLS:Alpha|Mage Hand',
      ]),
      'FILE_SPELL': lst('spells.lst', [
        'Light\tSCHOOL:Evocation\tSOURCEPAGE:p.1',
        'Magic Missile\tSCHOOL:Evocation\tSOURCEPAGE:p.2',
        'Mage Hand\tSCHOOL:Transmutation\tSOURCEPAGE:p.3',
        'Detect Evil\tSCHOOL:Divination\tSOURCEPAGE:p.4',
      ]),
      // a: an item with SPELLS, and one whose EQMOD has SPELLS.
      'FILE_EQUIP_MOD': lst('eqmods.lst', ['Glowing\tKEY:GLOW\tTYPE:Ring\tSPELLS:Item|TIMES=1|Light']),
      'FILE_EQUIP': lst('equip.lst', [
        'Ring of Hands\tTYPE:Ring\tCOST:1\tSPELLS:Item|TIMES=ATWILL|Mage Hand',
        'Glow Ring\tTYPE:Ring\tCOST:1\tEQMOD:GLOW',
      ]),
    };
    final extraFiles = <String, File>{
      // h: as the APG's "Detect Evil.MOD CLASSES:Inquisitor=1".
      'FILE_SPELL': lst('extra_spells.lst', [
        'Detect Evil.MOD\tTYPE:Divine',
        'Light.MOD\tSOURCEPAGE:p.99',
      ]),
    };
    core = Campaign()..setName('FP197 Core');
    extra = Campaign()..setName('FP197 Extra');
    for (final (c, files) in [(core, coreFiles), (extra, extraFiles)]) {
      for (final e in files.entries) {
        c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, e.value.uri.toString()));
      }
    }
    final loader = SourceFileLoader(_QuietDelegate(), [core, extra], 'FP197Mode');
    await loader.run();
    ds = loader.getDataSetFacade() as DataSet;
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  CharacterFacadeImpl pc(String race, String cls,
          {int levels = 1, List<String> gear = const [], List<String> equipped = const []}) =>
      CharacterFacadeImpl({
        'name': 'P',
        'gameMode': 'FP197Mode',
        'raceKey': race,
        'statScores': {'CHA': 12},
        'classLevels': [for (var i = 0; i < levels; i++) {'classKey': cls}],
        'gear': [for (final g in gear) {'key': g, 'name': g, 'quantity': 1}],
        'equippedOther': [...equipped],
      })
        ..restoreFromDataset(ds)
        ..rebuildBonuses(ds);

  List<String> innate(CharacterFacadeImpl c) => [
        for (final s in c.innateSpells())
          '${s.spell.getKeyName()}|${s.book}|${s.times}|dc ${s.dcFormula}|from ${s.source is Campaign ? '' : (s.source as dynamic).getKeyName()}',
      ];

  test('a: an equipped item and its EQMOD give innate spells; carried ones do not', () {
    expect(innate(pc('Human', 'Fighter', gear: ['Ring of Hands', 'Glow Ring'], equipped: ['Ring of Hands', 'Glow Ring'])), [
      'Light|Item|1|dc null|from GLOW',
      'Mage Hand|Item|-1|dc null|from Ring of Hands',
    ]);
    expect(innate(pc('Human', 'Fighter', gear: ['Ring of Hands', 'Glow Ring'])), isEmpty, reason: 'carried, not equipped');
  });

  test('f: a class caster level below 1 is 1', () {
    expect(pc('Human', 'Paladin', levels: 2).getCasterLevel('Paladin'), 1, reason: 'CL-3 at level 2 is -1');
    expect(pc('Human', 'Paladin', levels: 5).getCasterLevel('Paladin'), 2);
    expect(pc('Human', 'Fighter').getCasterLevel('NoSuchClass'), 1, reason: 'Java floors every path');
  });

  test('g: past the caster level, by book, times and fixed DC, as CharacterSpell.compareTo', () {
    expect(innate(pc('Gnome', 'Fighter')).map((s) => s.split('|from').first), [
      'Light|Innate|1|dc 19',
      'Light|Innate|1|dc 20',
      'Mage Hand|Alpha|1|dc null',
      'Mage Hand|Arcane|1|dc null',
      'Magic Missile|Innate|2|dc null',
      'Magic Missile|Innate|3|dc null',
    ]);
  });

  test('h: a .MOD keeps the source unless it sets SOURCEPAGE', () {
    Object? campaignOf(String key) =>
        (ds.spells.firstWhere((s) => s.getKeyName() == key) as dynamic).getObject(CDOMObjectKey.sourceCampaign);
    expect(campaignOf('Detect Evil'), same(core), reason: 'the .MOD sets no SOURCEPAGE');
    expect(campaignOf('Light'), same(extra), reason: 'the .MOD sets SOURCEPAGE: its campaign, as Java');
    expect(campaignOf('Magic Missile'), same(core));
  });
}
