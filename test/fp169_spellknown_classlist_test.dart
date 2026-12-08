// FP-169: a SPELLKNOWN:CLASS spell is also on the class's spell list, as in
// Java: SpellknownLst adds it to the ClassSpellList with SPELL_LEVEL (and
// KNOWN), and AvailableSpellInputFacet.processList puts every entry of a
// class or domain list into the available spells, KNOWN or not. Before,
// classSpellLevel read only SPELLLEVEL:CLASS, so such a spell had no class
// level (an empty SOURCELEVEL). Tiny data in a temp folder.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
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
    tmp = Directory.systemTemp.createTempSync('fp169_');
    final classes = File(p.join(tmp.path, 'classes.lst'))
      ..writeAsStringSync([
        'CLASS:Mage\tHD:4\tTYPE:Base.PC\tFACT:SpellType|Arcane\tFACT:Abb|Mag\tMEMORIZE:YES\tKNOWNSPELLS:LEVEL=0',
        '1\tCAST:3,1',
        '2\tCAST:3,2\tSPELLKNOWN:CLASS|Mage=1|Ward',
      ].join('\n'));
    final spells = File(p.join(tmp.path, 'spells.lst'))
      ..writeAsStringSync(['Light\tCLASSES:Mage=0', 'Glow', 'Flare', 'Ward', 'Hex'].join('\n'));
    final domains = File(p.join(tmp.path, 'domains.lst'))
      ..writeAsStringSync('Lore'
          '\tSPELLKNOWN:CLASS|Mage=1|Glow|PREALIGN:LG'
          '\tSPELLKNOWN:CLASS|Mage=1|Flare|PREALIGN:CE'
          '\tSPELLLEVEL:CLASS|Mage=2|Hex'
          '\tSPELLKNOWN:CLASS|Mage=1|Hex');
    final c = Campaign()..setName('FP169 Test');
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_CLASS'),
        CampaignSourceEntry(c, classes.uri.toString()));
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_DOMAIN'),
        CampaignSourceEntry(c, domains.uri.toString()));
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_SPELL'),
        CampaignSourceEntry(c, spells.uri.toString()));
    final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP169Mode');
    await loader.run();
    ds = loader.getDataSetFacade() as DataSet;
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  CharacterFacadeImpl mage(String align, [int levels = 1]) => CharacterFacadeImpl({
        'name': 'M',
        'gameMode': 'FP169Mode',
        'alignmentKey': align,
        'classLevels': [for (var i = 0; i < levels; i++) {'classKey': 'Mage'}],
        'selectedDomains': ['Lore'],
        'domainSources': {'Lore': 'Mage'},
      })..restoreFromDataset(ds);

  PCClass mageCls() => ds.classes.firstWhere((c) => c.getKeyName() == 'Mage');
  Spell spell(String n) => ds.spells.firstWhere((s) => s.getKeyName() == n);
  Map<String, int?> levels(CharacterFacadeImpl c) =>
      {for (final n in ['Light', 'Glow', 'Flare', 'Ward', 'Hex']) n: c.classSpellLevel(spell(n), mageCls())};

  test('a SPELLKNOWN spell has its class level; one whose PRE fails has none', () {
    expect(levels(mage('LG')), {'Light': 0, 'Glow': 1, 'Flare': null, 'Ward': null, 'Hex': 2});
    expect(levels(mage('CE')), {'Light': 0, 'Glow': null, 'Flare': 1, 'Ward': null, 'Hex': 2});
  });

  test("a class level line's SPELLKNOWN puts the spell on the list from that level on", () {
    expect(levels(mage('LG', 2))['Ward'], 1);
  });

  test("SOURCELEVEL names each class level, a SPELLKNOWN one too (Java's TreeSet)", () {
    final c = mage('LG');
    expect([for (final n in ['Light', 'Glow', 'Flare', 'Hex']) c.spellSourceLevel(spell(n))], ['Mag0', 'Mag1', '', 'Mag1, Mag2']);
  });

  test('a spell known through SPELLKNOWN is known once', () {
    expect([for (final s in mage('LG').getKnownSpellEntries()) '${s['level']}:${s['name']}']..sort(),
        ['0:Light', '1:Glow', '1:Hex']);
  });
}
