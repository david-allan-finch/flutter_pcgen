// FP-68 point 3: preparing spells as Java's Prepared Spells tab
// (SpellSupportFacadeImpl.addPreparedSpell / removePreparedSpell): one more
// TIMES for a spell already on the list, one less on remove, gone at zero;
// the PCG writes what was prepared, with a SPELLBOOK line for a new list.
// Strings only: nothing is saved to disk.
import 'package:flutter_pcgen/src/core/spell/prepared_spells.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('prepare twice gives TIMES 2; unprepare takes one off, then the entry', () {
    final data = <String, dynamic>{'preparedSpells': <dynamic>[]};
    prepareSpell(data, name: 'Magic Missile', cls: 'Wizard', level: 1);
    prepareSpell(data, name: 'Magic Missile', cls: 'Wizard', level: 1);
    prepareSpell(data, name: 'Light', cls: 'Wizard', level: 0);
    final l = data['preparedSpells'] as List;
    expect(l.length, 2);
    expect(l.first['times'], 2);
    expect(preparedCount(data, cls: 'Wizard', level: 1), 2);
    unprepareSpell(data, name: 'Magic Missile', cls: 'Wizard', level: 1);
    expect(preparedCount(data, cls: 'Wizard', level: 1), 1);
    unprepareSpell(data, name: 'Magic Missile', cls: 'Wizard', level: 1);
    expect(l.length, 1);
    expect(preparedCount(data, cls: 'Wizard', level: 1), 0);
  });

  test('the same spell on another book, class or level is its own entry', () {
    final data = <String, dynamic>{};
    prepareSpell(data, name: 'Bless', cls: 'Cleric', level: 1);
    prepareSpell(data, name: 'Bless', cls: 'Cleric', level: 1, book: 'Prepared');
    prepareSpell(data, name: 'Bless', cls: 'Paladin', level: 1);
    final tree = preparedTree(data);
    expect(tree.keys, [defaultPreparedBook, 'Prepared']);
    expect(tree[defaultPreparedBook]!.keys, ['Cleric', 'Paladin']);
    expect(preparedCount(data, cls: 'Cleric', level: 1), 1);
  });

  test('the tree lists entries by name within a level', () {
    final data = <String, dynamic>{};
    for (final n in ['Sleep', 'Charm Person', 'Magic Missile']) {
      prepareSpell(data, name: n, cls: 'Wizard', level: 1);
    }
    expect([for (final s in preparedTree(data)[defaultPreparedBook]!['Wizard']![1]!) s['name']],
        ['Charm Person', 'Magic Missile', 'Sleep']);
  });

  test('what is prepared is written to the PCG as Java writes it', () {
    final c = PCGCharacterIO.read(['PCGVERSION:2.0', 'CHARACTERNAME:Prep', 'CLASS:Wizard|LEVEL:1'].join('\n'));
    final data = c.toJson();
    prepareSpell(data, name: 'Sleep', cls: 'Wizard', level: 1);
    prepareSpell(data, name: 'Sleep', cls: 'Wizard', level: 1);
    final out = PCGCharacterIO.write(c).split(RegExp(r'\r?\n'));
    expect(out.where((l) => l.startsWith('SPELLBOOK:') || l.startsWith('SPELLNAME:')), [
      'SPELLBOOK:Prepared Spells|TYPE:2',
      'SPELLNAME:Sleep|TIMES:2|CLASS:Wizard|BOOK:Prepared Spells|SPELLLEVEL:1|SOURCE:[TYPE:CLASS|NAME:Wizard]',
    ]);
  });
}
