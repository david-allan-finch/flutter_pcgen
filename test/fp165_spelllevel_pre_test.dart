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

// FP-165: SPELLLEVEL's PRE parts are kept on each spell of the token and
// judged for the character, as Java (SpelllevelLst puts them on every entry,
// tpr.addAllPrerequisites; ConditionallyAvailableSpellFacet keeps only the
// entries whose PREs pass). Before, they were dropped and the spell was
// always on the list. Tiny data in a temp folder, nothing saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/analysis/spell_level_entry.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/domain.dart';
import 'package:flutter_pcgen/src/core/spell/spell.dart';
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

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp165_');
    final classes = File(p.join(tmp.path, 'classes.lst'))
      ..writeAsStringSync([
        'CLASS:Mage\tHD:4\tTYPE:Base.PC\tFACT:SpellType|Arcane\tMEMORIZE:YES\tKNOWNSPELLS:LEVEL=0|LEVEL=1',
        '1\tCAST:3,1',
      ].join('\n'));
    final spells = File(p.join(tmp.path, 'spells.lst'))
      ..writeAsStringSync([
        'Light\tCLASSES:Mage=0',
        'Bless',
        'Ward',
        'Glow',
        'Flare',
        'Aid',
        'Shield',
      ].join('\n'));
    // Lore: each SPELLLEVEL token with its own PREs. Java: a passing PRE
    // keeps the spell, a failing one leaves it off; a negated one (!PRE)
    // turns round; two PREs must both pass.
    final domains = File(p.join(tmp.path, 'domains.lst'))
      ..writeAsStringSync([
        'Lore'
            '\tSPELLLEVEL:CLASS|Mage=1|Bless|PREALIGN:LG'
            '\tSPELLLEVEL:CLASS|Mage=1|Ward|PREALIGN:CE'
            '\tSPELLLEVEL:CLASS|Mage=1|Glow|!PREALIGN:LG'
            '\tSPELLLEVEL:CLASS|Mage=1|Flare|PREALIGN:LG,CE|PREALIGN:CE'
            '\tSPELLLEVEL:DOMAIN|Lore=1|Aid|PREALIGN:LG'
            '\tSPELLLEVEL:DOMAIN|Lore=1|Shield|PREALIGN:CE',
      ].join('\n'));
    final c = Campaign()..setName('FP165 Test');
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_CLASS'),
        CampaignSourceEntry(c, classes.uri.toString()));
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_DOMAIN'),
        CampaignSourceEntry(c, domains.uri.toString()));
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_SPELL'),
        CampaignSourceEntry(c, spells.uri.toString()));
    final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP165Mode');
    await loader.run();
    ds = loader.getDataSetFacade() as DataSet;
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  CharacterFacadeImpl mage(String align) => CharacterFacadeImpl({
        'name': 'M',
        'gameMode': 'FP165Mode',
        'alignmentKey': align,
        'classLevels': [{'classKey': 'Mage'}],
        'selectedDomains': ['Lore'],
        'domainSources': {'Lore': 'Mage'},
      })..restoreFromDataset(ds);

  List<String> known(CharacterFacadeImpl c) => [
        for (final s in c.getKnownSpellEntries())
          '${s['level']}:${s['name']}${s['domain'] == null ? '' : ' (${s['domain']})'}',
      ]..sort();

  Spell spell(String name) => ds.spells.firstWhere((s) => s.getKeyName() == name);
  Domain lore() => ds.domains.firstWhere((d) => d.getKeyName() == 'Lore');
  List<String> list(String key) => [...lore().getSafeListFor(ListKey.getConstant<String>(key))];

  test('the loader keeps each token\'s PREs on its entries', () {
    final cls = [for (final e in list('SPELLLEVEL_CLASS')) SpellLevelEntry.parse(e)!];
    expect([for (final e in cls) '${e.owner}|${e.level}|${e.spell} ${e.prereqs}'], [
      'Mage|1|Bless [PREALIGN:LG]',
      'Mage|1|Ward [PREALIGN:CE]',
      'Mage|1|Glow [!PREALIGN:LG]',
      'Mage|1|Flare [PREALIGN:LG,CE, PREALIGN:CE]',
    ]);
    final dom = [for (final e in list('SPELLLEVEL_DOMAIN')) SpellLevelEntry.parse(e)!];
    expect([for (final e in dom) '${e.owner}|${e.level}|${e.spell} ${e.prereqs}'],
        ['Lore|1|Aid [PREALIGN:LG]', 'Lore|1|Shield [PREALIGN:CE]']);
    final own = [for (final e in list('DOMAIN_SPELLS')) SpellLevelEntry.parseLevelSpell(e)!];
    expect([for (final e in own) '${e.level}:${e.spell} ${e.prereqs}'],
        ['1:Aid [PREALIGN:LG]', '1:Shield [PREALIGN:CE]']);
  });

  test('a lawful good mage: the spells whose PREs pass, not the others', () {
    expect(known(mage('LG')), ['0:Light', '1:Aid (Lore)', '1:Bless']);
  });

  test('a chaotic evil mage: the other spells (a negated PRE, two PREs both passing)', () {
    expect(known(mage('CE')), ['0:Light', '1:Flare', '1:Glow', '1:Shield (Lore)', '1:Ward']);
  });

  test("the export's spell level follows the PRE (SOURCELEVEL)", () {
    expect(mage('LG').spellFields(spell('Bless'), classKey: 'Mage')['SOURCELEVEL'], 'Mag1');
    expect(mage('CE').spellFields(spell('Bless'), classKey: 'Mage')['SOURCELEVEL'], '');
    expect(mage('LG').spellFields(spell('Aid'), classKey: 'Mage')['SOURCELEVEL'], 'Lore1');
    expect(mage('CE').spellFields(spell('Aid'), classKey: 'Mage')['SOURCELEVEL'], '');
  });

  test("the domain's own spell map keeps only the entries whose PREs pass", () {
    final lg = mage('LG'), ce = mage('CE');
    expect(lore().getDomainSpellMap(lg.spellEntryQualifies), {1: 'Aid'});
    expect(lore().getDomainSpellMap(ce.spellEntryQualifies), {1: 'Shield'});
  });

  test("the domain spells the character keeps (the Domains tab's list) follow the PREs", () {
    String spells(CharacterFacadeImpl c) =>
        [for (final s in c.getDomainSpells()) '${s['domain']} ${s['level']}:${s['spell']}'].join(', ');
    expect(spells(mage('LG')), 'Lore 1:Aid');
    expect(spells(mage('CE')), 'Lore 1:Shield');
  });
}
