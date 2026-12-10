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

// FP-89: spells as Java's sheets, on pcgen-java's own sample characters.
// - Domain "+1" slots (Java SpellSupportForPCClass.getBonusCastForLevelString):
//   3e_CleElf (Cleric 2, domains Law and Protection from the Cleric) has
//   cast="4", "3+1", "0" at levels 0, 1, 2 (csheets/3e_CleElf.xml).
//
// Opened from a temp copy; nothing saved (PCGCharacterIO.write in memory).
// Run:  flutter test --tags compat --run-skipped test/compat/fp89_spells_compat_test.dart
@Tags(['compat'])
library;

import 'dart:io';

import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';

Campaign? _campaign(String name) {
  final k = Globals.getCampaignKeyed(name);
  if (k != null) return k;
  final lower = name.toLowerCase();
  for (final c in Globals.getCampaignList()) {
    if (c.getDisplayName().toLowerCase() == lower || c.getKeyName().toLowerCase() == lower) return c;
  }
  return null;
}

final _loaded = <String>{};

Future<CharacterFacadeImpl> _open(String file, Directory tmp) async {
  final text = File('${pcgenJavaDir()}/code/testsuite/PCGfiles/$file').readAsStringSync();
  var gameMode = '';
  final camps = <Campaign>[];
  for (final l in text.split(RegExp(r'\r\n?|\n'))) {
    if (l.startsWith('GAMEMODE:')) gameMode = l.substring(9).trim();
    if (l.startsWith('CAMPAIGN:')) {
      for (final n in l.trim().substring(9).split('|CAMPAIGN:')) {
        camps.add(_campaign(n.trim())!);
      }
    }
  }
  final key = '$gameMode|${camps.map((c) => c.getKeyName()).join(',')}';
  if (_loaded.add(key)) {
    final loader = SourceFileLoader(NullDelegate(), camps, gameMode);
    await loader.run();
    registerLoadedSources(gameMode, loader.getDataSetFacade()!, camps.map((c) => c.getDisplayName()));
  }
  final f = File('${tmp.path}/$file')..writeAsStringSync(text);
  return (await CharacterFileIO.load(f.path, dataset: datasetRegistry[gameMode.toLowerCase()]))!;
}

