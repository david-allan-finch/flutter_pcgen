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

// FP-111: PCG lines the save lost or changed, written as Java's
// PCGVer2Creator (pcgen-java 798dca368e) does. Read then written, in memory.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_test/flutter_test.dart';

late Directory tmp;

T withTokens<T extends CDOMObject>(T obj, List<String> toks) {
  final f = File('${tmp.path}/e.lst')..writeAsStringSync('');
  final src = CampaignSourceEntry(Campaign(), Uri.file(f.path).toString());
  for (final t in toks) {
    GenericLoader<CDOMObject>(() => obj).processToken(RuntimeLoadContext(), obj, src, t);
  }
  return obj;
}

const _head = [
  'PCGVERSION:2.0',
  'CHARACTERNAME:Leftovers',
  'STAT:STR|SCORE:10',
  'RACE:Human',
];

/// The lines of the saved file that start with [tag].
List<String> saved(List<String> lines, String tag, {DataSet? ds, void Function(Map<String, dynamic>)? change}) {
  final c = PCGCharacterIO.read([..._head, ...lines].join('\n'), dataset: ds);
  change?.call(c.toJson());
  return [
    for (final l in PCGCharacterIO.write(c).split(RegExp(r'\r?\n')))
      if (l.startsWith(tag)) l,
  ];
}

