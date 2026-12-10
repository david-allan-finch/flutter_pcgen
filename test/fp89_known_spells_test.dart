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

// FP-89: the spells a class knows from its whole list, as Java's
// PlayerCharacter.calculateKnownSpellsForClassLevel, on a small data set
// loaded from .lst text:
// - KNOWNSPELLS is a list of filters (LEVEL=n, a spell, TYPE=x), each
//   token adding to it;
// - only levels the class has slots for, up to the highest it casts;
// - PROHIBITSPELL (ALIGNMENT.x with PREALIGN) takes spells off;
// - a class without KNOWNSPELLS knows nothing automatically;
// - the spell's DOMAINS token puts it on a domain list, and a domain from
//   the class adds its spells as their own entries.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/spell/spell.dart';
import 'package:flutter_pcgen/src/core/spell/spell_lists.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/io/freemarker/ftl_engine.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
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
    tmp = Directory.systemTemp.createTempSync('fp89_known_');
    final classes = File(p.join(tmp.path, 'classes.lst'))
      ..writeAsStringSync([
        'CLASS:Priest\tHD:8\tTYPE:Base.PC\tFACT:SpellType|Divine\tMEMORIZE:YES'
            '\tKNOWNSPELLS:LEVEL=0|LEVEL=1\tKNOWNSPELLS:LEVEL=2'
            '\tPROHIBITSPELL:ALIGNMENT.Evil|PREALIGN:LG,NG,CG'
            '\tPROHIBITSPELL:ALIGNMENT.Good|PREALIGN:LE,NE,CE',
        '1\tCAST:3,1\tBONUS:DOMAIN|NUMBER|2',
        '2\tCAST:4,2,1',
        'CLASS:Knight\tHD:10\tTYPE:Base.PC\tFACT:SpellType|Divine\tMEMORIZE:YES',
        '1\tCAST:0,1',
        'CLASS:Mage\tHD:4\tTYPE:Base.PC\tFACT:SpellType|Arcane\tMEMORIZE:YES\tKNOWNSPELLS:LEVEL=0',
        '1\tCAST:3,1',
        'SUBCLASS:Evoker\tCOST:4\tCHOICE:SCHOOL|Evocation\tKNOWNSPELLSFROMSPECIALTY:1',
        'CLASS:Bard\tHD:6\tTYPE:Base.PC\tFACT:SpellType|Arcane\tMEMORIZE:NO',
        '1\tCAST:2\tKNOWN:4',
        'CLASS:Oracle\tHD:8\tTYPE:Base.PC\tFACT:SpellType|Divine\tMEMORIZE:YES',
        '1\tCAST:3,2',
      ].join('\n'));
    final spells = File(p.join(tmp.path, 'spells.lst'))
      ..writeAsStringSync([
        'Light\tCLASSES:Priest,Mage,Bard=0\tSCHOOL:Evocation',
        'Bless\tCLASSES:Priest=1',
        'Desecrate\tCLASSES:Priest=1\tDESCRIPTOR:Evil',
        'Holy Smite\tCLASSES:Priest=1\tDESCRIPTOR:Good',
        'Magic Missile\tCLASSES:Mage=1',
        'Ray (Greater)\tOUTPUTNAME:Ray, Greater\tCLASSES:Mage=0\tSCHOOL:Illusion',
        'Aid\tCLASSES:Priest=2',
        'Blessed Rite\tCLASSES:Priest=1[PREDEITY:1,Nobody]',
        'Lawful Rite\tCLASSES:Priest=1[PREALIGN:LG]',
        'Sunbeam\tCLASSES:Priest=1\tDOMAINS:Sun=1',
        'Heat Metal\tDOMAINS:Sun=1|Fire=2',
        'Glow\tCLASSES:Mage=1\tRANGE:Close\tCOMPS:V|S\tCOMPS:M\tCASTTIME:1 standard action'
            '\tDURATION:(CASTERLEVEL*10) minutes (D)\tSPELLRES:Yes (harmless)'
            '\tTARGETAREA:(CASTERLEVEL) objects\tDESC:Lights (CASTERLEVEL*2) torches (see text).',
        'Glow.MOD\tRANGE:.CLEAR|Touch',
        'Flare\tCLASSES:Mage=1\tRANGE:Medium\tDURATION:Instantaneous',
      ].join('\n'));
    final domains = File(p.join(tmp.path, 'domains.lst'))
      ..writeAsStringSync([
        'Arcana\tSPELLLEVEL:CLASS|Mage=1|Bless\tSPELLKNOWN:CLASS|Mage=1|Glow,Flare'
            '\tSPELLLEVEL:DOMAIN|Arcana=1|Aid',
      ].join('\n'));
    final c = Campaign()..setName('FP89 Test');
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_CLASS'),
        CampaignSourceEntry(c, classes.uri.toString()));
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_DOMAIN'),
        CampaignSourceEntry(c, domains.uri.toString()));
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_SPELL'),
        CampaignSourceEntry(c, spells.uri.toString()));
    final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP89Mode');
    await loader.run();
    ds = loader.getDataSetFacade() as DataSet;
  });
  tearDownAll(() => tmp.deleteSync(recursive: true));

  CharacterFacadeImpl character(String cls, int levels, {String align = 'LG', List<String> domains = const []}) =>
      CharacterFacadeImpl({
        'name': 'K',
        'gameMode': 'FP89Mode',
        'alignmentKey': align,
        'selectedDomains': domains,
        'classLevels': [for (var i = 0; i < levels; i++) {'classKey': cls}],
      })..restoreFromDataset(ds);

  List<String> known(CharacterFacadeImpl c, [String? cls]) => [
        for (final s in c.getKnownSpellEntries())
          if (cls == null || s['class'] == cls)
            '${s['level']}:${s['name']}${s['domain'] == null ? '' : ' (${s['domain']})'}',
      ]..sort();

  Spell spell(String name) => ds.spells.firstWhere((s) => s.getKeyName() == name);

  test("a spell's DOMAINS token is its domain lists (it was read as a deity's domains)", () {
    expect(spellLevelForDomain(spell('Heat Metal'), 'Sun'), 1);
    expect(spellLevelForDomain(spell('Heat Metal'), 'Fire'), 2);
    expect(spellLevelForDomain(spell('Light'), 'Sun'), isNull);
    expect(spell('Heat Metal').getDomainLevels().map((e) => '$e'), ['Sun=1', 'Fire=2']);
  });

  test('KNOWNSPELLS tokens add up', () {
    final priest = ds.classes.firstWhere((c) => c.getKeyName() == 'Priest');
    expect(priest.getSafeListFor(ListKey.getConstant<String>('KNOWN_SPELL_FILTERS')),
        ['LEVEL=0', 'LEVEL=1', 'LEVEL=2']);
  });

  test('a lawful good Priest 1 knows its list at levels 0 and 1, less the evil spells; '
      'an entry with a PRE only when the character meets it', () {
    expect(known(character('Priest', 1)),
        ['0:Light', '1:Bless', '1:Holy Smite', '1:Lawful Rite', '1:Sunbeam']);
  });

  test('a neutral evil Priest loses the good spells instead', () {
    expect(known(character('Priest', 1, align: 'NE')),
        ['0:Light', '1:Bless', '1:Desecrate', '1:Sunbeam']);
  });

  test('level 2 slots come with Priest 2', () {
    expect(known(character('Priest', 2)), contains('2:Aid'));
    expect(known(character('Priest', 1)), isNot(contains('2:Aid')));
  });

  test("a domain from the class adds its spells up to the class's highest level, "
      'as their own entries', () {
    final c = character('Priest', 1, domains: ['Sun', 'Fire']);
    expect(known(c), ['0:Light', '1:Bless', '1:Heat Metal (Sun)', '1:Holy Smite', '1:Lawful Rite',
        '1:Sunbeam', '1:Sunbeam (Sun)']);
  });

  test('a Mage (KNOWNSPELLS:LEVEL=0) knows its cantrips only; a Bard (no KNOWNSPELLS) nothing', () {
    expect(known(character('Mage', 1)), ['0:Light', '0:Ray (Greater)']);
    expect(known(character('Bard', 1)), isEmpty);
  });

  test("the character's own known spells stay, once, and the PCG is not changed", () {
    final c = CharacterFacadeImpl({
      'name': 'K',
      'gameMode': 'FP89Mode',
      'alignmentKey': 'LG',
      'classLevels': [{'classKey': 'Mage'}],
      'knownSpells': [
        {'name': 'Magic Missile', 'class': 'Mage', 'level': 1},
        {'name': 'Light', 'class': 'Mage', 'level': 0},
      ],
    })..restoreFromDataset(ds);
    expect(known(c), ['0:Light', '0:Ray (Greater)', '1:Magic Missile']);
    // Light is the character's own entry; only Ray is added.
    expect([for (final s in c.getKnownSpellEntries()) if (s['auto'] == true) s['name']],
        ['Ray (Greater)']);
    final out = PCGCharacterIO.write(c);
    expect(RegExp('SPELLNAME:Light').allMatches(out).length, 1);
  });

  test("the export prints the spell's OUTPUTNAME, as Java "
      '(OutputNameFormatting.getOutputName), in the key order', () {
    final c = character('Mage', 1);
    String tok(String t) => FtlEngine().render('<@pcstring tag="$t"/>', PcgenTokenContext(c, ds));
    expect(tok('SPELLMEM.0.0.0.0.NAME'), 'Light');
    expect(tok('SPELLMEM.0.0.0.1.NAME'), 'Ray, Greater');
    expect(tok('SPELLMEM.0.0.0.1.OUTPUTNAME'), 'Ray, Greater');
    expect(tok('SPELLMEM.0.0.0.1.BASENAME'), 'Ray, Greater');
  });

  // FP-89 part 2: Java's spell list tokens and SpellMemToken's fields.
  test("a spell's RANGE, COMPS and the like are lists, as Java: tokens add up, .CLEAR empties", () {
    expect(spell('Glow').getListString('COMPS'), 'V, S, M');
    expect(spell('Glow').getListString('RANGE'), 'Touch', reason: 'the .MOD cleared Close');
  });

  test('the spell fields as SpellMemToken: worked out at the caster level, '
      '"(D)" as "[D]", a range formula with its distance', () {
    final c = character('Mage', 3);
    final f = c.spellFields(spell('Glow'), classKey: 'Mage');
    expect(f['DURATION'], '30 minutes [D]');
    expect(f['TARGET'], '3 objects');
    expect(f['EFFECT'], 'Lights 6 torches [see text].');
    expect(f['DESCRIPTION'], 'Lights (CASTERLEVEL*2) torches (see text).');
    expect(f['COMPONENTS'], 'V, S, M');
    expect(f['CASTINGTIME'], '1 standard action');
    expect(f['SR'], 'Yes (harmless)');
    expect(f['SRSHORT'], 'Y');
    expect(f['SOURCELEVEL'], 'Mag1', reason: "no FACT Abb: Java's first 3 letters");
    expect(c.spellFields(spell('Flare'), classKey: 'Mage')['RANGE'], 'Medium (130 ft.)',
        reason: "Java's own formula when the game mode has none: CL*10+100");
    // No spell class: the text as written (Java parseSpellString).
    expect(c.spellFields(spell('Glow'))['DURATION'], '(CASTERLEVEL*10) minutes (D)');
  });

  test('SPELLMEM prints the same fields', () {
    final c = CharacterFacadeImpl({
      'name': 'K',
      'gameMode': 'FP89Mode',
      'classLevels': [for (var i = 0; i < 3; i++) {'classKey': 'Mage'}],
      'knownSpells': [{'name': 'Glow', 'class': 'Mage', 'level': 1}],
    })..restoreFromDataset(ds);
    String tok(String t) => FtlEngine().render('<@pcstring tag="$t"/>', PcgenTokenContext(c, ds));
    expect(tok('SPELLMEM.0.0.1.0.NAME'), 'Glow');
    expect(tok('SPELLMEM.0.0.1.0.DURATION'), '30 minutes [D]');
    expect(tok('SPELLMEM.0.0.1.0.RANGE'), 'Touch');
    expect(tok('SPELLMEM.0.0.1.0.SR'), 'Yes (harmless)');
  });

  // FP-89 part 2 (review R2): Java's PCGVer2Parser makes each PROHIBITED
  // school a SCHOOL and a SUBSCHOOL prohibitor of the class;
  // isAutoKnownSpell keeps a prohibited spell of the specialty.
  test("a specialist's prohibited schools are not known; a specialty spell is kept", () {
    CharacterFacadeImpl mage(String prohibited, [String? sub]) => CharacterFacadeImpl({
          'name': 'P',
          'gameMode': 'FP89Mode',
          'classLevels': [{'classKey': 'Mage'}],
          'classSubClass': {'Mage': ?sub},
          'classProhibited': {'Mage': prohibited},
        })..restoreFromDataset(ds);
    expect(known(mage('Illusion')), ['0:Light']);
    expect(known(mage('None')), ['0:Light', '0:Ray (Greater)']);
    expect(known(mage('Evocation,Illusion', 'Evoker')), ['0:Light'],
        reason: 'Light is Evocation, the Evoker specialty');
    expect(PCGCharacterIO.write(mage('Illusion')), contains('|PROHIBITED:Illusion'));
  });

  // FP-89 review R1: Java's default domain source. A level that opens a
  // domain slot (BONUS:DOMAIN|NUMBER) is it; with none, the last class
  // level. Before, a domain chosen here went to the first divine class.
  test('a domain chosen here comes from the class level that opened the slot, as Java', () {
    PCClass cls(String k) => ds.classes.firstWhere((c) => c.getKeyName() == k);
    final c = CharacterFacadeImpl({'name': 'D', 'gameMode': 'FP89Mode', 'alignmentKey': 'LG'})
      ..restoreFromDataset(ds)
      ..addCharacterLevels([cls('Knight')])
      ..addCharacterLevels([cls('Priest')])
      ..addCharacterLevels([cls('Knight')])
      ..addDomainKey('Sun');
    expect(c.domainSourceClass('Sun')?.getKeyName(), 'Priest', reason: 'not the first divine class (Knight)');
    expect(c.getCastString('Priest', 1), '1+1');
    expect(c.getCastString('Knight', 1), '1');
    expect(PCGCharacterIO.write(c), contains('DOMAIN:Sun|SOURCE:[TYPE:PCClass|NAME:Priest|LEVEL:1]'));

    final noSlot = CharacterFacadeImpl({'name': 'E', 'gameMode': 'FP89Mode'})
      ..restoreFromDataset(ds)
      ..addCharacterLevels([cls('Knight')])
      ..addCharacterLevels([cls('Bard')])
      ..addDomainKey('Fire');
    expect(noSlot.domainSourceClass('Fire')?.getKeyName(), 'Bard', reason: 'the last class level');
  });

  // FP-89 5c: Java's DomainApplication.applyDomain gives the domain's
  // source class its spells, KNOWNSPELLS or not, up to the level before the
  // first one the class can't cast.
  test('a class without KNOWNSPELLS knows its domains\' spells, as Java (35e_Bob)', () {
    final c = CharacterFacadeImpl({
      'name': 'O',
      'gameMode': 'FP89Mode',
      'alignmentKey': 'LG',
      'classLevels': [{'classKey': 'Oracle'}],
      'selectedDomains': ['Sun'],
    })..restoreFromDataset(ds);
    expect(known(c), ['1:Heat Metal (Sun)', '1:Sunbeam (Sun)'], reason: 'no whole-list spells');
    expect(known(character('Knight', 1, domains: ['Sun'])), isEmpty,
        reason: 'the Knight casts nothing at level 0, so applyDomain gives nothing');
  });

  // FP-89 5c: Java's SPELLLEVEL:CLASS, SPELLKNOWN:CLASS and
  // SPELLLEVEL:DOMAIN on an object apply while the character has it (here
  // a domain; 35e_Alice has them on feats, 35e_Bob on a domain).
  test('SPELLLEVEL and SPELLKNOWN on an object the character has', () {
    final withArcana = CharacterFacadeImpl({
      'name': 'A',
      'gameMode': 'FP89Mode',
      'classLevels': [{'classKey': 'Mage'}],
      'selectedDomains': ['Arcana'],
      'domainSources': {'Arcana': 'Mage'},
    })..restoreFromDataset(ds);
    expect(known(withArcana), ['0:Light', '0:Ray (Greater)', '1:Aid (Arcana)', '1:Flare', '1:Glow']);
    expect(withArcana.spellFields(spell('Bless'), classKey: 'Mage')['SOURCELEVEL'], 'Mag1',
        reason: 'SPELLLEVEL:CLASS|Mage=1|Bless puts it on the Mage list');
    expect(character('Mage', 1).spellFields(spell('Bless'), classKey: 'Mage')['SOURCELEVEL'], '',
        reason: 'without the domain, not on the list');
  });

  // FP-89 review F1: Java's parseDomainLine drops a DOMAIN line with no
  // SOURCE, so every domain is written with one.
  test("a domain line without a SOURCE is saved with the domain's class, as Java needs", () {
    // A pre-FP-89 port save: the domain has no SOURCE; its class is the
    // first divine class (no LEVEL: Java's ClassSource without one).
    expect(PCGCharacterIO.write(character('Priest', 1, domains: ['Sun'])),
        contains('DOMAIN:Sun|SOURCE:[TYPE:PCClass|NAME:Priest]'));
    // A domain chosen before any class level: the Priest level that then
    // opens the slot is its source.
    final early = CharacterFacadeImpl({'name': 'F', 'gameMode': 'FP89Mode', 'alignmentKey': 'LG'})
      ..restoreFromDataset(ds)
      ..addDomainKey('Sun')
      ..addCharacterLevels([ds.classes.firstWhere((c) => c.getKeyName() == 'Priest')]);
    expect(PCGCharacterIO.write(early), contains('DOMAIN:Sun|SOURCE:[TYPE:PCClass|NAME:Priest|LEVEL:1]'));
    // A line read with a SOURCE keeps it as read.
    final read = CharacterFacadeImpl({
      'name': 'R',
      'gameMode': 'FP89Mode',
      'classLevels': [{'classKey': 'Priest'}],
      'selectedDomains': ['Sun'],
      'domainLineRest': {'Sun': 'DOMAINGRANTS:x|SOURCE:[TYPE:PCClass|NAME:PRIEST|LEVEL:1]'},
    })..restoreFromDataset(ds);
    expect(PCGCharacterIO.write(read), contains('DOMAIN:Sun|DOMAINGRANTS:x|SOURCE:[TYPE:PCClass|NAME:PRIEST|LEVEL:1]'));
  });

  test('a specialist (a subclass with a CHOICE) gets "+" and its '
      'KNOWNSPELLSFROMSPECIALTY on each level it casts; a plain Mage none', () {
    final evoker = CharacterFacadeImpl({
      'name': 'E',
      'gameMode': 'FP89Mode',
      'classLevels': [{'classKey': 'Mage'}],
      'classSubClass': {'Mage': 'Evoker'},
    })..restoreFromDataset(ds);
    final mage = ds.classes.firstWhere((c) => c.getKeyName() == 'Mage');
    expect(evoker.getSpecialtyOf(mage), 'Evocation');
    expect([for (var l = 0; l < 3; l++) evoker.getCastString('Mage', l)], ['3+1', '1+1', '0']);
    expect([for (var l = 0; l < 3; l++) character('Mage', 1).getCastString('Mage', l)], ['3', '1', '0']);
  });
}
