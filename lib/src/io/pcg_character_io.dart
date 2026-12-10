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
//
// Based on PCGen (pcgen.org)

// PCGen PCG v2 character file format — read and write.
//
// Reference format from real PCGen files:
//   PCGVERSION:2.0
//   CAMPAIGN:Book1|CAMPAIGN:Book2
//   VERSION:6.09.07          ← PCGen app version (ignored on read)
//   STAT:STR|SCORE:16
//   ALIGN:LG
//   RACE:Human
//   CLASS:Fighter|SUBCLASS:None|LEVEL:5|...
//   CLASSABILITIESLEVEL:Fighter=1|HITPOINTS:10|SKILLSGAINED:2|...
//   SKILL:Climb|OUTPUTORDER:0|CLASSBOUGHT:[CLASS:Fighter|RANKS:5.0|COST:1|CLASSSKILL:Y]
//   ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Power Attack|TYPE:Combat|DESC:...
//   TEMPLATESAPPLIED:[NAME:Human]
//   EQUIPNAME:Longsword|OUTPUTORDER:0|COST:15.0|WT:4.0|QUANTITY:1.0
//   MONEY:0
//   CHARACTERBIO:text
//   CHARACTERDESC:text
//   SPELLBOOK:Class|TYPE:4
//   SPELLNAME:Fireball|TIMES:1|CLASS:Wizard|BOOK:Class|SPELLLEVEL:3|SOURCE:[TYPE:CLASS|NAME:Wizard]
//   NOTE:name|ID:1|PARENTID:-1|VALUE:text

import 'dart:io';
import 'package:flutter_pcgen/src/io/migration/migration_utils.dart';
import 'package:flutter_pcgen/src/io/migration/ability_migration.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/settings_handler.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/gender.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/entity_encoder.dart';
import 'package:flutter_pcgen/src/io/equip_sets.dart';

class PCGCharacterIO {
  static const String _pcgVersion = '2.0';
  /// The VERSION a new character is written with: the Java PCGen release
  /// the port matches (PCGenProp.properties VersionNumber at 798dca368e).
  static const String javaVersion = '6.09.08.RC1';

  // Flutter-PCGen extension tags — ignored by Java PCGen (unknown tags are silently skipped).
  // FLUTTERPCG_ prefix avoids collisions with any future official PCGen tags.
  static const String _tagUuid    = 'FLUTTERPCG_UUID';
  static const String _tagVersion = 'FLUTTERPCG_SAVEVERSION';
  static const String _tagSaved   = 'FLUTTERPCG_SAVED';
  // Native Java PCGen tag: PREVIEWVAR:key|value
  // Matches IOConstants.TAG_PREVIEWSHEETVAR in PCGVer2Creator/PCGVer2Parser.
  static const String _tagPreviewVar = 'PREVIEWVAR';

  // ---------------------------------------------------------------------------
  // Write
  // ---------------------------------------------------------------------------

