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

// FP-185: innate spells (spell-like abilities) as Java's SPELLS token
// (SpellsLst), SpellsFacet and ActiveSpellsFacet: every SPELLS on the race,
// a template, a domain, an ability or a class level the character has gives
// a race-owned spell at level 0 in the token's book, when its PREs pass.
// The export shows the race as spell class 0 (getSpellClassList), with the
// token's TIMES, TIMEUNIT, caster level and DC. Tiny data in a temp folder;
// nothing is saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/analysis/spell_like_ability.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  group('SpellsToken.parse, as Java SpellsLst', () {
    test('book, settings, spells with a DC, PREs', () {
      final t = SpellsToken.parse('Innate|TIMES=ATWILL|TIMEUNIT=Week|CASTERLEVEL=max(TL,1)|Light|Bless,11+CHA|PRECLASS:1,Wizard=1')!;
      expect(t.book, 'Innate');
      expect(t.times, 'ATWILL');
      expect(t.timeUnit, 'Week');
      expect(t.casterLevel, 'max(TL,1)');
      expect([for (final s in t.spells) '${s.name}/${s.dc}'], ['Light/null', 'Bless/11+CHA']);
      expect(t.prereqs, ['PRECLASS:1,Wizard=1']);
    });

    test('defaults: TIMES 1, no TIMEUNIT, no CASTERLEVEL', () {
      final t = SpellsToken.parse('Innate|Light')!;
      expect((t.times, t.timeUnit, t.casterLevel), ('1', null, null));
    });

    test('a | inside brackets does not split', () {
      final t = SpellsToken.parse('Innate|CASTERLEVEL=max(var("A|B"),1)|Light')!;
      expect(t.casterLevel, 'max(var("A|B"),1)');
      expect(t.spells.single.name, 'Light');
    });

    test('Java fails the token', () {
      for (final bad in [
        '', '.CLEARALL', 'Innate', '|Light', 'Innate|TIMES=1',
        'Innate|TIMES=1|TIMES=2|Light', 'Innate|TIMEUNIT=|Light', 'Innate|CASTERLEVEL=1|CASTERLEVEL=2|Light',
        'Innate|,Light', 'Innate|Light,', 'Innate|Light,,11', 'Innate|Light||Bless',
        'Innate|Light|PRECLASS:1,Wizard=1|Bless',
      ]) {
        expect(SpellsToken.parse(bad), isNull, reason: bad);
      }
    });
  });

  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp185_');
    File lst(String name, List<String> lines) =>
        File(p.join(tmp.path, name))..writeAsStringSync(lines.join('\n'));
    final files = <String, File>{
      'FILE_STAT': lst('stats.lst', ['Charisma\tSORTKEY:1\tABB:CHA\tKEY:CHA\tSTATMOD:floor(SCORE/2)-5']),
      'FILE_ABILITY_CATEGORY': lst('cats.lst', ['ABILITYCATEGORY:FEAT\tCATEGORY:FEAT\tPLURAL:Feats']),
      'FILE_CLASS': lst('classes.lst', [
        'CLASS:Fighter\tHD:10\tTYPE:Base.PC\tMAXLEVEL:20',
        '2\tSPELLS:Class|TIMES=ATWILL|TIMEUNIT=Week|CASTERLEVEL=3|Mage Hand',
        'CLASS:Wizard\tHD:4\tTYPE:Base.PC\tMAXLEVEL:20',
      ]),
      'FILE_RACE': lst('races.lst', [
        'Gnome\tSIZE:M\tBONUS:STAT|CHA|4'
            '\tBONUS:CASTERLEVEL|RACE.Gnome|1\tBONUS:CASTERLEVEL|Gnome|5\tBONUS:CASTERLEVEL|CLASS.Gnome|5'
            '\tBONUS:CASTERLEVEL|SCHOOL.Illusion|2\tBONUS:DC|DESCRIPTOR.Sonic|1'
            '\tSPELLS:Innate|TIMES=1|Dancing Lights,10+CHA|Ghost Sound'
            '\tSPELLS:Innate|TIMES=2|CASTERLEVEL=4|Light|PRECLASS:1,Wizard=1'
            '\tSPELLS:Innate|TIMES=1|TIMES=2|Mage Hand',
        'Human\tSIZE:M',
      ]),
      'FILE_ABILITY': lst('abilities.lst', ['Bright Eyes\tCATEGORY:FEAT\tSPELLS:Eyes|TIMES=3|CASTERLEVEL=5|Light,14\tSPELLS:Eyes|Mage Hand']),
      'FILE_SPELL': lst('spells.lst', [
        'Dancing Lights\tSCHOOL:Evocation\tDESCRIPTOR:Light\tSAVEINFO:None',
        'Ghost Sound\tSCHOOL:Illusion\tSUBSCHOOL:Figment\tDESCRIPTOR:Sonic|Mind-Affecting\tSAVEINFO:Will disbelief',
        'Light\tSCHOOL:Evocation\tDESCRIPTOR:Light\tSAVEINFO:None',
        'Mage Hand\tSCHOOL:Transmutation\tSAVEINFO:None',
      ]),
    };
    final c = Campaign()..setName('FP185 Test');
    for (final e in files.entries) {
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, e.value.uri.toString()));
    }
    final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP185Mode');
    await loader.run();
    ds = loader.getDataSetFacade() as DataSet;
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  CharacterFacadeImpl pc(String race, String cls, {int levels = 1, List<String> feats = const []}) => CharacterFacadeImpl({
        'name': 'P',
        'gameMode': 'FP185Mode',
        'raceKey': race,
        'statScores': {'CHA': 12},
        'classLevels': [for (var i = 0; i < levels; i++) {'classKey': cls}],
        'selectedAbilities': {'FEAT': [...feats]},
      })
        ..restoreFromDataset(ds)
        ..rebuildBonuses(ds);

  List<String> innate(CharacterFacadeImpl c) => [
        for (final s in c.innateSpells())
          '${s.spell.getKeyName()}|${s.book}|${s.times}/${s.timeUnit}|cl ${c.innateCasterLevel(s)}|dc ${c.innateDC(s)}',
      ];

  test("the race's spells, a failing PRE left out, a token Java fails ignored", () {
    // Dancing Lights: DC 10+CHA with CHA 16 (12 + the race's 4) = 13; CL
    // from the bonus to RACE.Gnome (1; FP-185 R1: the bonuses to "Gnome"
    // and "CLASS.Gnome" do not count for the race). Ghost Sound: 10 +
    // DESCRIPTOR.Sonic 1; CL 1 + SCHOOL.Illusion 2. Light needs a wizard.
    expect(innate(pc('Gnome', 'Fighter')), [
      'Dancing Lights|Innate|1/Day|cl 1|dc 13',
      'Ghost Sound|Innate|1/Day|cl 3|dc 11',
    ]);
  });

  test('a PRE that passes; TIMES and the fixed caster level', () {
    expect(innate(pc('Gnome', 'Wizard')), [
      'Dancing Lights|Innate|1/Day|cl 1|dc 13',
      'Ghost Sound|Innate|1/Day|cl 3|dc 11',
      'Light|Innate|2/Day|cl 4|dc 10',
    ]);
  });

  test('an ability and a class level give them too; ATWILL is -1; sorted by spell', () {
    // FP-185 R1: Mage Hand has no CASTERLEVEL and the human no bonus: CL 1,
    // Java's floor (tallyCasterlevelBonuses), as 35e_Jango's TEST-67 spells.
    expect(innate(pc('Human', 'Fighter', feats: ['Bright Eyes'])),
        ['Light|Eyes|3/Day|cl 5|dc 14', 'Mage Hand|Eyes|1/Day|cl 1|dc 10']);
    expect(innate(pc('Human', 'Fighter')), isEmpty);
    expect(innate(pc('Human', 'Fighter', levels: 2)), ['Mage Hand|Class|-1/Week|cl 3|dc 10']);
  });

  group('the export', () {
    String tok(CharacterFacadeImpl c, String t) => PcgenTokenContext(c, c.dataSet).pcstring(t);

    test('the race is spell class 0 with its books; COUNT[SPELLRACE]', () {
      final c = pc('Gnome', 'Fighter', feats: ['Bright Eyes']);
      expect(tok(c, 'COUNT[SPELLRACE]'), '1');
      // FP-185 R1 (review F1): Java prints SPELLLISTCLASS only for a PCClass.
      expect(tok(c, 'SPELLLISTCLASS.0'), '');
      expect(tok(c, 'SPELLBOOKNAME.1'), 'Innate');
      expect(tok(c, 'SPELLBOOKNAME.2'), 'Eyes');
      expect(tok(c, 'SPELLMEM.0.1.0.0.NAME'), 'Dancing Lights');
      expect(tok(c, 'SPELLMEM.0.1.0.1.NAME'), 'Ghost Sound');
      expect(tok(c, 'SPELLMEM.0.1.0.1.CASTERLEVEL'), '3');
      expect(tok(c, 'SPELLMEM.0.1.0.1.DC'), '11');
      expect(tok(c, 'SPELLMEM.0.1.0.1.TIMES'), '1');
      expect(tok(c, 'SPELLMEM.0.1.0.1.TIMEUNIT'), 'Day');
      expect(tok(c, 'SPELLMEM.0.2.0.0.NAME'), 'Light');
      expect(tok(c, 'SPELLMEM.0.2.0.0.DC'), '', reason: 'SAVEINFO None: no DC');
      expect(tok(c, 'SPELLMEM.0.1.1.0.NAME'), '', reason: 'innate spells are level 0 only');
      expect(tok(c, 'COUNT[SPELLRACE]'), '1');
      expect(tok(pc('Human', 'Fighter'), 'COUNT[SPELLRACE]'), '0');
    });

    test('SCHOOL, SUBSCHOOL and DESCRIPTOR lists are joined with ", " (getListAsString)', () {
      final c = pc('Gnome', 'Fighter');
      expect(tok(c, 'SPELLMEM.0.1.0.1.DESCRIPTOR'), 'Sonic, Mind-Affecting');
      expect(tok(c, 'SPELLMEM.0.1.0.1.FULLSCHOOL'), 'Illusion (Figment) [Sonic, Mind-Affecting]');
    });

    test('COUNT[SPELLSINBOOK...] as Java: class.book[.level], the text from after "SPELLSINBOOK" plus one', () {
      final c = pc('Gnome', 'Fighter', feats: ['Bright Eyes']);
      expect(tok(c, 'COUNT[SPELLSINBOOK.0.1.0]'), '2');
      expect(tok(c, 'COUNT[SPELLSINBOOK.0.1]'), '2', reason: 'no level: every level');
      expect(tok(c, 'COUNT[SPELLSINBOOK.0.2.0]'), '2');
      expect(tok(c, 'COUNT[SPELLSINBOOK.0.9.0]'), '0', reason: 'no such book');
      // base.xml.ftl's COUNT[SPELLSINBOOK0.1.0] reads ".1.0": class 1, book 0.
      expect(tok(c, 'COUNT[SPELLSINBOOK0.1.0]'), '0');
    });
  });
}
