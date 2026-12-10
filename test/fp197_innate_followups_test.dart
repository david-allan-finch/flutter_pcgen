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

// FP-197: FP-185's follow-ups, as Java 798.
//   a. The equipped items and their EQMODs give innate spells too (Java
//      FacetInitialization 173-177: active equipment, heads and EQMODs feed
//      CDOMObjectFacet, which SpellsFacet reads); a carried item does not.
//   f. A class's caster level is at least 1 (tallyCasterlevelBonuses,
//      PlayerCharacter 4067-4070), as the innate ones were.
//   g. Innate spells sort as CharacterSpell.compareTo: past the caster
//      level to the SpellInfo (book, times, time unit, fixed DC).
//   h. R1: as Java, every line (a .MOD's, a .COPY's) sets the campaign
//      (GenericLoader.parseLine 78-89); the source text is the object's
//      own, from its file's SOURCE header (addStatefulInformation), the
//      campaign's only when it has none (SourceFormat 172-230); a .MOD
//      that sets SOURCEPAGE also takes the MOD's campaign's SOURCE_SHORT,
//      LONG, DATE and WEB (LstObjectFileLoader.performMod 563-575). So the
//      APG's Detect Evil.MOD leaves the Core Rulebook's text (pf_Paladin).
//      (LstObjectFileLoader.performMod 563-575).
// Tiny data in a temp folder; nothing is saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/source_format.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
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
            '\tSPELLS:Innate|Light,20\tSPELLS:Innate|Light,19\tSPELLS:Arcane|Mage Hand\tSPELLS:Alpha|Mage Hand'
            '\tSPELLS:Innate|Cure Moderate Wounds|Cure light Wounds',
      ]),
      'FILE_SPELL': lst('spells.lst', [
        'SOURCELONG:Core Book\tSOURCESHORT:CB\tSOURCEWEB:http://core.example\tSOURCEDATE:2009-08',
        'Light\tSCHOOL:Evocation\tSOURCEPAGE:p.1',
        'Magic Missile\tSCHOOL:Evocation\tSOURCEPAGE:p.2',
        'Mage Hand\tSCHOOL:Transmutation\tSOURCEPAGE:p.3',
        'Detect Evil\tSCHOOL:Divination\tSOURCEPAGE:p.4',
        'Cure light Wounds\tSCHOOL:Conjuration',
        'Cure Moderate Wounds\tSCHOOL:Conjuration',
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
        'Bare Spell.MOD\tTYPE:Divine',
        'Light.COPY=Lamp\tTYPE:Copied',
        'Bare Spell.COPY=Bare Copy\tTYPE:Copied',
      ]),
    };
    core = Campaign()..setName('FP197 Core');
    extra = Campaign()..setName('FP197 Extra');
    for (final (c, s, l, w, pub) in [(core, 'CC', 'Core Campaign', 'http://cc', 'Core Pub'), (extra, 'EX', 'Extra Campaign', 'http://ex', 'Extra Pub')]) {
      c
        ..putString(StringKey.sourceShort, s)
        ..putString(StringKey.sourceLong, l)
        ..putString(StringKey.sourceWeb, w)
        ..putString(StringKey.pubNameLong, pub);
    }
    extra.putObject(CDOMObjectKey.sourceDate, DateTime(2011, 3));
    // A spell file with no SOURCE header (Java falls back to the campaign).
    core.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_SPELL'),
        CampaignSourceEntry(core, lst('bare_spells.lst', ['Bare Spell\tSCHOOL:Divination\tSOURCEPAGE:p.5']).uri.toString()));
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
      // R1 N2: the keys ignoring case, as PObject.compareTo ("light" < "Moderate").
      'Cure light Wounds|Innate|1|dc null',
      'Cure Moderate Wounds|Innate|1|dc null',
      'Light|Innate|1|dc 19',
      'Light|Innate|1|dc 20',
      'Mage Hand|Alpha|1|dc null',
      'Mage Hand|Arcane|1|dc null',
      'Magic Missile|Innate|2|dc null',
      'Magic Missile|Innate|3|dc null',
    ]);
  });

  group('h (R1): the source as Java', () {
    dynamic spell(String key) => ds.spells.firstWhere((s) => s.getKeyName() == key);
    Object? campaignOf(String key) => spell(key).getObject(CDOMObjectKey.sourceCampaign);
    String short(String key) => SourceFormat.formatShort(spell(key), 20);
    String long(String key) => SourceFormat.getFormattedString(spell(key), SourceFormat.long_, false);

    test("a .MOD sets the campaign; the text stays its file's header (Detect Evil stays CR)", () {
      expect(campaignOf('Detect Evil'), same(extra), reason: 'every line sets it, as Java');
      expect([short('Detect Evil'), spell('Detect Evil').getString(StringKey.sourceLong)], ['CB', 'Core Book']);
      expect(spell('Detect Evil').getObject(CDOMObjectKey.sourceDate), DateTime(2009, 8));
      expect([short('Magic Missile'), campaignOf('Magic Missile')], ['CB', same(core)]);
    });

    test("a header-less file's object modded from another campaign shows the MOD's campaign", () {
      expect(campaignOf('Bare Spell'), same(extra));
      expect(short('Bare Spell'), 'EX');
      expect(long('Bare Spell'), 'Extra Pub - Extra Campaign', reason: "the publisher too: the MOD's campaign");
    });

    test("a SOURCEPAGE .MOD takes the MOD's campaign's text and date", () {
      final s = spell('Light');
      expect(campaignOf('Light'), same(extra));
      expect([short('Light'), s.getString(StringKey.sourceLong), s.getString(StringKey.sourceWeb), s.getString(StringKey.sourcePage)],
          ['EX', 'Extra Campaign', 'http://ex', 'p.99']);
      expect(s.getObject(CDOMObjectKey.sourceDate), DateTime(2011, 3), reason: "the MOD's campaign's date, not the header's");
    });

    test("a .COPY takes the copy file's campaign, and keeps the base's header text", () {
      expect([campaignOf('Lamp'), short('Lamp')], [same(extra), 'CB'], reason: "cloned from Light's header (made before Light.MOD ran)");
      expect([campaignOf('Bare Copy'), short('Bare Copy')], [same(extra), 'EX'], reason: 'no header: the campaign');
    });
  });
}