  static String write(CharacterFacadeImpl character) {
    final buf = StringBuffer();
    final data = character.toJson();

    buf.writeln('PCGVERSION:2.0');

    // Flutter-PCGen extension tags (ignored by Java PCGen).
    // UUID: stable per character, regenerated only on copy/duplication.
    // SAVEVERSION: monotonically increasing save counter.
    // SAVED: ISO 8601 UTC timestamp of this save.
    final uuid        = character.ensureUuid();
    final saveVersion = character.incrementSaveVersion();
    final savedAt     = DateTime.now().toUtc().toIso8601String();
    buf.writeln('$_tagUuid:$uuid');
    buf.writeln('$_tagVersion:$saveVersion');
    buf.writeln('$_tagSaved:$savedAt');

    buf.writeln('# System Information');
    // Write campaigns as a single pipe-separated CAMPAIGN: line matching Java PCGen format:
    //   CAMPAIGN:Book1|CAMPAIGN:Book2|CAMPAIGN:Book3
    // Prefer the active dataset's campaign list; fall back to names stored on load.
    final campaignNames = (character.getActiveCampaignNames().isNotEmpty
        ? character.getActiveCampaignNames()
        : (data['campaignNames'] as List?)?.cast<String>() ?? []);
    final nonEmpty = campaignNames.where((n) => n.isNotEmpty).toList();
    if (nonEmpty.isNotEmpty) {
      // First segment has no prefix; subsequent segments use |CAMPAIGN: prefix.
      buf.writeln('CAMPAIGN:${nonEmpty.join('|CAMPAIGN:')}');
    } else {
      final single = data['campaignName'] as String? ?? '';
      if (single.isNotEmpty) buf.writeln('CAMPAIGN:$single');
    }
    // VERSION as read: the port runs none of Java's migrations, so the keys
    // in the file are still those of that version, and Java must see that
    // version to migrate them (PCGVer2Parser parseVersionLine). Likewise
    // CAMPAIGN keys are kept without Java's SourceMigration.getNewSourceKey.
    // - a new character (not read from a file): Java's own version;
    // - a file with no VERSION line: none, so Java still reads it as version
    //   0.0.0 (its default) and runs every migration, as on the original;
    // - the port's own old files (8.00.00): Java's version, since their keys
    //   came from the port's current data.
    final readSettings = data['pcgSettings'] as Map?;
    final readVersion = readSettings?['VERSION'] as String?;
    if (readSettings == null || readVersion?.trim() == legacyPortVersion) {
      buf.writeln('VERSION:$javaVersion');
    } else if (readVersion != null) {
      buf.writeln('VERSION:$readVersion');
    }
    // Java's order (PCGVer2Creator.createPCGString). Each setting is written
    // back as it was read; a character that never had one gets the default.
    String setting(String tag) => _setting(data, tag);
    // Unmodelled tags (rawTags), written back as read.
    void raw(String tag) {
      for (final v in ((data['pcgRaw'] as Map?)?[tag] as List?) ?? const []) {
        buf.writeln('$tag:$v');
      }
    }
    buf.writeln('ROLLMETHOD:${setting('ROLLMETHOD')}');
    buf.writeln('PURCHASEPOINTS:${setting('PURCHASEPOINTS')}');
    buf.writeln('CHARACTERTYPE:${setting('CHARACTERTYPE')}');
    buf.writeln('PREVIEWSHEET:${setting('PREVIEWSHEET')}');
    buf.writeln('POOLPOINTS:${setting('POOLPOINTS')}');
    buf.writeln('POOLPOINTSAVAIL:${setting('POOLPOINTSAVAIL')}');
    buf.writeln('GAMEMODE:${data['gameMode'] ?? '35e'}');
    buf.writeln('AUTOSPELLS:${setting('AUTOSPELLS')}');
    buf.writeln('USEHIGHERKNOWN:${setting('USEHIGHERKNOWN')}');
    buf.writeln('USEHIGHERPREPPED:${setting('USEHIGHERPREPPED')}');
    buf.writeln('LOADCOMPANIONS:${setting('LOADCOMPANIONS')}');
    buf.writeln('USETEMPMODS:${setting('USETEMPMODS')}');
    raw('OUTPUTSHEETHTML');
    raw('OUTPUTSHEETPDF');
    buf.writeln('SKILLSOUTPUTORDER:${setting('SKILLSOUTPUTORDER')}');
    buf.writeln('SKILLFILTER:${setting('SKILLFILTER')}');
    buf.writeln('IGNORECOST:${setting('IGNORECOST')}');
    buf.writeln('ALLOWDEBT:${setting('ALLOWDEBT')}');
    buf.writeln('AUTORESIZEGEAR:${setting('AUTORESIZEGEAR')}');
    buf.writeln();

    // Character bio
    buf.writeln('# Character Bio');
    // Java's order and form (PCGVer2Creator append*Line): every text goes
    // through EntityEncoder.encode; values are written back as read.
    String enc(String key) => EntityEncoder.encode(data[key]?.toString() ?? '');
    buf.writeln('CHARACTERNAME:${EntityEncoder.encode(character.getName())}');
    buf.writeln('TABNAME:${enc('tabName')}');
    buf.writeln('PLAYERNAME:${EntityEncoder.encode(character.getPlayersName())}');
    buf.writeln('HEIGHT:${data['height'] ?? 0}');
    buf.writeln('WEIGHT:${data['weight'] ?? 0}');
    buf.writeln('AGE:${data['age'] ?? 0}');
    // FP-164: Java's appendGenderLine writes getGenderObject().name(), so
    // never an empty value (a new character is Male).
    buf.writeln('GENDER:${EntityEncoder.encode(character.getGender())}');
    final handed = data['handed']?.toString() ?? '';
    buf.writeln('HANDED:${EntityEncoder.encode(handed.isEmpty ? 'Right' : handed)}');
    buf.writeln('SKINCOLOR:${enc('skinColor')}');
    buf.writeln('EYECOLOR:${enc('eyeColor')}');
    buf.writeln('HAIRCOLOR:${enc('hairColor')}');
    buf.writeln('HAIRSTYLE:${enc('hairStyle')}');
    buf.writeln('LOCATION:${enc('location')}');
    buf.writeln('CITY:${enc('city')}');
    buf.writeln('BIRTHDAY:${enc('birthday')}');
    buf.writeln('BIRTHPLACE:${enc('birthplace')}');
    buf.writeln('PERSONALITYTRAIT1:${enc('personalityTrait1')}');
    buf.writeln('PERSONALITYTRAIT2:${enc('personalityTrait2')}');
    buf.writeln('SPEECHPATTERN:${enc('speechTendency')}');
    buf.writeln('PHOBIAS:${enc('phobias')}');
    buf.writeln('INTERESTS:${enc('interests')}');
    buf.writeln('CATCHPHRASE:${enc('catchPhrase')}');
    buf.writeln('PORTRAIT:${enc('portraitPath')}');
    final thumb = data['portraitThumbnailRect']?.toString() ?? '';
    if (thumb.isNotEmpty) buf.writeln('PORTRAITTHUMBNAILRECT:$thumb');
    buf.writeln();

    // Attributes
    buf.writeln('# Character Attributes');
    final scores = data['statScores'] as Map? ?? {};
    for (final entry in scores.entries) {
      buf.writeln('STAT:${entry.key}|SCORE:${entry.value}');
    }
    final alignKey = data['alignmentKey'] as String? ?? '';
    if (alignKey.isNotEmpty) buf.writeln('ALIGN:$alignKey');
    final raceKey = data['raceKey'] as String? ?? '';
    if (raceKey.isNotEmpty) buf.writeln('RACE:$raceKey${data['raceLineRest'] as String? ?? ''}');
    final favoredClass = data['favoredClass']?.toString() ?? '';
    if (favoredClass.isNotEmpty) {
      buf.writeln('FAVOREDCLASS:${EntityEncoder.encode(favoredClass)}');
    }
    buf.writeln();

    // Classes
    final classLevels = data['classLevels'] as List? ?? [];
    buf.writeln('# Character Class(es)');
    if (classLevels.isNotEmpty) {
      final counts = <String, int>{};
      for (final l in classLevels) {
        if (l is Map) {
          final k = l['classKey'] as String? ?? '';
          counts[k] = (counts[k] ?? 0) + 1;
        }
      }
      final classSpellPart = data['classSpellPart'] as Map? ?? {};
      final classSkillPool = data['classSkillPool'] as Map? ?? {};
      final classSubClass = data['classSubClass'] as Map? ?? {};
      final classProhibited = data['classProhibited'] as Map? ?? {};
      // FP-84 (review F2): each level's skill points. A level read from a
      // file keeps its SKILLSGAINED; one the app added gets the points it
      // gave (skillPointsForNewLevel), as Java writes pcl.getSkillPointsGained.
      // SKILLSREMAINING (review N4): the counters add up to the facade's
      // points remaining, as Java's do, so a reload gives the same: the
      // facade's skillRemainingByLevel (FP-91: the points spent in the app
      // come off from the first level with points left, as Java's Skills
      // tab spends them; before, from the last levels). Before FP-84, a new
      // level was written 0 and 0, so it lost its points on a reload.
      final gainedOf = <int>[];
      final readRemaining = <int?>[];
      {
        final nums = <String, int>{};
        var charLevel = 0;
        for (final l in classLevels) {
          if (l is! Map) continue;
          charLevel++;
          final k = l['classKey'] as String? ?? '';
          final n = nums[k] = (nums[k] ?? 0) + 1;
          final isRead = CharacterFacadeImpl.levelRead(l);
          gainedOf.add((isRead ? (l['skillsGained'] as num?)?.toInt() : null) ??
              character.skillPointsForNewLevel(k, charLevel, n));
          readRemaining.add(isRead ? (l['skillsRemaining'] as num?)?.toInt() ?? 0 : null);
        }
      }
      final remainingOf = character.skillRemainingByLevel();
      // The CLASS lines (Java appendClassLines).
      final levelClass = <String>[
        for (final l in classLevels)
          if (l is Map) l['classKey'] as String? ?? '',
      ];
      for (final entry in counts.entries) {
        // SKILLPOOL: Java thePC.getSkillPool(pcClass), which buying a rank
        // lowers. FP-109: the pool as read, moved as much as this class's
        // levels' SKILLSREMAINING moved (before, it stayed as read, so a
        // save after buying ranks wrote SKILLPOOL:0 beside -1); a class the
        // port added: its levels' points remaining.
        // Java has two pools: this one (PlayerCharacter.getSkillPool, the
        // skillPoolFacet: the SKILLPOOL read, lowered by SkillRankControl
        // when a rank is bought) is what PCGVer2Creator writes; the sheet's
        // SKILLPOINTS uses PCClass.getSkillPool(pc), the levels' points left.
        // 35e_Bob: SKILLPOOL 4 written back, 5 on the sheet.
        var moved = 0, remaining = 0;
        for (var i = 0; i < levelClass.length; i++) {
          if (levelClass[i] != entry.key) continue;
          moved += remainingOf[i] - (readRemaining[i] ?? 0);
          remaining += remainingOf[i];
        }
        final readPool = (classSkillPool[entry.key] as num?)?.toInt();
        final pool = readPool == null ? remaining : readPool + moved;
        // Java PCGVer2Creator: |SUBCLASS:<key> when the class has one.
        final sub = classSubClass[entry.key] as String? ?? '';
        // SPELLBASE and CANCASTPERDAY as read; for a class the port added,
        // as Java: only when the class cannot cast.
        final spell = classSpellPart[entry.key] as String? ??
            (character.classCastsSpells(entry.key) ? '' : '|SPELLBASE:None|CANCASTPERDAY:');
        // FP-89 part 2 (FP-111 point 1): the specialist's prohibited
        // schools, written back as read after the spell part (Java
        // PCGVer2Creator: PROHIBITED, encoded).
        final prohibited = classProhibited[entry.key];
        buf.writeln('CLASS:${entry.key}${sub.isEmpty ? '' : '|SUBCLASS:$sub'}|LEVEL:${entry.value}'
            '|SKILLPOOL:$pool$spell'
            '${prohibited == null ? '' : '|PROHIBITED:${EntityEncoder.encode(prohibited.toString())}'}');
      }
      final levelNums = <String, int>{};
      var levelIndex = 0;
      for (final l in classLevels) {
        if (l is Map) {
          final k = l['classKey'] as String? ?? '';
          levelNums[k] = (levelNums[k] ?? 0) + 1;
          final n = levelNums[k]!;
          final hp = (l['hp'] as num?)?.toInt() ?? 0;
          final skillsGained = gainedOf[levelIndex];
          final skillsRemaining = remainingOf[levelIndex];
          levelIndex++;
          final statGains = l['statGains'] as Map? ?? {};
          // FP-111 point 1: as Java's PCGVer2Creator, SUBSTITUTIONLEVEL
          // before HITPOINTS; SAVES, SPECIALTIES, SPECIALABILITIES and ADD
          // (kept as read) after it, before PRESTAT. Before, SAVES, ADD and
          // the rest were dropped, and SPECIALTIES came after PRESTAT.
          final sub = l['subLevel'] as String?;
          final b2 = StringBuffer('CLASSABILITIESLEVEL:$k=$n${sub == null ? '' : '|$sub'}|HITPOINTS:$hp');
          final extras = l['extraParts'] as List?;
          // FP-89: the class's specialty, on its first level line (Java).
          final spec = (data['classSpecialty'] as Map?)?[k];
          if (extras != null) {
            for (final x in extras) {
              b2.write('|$x');
            }
          } else if (n == 1 && spec is String && spec.isNotEmpty) {
            b2.write('|SPECIALTIES:[SPECIALTY:$spec]');
          }
          final gainLines = l['statGainLines'] as List?;
          if (gainLines != null) {
            for (final g in gainLines) {
              b2.write('|PRESTAT:$g');
            }
          } else {
            for (final sg in statGains.entries) {
              b2.write('|PRESTAT:${sg.key}=${sg.value}');
            }
          }
          b2.write('|SKILLSGAINED:$skillsGained|SKILLSREMAINING:$skillsRemaining');
          buf.writeln(b2);
        }
      }
    }
    buf.writeln();

    // Experience
    buf.writeln('# Character Experience');
    buf.writeln('EXPERIENCE:${data['xp'] ?? 0}');
    buf.writeln('EXPERIENCETABLE:${data['xpTableName'] ?? 'Default'}');
    buf.writeln();

    // Templates — one TEMPLATESAPPLIED line per template (Java PCGen format)
    final templates = data['appliedTemplates'] as List? ?? [];
    buf.writeln('# Character Templates');
    // FP-75: a line read with more than its NAME (CHOSENTEMPLATE,
    // APPLIEDTO, ADD) is written back as read.
    final templateLines = data['templateLines'] as Map? ?? const {};
    for (final t in templates) {
      buf.writeln('TEMPLATESAPPLIED:[${templateLines[t] ?? 'NAME:$t'}]');
    }
    buf.writeln();

    // Region
    buf.writeln('# Character Region');
    buf.writeln('REGION:${setting('REGION')}');
    buf.writeln();

    // Skills — write all skills in saved order; zero-rank ones get trailing |
    final skillRanks = data['skillRanks'] as Map? ?? {};
    final skillList = data['skillList'] as List? ?? [];
    // Primary class (spell lines below)
    final primaryClass = classLevels.isNotEmpty && classLevels[0] is Map
        ? classLevels[0]['classKey'] as String? ?? '' : '';
    buf.writeln('# Character Skills');
    final writtenSkills = <String>{};
    int skillOrder = 1;
    // FP-111 point 6: the OUTPUTORDER read (Java's own, the sheet's skill
    // order); before, renumbered 1, 2, ..., so the order changed after a
    // reload (Craft (Untrained) ahead of its sub-skills).
    final readOrder = data['skillOutputOrder'] as Map? ?? const {};
    String outputOrder(String skill) {
      final o = readOrder[skill];
      skillOrder++;
      return o is int ? '$o' : '${skillOrder - 1}';
    }
    // FP-150: the skill's choices (Linguistics' languages), one
    // |ASSOCIATEDDATA:x each after the CLASSBOUGHT groups, as Java's
    // PCGVer2Creator.appendSkillLines. They were read but not written, so a
    // reload lost them (pf_Paladin: Linguistics(Varisian) became Linguistics).
    final skillAssoc = data['skillAssociations'] as Map? ?? const {};
    String assocText(String skill) => [
          for (final a in (skillAssoc[skill] as List?) ?? const []) '|ASSOCIATEDDATA:${EntityEncoder.encode('$a')}',
        ].join();
    for (final sn in skillList) {
      final skillName = sn.toString();
      writtenSkills.add(skillName);
      final rank = (skillRanks[skillName] as num?)?.toDouble() ?? 0.0;
      if (rank > 0) {
        final cb = _classBoughtText(skillName, character);
        buf.writeln('SKILL:$skillName|OUTPUTORDER:${outputOrder(skillName)}$cb${assocText(skillName)}');
      } else {
        buf.writeln('SKILL:$skillName|OUTPUTORDER:${outputOrder(skillName)}|${assocText(skillName)}');
      }
    }
    // Any skills with ranks not in the skill list (e.g. added after load)
    for (final entry in skillRanks.entries) {
      final skillName = entry.key.toString();
      if (writtenSkills.contains(skillName)) continue;
      final rank = (entry.value as num?)?.toDouble() ?? 0.0;
      if (rank > 0) {
        final cb = _classBoughtText(skillName, character);
        buf.writeln('SKILL:$skillName|OUTPUTORDER:${outputOrder(skillName)}$cb');
      }
    }
    buf.writeln();

    // Languages
    final languages = data['languageKeys'] as List? ?? [];
    buf.writeln('# Character Languages');
    if (languages.isNotEmpty) buf.writeln('LANGUAGE:${languages.join('|LANGUAGE:')}');
    buf.writeln();

    // Feats / Abilities
    final selectedAbilities = data['selectedAbilities'] as Map? ?? {};
    final abilityTypes = data['abilityTypes'] as Map? ?? {};
    final abilityDescs = data['abilityDescs'] as Map? ?? {};
    buf.writeln('# Character Feats');
    buf.writeln('FEATPOOL:${setting('FEATPOOL')}');
    buf.writeln();
    buf.writeln('# Character Abilities');
    // Java PCGVer2Creator.appendAbilityLines: one group per pool category
    // (the ability category it was chosen in, e.g. "Combat Feat"), sorted
    // by key, each followed by its USERPOOL line; CATEGORY: is the
    // ability's own category (e.g. FEAT). The port keeps a selection under
    // its own category, and its pool in abilityPools when the two differ
    // (FP-50; before, the pool was written as the category).
    final abilityPools = data['abilityPools'] as Map? ?? const {};
    final abilityNatures = data['abilityNatures'] as Map? ?? const {};
    final byPool = <String, List<(String, String)>>{};
    for (final catEntry in selectedAbilities.entries) {
      final category = catEntry.key as String;
      final keys = catEntry.value;
      if (keys is! List) continue;
      for (final stored in keys) {
        final s = stored.toString();
        final pool = abilityPools['$category|$s'] as String? ?? category;
        byPool.putIfAbsent(pool, () => []).add((category, s));
      }
    }
    for (final pool in byPool.keys.toList()..sort()) {
      for (final (category, s) in sortedPoolAbilities(byPool[pool]!)) {
        final sep = s.indexOf('|');
        final abilKey   = sep > 0 ? s.substring(0, sep) : s;
        final appliedTo = sep > 0 ? s.substring(sep + 1) : '';
        // FP-111 (R3): Java writes APPLIEDTO: for every MULT:YES ability,
        // empty too (*LANGBONUS); kept when read so, else from the data.
        final appliedEmpty = (data['abilityAppliedEmpty'] as List?)?.contains('$category|$s') ?? false;
        final mult = appliedTo.isEmpty && !appliedEmpty &&
            (character.dataSet?.findAbility(category, abilKey)?.isMult() ?? false);
        // FP-171: each choice through EntityEncoder.encode, joined by
        // commas (PCGVer2Creator.writeAbilityToBuffer); the comma is not
        // encoded, so encoding the joined choices is the same.
        final appliedToPart =
            appliedTo.isNotEmpty || appliedEmpty || mult ? '|APPLIEDTO:${EntityEncoder.encode(appliedTo)}' : '';
        final abilType = abilityTypes[abilKey] as String? ?? '';
        final abilDesc = abilityDescs[abilKey] as String? ?? '';
        final typePart = abilType.isNotEmpty ? '|TYPE:$abilType' : '|TYPE:';
        final nature = abilityNatures['$category|$s'] as String? ?? 'NORMAL';
        // FP-89: the line's SAVE: entries, as read (Java writes them after
        // TYPE).
        final saves = ((data['abilitySaves'] as Map?)?['$category|$s'] as List?) ?? const [];
        final savePart = saves.map((v) => '|SAVE:$v').join();
        // FP-111 point 2: Java writes a virtual ability once per saved
        // selection (its "TODO write each CNAbility only once"), so a
        // *LANGBONUS line can be there twice; as many times as read.
        final times = 1 + (((data['abilityRepeats'] as Map?)?['$category|$s'] as int?) ?? 0);
        for (var i = 0; i < times; i++) {
          buf.writeln('ABILITY:$pool|TYPE:$nature|CATEGORY:$category'
              '|KEY:$abilKey$appliedToPart$typePart$savePart|DESC:$abilDesc');
        }
      }
      buf.writeln('USERPOOL:$pool|POOLPOINTS:0.0');
    }
    buf.writeln();

    // Weapon proficiencies. FP-167b: as Java's appendWeaponProficiencyLines:
    // the keys of the proficiencies held (getSortedWeaponProfs), encoded, 10
    // a line; then each source's bonus weapon picks (race, templates,
    // classes) with its SOURCE. Before, both were written back as read, so
    // stale names stayed. Without data (nothing worked out), as read.
    final heldKeys = character.sortedWeaponProfKeys();
    final weaponProfs = heldKeys ?? (data['weaponProfs'] as List? ?? []);
    String profEnc(Object w) => heldKeys == null ? '$w' : EntityEncoder.encode('$w');
    buf.writeln('# Character Weapon proficiencies');
    for (int i = 0; i < weaponProfs.length; i += 10) {
      final chunk = weaponProfs.skip(i).take(10);
      buf.writeln('WEAPONPROF:[${chunk.map((w) => 'WEAPON:${profEnc(w)}').join('|')}]');
    }
    if (heldKeys == null) {
      for (final l in (data['weaponProfSourceLines'] as List?) ?? const []) {
        buf.writeln('WEAPONPROF:$l');
      }
    } else {
      // Java writes `size / 10 + 1` lines a source, so an empty extra line
      // after exactly 10; that empty line is not written here.
      for (final p in character.bonusWeaponProfPicks()) {
        for (int i = 0; i < p.profs.length; i += 10) {
          final chunk = p.profs.skip(i).take(10);
          buf.writeln('WEAPONPROF:[${chunk.map((w) => 'WEAPON:${EntityEncoder.encode(w.getKeyName())}').join('|')}]'
              '|SOURCE:[TYPE:${p.type}|NAME:${p.key}]');
        }
      }
    }
    buf.writeln();

    // Equipment
    final gear = data['gear'] as List? ?? [];
    final funds = (data['funds'] as num?)?.toDouble() ?? 0.0;
    buf.writeln('# Character Equipment');
    // FP-109: as read while the amount is the same (Java writes its
    // BigDecimal, e.g. 77.2699999999999960209606797434389591217041015625;
    // rounded to 77.27, the sheet's gold changed after a reload).
    final fundsText = data['fundsText'] as String?;
    buf.writeln('MONEY:${fundsText != null && double.tryParse(fundsText) == funds ? fundsText : funds.toStringAsFixed(2)}');
    // EQUIPNAME — inventory definition
    if (gear.isNotEmpty) {
      int eqOrder = 1;
      for (final item in gear) {
        if (item is! Map) continue;
        final name = item['name'] as String? ?? '';
        final qty  = (item['qty']    as num?)?.toInt()    ?? 1;
        final cost = (item['cost']   as num?)?.toDouble() ?? 0.0;
        final wt   = (item['weight'] as num?)?.toDouble() ?? 0.0;
        // FP-109: as Java's appendEquipmentLines. OUTPUTORDER is the item's
        // own (it was renumbered 1, 2, ...); COST, WT and QUANTITY as read
        // while the value is the same (Java's BigDecimal cost "250" was
        // written "250.0"); NOTE as read (it was written empty); and the
        // CUSTOMIZATION:[BASEITEM:x|DATA:y] part as read, which was left
        // out, so a customised item (magic armour, a stat item) lost its
        // base item and gave nothing after a reload.
        final order = (item['outputOrder'] as num?)?.toInt() ?? eqOrder;
        eqOrder++;
        String asRead(String key, num value, String written) {
          final t = item[key] as String?;
          return t != null && double.tryParse(t) == value.toDouble() ? t : written;
        }
        final note = item['note'] as String? ?? '';
        final custom = item['customization'] as String?;
        buf.writeln('EQUIPNAME:$name|OUTPUTORDER:$order'
            '|COST:${asRead('costText', cost, '$cost')}'
            '|WT:${asRead('weightText', wt, '$wt')}'
            '|QUANTITY:${asRead('qtyText', qty, '$qty.0')}'
            '|NOTE:$note'
            '${custom == null ? '' : '|CUSTOMIZATION:[$custom]'}');
      }
    }
    // EQUIPSET lines: every set as read, the active one made again from the
    // equipped state if that changed (FP-45, Java appendEquipmentSetLines).
    final (setLines, calcSet) = EquipSets.linesForSave(data);
    for (final l in setLines) {
      buf.writeln('EQUIPSET:$l');
    }
    buf.writeln('CALCEQUIPSET:$calcSet');
    buf.writeln();

    // Temporary Bonuses (section header only — our manual bonuses don't map to PCGen format)
    buf.writeln('# Temporary Bonuses');
    buf.writeln();
    buf.writeln('# EquipSet Temp Bonuses');
    raw('EQSETBONUS');
    buf.writeln();

    // Deity & Domains
    final deityKey = data['deityKey'] as String? ?? '';
    buf.writeln('# Character Deity/Domain');
    if (deityKey.isNotEmpty) buf.writeln('DEITY:$deityKey');
    final selectedDomains = data['selectedDomains'] as List? ?? [];
    // FP-89: the rest of a read DOMAIN line (DOMAINGRANTS, SOURCE, ...) is
    // written back as read; before, only the name was kept.
    final domainRest = data['domainLineRest'] as Map? ?? const {};
    for (final d in selectedDomains) {
      final rest = domainRest[d];
      var line = rest is String ? rest : '';
      // FP-89 review F1: Java's parseDomainLine drops a domain with no
      // SOURCE ("Domain not added due to no source"). A line without one
      // (a pre-FP-89 port save, a domain added before any class level) gets
      // the domain's class, as Java's getDomainSourcePcgString writes it
      // (LEVEL only when known).
      if (!RegExp(r'(^|\|)SOURCE:', caseSensitive: false).hasMatch(line)) {
        final cls = character.domainSourceClass(d.toString());
        if (cls != null) {
          final dflt = data['defaultDomainSource'];
          final level = dflt is Map && dflt['class'] == cls.getKeyName() ? dflt['level'] : null;
          final src = 'SOURCE:[TYPE:PCClass|NAME:${cls.getKeyName()}${level == null ? '' : '|LEVEL:$level'}]';
          line = line.isEmpty ? src : '$line|$src';
        }
      }
      buf.writeln(line.isNotEmpty ? 'DOMAIN:$d|$line' : 'DOMAIN:$d');
    }
    buf.writeln();

    // Spells
    buf.writeln('# Character Spells Information');
    for (final l in spellLines(data, primaryClass)) {
      buf.writeln(l);
    }
    raw('SPELLLIST');
    buf.writeln();

    // Bio / Description
    buf.writeln('# Character Description/Bio/History');
    buf.writeln('CHARACTERBIO:${enc('biography')}');
    buf.writeln('CHARACTERDESC:${enc('appearance')}');
    buf.writeln('CHARACTERCOMP:${enc('characterComp')}');
    buf.writeln('CHARACTERASSET:${enc('characterAsset')}');
    buf.writeln('CHARACTERMAGIC:${enc('characterMagic')}');
    buf.writeln('CHARACTERDMNOTES:${enc('characterDmNotes')}');
    buf.writeln();

    // Kits
    buf.writeln('# Kits');
    raw('KIT');
    buf.writeln();

    // Companions
    final companions = data['companions'] as List? ?? [];
    buf.writeln('# Character Master/Follower');
    raw('MASTER');
    for (final c in companions) {
      if (c is! Map) continue;
      final cName = c['name'] as String? ?? '';
      final cType = c['type'] as String? ?? 'Familiar';
      final cRace = c['race'] as String? ?? '';
      final cFile = c['file'] as String? ?? '';
      // FP-63: as Java's appendFollowerLines: the texts encoded, the race
      // key in capitals, HITDICE as read, FILE: always (empty when none).
      String enc(String s) => EntityEncoder.encode(s);
      final b2 = StringBuffer('FOLLOWER:${enc(cName)}|TYPE:${enc(cType)}');
      if (cRace.isNotEmpty) b2.write('|RACE:${enc(cRace.toUpperCase())}');
      b2.write('|HITDICE:${(c['hitDice'] as num?)?.toInt() ?? 0}');
      b2.write('|FILE:${enc(cFile)}');
      buf.writeln(b2);
    }
    buf.writeln();

    // Notes
    final notes = data['notes'] as String? ?? '';
    buf.writeln('# Character Notes Tab');
    // FP-111 point 4: the NOTE lines as read (Java's NoteItems: name, ID,
    // PARENTID, VALUE; empty ones too) while the notes are unchanged;
    // before, one line with the texts joined.
    final noteLines = data['noteLines'] as List?;
    if (noteLines != null && noteLines.isNotEmpty && notes == (data['notesRead'] as String? ?? '')) {
      for (final n in noteLines) {
        buf.writeln('NOTE:$n');
      }
    } else if (notes.isNotEmpty) {
      buf.writeln('NOTE:Character Sheet Notes|ID:1|PARENTID:-1|VALUE:${EntityEncoder.encode(notes)}');
    }
    buf.writeln();

    // Active temporary bonuses in native Java PCGen TEMPBONUS format.
    final tempBonuses = data['tempBonuses'];
    if (tempBonuses is List) {
      for (final entry in tempBonuses) {
        if (entry is! Map) continue;
        // FP-75: a switched-off bonus is written too, with TBACTIVE:N, as
        // Java's PCGVer2Creator (it was dropped).
        final active    = entry['active'] as bool? ?? true;
        final rawSource = entry['rawSource'] as String?;
        final name      = entry['name'] as String? ?? '';
        final source    = rawSource ?? 'SPELL=$name';
        final bonuses   = entry['bonuses'] as List? ?? [];
        if (bonuses.isEmpty) continue;
        // FP-127: the bonus's target as read (Java writes the item's
        // name); it was always PC.
        final sb = StringBuffer('TEMPBONUS:$source|TBTARGET:${entry['target'] as String? ?? 'PC'}');
        if (!active) sb.write('|TBACTIVE:N');
        for (final b in bonuses) {
          if (b is! Map) continue;
          final category  = b['category'] as String? ?? '';
          final targets   = (b['targets'] as List?)?.join(',') ?? b['target'] as String? ?? '';
          final formula   = b['formula'] as String? ?? '0';
          final bonusType = b['bonusType'] as String? ?? '';
          // Pipe chars inside the bonus value must be escaped as &pipe;,
          // TYPE too (FP-109: it was written after a plain |, so a reload
          // lost the type: Mage Armor's ARMOR bonus then counted in touch
          // AC). A bonus read from a file is written back as read (the
          // reader drops .REPLACE and .STACK from the type).
          final typeSuffix = bonusType.isNotEmpty ? '&pipe;TYPE=$bonusType' : '';
          final raw = b['raw'] as String?;
          sb.write('|TBBONUS:${raw ?? '$category&pipe;$targets&pipe;$formula$typeSuffix'}');
        }
        buf.writeln(sb.toString());
      }
      buf.writeln();
    }

    // Sheet input variables (ammo checkboxes, spell slots, PC.HP, etc.)
    // Native Java PCGen format: PREVIEWVAR:key|value
    //   PREVIEWVAR:key|value   (matches IOConstants.TAG_PREVIEWSHEETVAR)
    final sheetVars = data['sheetVars'];
    if (sheetVars is Map && sheetVars.isNotEmpty) {
      sheetVars.forEach((k, v) {
        if (k.toString().isNotEmpty && v.toString().isNotEmpty) {
          buf.writeln('$_tagPreviewVar:$k|$v');
        }
      });
      buf.writeln();
    }

    // Age Set
    buf.writeln('# Age Set Selections');
    buf.writeln('AGESET:${setting('AGESET')}');
    buf.writeln();

    // Campaign History
    buf.writeln('# Campaign History');
    raw('CHRONICLEENTRY');
    buf.writeln();

    // SUPPRESSBIOFIELDS is not written: Java 6.09 neither reads nor writes it.

    return buf.toString();
  }

