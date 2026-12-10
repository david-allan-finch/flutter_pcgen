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

// FP-70: the sheet's ability and feat rows, as Java's AbilityToken and its
// kin (pcgen-java 798dca368e): ABILITY / VABILITY / ABILITYAUTO . category
// [VISIBLE|HIDDEN] n, FEAT / VFEAT, and the counts countdistinct("ABILITIES",
// ...) and COUNT[FEATS.HIDDEN]:
// - the character's abilities of that nature (the PCG line's TYPE: NORMAL,
//   VIRTUAL; AUTOMATIC ones the port does not work out yet, so none), one row
//   per ability, sorted by SORTKEY else name;
// - VISIBLE shows VISIBLE YES / EXPORT, HIDDEN shows NO / DISPLAY;
// - the name is the output name with the choices ("Guileful Polyglot (Aklo,
//   Giant)"; NOCHOICE "Bonus Hit Point (6x)");
// - a key the data set lacks goes through the game mode's migration rules
//   for the file's VERSION (AbilityMigration), else the row is left out.
// Before FP-70 every nature and view listed all the character's abilities by
// key, AUTOMATIC and VIRTUAL rows with empty names. In memory only.

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/pc_template.dart';
import 'package:flutter_pcgen/src/core/system/migration_rule.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/migration/ability_migration.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/migration_loader.dart';
import 'package:flutter_pcgen/src/rules/parsed_choose.dart';
import 'package:flutter_test/flutter_test.dart';

Ability ab(String name, {String? key, String? visible, String? outputName, String? choose, String? sortKey}) {
  final a = Ability()..setName(name);
  if (key != null) a.setKeyName(key);
  if (visible != null) a.putObject(CDOMObjectKey.getConstant<String>('VISIBLE'), visible);
  if (outputName != null) a.putString(StringKey.outputName, outputName);
  if (sortKey != null) a.putString(StringKey.sortKey, sortKey);
  if (choose != null) a.putObject(CDOMObjectKey.getConstant<ParsedChoose>('PARSED_CHOOSE'), ParsedChoose.parse(choose));
  a.addToListFor(ListKey.getConstant<String>('TYPE'), 'SpecialQuality');
  return a;
}

DataSet dataset() {
  final sa = AbilityCategory('Special Ability'), feat = AbilityCategory.feat;
  return DataSet()
    ..addAbility(sa, ab('Trap Spotter', key: 'Rogue Talent ~ Trap Spotter'))
    ..addAbility(sa, ab('Guileful Polyglot', key: 'Guileful Polyglot Language Selection', choose: 'LANG|ALL'))
    ..addAbility(sa, ab('Bonus Hit Point', key: 'Favored Class Bonus ~ Hit Point', visible: 'DISPLAY', choose: 'NOCHOICE'))
    ..addAbility(sa, ab('Brigand', key: 'Trait ~ Brigand', outputName: '[NAME] Trait'))
    ..addAbility(sa, ab('Zeal', sortKey: 'A'))
    ..addAbility(sa, ab('Secret', visible: 'NO'))
    ..addAbility(feat, ab('Dodge'))
    ..addAbility(feat, ab('Toughness', visible: 'NO'))
    ..addAbility(feat, ab('Alertness'));
}

PcgenTokenContext sheet({String version = '6.01.03'}) {
  final ds = dataset();
  final text = [
    'PCGVERSION:2.0',
    'CHARACTERNAME:Ability Test',
    'VERSION:$version',
    'GAMEMODE:FP70Test',
    'ABILITY:Rogue Talent|TYPE:NORMAL|CATEGORY:Special Ability|KEY:Trap Spotter|TYPE:x',
    'ABILITY:Guileful Polyglot Additional Language|TYPE:NORMAL|CATEGORY:Special Ability|KEY:Guileful Polyglot Language Selection|APPLIEDTO:Giant,Aklo|TYPE:x',
    'ABILITY:Favored Class Bonus|TYPE:NORMAL|CATEGORY:Special Ability|KEY:Favored Class Bonus ~ Hit Point|APPLIEDTO:,,,,,|TYPE:x',
    'ABILITY:Traits|TYPE:NORMAL|CATEGORY:Special Ability|KEY:Trait ~ Brigand|TYPE:x',
    'ABILITY:Special Ability|TYPE:NORMAL|CATEGORY:Special Ability|KEY:Zeal|TYPE:x',
    'ABILITY:Special Ability|TYPE:NORMAL|CATEGORY:Special Ability|KEY:Secret|TYPE:x',
    'ABILITY:Special Ability|TYPE:NORMAL|CATEGORY:Special Ability|KEY:Not In The Data|TYPE:x',
    'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Dodge|TYPE:x',
    'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Toughness|TYPE:x',
    'ABILITY:FEAT|TYPE:VIRTUAL|CATEGORY:FEAT|KEY:Alertness|TYPE:x',
  ].join('\n');
  final c = PCGCharacterIO.read(text, dataset: ds)..restoreFromDataset(ds);
  return PcgenTokenContext(c, ds);
}

