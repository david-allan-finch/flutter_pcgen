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

import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/entity_encoder.dart';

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
    buf.writeln('GENDER:${enc('gender')}');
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
    if (raceKey.isNotEmpty) buf.writeln('RACE:$raceKey');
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
      final classSpellBase = data['classSpellBase'] as Map? ?? {};
      final classSkillPool = data['classSkillPool'] as Map? ?? {};
      for (final entry in counts.entries) {
        final spellBase = classSpellBase[entry.key] as String? ?? 'None';
        // SKILLPOOL: the class's unspent skill points as read (Java
        // thePC.getSkillPool(pcClass)); 0 for a class the port added.
        final pool = classSkillPool[entry.key] ?? 0;
        buf.writeln('CLASS:${entry.key}|LEVEL:${entry.value}'
            '|SKILLPOOL:$pool|SPELLBASE:$spellBase|CANCASTPERDAY:');
      }
      final levelNums = <String, int>{};
      for (final l in classLevels) {
        if (l is Map) {
          final k = l['classKey'] as String? ?? '';
          levelNums[k] = (levelNums[k] ?? 0) + 1;
          final n = levelNums[k]!;
          final hp = (l['hp'] as num?)?.toInt() ?? 0;
          final skillsGained = (l['skillsGained'] as num?)?.toInt() ?? 0;
          final statGains = l['statGains'] as Map? ?? {};
          final b2 = StringBuffer('CLASSABILITIESLEVEL:$k=$n|HITPOINTS:$hp');
          for (final sg in statGains.entries) b2.write('|PRESTAT:${sg.key}=${sg.value}');
          // SKILLSREMAINING: the level's unspent points as read (Java
          // pcl.getSkillPointsRemaining()); 0 for a level the port added.
          final skillsRemaining = (l['skillsRemaining'] as num?)?.toInt() ?? 0;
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
    for (final t in templates) buf.writeln('TEMPLATESAPPLIED:[NAME:$t]');
    buf.writeln();

    // Region
    buf.writeln('# Character Region');
    buf.writeln('REGION:${setting('REGION')}');
    buf.writeln();

    // Skills — write all skills in saved order; zero-rank ones get trailing |
    final skillRanks = data['skillRanks'] as Map? ?? {};
    final skillList = data['skillList'] as List? ?? [];
    final skillClassBought = data['skillClassBought'] as Map? ?? {};
    // Primary class for skills with no class info
    final primaryClass = classLevels.isNotEmpty && classLevels[0] is Map
        ? classLevels[0]['classKey'] as String? ?? '' : '';
    buf.writeln('# Character Skills');
    final writtenSkills = <String>{};
    int skillOrder = 1;
    for (final sn in skillList) {
      final skillName = sn.toString();
      writtenSkills.add(skillName);
      final rank = (skillRanks[skillName] as num?)?.toDouble() ?? 0.0;
      if (rank > 0) {
        final cls = skillClassBought[skillName] as String?
            ?? (primaryClass.isNotEmpty ? primaryClass : '');
        final cb = cls.isNotEmpty
            ? '|CLASSBOUGHT:[CLASS:$cls|RANKS:${rank.toStringAsFixed(1)}'
              '|COST:1|CLASSSKILL:Y]'
            : '';
        buf.writeln('SKILL:$skillName|OUTPUTORDER:${skillOrder++}$cb');
      } else {
        buf.writeln('SKILL:$skillName|OUTPUTORDER:${skillOrder++}|');
      }
    }
    // Any skills with ranks not in the skill list (e.g. added after load)
    for (final entry in skillRanks.entries) {
      final skillName = entry.key.toString();
      if (writtenSkills.contains(skillName)) continue;
      final rank = (entry.value as num?)?.toDouble() ?? 0.0;
      if (rank > 0) {
        final cls = skillClassBought[skillName] as String?
            ?? (primaryClass.isNotEmpty ? primaryClass : '');
        final cb = cls.isNotEmpty
            ? '|CLASSBOUGHT:[CLASS:$cls|RANKS:${rank.toStringAsFixed(1)}'
              '|COST:1|CLASSSKILL:Y]'
            : '';
        buf.writeln('SKILL:$skillName|OUTPUTORDER:${skillOrder++}$cb');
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
    for (final catEntry in selectedAbilities.entries) {
      final category = catEntry.key as String;
      final keys = catEntry.value;
      if (keys is! List) continue;
      for (final stored in keys) {
        final s = stored.toString();
        final sep = s.indexOf('|');
        final abilKey   = sep > 0 ? s.substring(0, sep) : s;
        final appliedTo = sep > 0 ? s.substring(sep + 1) : '';
        final appliedToPart = appliedTo.isNotEmpty ? '|APPLIEDTO:$appliedTo' : '';
        final abilType = abilityTypes[abilKey] as String? ?? '';
        final abilDesc = abilityDescs[abilKey] as String? ?? '';
        final typePart = abilType.isNotEmpty ? '|TYPE:$abilType' : '|TYPE:';
        buf.writeln('ABILITY:$category|TYPE:NORMAL|CATEGORY:$category'
            '|KEY:$abilKey$appliedToPart$typePart|DESC:$abilDesc');
      }
      buf.writeln('USERPOOL:$category|POOLPOINTS:0.0');
    }
    buf.writeln();

    // Weapon proficiencies
    final weaponProfs = data['weaponProfs'] as List? ?? [];
    buf.writeln('# Character Weapon proficiencies');
    if (weaponProfs.isNotEmpty) {
      // Write in chunks of 10 (matching Java PCGen style)
      for (int i = 0; i < weaponProfs.length; i += 10) {
        final chunk = weaponProfs.skip(i).take(10);
        buf.writeln('WEAPONPROF:[${chunk.map((w) => 'WEAPON:$w').join('|')}]');
      }
    }
    buf.writeln();

    // Equipment
    final gear = data['gear'] as List? ?? [];
    final funds = (data['funds'] as num?)?.toDouble() ?? 0.0;
    buf.writeln('# Character Equipment');
    buf.writeln('MONEY:${funds.toStringAsFixed(2)}');
    final equippedSlots   = data['equippedSlots']   as Map?    ?? {};
    final carriedItemKeys = (data['carriedItems']   as List?   ?? []).cast<String>();
    final containerConts  = (data['containerContents'] as Map? ?? {});
    // key → slot (body slots only)
    final keyToSlot = <String, String>{};
    equippedSlots.forEach((slot, key) {
      if (key is String && key.isNotEmpty) keyToSlot[key] = slot as String;
    });
    // name → gear entry for quick lookup
    final nameToGear = <String, Map>{};
    final keyToGear  = <String, Map>{};
    for (final item in gear) {
      if (item is! Map) continue;
      final n = item['name'] as String? ?? '';
      final k = item['key']  as String? ?? '';
      if (n.isNotEmpty) nameToGear[n] = item;
      if (k.isNotEmpty) keyToGear[k]  = item;
    }
    // Build set of items that live INSIDE a container (skip at top level).
    final insideContainer = <String>{};
    for (final e in containerConts.entries) {
      final contents = e.value;
      if (contents is List) {
        for (final n in contents) { if (n is String) insideContainer.add(n); }
      }
    }

    // EQUIPNAME — inventory definition
    if (gear.isNotEmpty) {
      int eqOrder = 1;
      for (final item in gear) {
        if (item is! Map) continue;
        final name = item['name'] as String? ?? '';
        final qty  = (item['qty']    as num?)?.toInt()    ?? 1;
        final cost = (item['cost']   as num?)?.toDouble() ?? 0.0;
        final wt   = (item['weight'] as num?)?.toDouble() ?? 0.0;
        buf.writeln('EQUIPNAME:$name|OUTPUTORDER:${eqOrder++}'
            '|COST:$cost|WT:$wt|QUANTITY:$qty.0|NOTE:');
      }
    }
    // EQUIPSET tree
    buf.writeln('EQUIPSET:Default Set|ID:0.1|USETEMPMODS:Y');
    int esIdx = 1;
    // Track container top-level indices so we can write nested contents
    final containerTopIdx = <String, int>{}; // containerName → esIdx

    for (final item in gear) {
      if (item is! Map) continue;
      final name = item['name'] as String? ?? '';
      final key  = item['key']  as String? ?? '';
      final qty  = (item['qty'] as num?)?.toInt() ?? 1;
      if (name.isEmpty) continue;
      // Items inside containers are written nested — skip here.
      if (insideContainer.contains(name)) continue;

      final ourSlot = keyToSlot[key];
      String esSlot;
      if (ourSlot != null && ourSlot != 'Carried') {
        esSlot = _slotToEquipsetName(ourSlot);
      } else {
        esSlot = 'Equipped'; // Java PCGen uses 'Equipped' for all carried items
      }
      final id = '0.1.${esIdx.toString().padLeft(2, '0')}';
      buf.writeln('EQUIPSET:$esSlot|ID:$id|VALUE:$name|QUANTITY:$qty.0|USETEMPMODS:Y');
      // If this item is a container, record its index for nested writes
      if (containerConts.containsKey(name)) {
        containerTopIdx[name] = esIdx;
      }
      esIdx++;
    }
    // Write container contents as nested EQUIPSET lines
    for (final e in containerConts.entries) {
      final containerName = e.key as String;
      final contents      = e.value;
      if (contents is! List) continue;
      final parentIdx = containerTopIdx[containerName];
      if (parentIdx == null) continue; // container not in gear
      int subIdx = 1;
      for (final itemName in contents) {
        if (itemName is! String) continue;
        final subItem = nameToGear[itemName];
        final qty = (subItem?['qty'] as num?)?.toInt() ?? 1;
        final subId = '0.1.${parentIdx.toString().padLeft(2,'0')}.${subIdx.toString().padLeft(2,'0')}';
        buf.writeln('EQUIPSET:$containerName|ID:$subId|VALUE:$itemName|QUANTITY:$qty.0|USETEMPMODS:Y');
        subIdx++;
      }
    }
    buf.writeln('CALCEQUIPSET:0.1');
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
    for (final d in selectedDomains) buf.writeln('DOMAIN:$d');
    buf.writeln();

    // Spells
    final knownSpells = data['knownSpells'] as List? ?? [];
    buf.writeln('# Character Spells Information');
    if (knownSpells.isNotEmpty) {
      // Group by class
      final byClass = <String, List<Map>>{};
      for (final spell in knownSpells) {
        if (spell is! Map) continue;
        final cls = spell['class'] as String? ?? primaryClass;
        (byClass[cls] ??= []).add(spell);
      }
      for (final entry in byClass.entries) {
        final cls = entry.key;
        buf.writeln('SPELLBOOK:Known Spells|TYPE:0');
        for (final spell in entry.value) {
          final sName  = spell['name']  as String? ?? '';
          final sLevel = spell['level'] as int?    ?? 0;
          buf.writeln('SPELLNAME:$sName|TIMES:1|CLASS:$cls|BOOK:Known Spells'
              '|SPELLLEVEL:$sLevel|SOURCE:[TYPE:CLASS|NAME:$cls]');
        }
      }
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
      final b2 = StringBuffer('FOLLOWER:$cName|TYPE:$cType');
      if (cRace.isNotEmpty) b2.write('|RACE:$cRace');
      b2.write('|HITDICE:0');
      if (cFile.isNotEmpty) b2.write('|FILE:$cFile');
      buf.writeln(b2);
    }
    buf.writeln();

    // Notes
    final notes = data['notes'] as String? ?? '';
    buf.writeln('# Character Notes Tab');
    if (notes.isNotEmpty) {
      buf.writeln('NOTE:Character Sheet Notes|ID:1|PARENTID:-1|VALUE:${EntityEncoder.encode(notes)}');
    }
    buf.writeln();

    // Active temporary bonuses in native Java PCGen TEMPBONUS format.
    final tempBonuses = data['tempBonuses'];
    if (tempBonuses is List) {
      for (final entry in tempBonuses) {
        if (entry is! Map) continue;
        final active    = entry['active'] as bool? ?? true;
        if (!active) continue;
        final rawSource = entry['rawSource'] as String?;
        final name      = entry['name'] as String? ?? '';
        final source    = rawSource ?? 'SPELL=$name';
        final bonuses   = entry['bonuses'] as List? ?? [];
        if (bonuses.isEmpty) continue;
        final sb = StringBuffer('TEMPBONUS:$source|TBTARGET:PC');
        for (final b in bonuses) {
          if (b is! Map) continue;
          final category  = b['category'] as String? ?? '';
          final targets   = (b['targets'] as List?)?.join(',') ?? b['target'] as String? ?? '';
          final formula   = b['formula'] as String? ?? '0';
          final bonusType = b['bonusType'] as String? ?? '';
          final typeSuffix = bonusType.isNotEmpty ? '|TYPE=$bonusType' : '';
          // Pipe chars inside the bonus value must be escaped as &pipe;
          sb.write('|TBBONUS:${category}&pipe;${targets}&pipe;$formula$typeSuffix');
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
  static String _setting(Map<String, dynamic> data, String tag) {
    final read = (data['pcgSettings'] as Map?)?[tag];
    return read?.toString() ?? settingDefaults[tag] ?? '';
  }

  // ---------------------------------------------------------------------------
  // Read
  // ---------------------------------------------------------------------------

  static CharacterFacadeImpl read(String content, {dynamic dataset}) {
    final data = <String, dynamic>{
      'name': '', 'tabName': '', 'fileName': null, 'modified': false,
      'playerName': '', 'gender': '', 'age': 0,
      'height': 0, 'weight': 0, 'eyeColor': '', 'hairColor': '', 'skinColor': '',
      'xp': 0, 'hp': 0, 'funds': 0.0,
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
    final rawEquipSets = <Map<String, String>>[];  // {slot, id, value, qty}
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
          {
            final esParts = value.split('|');
            if (esParts.isNotEmpty) {
              final esSlot = esParts[0].trim();
              String esId = '', esValue = '';
              for (final ep in esParts.skip(1)) {
                final up = ep.toUpperCase();
                if (up.startsWith('ID:'))    esId    = ep.substring(3).trim();
                if (up.startsWith('VALUE:')) esValue = ep.substring(6).trim();
              }
              if (esValue.isNotEmpty) {
                rawEquipSets.add({'slot': esSlot, 'id': esId, 'value': esValue});
              }
              // FP-9 review F1: count the top-level sets (ID 0.n). The port
              // keeps only the CALCEQUIPSET set's items; the export uses the
              // count to say what it skips.
              if (RegExp(r'^0\.[^.]+$').hasMatch(esId)) {
                data['fileEquipSetCount'] =
                    ((data['fileEquipSetCount'] as int?) ?? 0) + 1;
              }
            }
          }
          break;
        case 'WEAPONPROF':
          // WEAPONPROF:[WEAPON:Longsword|WEAPON:Dagger|...]
          {
            final profs = data['weaponProfs'] as List;
            final matches = RegExp(r'WEAPON:([^|\]]+)').allMatches(value);
            for (final m in matches) { profs.add(m.group(1)!.trim()); }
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
          break; // explicitly ignored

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
          data['gender'] = EntityEncoder.decode(value).trim();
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
          data['raceKey'] = value.trim();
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
          });
        }
      }
    }

    // An empty TABNAME stays empty, as Java writes it back; the UI already
    // shows the name when the tab name is empty (getTabName, character_tabs).

    // Build equippedSlots from EQUIPSET lines (Java PCGen stores slots this way).
    // Only process entries whose ID is a direct child of the active CALCEQUIPSET.
    _resolveEquipSets(data, rawEquipSets, calcEquipSet);

    final character = CharacterFacadeImpl(data);
    if (dataset != null) character.restoreFromDataset(dataset);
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
    for (final p in parts.skip(1)) {
      final up = p.toUpperCase();
      if (up.startsWith('LEVEL:')) {
        level = int.tryParse(p.substring(6).trim()) ?? 0;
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
    final parts = value.split('|');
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
      } else if (up.startsWith('PRESTAT:')) {
        // PRESTAT:STR=1
        final rest = p.substring(8).trim();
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
      if (statGains.isNotEmpty) 'statGains': statGains,
    });
  }

  static void _readTemplates(Map<String, dynamic> data, String value) {
    // TEMPLATESAPPLIED:[NAME:Human][NAME:Vampire]
    final regex = RegExp(r'\[NAME:([^\]]+)\]');
    for (final m in regex.allMatches(value)) {
      final name = m.group(1)?.trim() ?? '';
      if (name.isNotEmpty) (data['appliedTemplates'] as List).add(name);
    }
  }

  static void _readSkill(Map<String, dynamic> data, String value) {
    // SKILL:Diplomacy|OUTPUTORDER:6|CLASSBOUGHT:[CLASS:Paladin|RANKS:5.0|COST:1|CLASSSKILL:Y]
    final nameEnd = value.indexOf('|');
    final skillName = nameEnd > 0 ? value.substring(0, nameEnd).trim() : value.trim();
    if (skillName.isEmpty) return;

    // Track all skill names in file order for round-trip
    final skillList = data['skillList'] as List;
    if (!skillList.contains(skillName)) skillList.add(skillName);

    // Extract RANKS and CLASS from CLASSBOUGHT block
    double rank = 0;
    String boughtClass = '';
    final cbMatch = RegExp(r'CLASSBOUGHT:\[([^\]]+)\]').firstMatch(value);
    if (cbMatch != null) {
      for (final part in cbMatch.group(1)!.split('|')) {
        final up = part.toUpperCase();
        if (up.startsWith('RANKS:')) rank = double.tryParse(part.substring(6).trim()) ?? 0;
        if (up.startsWith('CLASS:')) boughtClass = part.substring(6).trim();
      }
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

  static void _readAbility(Map<String, dynamic> data, String value) {
    // ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Power Attack|APPLIEDTO:Longsword|TYPE:Combat|DESC:...
    final parts = value.split('|');
    if (parts.isEmpty) return;

    String category   = parts[0].trim();
    String abilityKey = '';
    String appliedTo  = '';
    String abilType   = '';
    String abilDesc   = '';
    bool typeFound = false;
    for (final p in parts.skip(1)) {
      final up = p.toUpperCase();
      if (up.startsWith('CATEGORY:'))  category   = p.substring(9).trim();
      if (up.startsWith('KEY:'))       abilityKey = p.substring(4).trim();
      if (up.startsWith('APPLIEDTO:')) appliedTo  = p.substring(10).trim();
      if (up.startsWith('DESC:'))      abilDesc   = p.substring(5);
      // The first TYPE: after CATEGORY is the ability type (General, Fighter, etc.)
      // TYPE:NORMAL is the selection type, not the ability category type — skip it.
      if (up.startsWith('TYPE:') && !typeFound && p.substring(5).trim() != 'NORMAL') {
        abilType = p.substring(5).trim();
        typeFound = true;
      }
    }
    if (abilityKey.isEmpty) return;

    final storeKey = appliedTo.isNotEmpty ? '$abilityKey|$appliedTo' : abilityKey;
    final abilities = data['selectedAbilities'] as Map;
    final list = (abilities[category] ??= <String>[]) as List;
    if (!list.contains(storeKey)) list.add(storeKey);

    // Preserve TYPE and DESC for round-trip
    if (abilType.isNotEmpty) (data['abilityTypes'] as Map)[abilityKey] = abilType;
    if (abilDesc.isNotEmpty) (data['abilityDescs'] as Map)[abilityKey] = abilDesc;
  }

  static void _readTempBonus(Map<String, dynamic> data, String value) {
    // Format (| separators, &pipe; inside bonus values):
    //   SPELL=SpellName|TBTARGET:PC|TBBONUS:COMBAT&pipe;AC&pipe;formula&pipe;TYPE=X
    // All TEMPBONUS lines saved in a PCG were active at save time.
    final parts = value.split('|');
    if (parts.isEmpty) return;
    final rawSource = parts[0].trim(); // e.g. "SPELL=Barkskin"
    final name = _formatTempBonusSource(rawSource);
    final tempBonuses = (data['tempBonuses'] ??= <dynamic>[]) as List;

    // Group all TBBONUS lines under one entry per source (one checkbox per spell/effect).
    final existing = tempBonuses.cast<Map>()
        .where((e) => e['rawSource'] == rawSource)
        .firstOrNull;
    final entry = existing ?? <String, dynamic>{
      'name':      name,
      'rawSource': rawSource,
      'active':    true,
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
    final abilities = data['selectedAbilities'] as Map;
    final feats = (abilities['FEAT'] ??= <String>[]) as List;
    if (!feats.contains(featName)) feats.add(featName);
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
    List<String> eqmods = []; // from CUSTOMIZATION DATA:EQMOD=... (key names only)
    final Map<String, String> eqmodArgs = {}; // key → arg (e.g. BOWSTR → "7", PLUS2W → "")
    // Extract CUSTOMIZATION:[...] block BEFORE splitting on | because the block
    // itself contains | characters (e.g. BASEITEM:X|DATA:NAME=Y$EQMOD=Z).
    final custMatch = RegExp(r'CUSTOMIZATION:\[([^\]]+)\]', caseSensitive: false).firstMatch(value);
    if (custMatch != null) {
      final custContent = custMatch.group(1)!;
      final bm = RegExp(r'BASEITEM:([^|$]+)', caseSensitive: false).firstMatch(custContent);
      if (bm != null) baseItem = bm.group(1)!.trim();
      final em = RegExp(r'\$EQMOD=([^\$\]]+)').firstMatch(custContent);
      if (em != null) {
        final raw = em.group(1)!.replaceAll('&pipe;', '|');
        // Each segment is KEY or KEY|ARG. Preserve the arg for numeric EQMODs.
        for (final seg in raw.split('.')) {
          if (seg.trim().isEmpty) continue;
          final pipeIdx = seg.indexOf('|');
          final k = (pipeIdx > 0 ? seg.substring(0, pipeIdx) : seg).trim();
          final a = pipeIdx > 0 ? seg.substring(pipeIdx + 1).trim() : '';
          if (k.isNotEmpty) {
            eqmods.add(k);
            if (a.isNotEmpty) eqmodArgs[k.toUpperCase()] = a;
          }
        }
      }
    }
    // Scan remaining simple key:value fields (safe to split on | here since
    // CUSTOMIZATION block has already been extracted above).
    for (final p in value.split('|').skip(1)) {
      final up = p.toUpperCase();
      if (up.startsWith('QUANTITY:') || up.startsWith('QTY:')) {
        qty = double.tryParse(p.substring(p.indexOf(':') + 1).trim()) ?? 1;
      } else if (up.startsWith('COST:')) {
        cost = double.tryParse(p.substring(5).trim()) ?? 0;
      } else if (up.startsWith('WT:')) {
        weight = double.tryParse(p.substring(3).trim()) ?? 0;
      } else if (up.startsWith('LOCATION:')) {
        location = p.substring(9).trim();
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
    if (eqmods.isNotEmpty)   entry['eqmods']   = eqmods;
    if (eqmodArgs.isNotEmpty) entry['eqmodArgs'] = eqmodArgs;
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

  /// Convert collected EQUIPSET entries into equippedSlots and containerContents.
  ///
  /// Java PCGen uses a tree-structured equipment set where:
  ///   Direct children of the root set → body-slot items
  ///   Children of a body-slot item   → contents of that container
  ///
  /// Example:
  ///   EQUIPSET:Hands|ID:0.1.58|VALUE:Glove of Storing      → equippedSlots['Hands']
  ///   EQUIPSET:Glove of Storing|ID:0.1.58.01|VALUE:Diamond Lance → containerContents['Glove of Storing'] += [Diamond Lance]
  static void _resolveEquipSets(Map<String, dynamic> data,
      List<Map<String, String>> sets, String activeId) {
    if (sets.isEmpty) return;
    final gear = data['gear'] as List? ?? [];
    // name (lower) → item key
    final nameToGearKey = <String, String>{};
    for (final item in gear) {
      if (item is Map) {
        final n = (item['name'] as String? ?? '').toLowerCase();
        final k = item['key'] as String? ?? '';
        if (n.isNotEmpty && k.isNotEmpty) nameToGearKey[n] = k;
      }
    }

    // Build ID → entry map for parent-chain lookups
    final idToEntry = <String, Map<String, String>>{};
    for (final entry in sets) {
      final id = entry['id'] ?? '';
      if (id.isNotEmpty) idToEntry[id] = entry;
    }

    final eq      = (data['equippedSlots'] ??= <String, String>{}) as Map;
    final carried = (data['carriedItems']  ??= <String>[])         as List;
    final cont    = (data['containerContents'] ??= <String, List<String>>{}) as Map<String, List<String>>;
    bool rightRingUsed = false;

    for (final entry in sets) {
      final esId    = entry['id']    ?? '';
      final esSlot  = entry['slot']  ?? '';
      final value   = entry['value'] ?? '';
      if (value.isEmpty || !esId.startsWith('$activeId.')) continue;

      final gearKey = nameToGearKey[value.toLowerCase()] ?? value;

      // Determine depth: count dots beyond the active ID prefix
      final suffix    = esId.substring(activeId.length + 1); // e.g. "58.01"
      final depth     = '.'.allMatches(suffix).length;       // 0 = direct child, 1 = container content

      if (depth == 0) {
        // Direct child of active set → body slot
        final slot = _equipsetSlotToSlot(esSlot, rightRingUsed);
        if (slot == 'Carried') {
          // Multiple items can be carried — store in list, not single-value map.
          if (!carried.contains(gearKey)) carried.add(gearKey);
        } else if (slot != null) {
          if (slot == 'Ring (Right)') rightRingUsed = true;
          eq[slot] = gearKey;
        }
        // Items with 'Equipped' slot that aren't body slots go to Carried
        // (slot == 'Carried' handled above)
      } else {
        // Nested item → inside a container.  Record in containerContents.
        // The slot name IS the container's item name (e.g. "Glove of Storing").
        (cont[esSlot] ??= []).add(value);

        // If the container is in a hand-type slot, a weapon inside it is the
        // effective equipped weapon for that slot.
        final parentId = esId.substring(0, esId.lastIndexOf('.'));
        final parentEntry = idToEntry[parentId];
        if (parentEntry != null) {
          final parentSlot = _equipsetSlotToSlot(parentEntry['slot'] ?? '', rightRingUsed);
          if (parentSlot == 'Hands' || parentSlot == 'Primary Hand') {
            // Weapon inside a hand-slot container → treat as Primary Hand weapon
            // only if no explicit Primary Hand item is already set.
            if (!eq.containsKey('Primary Hand')) {
              eq['Primary Hand'] = gearKey;
            }
          }
        }
      }
    }
  }

  static String? _equipsetSlotToSlot(String slot, bool rightRingUsed) {
    switch (slot.toLowerCase()) {
      case 'primary hand':   return 'Primary Hand';
      case 'both hands':     return 'Primary Hand';
      case 'secondary hand':
      case 'off hand':       return 'Off Hand';
      case 'shield':         return 'Off Hand';
      case 'head':           return 'Head';
      case 'eyes':           return 'Eyes';
      case 'neck':           return 'Neck';
      case 'shoulders':      return 'Shoulders';
      case 'back':           return 'Back';
      case 'body':
      case 'armor':          return 'Armor';
      case 'torso':
      case 'clothing':       return 'Torso';
      case 'arms':           return 'Arms';
      case 'hands':          return 'Hands';
      case 'fingers':        return rightRingUsed ? 'Ring (Right)' : 'Ring (Left)';
      case 'ring (left)':    return 'Ring (Left)';
      case 'ring (right)':   return 'Ring (Right)';
      case 'waist':
      case 'belt':           return 'Belt';
      case 'foot':
      case 'feet':           return 'Feet';
      case 'ammunition':     return 'Ammunition';
      case 'natural-primary':   return 'Natural-Primary';
      case 'natural-secondary': return 'Natural-Secondary';
      case 'equipped':
      case 'carried':        return 'Carried';
      default:               return null; // container or unknown
    }
  }

  /// Convert our slot name to the Java PCGen EQUIPSET slot name.
  static String _slotToEquipsetName(String slot) {
    switch (slot) {
      case 'Primary Hand':  return 'Primary Hand';
      case 'Off Hand':      return 'Secondary Hand';
      case 'Head':          return 'Head';
      case 'Eyes':          return 'Eyes';
      case 'Neck':          return 'Neck';
      case 'Shoulders':     return 'Shoulders';
      case 'Back':          return 'Back';
      case 'Armor':         return 'Body';
      case 'Torso':         return 'Clothing';
      case 'Arms':          return 'Arms';
      case 'Hands':         return 'Hands';
      case 'Ring (Left)':   return 'Fingers';
      case 'Ring (Right)':  return 'Fingers';
      case 'Belt':          return 'Waist';
      case 'Feet':          return 'Feet';
      case 'Ammunition':    return 'Ammunition';
      default:              return 'Carried';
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
    // SPELLNAME:Fireball|TIMES:1|CLASS:Wizard|BOOK:Known Spells|SPELLLEVEL:3|SOURCE:[...]
    final parts = value.split('|');
    if (parts.isEmpty) return;
    final spellName = parts[0].trim();
    int level = 0;
    String book = 'Class';
    String spellClass = '';
    for (final p in parts.skip(1)) {
      final up = p.toUpperCase();
      if (up.startsWith('SPELLLEVEL:')) {
        level = int.tryParse(p.substring(11).trim()) ?? 0;
      } else if (up.startsWith('BOOK:')) {
        book = p.substring(5).trim();
      } else if (up.startsWith('CLASS:')) {
        spellClass = p.substring(6).trim();
      }
    }
    // "Prepared Spells" book → prepared list; anything else → known list.
    final isPrepared = book.toLowerCase().contains('prepared');
    final spell = {
      'name': spellName,
      'key': spellName.toLowerCase().replaceAll(' ', '_'),
      'level': level,
      if (spellClass.isNotEmpty) 'class': spellClass,
      'book': book,
    };
    if (isPrepared) {
      (data['preparedSpells'] as List).add(spell);
    } else {
      (data['knownSpells'] as List).add(spell);
    }
  }

  static void _readDomain(Map<String, dynamic> data, String value) {
    // DOMAIN:Protection|DOMAINGRANTS:text|SOURCE:[...]
    final nameEnd = value.indexOf('|');
    final domainName = nameEnd > 0 ? value.substring(0, nameEnd).trim() : value.trim();
    if (domainName.isEmpty) return;
    final domains = (data['selectedDomains'] ??= <String>[]) as List;
    if (!domains.contains(domainName)) domains.add(domainName);
  }

  static void _readFollower(Map<String, dynamic> data, String value) {
    // FOLLOWER:name|TYPE:Familiar|RACE:race|HITDICE:0|FILE:x.pcg
    final parts = value.split('|');
    if (parts.isEmpty) return;
    final name = parts[0].trim();
    String type = '';
    String race = '';
    String file = '';
    for (final p in parts.skip(1)) {
      final up = p.toUpperCase();
      if (up.startsWith('TYPE:'))     type = p.substring(5).trim();
      if (up.startsWith('RACE:'))     race = p.substring(5).trim();
      if (up.startsWith('FILE:'))     file = p.substring(5).trim();
    }
    (data['companions'] as List).add({
      'name': name,
      'type': type,
      'race': race,
      'file': file,
    });
  }

  static void _readNote(Map<String, dynamic> data, String value, bool legacyPort) {
    // NOTE:name|ID:n|PARENTID:n|VALUE:text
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
          final cbMatch = RegExp(r'CLASSBOUGHT:\[([^\]]+)\]').firstMatch(rest);
          if (cbMatch != null) {
            for (final part in cbMatch.group(1)!.split('|')) {
              if (part.toUpperCase().startsWith('RANKS:')) {
                rank = double.tryParse(part.substring(6).trim()) ?? 0;
                break;
              }
            }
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
  /// Returns a map with keys: name, gameMode, race, primaryClass, totalLevel, campaigns.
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
            if (p.toUpperCase().startsWith('LEVEL:')) {
              level = int.tryParse(p.substring(6).trim()) ?? 0;
              break;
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
    }
    return result;
  }
}