  /// Tags Java writes that the port does not model. Each is kept as read and
  /// written back unchanged where PCGVer2Creator puts it: OUTPUTSHEET* after
  /// USETEMPMODS, EQSETBONUS under EquipSet Temp Bonuses, SPELLLIST after
  /// the spells, KIT under Kits, MASTER before the followers and
  /// CHRONICLEENTRY under Campaign History.
  static const List<String> rawTags = [
    'OUTPUTSHEETHTML', 'OUTPUTSHEETPDF', 'EQSETBONUS', 'SPELLLIST', 'KIT',
    'MASTER', 'CHRONICLEENTRY',
  ];

  /// What the writer puts for each settings tag when the character has no
  /// value read from a file (a new character): the values the port wrote
  /// before FP-10.
  static const Map<String, String> settingDefaults = {
    'ROLLMETHOD': '3|EXPRESSION:roll(4,6,top(3))',
    'PURCHASEPOINTS': 'N',
    'CHARACTERTYPE': 'PC',
    'PREVIEWSHEET': 'Standard.htm.ftl',
    'POOLPOINTS': '0',
    'POOLPOINTSAVAIL': '-1',
    'AUTOSPELLS': 'Y',
    'USEHIGHERKNOWN': 'N',
    'USEHIGHERPREPPED': 'N',
    'LOADCOMPANIONS': 'N',
    'USETEMPMODS': 'Y',
    'SKILLSOUTPUTORDER': '0',
    'SKILLFILTER': '2',
    'IGNORECOST': 'N',
    'ALLOWDEBT': 'N',
    'AUTORESIZEGEAR': 'Y',
    'FEATPOOL': '0.0',
    'AGESET': '1:0:0:0:0:0:0:0:0:0',
    'REGION': 'None',
  };

  /// The value of a settings tag as read, else its default.
  /// FP-84: a skill's CLASSBOUGHT groups for the save (Java PCGVer2Creator
  /// writes one group per class): the facade's [skillGroupsNow], the ones
  /// the points spent count. The groups read stay as written; ranks added in
  /// the app are one more group with the skill's COST and CLASSSKILL now
  /// (review F2: before, one group COST:1|CLASSSKILL:Y, so a cross-class
  /// skill reloaded at half its cost). A group with no class is not written.
  static String _classBoughtText(String skillName, CharacterFacadeImpl character) {
    final groups = character.skillGroupsNow(skillName)
        .where((g) => !g.startsWith('CLASSBOUGHT:[CLASS:|'));
    return groups.isEmpty ? '' : '|${groups.join('|')}';
  }

  static String _setting(Map<String, dynamic> data, String tag) {
    final read = (data['pcgSettings'] as Map?)?[tag];
    // FP-96 review N1: a new character's ALLOWDEBT is the preference
    // GearTab.allowDebt, as Java's PlayerCharacter.isAllowDebt.
    if (read == null && tag == 'ALLOWDEBT') return SettingsHandler.getGearTab_AllowDebt() ? 'Y' : 'N';
    return read?.toString() ?? settingDefaults[tag] ?? '';
  }

  // ---------------------------------------------------------------------------
  // Read
  // ---------------------------------------------------------------------------