List<String> rows(PcgenTokenContext t, String tok, String count) => [
      for (var i = 0; i < t.pcvar(count).toInt(); i++) t.pcstring('$tok.$i'),
    ];

const visSA = 'countdistinct("ABILITIES","CATEGORY=Special Ability","VISIBILITY=DEFAULT[or]VISIBILITY=OUTPUT_ONLY","NATURE=NORMAL")';
const hidSA = 'countdistinct("ABILITIES","CATEGORY=Special Ability","VISIBILITY=HIDDEN[or]VISIBILITY=DISPLAY_ONLY","NATURE=NORMAL")';

void main() {
  setUpAll(() {
    // The game mode's migration rule for an old key (migration.lst).
    SystemCollections.addToMigrationRulesList(
        MigrationRule.categorized(ObjectType.ability, 'Special Ability', 'Trap Spotter')
          ..newKey = 'Rogue Talent ~ Trap Spotter'
          ..maxVer = '6.4.00',
        'FP70Test');
  });

  test('visible rows: output names with choices, sorted, unknown keys left out', () {
    final t = sheet();
    expect(rows(t, 'ABILITY.Special Ability.VISIBLE', visSA),
        ['Zeal', 'Brigand Trait', 'Guileful Polyglot (Aklo, Giant)', 'Trap Spotter'],
        reason: 'SORTKEY A first; Trap Spotter by its migrated key; "Not In The Data" is dropped as Java');
    expect(t.pcstring('ABILITY.Special Ability.VISIBLE.2.ASSOCIATED'), 'Aklo,Giant');
    expect(t.pcstring('ABILITY.Special Ability.VISIBLE.2.ASSOCIATEDCOUNT'), '2');
    expect(t.pcstring('ABILITY.Special Ability.VISIBLE.2.TYPE'), 'SPECIALQUALITY');
    expect(t.pcstring('ABILITY.Special Ability.VISIBLE.1.NAME'), 'Brigand');
    expect(t.pcstring('ABILITY.Special Ability.VISIBLE.4'), '');
  });

  test('hidden rows: VISIBLE NO and DISPLAY; NOCHOICE shows the count', () {
    final t = sheet();
    expect(rows(t, 'ABILITY.Special Ability.HIDDEN', hidSA), ['Bonus Hit Point (6x)', 'Secret']);
    expect(t.pcstring('ABILITY.Special Ability.HIDDEN.0.ASSOCIATED'), ',,,,,');
    expect(t.pcstring('ABILITY.Special Ability.HIDDEN.0.ASSOCIATEDCOUNT'), '6');
  });

  test('no AUTOMATIC or VIRTUAL rows without such abilities: no empty-name rows', () {
    final t = sheet();
    expect(t.pcvar(visSA.replaceAll('NORMAL', 'AUTOMATIC')), 0);
    expect(t.pcvar(visSA.replaceAll('NORMAL', 'VIRTUAL')), 0);
    expect(t.pcstring('ABILITYAUTO.Special Ability.VISIBLE.0'), '');
    expect(t.pcstring('VABILITY.Special Ability.VISIBLE.0'), '');
  });

  test('feats by nature: FEAT, VFEAT, FEAT.HIDDEN and their counts', () {
    final t = sheet();
    expect(rows(t, 'ABILITY.FEAT.VISIBLE',
        'countdistinct("ABILITIES","CATEGORY=FEAT","VISIBILITY=DEFAULT[or]VISIBILITY=OUTPUT_ONLY","NATURE=NORMAL")'), ['Dodge']);
    expect(rows(t, 'VFEAT.VISIBLE', 'COUNT[VFEATS.VISIBLE]'), ['Alertness']);
    expect(rows(t, 'FEAT.HIDDEN', 'COUNT[FEATS.HIDDEN]'), ['Toughness']);
    expect(t.pcvar('COUNT[FEATS]'), 1);
    expect(t.pcvar('COUNT[FEATSALL.ALL]'), 3);
  });

  test('a VIRTUAL line keeps its nature through the PCG writer', () {
    final ds = dataset();
    final c = PCGCharacterIO.read(
        'PCGVERSION:2.0\nCHARACTERNAME:V\nABILITY:FEAT|TYPE:VIRTUAL|CATEGORY:FEAT|KEY:Alertness|TYPE:General',
        dataset: ds);
    final out = PCGCharacterIO.write(c);
    expect(out, contains('ABILITY:FEAT|TYPE:VIRTUAL|CATEGORY:FEAT|KEY:Alertness|TYPE:General'));
  });

  test('migration: by category and key, only up to MAXVER', () {
    expect(AbilityMigration.getNewAbilityKey('Special Ability', 'trap spotter', [6, 1, 3], 'FP70Test').key,
        'Rogue Talent ~ Trap Spotter');
    expect(AbilityMigration.getNewAbilityKey('Special Ability', 'Trap Spotter', [6, 8, 0], 'FP70Test').key,
        'Trap Spotter');
    expect(AbilityMigration.getNewAbilityKey('FEAT', 'Trap Spotter', [6, 1, 3], 'FP70Test').key, 'Trap Spotter');
    expect(rows(sheet(version: '6.08.00'), 'ABILITY.Special Ability.VISIBLE', visSA), isNot(contains('Trap Spotter')));
  });

  test('templates: visible on export, by key, output names; COUNT[TEMPLATES] counts them', () {
    PCTemplate tp(String name, {String? visible, String? outputName}) {
      final t = PCTemplate()..setName(name);
      if (visible != null) t.putObject(CDOMObjectKey.getConstant<String>('VISIBLE'), visible);
      if (outputName != null) t.putString(StringKey.outputName, outputName);
      return t;
    }
    final ds = DataSet()
      ..addTemplate(tp('Test-b'))
      ..addTemplate(tp('TEST-a', outputName: '[NAME] Shown'))
      ..addTemplate(tp('Halfling', visible: 'NO'))
      ..addTemplate(tp('Chosen'));
    final c = PCGCharacterIO.read([
      'PCGVERSION:2.0', 'CHARACTERNAME:T',
      'TEMPLATESAPPLIED:[NAME:Test-b]',
      'TEMPLATESAPPLIED:[NAME:Halfling]',
      'TEMPLATESAPPLIED:[NAME:Chosen|CHOSENTEMPLATE:[NAME:Test-b]]',
      'TEMPLATESAPPLIED:[NAME:TEST-a]',
      'TEMPLATESAPPLIED:[NAME:Missing]',
    ].join('\n'), dataset: ds)..restoreFromDataset(ds);
    final t = PcgenTokenContext(c, ds);
    expect(t.pcvar('COUNT[TEMPLATES]'), 3, reason: 'not Halfling (VISIBLE NO), not Missing');
    expect(t.pcstring('TEMPLATELIST'), 'Chosen, TEST-a Shown, Test-b', reason: 'by key, case first');
    expect(t.pcstring('TEMPLATE.0.NAME'), 'Chosen');
    expect(t.pcstring('TEMPLATE.1'), 'TEST-a Shown');
    expect(t.pcstring('TEMPLATE.3.NAME'), '');
  });

  test('the migration loader reads an ABILITY line as "category|key", as Java', () {
    // Through the real loader (FP-70 ac-check: the other test builds its
    // rule by hand). Before FP-70 the loader kept "Special Ability|Old Key"
    // as the key with no category, so no ability rule ever matched.
    final loader = MigrationLoader()..setGameMode('FP70Loader');
    final uri = Uri.parse('file:///migration.lst');
    loader.parseLine(null, 'ABILITY:Special Ability|Old Key\tMAXVER:6.4.00\tNEWKEY:New Key', uri);
    loader.parseLine(null, 'ABILITY:NoCategory Key\tNEWKEY:Never', uri);
    loader.parseLine(null, 'FEAT:Old Feat\tNEWKEY:Never Either', uri);
    final rules = SystemCollections.getUnmodifiableMigrationRuleList('FP70Loader');
    expect([for (final r in rules) '${r.oldCategory}|${r.oldKey}'], ['Special Ability|Old Key'],
        reason: 'no category: Java logs and drops it; FEAT is not a Java rule type');
    expect(AbilityMigration.getNewAbilityKey('Special Ability', 'old key', [6, 1, 3], 'FP70Loader').key, 'New Key');
    expect(AbilityMigration.getNewAbilityKey('FEAT', 'Old Feat', [6, 1, 3], 'FP70Loader').key, 'Old Feat');
  });
}