void main() {
  late CharacterFacadeImpl cleElf, sWizSam, wizShar, ivan, bob, alice;
  late Directory tmp;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp89_compat_');
    expect(isForbiddenPath(tmp.path), isFalse);
    final printed = <String>[], refused = <String>[];
    await guardedZone(() async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();
      cleElf = await _open('3e_CleElf.pcg', tmp);
      sWizSam = await _open('3e_SWizSam.pcg', tmp);
      wizShar = await _open('3e_WizShar.pcg', tmp);
      ivan = await _open('35e_Ivan.pcg', tmp);
      bob = await _open('35e_Bob.pcg', tmp);
      alice = await _open('35e_Alice.pcg', tmp);
    }, printed: printed, refused: refused);
    expect(refused, isEmpty, reason: 'the check touched a real user folder');
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  test('3e_CleElf: the domain slot prints "3+1" at level 1, as Java', () {
    expect([for (var l = 0; l < 3; l++) cleElf.getCastString('Cleric', l)], ['4', '3+1', '0']);
    expect(cleElf.domainSourceClass('Law')?.getKeyName(), 'Cleric');
  });

  test("3e_CleElf: a DOMAIN line's DOMAINGRANTS and SOURCE are saved back as read", () {
    final out = PCGCharacterIO.write(cleElf);
    expect(out, contains('DOMAIN:Law|DOMAINGRANTS:You cast law spells at +1 caster level.'
        '|SOURCE:[TYPE:PCCLASS|NAME:CLERIC|LEVEL:1]'));
  });

  // Java's PlayerCharacter.calculateKnownSpellsForClassLevel: the Cleric
  // (KNOWNSPELLS:LEVEL=0|...|LEVEL=9) knows its whole list up to the highest
  // level it has slots for, less the spells its alignment prohibits, plus
  // its domains' spells as their own entries. csheets/3e_CleElf.xml lists
  // 12 at level 0 and 31 at level 1 (43), with Protection from Chaos (Law)
  // and Sanctuary (Protection) twice.
  test('3e_CleElf: the Cleric knows its whole list and its domain spells, as Java', () {
    List<String> at(int level) => [
          for (final s in cleElf.getKnownSpellEntries())
            if (s['class'] == 'Cleric' && s['level'] == level) s['name'] as String,
        ]..sort();
    expect(at(0), ['Create Water', 'Cure Minor Wounds', 'Detect Magic', 'Detect Poison', 'Guidance',
        'Inflict Minor Wounds', 'Light', 'Mending', 'Purify Food and Drink', 'Read Magic',
        'Resistance', 'Virtue']);
    expect(at(1), ['Bane', 'Bless', 'Bless Water', 'Cause Fear', 'Command', 'Comprehend Languages',
        'Cure Light Wounds', 'Deathwatch', 'Detect Chaos', 'Detect Evil', 'Detect Good',
        'Detect Law', 'Detect Undead', 'Divine Favor', 'Doom', 'Endure Elements',
        'Entropic Shield', 'Inflict Light Wounds', 'Invisibility to Undead', 'Magic Stone',
        'Magic Weapon', 'Obscuring Mist', 'Protection from Chaos', 'Protection from Chaos',
        'Protection from Evil', 'Random Action', 'Remove Fear', 'Sanctuary', 'Sanctuary',
        'Shield of Faith', 'Summon Monster I']);
    expect(at(2), isEmpty);
    // Worked out, not stored: the PCG gets no known-spell lines from them.
    expect(PCGCharacterIO.write(cleElf), isNot(contains('BOOK:Known Spells')));
  });

  // FP-89 part 2: the spell fields as Java's SpellMemToken, the Cleric 2's
  // values in csheets/3e_CleElf.xml. Range: the game mode's SPELLRANGE
  // formula at caster level 2; duration, effect and target: each "(...)"
  // worked out at caster level 2, "(D)" giving "[D]"; SOURCELEVEL: the
  // character's class and domain lists.
  test('3e_CleElf: the spell fields as Java prints them at caster level 2', () {
    Map<String, String> f(String name) =>
        cleElf.spellFields(cleElf.dataSet!.spells.firstWhere((s) => s.getKeyName() == name), classKey: 'Cleric');
    final water = f('Create Water');
    expect(water['RANGE'], 'Close (30 ft.)');
    expect(water['COMPONENTS'], 'V, S');
    expect(water['CASTINGTIME'], '1 action');
    expect(water['DURATION'], 'Instantaneous');
    expect(water['EFFECT'], 'Creates 4 gallons of pure water.');
    expect(water['TARGET'], 'Up to 4 gallons of water');
    expect(water['SR'], 'No');
    expect(water['DESCRIPTION'], 'Creates (CASTERLEVEL*2) gallons of pure water.');
    expect(water['SOURCELEVEL'], 'Clr0');
    expect(f('Light')['DURATION'], '20 minutes [D]');
    expect(f('Doom')['RANGE'], 'Medium (120 ft.)');
    expect(f('Bless')['SR'], 'Yes (Harmless)');
    expect(f('Sanctuary')['SOURCELEVEL'], 'Clr1, Protection1');
  });

  // Java's getBonusCastForLevelString for a specialist: "+" and
  // getSpecialtyKnownForLevel (the Transmuter's KNOWNSPELLSFROMSPECIALTY:1).
  // csheets/3e_SWizSam.xml: "3+1", "2+1", then "0"; a plain Wizard
  // (3e_WizShar) has no "+".
  test('3e_SWizSam: the specialist slot prints "3+1" and "2+1", as Java', () {
    expect([for (var l = 0; l < 3; l++) sWizSam.getCastString('Wizard', l)], ['3+1', '2+1', '0']);
    expect([for (var l = 0; l < 3; l++) wizShar.getCastString('Wizard', l)], ['3', '2', '0']);
  });

  // FP-89 part 2 (review R2): the CLASS line's PROHIBITED:Enchantment,Illusion
  // takes those schools' cantrips off the Transmuter's whole-list cantrips
  // (Daze, Ghost Sound), as csheets/3e_SWizSam.xml's 14.
  test("3e_SWizSam: the prohibited schools' cantrips are not known, as Java", () {
    expect([
      for (final s in sWizSam.getKnownSpellEntries())
        if (s['class'] == 'Wizard' && s['level'] == 0) s['name'] as String,
    ]..sort(), ['Arcane Mark', 'Dancing Lights', 'Detect Magic', 'Detect Poison', 'Disrupt Undead',
        'Flare', 'Light', 'Mage Hand', 'Mending', 'Open/Close', 'Prestidigitation', 'Ray of Frost',
        'Read Magic', 'Resistance']);
    expect(PCGCharacterIO.write(sWizSam), contains('|PROHIBITED:Enchantment,Illusion'));
  });

  // FP-89 5c: MonKee has no KNOWNSPELLS, but Java's applyDomain gives it
  // its domain Bar Ball's Fireball at level 1 (csheets/35e_Bob.xml: the
  // known block's one spell, SOURCELEVEL "Bar Ball1, Mon1", cast "8").
  test("35e_Bob: the Bar Ball domain's Fireball is known at level 1, as Java", () {
    expect([
      for (final s in bob.getKnownSpellEntries())
        if (s['class'] == 'MonKee') '${s['level']}:${s['name']}:${s['domain']}',
    ], ['1:Fireball:Bar Ball']);
    expect(bob.getCastString('MonKee', 1), '8');
    final fireball = bob.dataSet!.spells.firstWhere((s) => s.getKeyName() == 'Fireball');
    expect(bob.spellFields(fireball, classKey: 'MonKee')['SOURCELEVEL'], 'Bar Ball1, Mon1');
  });

  // FP-89 5c: Alice's feats ALICE ~ SPELLLEVEL Test (SPELLLEVEL:CLASS|Alice
  // Class=5|Alice Adds Spell Through SPELLLEVEL|...) and ALICE ~ SPELLKNOWN
  // Test (SPELLKNOWN:CLASS|Alice Class=1|Alice Known Spell). With the
  // class's KNOWNSPELLS:Alice Class Known Spell|LEVEL=5, Java knows three
  // (csheets/35e_Alice.xml): two at level 1, one at 5; not the level 8 one.
  test('35e_Alice: SPELLLEVEL and SPELLKNOWN on her feats, as Java', () {
    expect([
      for (final s in alice.getKnownSpellEntries())
        if (s['class'] == 'Alice Class') '${s['level']}:${s['name']}',
    ]..sort(), ['1:Alice Class Known Spell', '1:Alice Known Spell', '5:Alice Adds Spell Through SPELLLEVEL']);
    final sp = alice.dataSet!.spells.firstWhere((s) => s.getKeyName() == 'Alice Adds Spell Through SPELLLEVEL');
    expect(alice.spellFields(sp, classKey: 'Alice Class')['SOURCELEVEL'], 'Ali5');
  });

  test("3e_SWizSam: the class's SPECIALTIES is saved back as read", () {
    expect(PCGCharacterIO.write(sWizSam),
        contains('CLASSABILITIESLEVEL:Wizard=1|HITPOINTS:4|SPECIALTIES:[SPECIALTY:Transmutation]|SKILLSGAINED:'));
    expect(PCGCharacterIO.write(wizShar), isNot(contains('SPECIALTIES')));
  });

  // Feat Test-77 (ADD:SPELLCASTER|Sorcerer) is saved as
  // SAVE:BONUS&pipe;PCLEVEL&pipe;SORCERER&pipe;1: the Sorcerer 1 casts as a
  // Sorcerer 2, so level 1 is 4 + 1 (CHA 12) = 5 (csheets/35e_Ivan.xml).
  test('35e_Ivan: the saved ADD:SPELLCASTER bonus counts, level 1 per day 5 as Java', () {
    expect(ivan.getCastString('Sorcerer', 1), '5');
    expect(PCGCharacterIO.write(ivan),
        contains('|KEY:Test-77|TYPE:Test77|SAVE:BONUS&pipe;PCLEVEL&pipe;SORCERER&pipe;1|'));
  });
}