  /// [path] is the file's own path and [pcgDir] the characters folder, for
  /// finding a FOLLOWER's file as Java does (FP-63); without them no
  /// follower file is found.
  /// [openCharacters] are the characters already open (Java's
  /// Globals.getPCList): a companion's MASTER is looked for among them, by
  /// its FILE then by its name (Java getMasterPC), and the master's
  /// companion mods apply to it only then (FP-63 part B).
  static CharacterFacadeImpl read(String content,
      {dynamic dataset, String? path, String? pcgDir, List<CharacterFacadeImpl>? openCharacters}) {
    final data = <String, dynamic>{
      'name': '', 'tabName': '', 'fileName': null, 'modified': false,
      'playerName': '', 'gender': '', 'age': 0,
      'height': 0, 'weight': 0, 'eyeColor': '', 'hairColor': '', 'skinColor': '',
      // FP-92 (A4): no current HP unless the file has PC.HP. Java's PCG has
      // none by default, and the 0 here made the Summary show "0 / max";
      // the facade's getHP() gives max HP when it is unset.
      'xp': 0, 'funds': 0.0,
      'biography': '', 'appearance': '', 'notes': '',
      'raceKey': '', 'alignmentKey': '', 'deityKey': '',
      'gameMode': '35e', 'campaignName': '', 'campaignNames': <String>[],
      'charUuid': '', 'saveVersion': 0, 'savedAt': '',
      'statScores': <String, dynamic>{},
      'classLevels': <dynamic>[],
      'classSpellBase': <String, String>{},
      'classSpellSlots': <String, List<int>>{},
      'skillRanks': <String, dynamic>{},
      'skillList': <String>[],           // all skill names in file order
      'skillClassBought': <String, String>{}, // skill → class that bought ranks
      'weaponProfs': <String>[],         // raw WEAPONPROF weapon names
      'selectedAbilities': <String, dynamic>{},
      'abilityDescs': <String, String>{}, // key → DESC text from ABILITY: lines
      'abilityTypes': <String, String>{}, // key → TYPE from ABILITY: lines
      'selectedDomains': <String>[],
      'appliedTemplates': <String>[],
      'languageKeys': <String>[],
      'gear': <dynamic>[],
      'equippedSlots': <String, String>{},
      'carriedItems': <String>[],              // item keys carried but not in a body slot
      'containerContents': <String, List<String>>{}, // containerItemName → [itemNames]
      'abilityChoices': <String, String>{},
      'companions': <dynamic>[],
      'tempBonuses': <dynamic>[],
      'knownSpells': <dynamic>[],
      'preparedSpells': <dynamic>[],
      'pcgSettings': <String, String>{}, // settings tag -> value, as read
      'pcgRaw': <String, List<String>>{}, // unmodelled tag -> values, as read
    };

    // Temp: class summary from CLASS: lines (fallback if no CLASSABILITIESLEVEL)
    final classSummary = <String, int>{};
    bool hasClassAbilityLines = false;

    // Equipment set tracking — resolved after full parse
    final readEquipSets = <Map<String, dynamic>>[]; // every EQUIPSET line
    String calcEquipSet = '0.1';

    final legacyPort = isLegacyPortFile(content);
    for (final rawLine in content.split('\n')) {
      // Only the \r of a CRLF file is stripped: Java's readLine keeps trailing
      // spaces, and a bio or raw line must be written back as read.
      final line = rawLine.endsWith('\r')
          ? rawLine.substring(0, rawLine.length - 1)
          : rawLine;
      if (line.isEmpty || line.startsWith('#')) continue;

      final colonIdx = line.indexOf(':');
      if (colonIdx < 0) continue;

      final key   = line.substring(0, colonIdx).toUpperCase();
      final value = line.substring(colonIdx + 1);

      switch (key) {
        case 'FLUTTERPCG_UUID':
          data['charUuid'] = value.trim();
          break;
        case 'FLUTTERPCG_SAVEVERSION':
          data['saveVersion'] = int.tryParse(value.trim()) ?? 0;
          break;
        case 'FLUTTERPCG_SAVED':
          data['savedAt'] = value.trim();
          break;
        case 'PCGVERSION':
          break; // always written as 2.0, as Java does
        case 'VERSION':
          (data['pcgSettings'] as Map<String, String>)['VERSION'] = value;
          break;
        case 'GAMEMODE':
          data['gameMode'] = value.trim();
          break;
        // Settings the port does not model: kept as read and written back
        // (Java reads each one into the character and writes it back).
        case 'ROLLMETHOD':
        case 'PURCHASEPOINTS':
        case 'CHARACTERTYPE':
        case 'PREVIEWSHEET':
        case 'POOLPOINTS':
        case 'POOLPOINTSAVAIL':
        case 'AUTOSPELLS':
        case 'USEHIGHERKNOWN':
        case 'USEHIGHERPREPPED':
        case 'LOADCOMPANIONS':
        case 'USETEMPMODS':
        case 'SKILLSOUTPUTORDER':
        case 'SKILLFILTER':
        case 'IGNORECOST':
        case 'ALLOWDEBT':
        case 'AUTORESIZEGEAR':
        case 'FEATPOOL':
        case 'AGESET':
        case 'REGION':
          (data['pcgSettings'] as Map<String, String>)[key] = value;
          break;
        case 'TABLABEL':
        case 'AUTOSORTGEAR':
        case 'SUPPRESSBIOFIELDS':
          break; // not Java 6.09 tags: Java ignores them and does not write them
        case 'CALCEQUIPSET':
          calcEquipSet = value.trim();
          break;
        case 'EQUIPSET':
          // Format: SlotName|ID:x.y.z|VALUE:ItemName|QUANTITY:n.0|...
          // Every line is kept as read (FP-45).
          readEquipSets.add(EquipSets.parseLine(value));
          break;
        case 'WEAPONPROF':
          // WEAPONPROF:[WEAPON:Longsword|WEAPON:Dagger|...]
          {
            final profs = data['weaponProfs'] as List;
            // FP-150: a line with |SOURCE: holds a source's bonus weapons,
            // which the full list has already (Java writes both). It was
            // added to the list, so a save wrote those weapons twice and
            // lost the SOURCE line (35e_Bob's Template Weapon Test).
            final close = value.indexOf(']');
            final sourced = close >= 0 && value.substring(close + 1).toUpperCase().startsWith('|SOURCE:');
            if (sourced) ((data['weaponProfSourceLines'] ??= <String>[]) as List).add(value);
            final matches = RegExp(r'WEAPON:([^|\]]+)').allMatches(close >= 0 ? value.substring(0, close) : value);
            for (final m in matches) {
              final w = m.group(1)!.trim();
              if (!sourced || !profs.contains(w)) profs.add(w);
            }
          }
          break;
        case 'USERPOOL':
          break;
        // Bio texts: Java's PCGVer2Parser decodes each with
        // EntityEncoder.decode and does not trim.
        case 'LOCATION':          data['location']          = EntityEncoder.decode(value); break;
        case 'CITY':              data['city']              = EntityEncoder.decode(value); break;
        case 'BIRTHDAY':          data['birthday']          = EntityEncoder.decode(value); break;
        case 'BIRTHPLACE':        data['birthplace']        = EntityEncoder.decode(value); break;
        case 'HAIRSTYLE':         data['hairStyle']         = EntityEncoder.decode(value); break;
        case 'PERSONALITYTRAIT1': data['personalityTrait1'] = EntityEncoder.decode(value); break;
        case 'PERSONALITYTRAIT2': data['personalityTrait2'] = EntityEncoder.decode(value); break;
        case 'SPEECHPATTERN':     data['speechTendency']    = EntityEncoder.decode(value); break;
        case 'PHOBIAS':           data['phobias']           = EntityEncoder.decode(value); break;
        case 'INTERESTS':         data['interests']         = EntityEncoder.decode(value); break;
        case 'CATCHPHRASE':       data['catchPhrase']       = EntityEncoder.decode(value); break;
        case 'PORTRAIT':          data['portraitPath']      = EntityEncoder.decode(value); break;
        case 'PORTRAITTHUMBNAILRECT': data['portraitThumbnailRect'] = value; break;
        case 'SPELLBOOK':
          // FP-68: `SPELLBOOK:<name>|TYPE:<n>[|AUTOADDKNOWN:Y]`, kept as read
          // (Java PCGVer2Creator.appendSpellBookLines).
          ((data['spellBooks'] ??= <dynamic>[]) as List).add(value.trim());
          break;

        case 'CHARACTERNAME':
        case 'NAME':
          data['name'] = _text(value, legacyPort);
          break;
        case 'TABNAME':
          data['tabName'] = EntityEncoder.decode(value);
          break;
        case 'PLAYERNAME':
          data['playerName'] = _text(value, legacyPort);
          break;
        case 'AGE':
          data['age'] = int.tryParse(value.trim()) ?? 0;
          break;
        case 'GENDER':
          // FP-164: Java's parseGenderLine: M, F or a gender's name, else
          // Male (Java also warns "Gender could not be found").
          data['gender'] = Gender.fromPcg(EntityEncoder.decode(value)).javaName;
          break;
        case 'HANDED':
          data['handed'] = EntityEncoder.decode(value).trim();
          break;
        case 'FAVOREDCLASS':
          data['favoredClass'] = EntityEncoder.decode(value).trim();
          break;
        case 'HEIGHT':
          data['height'] = int.tryParse(value.trim()) ?? 0;
          break;
        case 'WEIGHT':
          data['weight'] = int.tryParse(value.trim()) ?? 0;
          break;
        case 'EYECOLOR':
          data['eyeColor'] = EntityEncoder.decode(value);
          break;
        case 'HAIRCOLOR':
          data['hairColor'] = EntityEncoder.decode(value);
          break;
        case 'SKINCOLOR':
          data['skinColor'] = EntityEncoder.decode(value);
          break;
        case 'STAT':
          _readStat(data, value);
          break;
        case 'ALIGN':
        case 'ALIGNMENT':
          data['alignmentKey'] = value.trim();
          break;
        case 'RACE':
          // FP-68: `RACE:Alice Race|APPLIEDTO:Alice Class` (the race's CHOOSE
          // choice): the key is before the first '|'. Before, the whole line
          // was the key, so no race was found (no speed, size or traits).
          // The rest is kept and written back as read.
          final v = value.trim();
          final bar = v.indexOf('|');
          data['raceKey'] = bar < 0 ? v : v.substring(0, bar);
          if (bar >= 0) data['raceLineRest'] = v.substring(bar);
          break;
        case 'DEITY':
          final d = value.trim();
          if (d != 'None' && d.isNotEmpty) data['deityKey'] = d;
          break;
        case 'CLASS':
          _readClassSummary(data, classSummary, value);
          break;
        case 'CLASSABILITIESLEVEL':
          hasClassAbilityLines = true;
          _readClassAbilitiesLevel(data, value);
          break;
        case 'EXPERIENCE':
          data['xp'] = int.tryParse(value.trim()) ?? 0;
          break;
        case 'TEMPLATESAPPLIED':
          _readTemplates(data, value);
          break;
        case 'SKILL':
          _readSkill(data, value);
          break;
        case 'CAMPAIGN':
          // Java writes one line, CAMPAIGN:<key>|CAMPAIGN:<key>..., and reads
          // each element's text as a campaign KEY (PCGVer2Parser
          // getCampaignList). Older files have one CAMPAIGN line per book.
          for (final cName in campaignKeys(value)) {
            (data['campaignNames'] as List<String>).add(cName);
            if ((data['campaignName'] as String).isEmpty) data['campaignName'] = cName;
          }
          break;
        case 'EXPERIENCETABLE':
          final et = value.trim();
          if (et.isNotEmpty) data['xpTableName'] = et;
          break;
        case 'DOMAIN':
          _readDomain(data, value);
          break;
        case 'FOLLOWER':
          _readFollower(data, value);
          break;
        // Tags Java writes that the port does not model: kept as read and
        // written back unchanged in Java's place (see rawTags).
        case 'MASTER':
          _readMaster(data, value);
          ((data['pcgRaw'] as Map<String, List<String>>)[key] ??= <String>[]).add(value);
          break;
        case 'KIT':
        case 'CHRONICLEENTRY':
        case 'SPELLLIST':
        case 'EQSETBONUS':
        case 'OUTPUTSHEETHTML':
        case 'OUTPUTSHEETPDF':
          ((data['pcgRaw'] as Map<String, List<String>>)[key] ??= <String>[]).add(value);
          break;
        case 'TEMPBONUS':
          _readTempBonus(data, value);
          break;
        case 'LANGUAGE':
          _readLanguages(data, value);
          break;
        case 'ABILITY':
          _readAbility(data, value);
          break;
        case 'FEAT':
          _readFeat(data, value);
          break;
        case 'EQUIPNAME':
          _readEquip(data, value);
          break;
        case 'MONEY':
          data['funds'] = double.tryParse(value.trim()) ?? 0.0;
          data['fundsText'] = value.trim(); // FP-109: written back as read
          break;
        case 'GOLD':
          data['funds'] = double.tryParse(value.trim()) ?? 0.0;
          break;
        case 'SPELLNAME':
          _readSpell(data, value);
          break;
        case 'CHARACTERBIO':
        case 'BIOGRAPHY':
          data['biography'] = _text(value, legacyPort);
          break;
        case 'CHARACTERDESC':
        case 'APPEARANCE':
          data['appearance'] = _text(value, legacyPort);
          break;
        case 'CHARACTERCOMP':   data['characterComp']    = EntityEncoder.decode(value); break;
        case 'CHARACTERASSET':  data['characterAsset']   = EntityEncoder.decode(value); break;
        case 'CHARACTERMAGIC':  data['characterMagic']   = EntityEncoder.decode(value); break;
        case 'CHARACTERDMNOTES': data['characterDmNotes'] = EntityEncoder.decode(value); break;
        case 'NOTE':
          _readNote(data, value, legacyPort);
          break;
        case 'FLUTTERPCG_HP': // legacy tag — superseded by PREVIEWVAR:PC.HP|N
          data['hp'] = int.tryParse(value.trim()) ?? 0;
          break;
        case 'PREVIEWVAR': {
          // Native Java PCGen format: PREVIEWVAR:key|value
          final sep = value.indexOf('|');
          if (sep > 0) {
            final k = value.substring(0, sep);
            final v = value.substring(sep + 1);
            if (k == 'PC.HP') {
              data['hp'] = int.tryParse(v.trim()) ?? 0;
            } else {
              (data['sheetVars'] ??= <String, String>{})[k] = v;
            }
          }
          break;
        }
        case 'FLUTTERPCG_SHEETVAR': {
          // Legacy format (key=value) — kept for backward compatibility
          final eq = value.indexOf('=');
          if (eq > 0) {
            final k = value.substring(0, eq);
            final v = value.substring(eq + 1);
            (data['sheetVars'] ??= <String, String>{})[k] = v;
          }
          break;
        }
      }
    }

    // If no CLASSABILITIESLEVEL lines, synthesize from CLASS summary
    if (!hasClassAbilityLines && classSummary.isNotEmpty) {
      for (final entry in classSummary.entries) {
        for (int i = 0; i < entry.value; i++) {
          (data['classLevels'] as List).add({
            'classKey': entry.key,
            'className': entry.key,
            'hp': 0,
            'fromFile': true, // FP-91: read, not added in the app
          });
        }
      }
    }

    // An empty TABNAME stays empty, as Java writes it back; the UI already
    // shows the name when the tab name is empty (getTabName, character_tabs).

    // Build equippedSlots from EQUIPSET lines (Java PCGen stores slots this way).
    // Only process entries whose ID is a direct child of the active CALCEQUIPSET.
    EquipSets.afterRead(data, readEquipSets, calcEquipSet);

    // FP-68 review F1: with every SPELLBOOK line read, a book that is not a
    // prepared list (TYPE:1, 3, 4 or "Innate") is kept apart.
    final prepared = data['preparedSpells'] as List;
    final other = [for (final sp in prepared) if (sp is Map && !isPreparedBook(data, sp['book'] as String? ?? '')) sp];
    if (other.isNotEmpty) {
      prepared.removeWhere(other.contains);
      ((data['bookSpells'] ??= <dynamic>[]) as List).addAll(other);
    }

    // FP-63: as Java's PCGVer2Parser.parseFollowerLine, a follower counts
    // (Java adds it to the character) only when its FILE is found: next to
    // this file, in the characters folder, or as an absolute path
    // (makeFilenameAbsolute). The line is kept and written back either way.
    for (final c in data['companions'] as List) {
      if (c is Map) {
        // FP-154: the file found (absolute), for the Companions tab's Load
        // Companion (Java CompanionNotLoaded's file, made absolute).
        final at = resolvePcgFile(c['file'] as String? ?? '', path, pcgDir);
        c['found'] = at != null;
        if (at != null) c['path'] = at;
      }
    }
    data['notesRead'] = data['notes'] ?? ''; // FP-111 point 4
    // FP-63 part B: the file's own path (Java's PlayerCharacter fileName,
    // which getMasterPC matches a companion's MASTER FILE against).
    if (path != null && path.isNotEmpty) data['fileName'] = File(path).absolute.path;
    final character = CharacterFacadeImpl(data);
    character.masterCharacter = findMaster(data['master'], path, pcgDir, openCharacters ?? const []);
    if (dataset != null) character.restoreFromDataset(dataset);
    // FP-63 B6: Java setMaster's added hit dice (MONSTERCLASS levels).
    if (dataset is DataSet && character.masterCharacter != null) character.applyMasterHitDice(dataset);
    // The equipped state as built from the active set; a save writes the
    // set's lines as read until it changes (FP-45).
    EquipSets.markBaseline(character.toJson());
    return character;
  }

  // ---------------------------------------------------------------------------
  // Read helpers
  // ---------------------------------------------------------------------------

  static void _readStat(Map<String, dynamic> data, String value) {
    // STAT:STR|SCORE:16
    final parts = value.split('|');
    final statName = parts[0].trim().toUpperCase();
    int score = 10;
    for (final p in parts.skip(1)) {
      final up = p.toUpperCase();
      if (up.startsWith('SCORE:')) {
        score = int.tryParse(p.substring(6).trim()) ?? 10;
        break;
      }
    }
    (data['statScores'] as Map)[statName] = score;
  }