void main() {
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp111_'));
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* still held */}
  });

  test('R3: CLASS PROHIBITED is written back (Java reads it for specialist wizards); the spell part as read', () {
    expect(saved(['CLASS:Wizard|LEVEL:1|SKILLPOOL:0|PROHIBITED:Enchantment,Necromancy',
                  'CLASSABILITIESLEVEL:Wizard=1|HITPOINTS:4|SKILLSGAINED:4|SKILLSREMAINING:0'], 'CLASS:'),
        ['CLASS:Wizard|LEVEL:1|SKILLPOOL:0|PROHIBITED:Enchantment,Necromancy']);
  });

  test('R3: an empty APPLIEDTO: is written back (Java writes it for every MULT:YES ability)', () {
    expect(saved(['ABILITY:*LANGBONUS|TYPE:VIRTUAL|CATEGORY:*LANGBONUS|KEY:*LANGBONUS|APPLIEDTO:|TYPE:|DESC:'], 'ABILITY:'),
        ['ABILITY:*LANGBONUS|TYPE:VIRTUAL|CATEGORY:*LANGBONUS|KEY:*LANGBONUS|APPLIEDTO:|TYPE:|DESC:']);
    expect(saved(['ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Alertness|TYPE:General|DESC:'], 'ABILITY:'),
        ['ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Alertness|TYPE:General|DESC:'], reason: 'none read, not MULT');
  });

  test('R3: a MULT:YES ability added with no choice gets APPLIEDTO: from the data', () {
    final ds = DataSet()..addAbility(AbilityCategory('FEAT'), withTokens(Ability()..setName('Weapon Focus'), ['MULT:YES']));
    final lines = saved(const [], 'ABILITY:', ds: ds, change: (d) {
      ((d['selectedAbilities'] as Map)['FEAT'] ??= <String>[]).add('Weapon Focus');
    });
    expect(lines.single, contains('|KEY:Weapon Focus|APPLIEDTO:|TYPE:'));
  });

  test('point 2: a *LANGBONUS line read twice is written twice', () {
    const l = 'ABILITY:*LANGBONUS|TYPE:VIRTUAL|CATEGORY:*LANGBONUS|KEY:*LANGBONUS|APPLIEDTO:|TYPE:|DESC:';
    expect(saved([l, l], 'ABILITY:'), [l, l]);
  });

  test('point 1: CLASSABILITIESLEVEL keeps SUBSTITUTIONLEVEL, SAVES, SPECIALTIES, SPECIALABILITIES and ADD, '
      "in Java's order", () {
    const lines = [
      'CLASS:Loremaster|LEVEL:2|SKILLPOOL:0',
      'CLASSABILITIESLEVEL:Loremaster=1|HITPOINTS:4'
          '|SAVES:[SAVE:BONUS&pipe;PCLEVEL&pipe;Wizard&pipe;1]'
          '|ADD:[SPELLCASTER:Wizard|CHOICE:Wizard]|PRESTAT:INT=1|SKILLSGAINED:4|SKILLSREMAINING:0',
      'CLASSABILITIESLEVEL:Loremaster=2|SUBSTITUTIONLEVEL:Sage|HITPOINTS:3'
          '|SPECIALABILITIES:[SA:Secret]|ADD:[CLASSSKILLS:Lore,Ride|CHOICE:Lore]|SKILLSGAINED:4|SKILLSREMAINING:1',
    ];
    expect(saved(lines, 'CLASSABILITIESLEVEL:'), [lines[1], lines[2]]);
  });

  test("point 1: SPECIALTIES comes before PRESTAT, as Java", () {
    const l = 'CLASSABILITIESLEVEL:Wizard=1|HITPOINTS:4|SPECIALTIES:[SPECIALTY:Evocation]'
        '|PRESTAT:INT=1|SKILLSGAINED:4|SKILLSREMAINING:0';
    expect(saved(['CLASS:Wizard|LEVEL:1|SKILLPOOL:0', l], 'CLASSABILITIESLEVEL:'), [l]);
  });

  test("ac-check survivor: SPECIALTIES kept in its place between SAVES and SPECIALABILITIES, as Java's PCGVer2Creator", () {
    const l = 'CLASSABILITIESLEVEL:Wizard=1|HITPOINTS:4|SAVES:[SAVE:BONUS:CHECKS|Will|1]'
        '|SPECIALTIES:[SPECIALTY:Evocation]|SPECIALABILITIES:[SA:Summon Familiar]'
        '|PRESTAT:INT=1|SKILLSGAINED:4|SKILLSREMAINING:0';
    expect(saved(['CLASS:Wizard|LEVEL:1|SKILLPOOL:0', l], 'CLASSABILITIESLEVEL:'), [l]);
  });

  test('point 3: a DOMAIN line keeps DOMAINGRANTS and SOURCE', () {
    const l = 'DOMAIN:Sun|DOMAINGRANTS:Greater turning|SOURCE:[TYPE:PCClass|NAME:Cleric|LEVEL:1]';
    expect(saved([l], 'DOMAIN:'), [l]);
  });

  test('point 4: the Notes tab lines as read, empty ones too, while the notes are unchanged', () {
    const notes = [
      'NOTE:DM Notes|ID:2|PARENTID:-1|VALUE:',
      'NOTE:Hooks|ID:3|PARENTID:2|VALUE:The tower&nl;The well',
    ];
    expect(saved(notes, 'NOTE:'), notes);
    expect(saved(notes, 'NOTE:', change: (d) => d['notes'] = 'Rewritten'),
        ['NOTE:Character Sheet Notes|ID:1|PARENTID:-1|VALUE:Rewritten'], reason: 'edited in the app');
  });

  test("review F1: a legacy port file's multi-line note keeps its newline after a save and reload", () {
    // The port's old files (VERSION:8.00.00) wrote a newline as a literal
    // backslash-n; the save writes Java's version, so the raw line can't go back.
    final legacy = PCGCharacterIO.read(['VERSION:8.00.00', ..._head, r'NOTE:Notes|ID:1|PARENTID:-1|VALUE:line one\nline two'].join('\n'));
    expect(legacy.toJson()['notes'], 'line one\nline two');
    final again = PCGCharacterIO.read(PCGCharacterIO.write(legacy));
    expect(again.toJson()['notes'], 'line one\nline two');
  });

  test('point 6: SKILL OUTPUTORDER as read, not renumbered', () {
    const lines = [
      'SKILL:Craft (Untrained)|OUTPUTORDER:7|',
      'SKILL:Craft (Bows)|OUTPUTORDER:3|',
    ];
    expect(saved(lines, 'SKILL:'), lines);
  });
}