  static void _readClassSummary(
      Map<String, dynamic> data, Map<String, int> store, String value) {
    // CLASS:Fighter|SUBCLASS:None|LEVEL:5|SPELLBASE:WIS|CANCASTPERDAY:4,4,3
    final parts = value.split('|');
    if (parts.isEmpty) return;
    final className = parts[0].trim();
    int level = 0;
    // FP-109: the SPELLBASE and CANCASTPERDAY fields as read, written back
    // as they were. Java writes them only for a class that cannot cast
    // (PCGVer2Creator's isCaster is !canCastSpells), so a Cleric line has
    // none, and the port wrote SPELLBASE:None on it.
    final spellPart = StringBuffer();
    for (final p in parts.skip(1)) {
      final upf = p.toUpperCase();
      if (upf.startsWith('SPELLBASE:') || upf.startsWith('CANCASTPERDAY:')) spellPart.write('|$p');
    }
    ((data['classSpellPart'] ??= <String, String>{}) as Map)[className] = spellPart.toString();
    for (final p in parts.skip(1)) {
      final up = p.toUpperCase();
      if (up.startsWith('LEVEL:')) {
        level = int.tryParse(p.substring(6).trim()) ?? 0;
      } else if (up.startsWith('SUBCLASS:')) {
        // FP-74: the subclass taken (Java PCGVer2Parser), kept as written
        // and written back; before, it was dropped.
        ((data['classSubClass'] ??= <String, String>{}) as Map)[className] = p.substring(9);
      } else if (up.startsWith('PROHIBITED:')) {
        // FP-89 part 2 (FP-111 point 1): the specialist's prohibited
        // schools (Java PCGVer2Parser: each one but None is a SCHOOL and a
        // SUBSCHOOL SpellProhibitor of the class). Before, dropped.
        ((data['classProhibited'] ??= <String, String>{}) as Map)[className] =
            EntityEncoder.decode(p.substring(11));
      } else if (up.startsWith('SKILLPOOL:')) {
        final pool = int.tryParse(p.substring(10).trim());
        if (pool != null) {
          ((data['classSkillPool'] ??= <String, int>{}) as Map)[className] = pool;
        }
      } else if (up.startsWith('SPELLBASE:')) {
        final sb = p.substring(10).trim();
        if (sb.isNotEmpty && sb != 'None') {
          final spellBases = (data['classSpellBase'] ??= <String, String>{}) as Map;
          spellBases[className] = sb;
        }
      } else if (up.startsWith('CANCASTPERDAY:')) {
        final slots = p.substring(14).trim();
        if (slots.isNotEmpty) {
          final slotMap = (data['classSpellSlots'] ??= <String, List<int>>{}) as Map;
          slotMap[className] = slots.split(',')
              .map((s) => int.tryParse(s.trim()) ?? 0)
              .toList();
        }
      }
    }
    store[className] = level;
  }

  static void _readClassAbilitiesLevel(
      Map<String, dynamic> data, String value) {
    // CLASSABILITIESLEVEL:Fighter=1|HITPOINTS:10|PRESTAT:STR=1|SKILLSGAINED:2|...
    // FP-111 point 1: split at the top level only: ADD:[...|CHOICE:...] and
    // SAVES:[SAVE:BONUS|...] have bars inside.
    final parts = splitTopLevel(value);
    final extraParts = <String>[];
    String? subLevel;
    if (parts.isEmpty) return;

    // First token is ClassName=levelNum
    final eqIdx = parts[0].indexOf('=');
    final className = eqIdx > 0
        ? parts[0].substring(0, eqIdx).trim()
        : parts[0].trim();

    int hp = 0;
    int skillsGained = 0;
    int? skillsRemaining;
    final statGains = <String, int>{};
    final statGainLines = <String>[];

    for (final p in parts.skip(1)) {
      final up = p.toUpperCase();
      if (up.startsWith('HITPOINTS:')) {
        hp = int.tryParse(p.substring(10).trim()) ?? 0;
      } else if (up.startsWith('SKILLSGAINED:') || up.startsWith('SKILLPOINTSGAINED:')) {
        final idx = p.indexOf(':');
        skillsGained = int.tryParse(p.substring(idx + 1).trim()) ?? 0;
      } else if (up.startsWith('SKILLSREMAINING:') || up.startsWith('SKILLPOINTSREMAINING:')) {
        final idx = p.indexOf(':');
        skillsRemaining = int.tryParse(p.substring(idx + 1).trim());
      } else if (up.startsWith('SAVES:') || up.startsWith('SPECIALABILITIES:') || up.startsWith('ADD:')) {
        // FP-111 point 1: kept as read, for the save (Java writes the
        // level's saved bonuses and ADD: choices here).
        extraParts.add(p);
      } else if (up.startsWith('SUBSTITUTIONLEVEL:')) {
        subLevel = p;
      } else if (up.startsWith('SPECIALTIES:')) {
        extraParts.add(p); // FP-111: in its place among the others
        // FP-89: SPECIALTIES:[SPECIALTY:Transmutation] (Java's
        // AssociationKey.SPECIALTY of the class).
        final m = RegExp(r'SPECIALTY:([^\]|]+)', caseSensitive: false).firstMatch(p.substring(12));
        if (m != null) {
          ((data['classSpecialty'] ??= <String, String>{}) as Map)[className] = m.group(1)!.trim();
        }
      } else if (up.startsWith('PRESTAT:') || up.startsWith('POSTSTAT:')) {
        // PRESTAT:STR=1 (Java PCLevelInfo stat mods: history only, the
        // STAT score has them). Each entry is kept as written, for the
        // round trip (FP-75; Java writes POSTSTAT ones as PRESTAT too).
        final rest = p.substring(p.indexOf(':') + 1).trim();
        statGainLines.add(rest);
        final sIdx = rest.indexOf('=');
        if (sIdx > 0) {
          final stat = rest.substring(0, sIdx).toUpperCase();
          final gain = int.tryParse(rest.substring(sIdx + 1)) ?? 0;
          statGains[stat] = (statGains[stat] ?? 0) + gain;
        }
      }
    }
    (data['classLevels'] as List).add({
      'classKey': className,
      'className': className,
      'hp': hp,
      'skillsGained': skillsGained,
      if (skillsRemaining != null) 'skillsRemaining': skillsRemaining,
      'fromFile': true, // FP-91: read, not added in the app
      if (extraParts.isNotEmpty) 'extraParts': extraParts,
      'subLevel': ?subLevel,
      if (statGains.isNotEmpty) 'statGains': statGains,
      if (statGainLines.isNotEmpty) 'statGainLines': statGainLines,
    });
  }

  static void _readTemplates(Map<String, dynamic> data, String value) {
    // TEMPLATESAPPLIED:[NAME:Human][NAME:Vampire], or with children:
    // [NAME:Ghost|CHOSENTEMPLATE:[NAME:Ghost (1 Special Attack)]],
    // [NAME:First Level|APPLIEDTO:...]. FP-75: as Java's PCGTokenizer, each
    // top-level [...] is one template and its key is the NAME child; the
    // rest is kept to be written back (the chosen template has a line of
    // its own). Before, "Ghost|CHOSENTEMPLATE:[NAME:Ghost (1 Special
    // Attack)" was taken as the key, so Ghost's and Half Dragon's bonuses
    // were never found.
    for (final inner in _topLevelBrackets(value)) {
      final parts = _splitTopLevel(inner, '|');
      if (parts.isEmpty || !parts.first.toUpperCase().startsWith('NAME:')) continue;
      final name = parts.first.substring(5).trim();
      if (name.isEmpty) continue;
      (data['appliedTemplates'] as List).add(name);
      if (parts.length > 1) {
        ((data['templateLines'] ??= <String, String>{}) as Map)[name] = inner;
      }
    }
  }

  /// The contents of each top-level [...] in [s] (nested brackets kept).
  static List<String> _topLevelBrackets(String s) {
    final out = <String>[];
    var depth = 0, start = -1;
    for (var i = 0; i < s.length; i++) {
      if (s[i] == '[') {
        if (depth++ == 0) start = i + 1;
      } else if (s[i] == ']' && depth > 0) {
        if (--depth == 0) out.add(s.substring(start, i));
      }
    }
    return out;
  }

  /// [s] split at [sep] outside brackets.
  static List<String> _splitTopLevel(String s, String sep) {
    final out = <String>[];
    var depth = 0, start = 0;
    for (var i = 0; i < s.length; i++) {
      final c = s[i];
      if (c == '[') depth++;
      if (c == ']' && depth > 0) depth--;
      if (c == sep && depth == 0) {
        out.add(s.substring(start, i));
        start = i + 1;
      }
    }
    out.add(s.substring(start));
    return out;
  }

  /// FP-84: the CLASSBOUGHT:[...] groups of a SKILL line, each with its
  /// class, its ranks and the group's text as written.
  static List<({String cls, double ranks, String raw})> classBoughtGroups(String value) => [
        for (final m in RegExp(r'CLASSBOUGHT:\[([^\]]*)\]').allMatches(value))
          (
            cls: [
              for (final p in m.group(1)!.split('|'))
                if (p.toUpperCase().startsWith('CLASS:')) p.substring(6).trim(),
            ].firstOrNull ?? '',
            ranks: [
              for (final p in m.group(1)!.split('|'))
                if (p.toUpperCase().startsWith('RANKS:')) double.tryParse(p.substring(6).trim()) ?? 0.0,
            ].firstOrNull ?? 0.0,
            raw: m.group(0)!,
          ),
      ];

  static void _readSkill(Map<String, dynamic> data, String value) {
    // SKILL:Diplomacy|OUTPUTORDER:6|CLASSBOUGHT:[CLASS:Paladin|RANKS:5.0|COST:1|CLASSSKILL:Y]
    final nameEnd = value.indexOf('|');
    final skillName = nameEnd > 0 ? value.substring(0, nameEnd).trim() : value.trim();
    if (skillName.isEmpty) return;

    // Track all skill names in file order for round-trip
    final skillList = data['skillList'] as List;
    if (!skillList.contains(skillName)) skillList.add(skillName);

    // The skill's output order (Java pc.getSkillOrder), for the export's
    // skill list order (SkillDisplay.getSkillListInOutputOrder, FP-56).
    final orderMatch = RegExp(r'(?:^|\|)OUTPUTORDER:(-?\d+)').firstMatch(value);
    if (orderMatch != null) {
      ((data['skillOutputOrder'] ??= <String, int>{}) as Map)[skillName] = int.parse(orderMatch.group(1)!);
    }
    // The skill's choices (ASSOCIATEDDATA, e.g. the languages of Speak
    // Language), for its qualified name on the sheet (FP-56).
    final assoc = [
      for (final m in RegExp(r'\|ASSOCIATEDDATA:([^|\]]*)').allMatches(value)) EntityEncoder.decode(m.group(1)!),
    ];
    if (assoc.isNotEmpty) {
      ((data['skillAssociations'] ??= <String, List<String>>{}) as Map)[skillName] = assoc;
    }

    // FP-84 (FP-91): every CLASSBOUGHT group, its ranks added, as Java
    // PCGVer2Parser (a skill bought in two classes has two groups). Before,
    // only the first group was read, so a multiclass character lost the
    // ranks bought in the other classes. The groups are kept as read, for
    // the write-back.
    final groups = classBoughtGroups(value);
    double rank = 0;
    for (final g in groups) {
      rank += g.ranks;
    }
    final boughtClass = groups.isEmpty ? '' : groups.first.cls;
    if (groups.isNotEmpty) {
      ((data['skillClassGroups'] ??= <String, List<String>>{}) as Map)[skillName] =
          [for (final g in groups) g.raw];
    }
    // Fallback: simple RANK: token
    if (rank == 0) {
      final rankMatch = RegExp(r'RANK:([0-9.]+)').firstMatch(value);
      if (rankMatch != null) rank = double.tryParse(rankMatch.group(1)!) ?? 0;
    }

    if (rank > 0) {
      (data['skillRanks'] as Map)[skillName] = rank;
      if (boughtClass.isNotEmpty) (data['skillClassBought'] as Map)[skillName] = boughtClass;
    }
  }

  static void _readLanguages(Map<String, dynamic> data, String value) {
    // LANGUAGE:Common  or  Common|LANGUAGE:Elvish  (tag already stripped)
    // The value after 'LANGUAGE:' may be 'Common' or 'Common|LANGUAGE:Elvish'
    final langs = data['languageKeys'] as List;
    for (final part in value.split('|')) {
      // Each part may be 'Common' or 'LANGUAGE:Elvish'
      final lang = part.startsWith('LANGUAGE:')
          ? part.substring(9).trim()
          : part.trim();
      if (lang.isNotEmpty && !langs.contains(lang)) langs.add(lang);
    }
  }

  /// The abilities of one pool in Java's order (PCGVer2Creator sorts them
  /// with Collections.sort, CNAbility.compareTo → Ability.compareTo): the
  /// ability's own category key, then its key ignoring case. Ties keep their
  /// order (Java's sort is stable). Each entry is (own category, stored key
  /// "key[|appliedTo]"). FP-50 review N1.
  static List<(String, String)> sortedPoolAbilities(List<(String, String)> entries) {
    String keyOf(String stored) {
      final sep = stored.indexOf('|');
      return (sep > 0 ? stored.substring(0, sep) : stored).toLowerCase();
    }
    final indexed = [for (var i = 0; i < entries.length; i++) (i, entries[i])];
    indexed.sort((x, y) {
      final c = x.$2.$1.compareTo(y.$2.$1);
      if (c != 0) return c;
      final k = keyOf(x.$2.$2).compareTo(keyOf(y.$2.$2));
      return k != 0 ? k : x.$1.compareTo(y.$1);
    });
    return [for (final e in indexed) e.$2];
  }

  static void _readAbility(Map<String, dynamic> data, String value) {
    // ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Power Attack|APPLIEDTO:Longsword|TYPE:Combat|DESC:...
    final parts = value.split('|');
    if (parts.isEmpty) return;

    // The first part is the pool category (the category it was chosen in);
    // CATEGORY: is the ability's own category, which it is kept under.
    final pool        = parts[0].trim();
    String category   = pool;
    String abilityKey = '';
    String appliedTo  = '';
    String abilType   = '';
    String abilDesc   = '';
    bool typeFound = false;
    final saves = <String>[];
    for (final p in parts.skip(1)) {
      final up = p.toUpperCase();
      // FP-89: SAVE:BONUS&pipe;PCLEVEL&pipe;SORCERER&pipe;1, what Java saves
      // for a choice such as ADD:SPELLCASTER (PCGVer2Parser applies it).
      if (up.startsWith('SAVE:')) saves.add(p.substring(5));
      if (up.startsWith('CATEGORY:'))  category   = p.substring(9).trim();
      if (up.startsWith('KEY:'))       abilityKey = p.substring(4).trim();
      // FP-171: decoded (PCGVer2Parser.parseAbilityLine:
      // EntityEncoder.decode, then split at the commas into choices).
      if (up.startsWith('APPLIEDTO:')) appliedTo  = EntityEncoder.decode(p.substring(10).trim());
      if (up.startsWith('DESC:'))      abilDesc   = p.substring(5);
      // The first TYPE: after CATEGORY is the ability type (General, Fighter, etc.)
      // TYPE:NORMAL is the selection type, not the ability category type — skip it.
      // FP-70: so are AUTOMATIC and VIRTUAL, the line's nature.
      if (up.startsWith('TYPE:') && !typeFound &&
          !const {'NORMAL', 'AUTOMATIC', 'VIRTUAL'}.contains(p.substring(5).trim())) {
        abilType = p.substring(5).trim();
        typeFound = true;
      }
    }
    if (abilityKey.isEmpty) return;
    // Java PCGVer2Parser.parseAbilityLine: the category and key go through
    // the game mode's ability migration rules for the file's VERSION
    // (AbilityMigration), and the new ones are kept, so they are written
    // back. FP-74 point 5; before, only the export looked them up migrated
    // and the file kept the old keys.
    final migrated = AbilityMigration.getNewAbilityKey(
        category,
        abilityKey,
        MigrationUtils.convertVersionToNumber((data['pcgSettings'] as Map?)?['VERSION'] as String?),
        data['gameMode'] as String? ?? '');
    category = migrated.category;
    abilityKey = migrated.key;

    final storeKey = appliedTo.isNotEmpty ? '$abilityKey|$appliedTo' : abilityKey;
    final abilities = data['selectedAbilities'] as Map;
    final list = (abilities[category] ??= <String>[]) as List;
    if (!list.contains(storeKey)) {
      list.add(storeKey);
    } else {
      // FP-111 point 2: the same line again (Java writes a virtual
      // *LANGBONUS once per selection); counted, for the save.
      final r = (data['abilityRepeats'] ??= <String, int>{}) as Map;
      r['$category|$storeKey'] = ((r['$category|$storeKey'] as int?) ?? 0) + 1;
    }
    // FP-111 (R3): an empty APPLIEDTO: (Java writes it for MULT:YES).
    if (appliedTo.isEmpty && parts.any((p) => p.toUpperCase().startsWith('APPLIEDTO:'))) {
      final e = (data['abilityAppliedEmpty'] ??= <String>[]) as List;
      if (!e.contains('$category|$storeKey')) e.add('$category|$storeKey');
    }
    // The line's nature (its first TYPE:), when not NORMAL: Java's sheet
    // lists NORMAL and VIRTUAL abilities apart (FP-70).
    final natureMatch = RegExp(r'\|TYPE:(NORMAL|AUTOMATIC|VIRTUAL)(?:\||$)').firstMatch(value);
    final nature = natureMatch?.group(1) ?? 'NORMAL';
    if (nature != 'NORMAL') {
      ((data['abilityNatures'] ??= <String, String>{}) as Map)['$category|$storeKey'] = nature;
    }
    // The pool, when it is not the ability's own category, so it is written
    // back (FP-50: `ABILITY:Combat Feat|...|CATEGORY:FEAT` came back as FEAT).
    if (pool != category) {
      ((data['abilityPools'] ??= <String, String>{}) as Map)['$category|$storeKey'] = pool;
    }

    if (saves.isNotEmpty) {
      ((data['abilitySaves'] ??= <String, dynamic>{}) as Map)['$category|$storeKey'] = saves;
    }

    // Preserve TYPE and DESC for round-trip
    if (abilType.isNotEmpty) (data['abilityTypes'] as Map)[abilityKey] = abilType;
    if (abilDesc.isNotEmpty) (data['abilityDescs'] as Map)[abilityKey] = abilDesc;
  }

  /// FP-111: [value] split at the bars outside [...] (Java PCGTokenizer's
  /// top level), so ADD:[CLASSSKILLS:a,b|CHOICE:a] stays one part.
  static List<String> splitTopLevel(String value) {
    final out = <String>[];
    var depth = 0, start = 0;
    for (var i = 0; i < value.length; i++) {
      final c = value[i];
      if (c == '[') depth++;
      if (c == ']' && depth > 0) depth--;
      if (c == '|' && depth == 0) {
        out.add(value.substring(start, i));
        start = i + 1;
      }
    }
    out.add(value.substring(start));
    return out;
  }

  static void _readTempBonus(Map<String, dynamic> data, String value) {
    // Format (| separators, &pipe; inside bonus values):
    //   SPELL=SpellName|TBTARGET:PC|TBBONUS:COMBAT&pipe;AC&pipe;formula&pipe;TYPE=X
    // FP-75: TBACTIVE:N marks a bonus switched off (Java PCGVer2Parser:
    // active only when the value ends in Y; no TBACTIVE means on). Before,
    // every saved bonus was taken as on (Fria's Bull's Strength).
    final parts = value.split('|');
    final active = !parts.any((p) {
      final u = p.trim().toUpperCase();
      return u.startsWith('TBACTIVE:') && !u.endsWith('Y');
    });
    if (parts.isEmpty) return;
    final rawSource = parts[0].trim(); // e.g. "SPELL=Barkskin"
    var target = 'PC';
    // An item a bonus is on (TBTARGET other than PC): Java makes a temporary
    // copy of it for the export (FP-70).
    for (final p in parts.skip(1)) {
      if (p.toUpperCase().startsWith('TBTARGET:')) {
        final t = p.substring(9).trim();
        if (t.isNotEmpty) target = t;
        if (t.isNotEmpty && t.toUpperCase() != 'PC') {
          final targets = (data['tempBonusTargets'] ??= <String>[]) as List;
          if (!targets.contains(t)) targets.add(t);
        }
      }
    }
    final name = _formatTempBonusSource(rawSource);
    final tempBonuses = (data['tempBonuses'] ??= <dynamic>[]) as List;

    // Group all TBBONUS lines under one entry per source (one checkbox per spell/effect).
    final existing = tempBonuses.cast<Map>()
        .where((e) => e['rawSource'] == rawSource && (e['target'] ?? 'PC') == target)
        .firstOrNull;
    final entry = existing ?? <String, dynamic>{
      'name':      name,
      'rawSource': rawSource,
      // FP-127: TBTARGET (PC or an item's name), written back as read.
      if (target != 'PC') 'target': target,
      'active':    active,
      'bonuses':   <Map<String, dynamic>>[],
    };
    if (existing == null) tempBonuses.add(entry);

    for (final p in parts.skip(1)) {
      final pu = p.toUpperCase();
      if (!pu.startsWith('TBBONUS:')) continue;
      // Unescape &pipe; → | inside the bonus string
      final bonusStr = p.substring(8).replaceAll('&pipe;', '|');
      final bParts = bonusStr.split('|');
      if (bParts.length < 3) continue;
      final category = bParts[0].trim().toUpperCase();
      // Targets may be comma-separated: "FORTITUDE,REFLEX,WILL"
      final targets  = bParts[1].trim().split(',').map((t) => t.trim()).toList();
      final formula  = bParts[2].trim();
      String bonusType = '';
      for (int i = 3; i < bParts.length; i++) {
        final bp = bParts[i].trim();
        if (bp.toUpperCase().startsWith('TYPE=')) {
          bonusType = bp.substring(5).trim()
              .replaceAll(RegExp(r'\.REPLACE$', caseSensitive: false), '')
              .replaceAll(RegExp(r'\.STACK$',   caseSensitive: false), '');
        }
      }
      (entry['bonuses'] as List).add({
        'category':  category,
        'targets':   targets,
        'formula':   formula,
        'bonusType': bonusType,
        'raw':       p.substring(8),
      });
    }
  }

  static String _formatTempBonusSource(String raw) {
    final eq = raw.indexOf('=');
    return eq >= 0 ? raw.substring(eq + 1) : raw;
  }

  static void _readFeat(Map<String, dynamic> data, String value) {
    // Legacy FEAT:Power Attack|APPLIED:NORMAL|...
    final parts = value.split('|');
    if (parts.isEmpty) return;
    final featName = parts[0].trim();
    if (featName.isEmpty) return;
    // FP-167a: the APPLIEDTO choice too, as an ABILITY line's (Java
    // parseFeatsHandleAppliedToAndSaveTags gives a MULT:YES feat a selection
    // per choice), so `FEAT:Exotic Weapon Proficiency|APPLIEDTO:Flail (Dire)`
    // keeps its %LIST pick. Before, the choice was dropped.
    final applied = parts.skip(1).where((p) => p.toUpperCase().startsWith('APPLIEDTO:')).firstOrNull;
    final appliedTo = applied == null ? '' : EntityEncoder.decode(applied.substring(10).trim());
    final storeKey = appliedTo.isEmpty ? featName : '$featName|$appliedTo';
    final abilities = data['selectedAbilities'] as Map;
    final feats = (abilities['FEAT'] ??= <String>[]) as List;
    if (!feats.contains(storeKey)) feats.add(storeKey);
  }

  static void _readEquip(Map<String, dynamic> data, String value) {
    // EQUIPNAME:Longsword +1|OUTPUTORDER:2|COST:5015.0|WT:4.0|QUANTITY:1.0|LOCATION:Primary Hand|...
    final nameEnd = value.indexOf('|');
    final itemName = nameEnd > 0 ? value.substring(0, nameEnd).trim() : value.trim();
    double qty    = 1;
    double cost   = 0;
    double weight = 0;
    String location = '';
    String baseItem = ''; // from CUSTOMIZATION:[BASEITEM:X|...]
    String customName = ''; // from CUSTOMIZATION DATA:NAME=...
    String customSize = ''; // from CUSTOMIZATION DATA:...$SIZE=S
    int? outputOrder;
    String? costText, weightText, qtyText, note, customization;
    List<String> eqmods = []; // from CUSTOMIZATION DATA:EQMOD=... (key names only)
    final Map<String, String> eqmodArgs = {}; // key → arg (e.g. BOWSTR → "7", PLUS2W → "")
    // Extract CUSTOMIZATION:[...] block BEFORE splitting on | because the block
    // itself contains | characters (e.g. BASEITEM:X|DATA:NAME=Y$EQMOD=Z).
    final custMatch = RegExp(r'CUSTOMIZATION:\[([^\]]+)\]', caseSensitive: false).firstMatch(value);
    if (custMatch != null) {
      final custContent = custMatch.group(1)!;
      customization = custContent;
      final bm = RegExp(r'BASEITEM:([^|$]+)', caseSensitive: false).firstMatch(custContent);
      if (bm != null) baseItem = bm.group(1)!.trim();
      // DATA:NAME=x, the customized item's own name (Java
      // Equipment.load: setName and OUTPUT_NAME). FP-70.
      final nm = RegExp(r'(?:DATA:|\$)NAME=([^$\]|]*)').firstMatch(custContent);
      if (nm != null) customName = nm.group(1)!.trim();
      // FP-155 / FP-151 G2: DATA holds key=value pairs separated by '$'
      // (Java Equipment.load); the first follows DATA: with no '$', so
      // DATA:EQMOD=... (Java's own saves, e.g. `DATA:EQMOD=DP&pipe;-1`,
      // Fantasy Craft armour) was missed and the item kept no modifier.
      // SIZE and EQMOD are found in either place, as NAME above.
      final sz = RegExp(r'(?:DATA:|\$)SIZE=([A-Za-z]+)').firstMatch(custContent);
      if (sz != null) customSize = sz.group(1)!;
      final em = RegExp(r'(?:DATA:|\$)EQMOD=([^\$\]]+)').firstMatch(custContent);
      if (em != null) {
        final raw = em.group(1)!.replaceAll('&pipe;', '|');
        // Each segment is KEY or KEY|ARG. Preserve the arg for numeric EQMODs.
        for (final seg in raw.split('.')) {
          if (seg.trim().isEmpty) continue;
          final pipeIdx = seg.indexOf('|');
          final k = (pipeIdx > 0 ? seg.substring(0, pipeIdx) : seg).trim();
          // FP-159 phase 2b: the arguments decoded as Java's EntityEncoder
          // (a spell's SPELLNAME[x] is saved as SPELLNAME&lbracket;x...),
          // kept as written (its trailing space too).
          final a = pipeIdx > 0 ? EntityEncoder.decode(seg.substring(pipeIdx + 1)) : '';
          if (k.isNotEmpty) {
            eqmods.add(k);
            if (a.trim().isNotEmpty) eqmodArgs[k.toUpperCase()] = a;
          }
        }
      }
    }
    // Scan remaining simple key:value fields (safe to split on | here since
    // CUSTOMIZATION block has already been extracted above).
    final rest = custMatch == null ? value : value.replaceRange(custMatch.start, custMatch.end, '');
    for (final p in rest.split('|').skip(1)) {
      final up = p.toUpperCase();
      if (up.startsWith('QUANTITY:') || up.startsWith('QTY:')) {
        qtyText = p.substring(p.indexOf(':') + 1).trim();
        qty = double.tryParse(qtyText) ?? 1;
      } else if (up.startsWith('COST:')) {
        costText = p.substring(5).trim();
        cost = double.tryParse(costText) ?? 0;
      } else if (up.startsWith('WT:')) {
        weightText = p.substring(3).trim();
        weight = double.tryParse(weightText) ?? 0;
      } else if (up.startsWith('NOTE:')) {
        note = p.substring(5);
      } else if (up.startsWith('LOCATION:')) {
        location = p.substring(9).trim();
      } else if (up.startsWith('OUTPUTORDER:')) {
        outputOrder = int.tryParse(p.substring(12).trim());
      }
    }
    // Use the item name as a temporary key; restoreFromDataset() will replace
    // this with the proper dataset key (getKeyName()) by matching on name.
    final key = itemName;
    final entry = <String, dynamic>{
      'name':   itemName,
      'key':    key,
      'qty':    qty.toInt(),
      'cost':   cost,
      'weight': weight,
    };
    if (baseItem.isNotEmpty) entry['baseItem']  = baseItem;
    if (customName.isNotEmpty) entry['customName'] = customName;
    if (customSize.isNotEmpty) entry['customSize'] = customSize;
    if (outputOrder != null) entry['outputOrder'] = outputOrder;
    if (eqmods.isNotEmpty)   entry['eqmods']   = eqmods;
    if (eqmodArgs.isNotEmpty) entry['eqmodArgs'] = eqmodArgs;
    // FP-109: kept to be written back as read.
    if (customization != null) entry['customization'] = customization;
    if (costText != null) entry['costText'] = costText;
    if (weightText != null) entry['weightText'] = weightText;
    if (qtyText != null) entry['qtyText'] = qtyText;
    if (note != null && note.isNotEmpty) entry['note'] = note;
    (data['gear'] as List).add(entry);
    // Map PCGen Java location names to our slot names
    if (location.isNotEmpty) {
      final slot = _pcgenLocationToSlot(location);
      if (slot != null) {
        final eq = (data['equippedSlots'] ??= <String, String>{}) as Map;
        eq[slot] = key;
      }
    }
  }

  static String _slotToPcgenLocation(String slot) {
    switch (slot) {
      case 'Primary Hand':  return 'Primary Hand';
      case 'Off Hand':      return 'Secondary Hand';
      case 'Head':          return 'Head';
      case 'Eyes':          return 'Eyes';
      case 'Neck':          return 'Neck';
      case 'Shoulders':     return 'Shoulders';
      case 'Back':          return 'Back';
      case 'Armor':         return 'Body';
      case 'Torso':         return 'Torso';
      case 'Arms':          return 'Arms';
      case 'Hands':         return 'Hands';
      case 'Ring (Left)':   return 'Left Ring';
      case 'Ring (Right)':  return 'Right Ring';
      case 'Belt':          return 'Waist';
      case 'Feet':          return 'Feet';
      case 'Ammunition':    return 'Ammunition';
      case 'Carried':       return 'Carried';
      default:              return slot;
    }
  }

  static String? _pcgenLocationToSlot(String location) {
    switch (location.toLowerCase()) {
      case 'primary hand':   return 'Primary Hand';
      case 'secondary hand':
      case 'off hand':       return 'Off Hand';
      case 'head':           return 'Head';
      case 'eyes':           return 'Eyes';
      case 'neck':           return 'Neck';
      case 'shoulders':      return 'Shoulders';
      case 'back':           return 'Back';
      case 'body':
      case 'armor':          return 'Armor';
      case 'torso':          return 'Torso';
      case 'arms':           return 'Arms';
      case 'hands':          return 'Hands';
      case 'left ring':
      case 'ring (left)':    return 'Ring (Left)';
      case 'right ring':
      case 'ring (right)':   return 'Ring (Right)';
      case 'waist':
      case 'belt':           return 'Belt';
      case 'feet':           return 'Feet';
      case 'ammunition':     return 'Ammunition';
      case 'carried':        return 'Carried';
      default:               return null;
    }
  }

  static void _readSpell(Map<String, dynamic> data, String value) {
    // SPELLNAME:Fireball|TIMES:1|CLASS:Wizard|BOOK:Known Spells|SPELLLEVEL:3
    //   [|SPELLNUMPAGES:n][|FEATLIST:[FEAT:x|FEAT:y]]|SOURCE:[TYPE:CLASS|NAME:Wizard]
    // FP-68: every field is kept, so the line is written back as Java wrote
    // it (TIMES, the source, pages, metamagic feats).
    var head = value;
    var source = '';
    final si = value.indexOf('|SOURCE:');
    if (si >= 0) {
      head = value.substring(0, si);
      source = value.substring(si + 8);
    }
    var featList = '';
    final fi = head.indexOf('|FEATLIST:');
    if (fi >= 0) {
      featList = head.substring(fi + 10);
      head = head.substring(0, fi);
    }
    final parts = head.split('|');
    if (parts.isEmpty) return;
    final spellName = EntityEncoder.decode(parts[0].trim());
    int level = 0, times = 1, pages = 0;
    String book = 'Known Spells';
    String spellClass = '';
    for (final p in parts.skip(1)) {
      final up = p.toUpperCase();
      if (up.startsWith('SPELLLEVEL:')) {
        level = int.tryParse(p.substring(11).trim()) ?? 0;
      } else if (up.startsWith('BOOK:')) {
        book = EntityEncoder.decode(p.substring(5).trim());
      } else if (up.startsWith('CLASS:')) {
        spellClass = EntityEncoder.decode(p.substring(6).trim());
      } else if (up.startsWith('TIMES:')) {
        times = int.tryParse(p.substring(6).trim()) ?? 1;
      } else if (up.startsWith('SPELLNUMPAGES:')) {
        pages = int.tryParse(p.substring(14).trim()) ?? 0;
      }
    }
    final spell = <String, dynamic>{
      'name': spellName,
      'key': spellName.toLowerCase().replaceAll(' ', '_'),
      'level': level,
      if (spellClass.isNotEmpty) 'class': spellClass,
      'book': book,
      'times': times,
      if (pages > 0) 'pages': pages,
      if (featList.isNotEmpty) 'featList': featList,
      if (source.isNotEmpty) 'source': source,
    };
    // The default book (Known Spells) is the known list; a prepared list
    // (SPELLBOOK TYPE:2, or a book with no SPELLBOOK line) is a prepared
    // one; a spell book (TYPE:3), an innate list (TYPE:4, or "Innate") or
    // another known list (TYPE:1) is kept apart and written back as read
    // (review F1: Java's sample PCGs have TYPE:3 and TYPE:4 books).
    // (Sorted out once every SPELLBOOK line is read, at the end of read.)
    if (book == defaultSpellBook) {
      (data['knownSpells'] as List).add(spell);
    } else {
      (data['preparedSpells'] as List).add(spell);
    }
  }

  /// The TYPE of [book] from its SPELLBOOK line (Java SpellBook: 1 known
  /// spells, 2 prepared list, 3 spell book, 4 innate), null when it has none.
  static int? spellBookType(Map<String, dynamic> data, String book) {
    for (final l in (data['spellBooks'] as List? ?? const [])) {
      final parts = l.toString().split('|');
      if (parts.first != book) continue;
      for (final p in parts.skip(1)) {
        if (p.toUpperCase().startsWith('TYPE:')) return int.tryParse(p.substring(5).trim());
      }
    }
    return null;
  }

  /// Whether [book] is a prepared list: SPELLBOOK TYPE:2, or no SPELLBOOK
  /// line (the writer gives it TYPE:2); never the default or "Innate".
  static bool isPreparedBook(Map<String, dynamic> data, String book) {
    if (book == defaultSpellBook || book == 'Innate') return false;
    final t = spellBookType(data, book);
    return t == null || t == 2;
  }

  /// Java's default spell book (Globals.getDefaultSpellBook, the game
  /// mode's; "Known Spells" in every shipped mode).
  static const defaultSpellBook = 'Known Spells';

  /// The "# Character Spells Information" lines (FP-68, Java
  /// PCGVer2Creator.appendSpellBookLines and appendSpellLines): the
  /// SPELLBOOK lines as read (a prepared book used and not listed is added
  /// as TYPE:2, Java's prepared list), then per class (in the order the
  /// classes were taken) each spell in name order, its known line before
  /// its book lines, with TIMES, SPELLLEVEL, pages, metamagic and SOURCE.
  static List<String> spellLines(Map<String, dynamic> data, String primaryClass) {
    final out = <String>[];
    final books = [for (final b in (data['spellBooks'] as List? ?? const [])) b.toString()];
    String bookName(String line) => line.contains('|') ? line.substring(0, line.indexOf('|')) : line;
    final named = {for (final b in books) bookName(b)};
    final spells = <Map>[
      for (final s in (data['knownSpells'] as List? ?? const [])) if (s is Map) s,
      for (final s in (data['preparedSpells'] as List? ?? const [])) if (s is Map) s,
      for (final s in (data['bookSpells'] as List? ?? const [])) if (s is Map) s,
    ];
    for (final s in spells) {
      final b = s['book'] as String? ?? defaultSpellBook;
      if (b != defaultSpellBook && b != 'Innate' && named.add(b)) books.add('$b|TYPE:2');
    }
    for (final b in books) {
      out.add('SPELLBOOK:$b');
    }
    final classOrder = <String>[];
    for (final l in (data['classLevels'] as List? ?? const [])) {
      final k = l is Map ? l['classKey'] as String? ?? '' : '';
      if (k.isNotEmpty && !classOrder.contains(k)) classOrder.add(k);
    }
    final byClass = <String, List<Map>>{};
    for (final s in spells) {
      final cls = s['class'] as String? ?? primaryClass;
      (byClass[cls] ??= []).add(s);
      if (!classOrder.contains(cls)) classOrder.add(cls);
    }
    for (final cls in classOrder) {
      final list = byClass[cls];
      if (list == null) continue;
      final idx = [for (var i = 0; i < list.length; i++) i]
        ..sort((a, b) {
          final c = (list[a]['name'] as String? ?? '').toLowerCase()
              .compareTo((list[b]['name'] as String? ?? '').toLowerCase());
          if (c != 0) return c;
          final ka = (list[a]['book'] ?? defaultSpellBook) == defaultSpellBook ? 0 : 1;
          final kb = (list[b]['book'] ?? defaultSpellBook) == defaultSpellBook ? 0 : 1;
          return ka != kb ? ka - kb : a - b;
        });
      for (final i in idx) {
        final s = list[i];
        final b = StringBuffer('SPELLNAME:${EntityEncoder.encode(s['name'] as String? ?? '')}'
            '|TIMES:${s['times'] ?? 1}|CLASS:${EntityEncoder.encode(cls)}'
            '|BOOK:${EntityEncoder.encode(s['book'] as String? ?? defaultSpellBook)}'
            '|SPELLLEVEL:${s['level'] ?? 0}');
        final pages = s['pages'] as int? ?? 0;
        if (pages > 0) b.write('|SPELLNUMPAGES:$pages');
        final feats = s['featList'] as String? ?? '';
        if (feats.isNotEmpty) b.write('|FEATLIST:$feats');
        b.write('|SOURCE:${s['source'] as String? ?? '[TYPE:CLASS|NAME:$cls]'}');
        out.add(b.toString());
      }
    }
    return out;
  }

  static void _readDomain(Map<String, dynamic> data, String value) {
    // DOMAIN:Protection|DOMAINGRANTS:text|SOURCE:[...]
    final nameEnd = value.indexOf('|');
    final domainName = nameEnd > 0 ? value.substring(0, nameEnd).trim() : value.trim();
    if (domainName.isEmpty) return;
    final domains = (data['selectedDomains'] ??= <String>[]) as List;
    if (!domains.contains(domainName)) domains.add(domainName);
    // FP-89: the rest of the line, kept for the save, and the class the
    // domain is from (SOURCE:[TYPE:PCClass|NAME:x|...], Java's
    // getDomainSource: its "+1" slot is that class's).
    if (nameEnd > 0) {
      final rest = value.substring(nameEnd + 1);
      ((data['domainLineRest'] ??= <String, dynamic>{}) as Map)[domainName] = rest;
      final m = RegExp(r'SOURCE:\[TYPE:PCCLASS\|NAME:([^|\]]+)', caseSensitive: false).firstMatch(rest);
      if (m != null) {
        ((data['domainSources'] ??= <String, dynamic>{}) as Map)[domainName] = m.group(1)!.trim();
      }
    }
  }

  /// FP-63: Java's makeFilenameAbsolute: [file] relative to the folder of
  /// [pcPath], then to [pcgDir], then as it is.
  static bool followerFileFound(String file, String? pcPath, String? pcgDir) =>
      resolvePcgFile(file, pcPath, pcgDir) != null;

  /// FP-63 part B: Java's makeFilenameAbsolute: the absolute path of [file]
  /// next to [pcPath], in [pcgDir], or as an absolute path; null if none.
  static String? resolvePcgFile(String file, String? pcPath, String? pcgDir) {
    if (file.isEmpty) return null;
    bool there(String p) {
      try {
        return File(p).existsSync();
      } catch (_) {
        return false;
      }
    }
    for (final p in [
      if (pcPath != null && pcPath.isNotEmpty) '${File(pcPath).parent.path}${Platform.pathSeparator}$file',
      if (pcgDir != null && pcgDir.isNotEmpty) '$pcgDir${Platform.pathSeparator}$file',
      if (File(file).isAbsolute) file,
    ]) {
      if (there(p)) return File(p).absolute.path;
    }
    return null;
  }

  /// FP-63 part B: the MASTER line as Java's parseMasterLine: name, TYPE,
  /// HITDICE (used HD), FILE and ADJUSTMENT, texts entity-decoded.
  static void _readMaster(Map<String, dynamic> data, String value) {
    final parts = value.split('|');
    final m = <String, dynamic>{'name': EntityEncoder.decode(parts[0].trim()), 'type': '', 'hitDice': 0, 'file': '', 'adjustment': 0};
    for (final p in parts.skip(1)) {
      final up = p.toUpperCase();
      if (up.startsWith('TYPE:')) m['type'] = EntityEncoder.decode(p.substring(5).trim());
      if (up.startsWith('HITDICE:')) m['hitDice'] = int.tryParse(p.substring(8).trim()) ?? 0;
      if (up.startsWith('FILE:')) m['file'] = EntityEncoder.decode(p.substring(5).trim());
      if (up.startsWith('ADJUSTMENT:')) m['adjustment'] = int.tryParse(p.substring(11).trim()) ?? 0;
    }
    data['master'] = m;
  }

  /// FP-63 part B: Java's setMaster/getMasterPC. A MASTER counts only with
  /// a name, a type and a FILE that is found (parseMasterLine); the master
  /// is the open character whose file is that FILE, else the first whose
  /// name is the MASTER name; null if none is open.
  static CharacterFacadeImpl? findMaster(Object? master, String? pcPath, String? pcgDir, List<CharacterFacadeImpl> open) {
    if (master is! Map || open.isEmpty) return null;
    final name = master['name'] as String? ?? '';
    final type = master['type'] as String? ?? '';
    final file = resolvePcgFile(master['file'] as String? ?? '', pcPath, pcgDir);
    if (name.isEmpty || type.isEmpty || file == null) return null;
    for (final c in open) {
      final f = c.getFilePath();
      if (f != null && File(f).absolute.path == file) return c;
    }
    for (final c in open) {
      if (c.getName() == name) return c;
    }
    return null;
  }

  static void _readFollower(Map<String, dynamic> data, String value) {
    // FOLLOWER:name|TYPE:Familiar|RACE:race|HITDICE:0|FILE:x.pcg
    // FP-63: as Java's parseFollowerLine: each text decoded (EntityEncoder)
    // and HITDICE kept (Java's usedHD). Before, the texts were kept encoded
    // and HITDICE dropped (written back as 0).
    final parts = value.split('|');
    if (parts.isEmpty) return;
    final name = EntityEncoder.decode(parts[0].trim());
    String type = '';
    String race = '';
    String file = '';
    var hitDice = 0;
    for (final p in parts.skip(1)) {
      final up = p.toUpperCase();
      if (up.startsWith('TYPE:'))     type = EntityEncoder.decode(p.substring(5).trim());
      if (up.startsWith('RACE:'))     race = EntityEncoder.decode(p.substring(5).trim());
      if (up.startsWith('FILE:'))     file = EntityEncoder.decode(p.substring(5).trim());
      if (up.startsWith('HITDICE:'))  hitDice = int.tryParse(p.substring(8).trim()) ?? 0;
    }
    (data['companions'] as List).add(<String, dynamic>{
      'name': name,
      'type': type,
      'race': race,
      'file': file,
      'hitDice': hitDice,
    });
  }

  static void _readNote(Map<String, dynamic> data, String value, bool legacyPort) {
    // NOTE:name|ID:n|PARENTID:n|VALUE:text
    // FP-111 point 4: each line kept as read, for the save.
    // Not for a legacy port file (VERSION:8.00.00): its VALUE has a literal
    // \n the save (as Java's version) would keep (FP-111 review F1).
    if (!legacyPort) ((data['noteLines'] ??= <String>[]) as List).add(value);
    final valueMatch = RegExp(r'VALUE:(.*)$').firstMatch(value);
    if (valueMatch != null) {
      final text = _text(valueMatch.group(1) ?? '', legacyPort);
      if (text.isNotEmpty) {
        final existing = data['notes'] as String? ?? '';
        data['notes'] = existing.isEmpty ? text : '$existing\n$text';
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  static String _unesc(String s) => s.replaceAll('\\n', '\n');

  /// The campaign keys on one CAMPAIGN line, given the text after the first
  /// `CAMPAIGN:`: `a|CAMPAIGN:b|CAMPAIGN:c` gives [a, b, c].
  static List<String> campaignKeys(String value) => [
        for (final part in 'CAMPAIGN:$value'.split('|'))
          if (part.startsWith('CAMPAIGN:') && part.substring(9).trim().isNotEmpty)
            part.substring(9).trim(),
      ];

  /// The VERSION every save by the port wrote before FP-10. Java never
  /// writes it, so it marks the port's own old files.
  static const String legacyPortVersion = '8.00.00';

  /// True for a file the port wrote before FP-10 (VERSION:8.00.00). Those
  /// files escaped a newline as a literal `\n` in five texts.
  static bool isLegacyPortFile(String content) =>
      RegExp(r'^VERSION:8\.00\.00\r?$', multiLine: true).hasMatch(content);

  /// Decodes one of the five texts the old writer escaped (name, player name,
  /// bio, description, note value). Java's files decode exactly as Java
  /// decodes them; only the port's old files also turn a literal `\n` into a
  /// newline, so a Java text such as `C:\new` is kept.
  static String _text(String s, bool legacyPort) => legacyPort
      ? _unesc(EntityEncoder.decode(s))
      : EntityEncoder.decode(s);

  /// Returns true if content is a PCGen PCG file.
  /// Lightweight parse of a PCG file for history reconstruction.
  /// Extracts only classLevels, selectedAbilities, saveVersion, savedAt —
  /// no dataset required. Returns the raw data map.
  static Map<String, dynamic> parseHistoryData(String content) {
    final data = <String, dynamic>{
      'classLevels':       <Map<String, dynamic>>[],
      'selectedAbilities': <String, dynamic>{},
      'abilityTypes':      <String, dynamic>{},
      'abilityDescs':      <String, dynamic>{},
      'skillRanks':        <String, double>{},
      // item name → slot: '' = inventory/carried, 'Primary Hand' = equipped,
      //                    'in Backpack' = inside a container
      'equipment':         <String, String>{},
      'baseStats':         <String, int>{},     // STR/DEX/CON/INT/WIS/CHA → base score
      'previewVars':       <String, String>{},  // PREVIEWVAR sheet input state
      'race':              '',
      'saveVersion': 0,
      'savedAt': '',
    };

    // EQUIPSET lines collected for post-processing — they hold the actual slots.
    final equipsetRaw = <String>[];
    String activeSetRoot = '0.1'; // overridden by CALCEQUIPSET if present

    for (final rawLine in content.split('\n')) {
      final line = rawLine.trim();
      if (line.startsWith('FLUTTERPCG_SAVEVERSION:')) {
        data['saveVersion'] = int.tryParse(line.substring(23).trim()) ?? 0;
      } else if (line.startsWith('FLUTTERPCG_SAVED:')) {
        data['savedAt'] = line.substring(17).trim();
      } else if (line.startsWith('CLASSABILITIESLEVEL:')) {
        _readClassAbilitiesLevel(data, line.substring(20));
      } else if (line.startsWith('ABILITY:')) {
        _readAbility(data, line.substring(8));
      } else if (line.startsWith('SKILL:')) {
        // SKILL:Climb|OUTPUTORDER:1|CLASSBOUGHT:[CLASS:Fighter|RANKS:5.0|COST:1|CLASSSKILL:Y]
        final rest      = line.substring(6);
        final nameEnd   = rest.indexOf('|');
        final skillName = nameEnd > 0 ? rest.substring(0, nameEnd).trim() : rest.trim();
        if (skillName.isNotEmpty) {
          double rank = 0;
          for (final g in classBoughtGroups(rest)) {
            rank += g.ranks; // FP-84: every CLASSBOUGHT group, as Java
          }
          if (rank == 0) {
            final m = RegExp(r'RANK:([0-9.]+)').firstMatch(rest);
            if (m != null) rank = double.tryParse(m.group(1)!) ?? 0;
          }
          if (rank > 0) {
            (data['skillRanks'] as Map<String, double>)[skillName] = rank;
          }
        }
      } else if (line.startsWith('STAT:')) {
        // STAT:STR|SCORE:16
        final parts    = line.substring(5).split('|');
        final statName = parts.first.trim().toUpperCase();
        for (final p in parts.skip(1)) {
          if (p.toUpperCase().startsWith('SCORE:')) {
            final score = int.tryParse(p.substring(6).trim());
            if (score != null) (data['baseStats'] as Map<String, int>)[statName] = score;
            break;
          }
        }
      } else if (line.startsWith('RACE:')) {
        data['race'] = line.substring(5).trim();
      } else if (line.startsWith('EQUIPNAME:')) {
        // Register every item as ''  (inventory) by default.
        // The actual slot is resolved from EQUIPSET: lines after the full scan.
        final rest    = line.substring(10);
        final nameEnd = rest.indexOf('|');
        final name    = nameEnd > 0 ? rest.substring(0, nameEnd).trim() : rest.trim();
        if (name.isNotEmpty) {
          (data['equipment'] as Map<String, String>).putIfAbsent(name, () => '');
        }
      } else if (line.startsWith('EQUIPSET:')) {
        equipsetRaw.add(line.substring(9));
      } else if (line.startsWith('CALCEQUIPSET:')) {
        activeSetRoot = line.substring(13).trim();
      } else if (line.startsWith('PREVIEWVAR:')) {
        final rest = line.substring(11);
        final sep  = rest.indexOf('|');
        if (sep > 0) {
          final k = rest.substring(0, sep);
          final v = rest.substring(sep + 1);
          ((data['previewVars'] ??= <String, String>{}) as Map<String, String>)[k] = v;
        }
      } else if (line.startsWith('FLUTTERPCG_HP:')) {
        // Legacy tag — map to PC.HP in previewVars
        final v = line.substring(14).trim();
        if (v.isNotEmpty) {
          ((data['previewVars'] ??= <String, String>{}) as Map<String, String>)['PC.HP'] = v;
        }
      }
    }

    // ── Resolve actual slots from EQUIPSET lines ─────────────────────────────
    if (equipsetRaw.isNotEmpty) {
      // Build id → (slotLabel, itemName)
      final idToEntry = <String, (String slot, String value)>{};
      for (final es in equipsetRaw) {
        final parts = es.split('|');
        final slot  = parts.first.trim();
        String id = '', value = '';
        for (final p in parts.skip(1)) {
          final up = p.toUpperCase();
          if (up.startsWith('ID:'))    id    = p.substring(3).trim();
          if (up.startsWith('VALUE:')) value = p.substring(6).trim();
        }
        if (id.isNotEmpty && value.isNotEmpty) idToEntry[id] = (slot, value);
      }

      final eq      = data['equipment'] as Map<String, String>;
      final prefix  = '$activeSetRoot.';

      for (final entry in idToEntry.entries) {
        final id    = entry.key;
        final (slot, value) = entry.value;
        if (!id.startsWith(prefix)) continue; // not in the active set
        final depth = id.split('.').length;   // 0.1 = 2, 0.1.N = 3, 0.1.N.M = 4

        if (depth == 3) {
          // Direct child of the active set: body slot, Carried, or container placed on body.
          final normalized = _normalizeHistorySlot(slot);
          eq[value] = normalized; // '' for carried, slot name for equipped
        } else if (depth >= 4) {
          // Grandchild or deeper: item is inside a container.
          // Walk up to the direct-child ancestor to get the container name.
          final parts      = id.split('.');
          final parentId   = parts.sublist(0, 3).join('.');  // always 0.1.N
          final parentEntry = idToEntry[parentId];
          final container  = parentEntry?.$2 ?? 'Container';
          eq[value] = 'in $container';
        }
      }
    }

    return data;
  }

  /// Normalise a raw PCGen EQUIPSET slot name to our display slot name.
  /// Returns '' for carried/unequipped items, slot name for equipped, raw value otherwise.
  static String _normalizeHistorySlot(String slot) {
    switch (slot.toLowerCase()) {
      case 'carried':
      case 'equipped': return '';           // on person but not in a body slot
      case 'primary hand':
      case 'both hands':   return 'Primary Hand';
      case 'secondary hand':
      case 'off hand':
      case 'shield':       return 'Off Hand';
      case 'head':         return 'Head';
      case 'eyes':         return 'Eyes';
      case 'neck':         return 'Neck';
      case 'shoulders':    return 'Shoulders';
      case 'back':         return 'Back';
      case 'body':
      case 'armor':        return 'Armor';
      case 'torso':
      case 'clothing':     return 'Torso';
      case 'arms':         return 'Arms';
      case 'hands':        return 'Hands';
      case 'fingers':      return 'Fingers';
      case 'ring (left)':  return 'Ring (Left)';
      case 'ring (right)': return 'Ring (Right)';
      case 'waist':
      case 'belt':         return 'Belt';
      case 'foot':
      case 'feet':         return 'Feet';
      case 'ammunition':   return 'Ammunition';
      case 'natural-primary':   return 'Natural-Primary';
      case 'natural-secondary': return 'Natural-Secondary';
      default:             return slot; // unknown / container name used as slot label
    }
  }

  /// Accepts Java PCGen format (PCGVERSION: first) and our own format
  /// (# System Information first, written by older builds before build-097).
  static bool isPCGFormat(String content) {
    final trimmed = content.trimLeft();
    return trimmed.startsWith('PCGVERSION:') ||
        trimmed.startsWith('# System Information');
  }

  /// Quickly peek key fields from the first ~80 lines of a PCG or JSON file.
  /// Returns a map with keys: name, gameMode, race, primaryClass, totalLevel,
  /// classList (PCG only), campaigns.
  static Map<String, String> peekHeader(String content) {
    final result = <String, String>{};
    if (content.trimLeft().startsWith('{')) {
      // JSON — extract fields via regex
      try {
        final nameMatch  = RegExp(r'"name"\s*:\s*"([^"]*)"').firstMatch(content);
        if (nameMatch != null) result['name'] = nameMatch.group(1)!;
        final modeMatch  = RegExp(r'"gameMode"\s*:\s*"([^"]*)"').firstMatch(content);
        if (modeMatch != null) result['gameMode'] = modeMatch.group(1)!;
        final raceMatch  = RegExp(r'"raceKey"\s*:\s*"([^"]*)"').firstMatch(content);
        if (raceMatch != null) result['race'] = raceMatch.group(1)!;
        // classLevels: count entries for total level + find primary class
        final classKeys = RegExp(r'"classKey"\s*:\s*"([^"]*)"')
            .allMatches(content)
            .map((m) => m.group(1)!)
            .toList();
        if (classKeys.isNotEmpty) {
          final counts = <String, int>{};
          for (final k in classKeys) counts[k] = (counts[k] ?? 0) + 1;
          final primary = counts.entries
              .reduce((a, b) => a.value >= b.value ? a : b)
              .key;
          result['primaryClass'] = primary;
          result['totalLevel'] = '${classKeys.length}';
        }
      } catch (_) {}
      return result;
    }

    // PCG — scan first 80 lines
    // CLASS lines: CLASS:Name|SUBCLASS:None|LEVEL:5|...
    final classes    = <String, int>{}; // className → level (insertion order preserved)
    String? firstClass;                 // first CLASS entry — used for identity grouping
    final subClasses = <String, String>{}; // FP-154: className → SUBCLASS (not None)
    final campaigns  = <String>[];      // CAMPAIGN: entries
    int lineCount = 0;
    for (final raw in content.split('\n')) {
      if (++lineCount > 80) break;
      final line = raw.trimRight();
      if (line.isEmpty || line.startsWith('#')) continue;
      final idx = line.indexOf(':');
      if (idx < 0) continue;
      final key = line.substring(0, idx).toUpperCase();
      final val = line.substring(idx + 1).trim();
      switch (key) {
        case 'FLUTTERPCG_UUID':
          result['charUuid'] = val;
        case 'FLUTTERPCG_SAVEVERSION':
          result['saveVersion'] = val;
        case 'FLUTTERPCG_SAVED':
          result['savedAt'] = val;
        case 'CHARACTERNAME':
        case 'NAME':
          result['name'] = _text(val, isLegacyPortFile(content));
        case 'GAMEMODE':
          result['gameMode'] = val;
        case 'VERSION':
          result['pcgenVersion'] = val; // FP-53: for SourceMigration
        case 'RACE':
          result['race'] = val;
        case 'CAMPAIGN':
          // CAMPAIGN:<key>|CAMPAIGN:<key>|... (read as read() does)
          campaigns.addAll(campaignKeys(val));
        case 'CLASS':
          // CLASS:Paladin|SUBCLASS:None|LEVEL:5|...
          final parts = val.split('|');
          final className = parts[0].trim();
          int level = 0;
          for (final p in parts.skip(1)) {
            final up = p.toUpperCase();
            if (up.startsWith('LEVEL:')) level = int.tryParse(p.substring(6).trim()) ?? 0;
            // FP-154: Java's CLASSLIST shows a subclass by its name.
            if (up.startsWith('SUBCLASS:')) {
              final sub = p.substring(9).trim();
              if (sub.isNotEmpty && sub.toUpperCase() != 'NONE') subClasses[className] = sub;
            }
          }
          if (className.isNotEmpty) {
            classes[className] = level;
            firstClass ??= className; // first CLASS line = starting class
          }
      }
    }
    if (campaigns.isNotEmpty) result['campaigns'] = campaigns.join('|');
    if (classes.isNotEmpty) {
      final total = classes.values.fold(0, (s, v) => s + v);
      // Primary class = highest level; on tie, first encountered
      final primary = classes.entries
          .reduce((a, b) => a.value >= b.value ? a : b)
          .key;
      result['primaryClass'] = primary;
      result['totalLevel'] = '$total';
      if (firstClass != null) result['firstClass'] = firstClass!;
      // FP-154 (app check N4): every class with its level, as Java's
      // CLASSLIST token (ClassListToken.getClassListToken: name, or the
      // subclass, then the level, joined by a space): "Sorcerer9 Rogue3".
      // Before, the dialog showed the highest class with the total level
      // ("Sorcerer 12"). The file holds keys; Java shows output names.
      result['classList'] = [for (final e in classes.entries) '${subClasses[e.key] ?? e.key}${e.value}'].join(' ');
    }
    return result;
  }
}
