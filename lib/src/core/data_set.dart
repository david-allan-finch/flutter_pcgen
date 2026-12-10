// Copyright 2010 Connor Petty <cpmeister@users.sourceforge.net>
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
// Translation of pcgen.core.DataSet

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/bio_set.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/utils/last_group_separator.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/deity.dart';
import 'package:flutter_pcgen/src/core/domain.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/core/kit.dart';
import 'package:flutter_pcgen/src/core/language.dart';
import 'package:flutter_pcgen/src/core/pc_alignment.dart';
import 'package:flutter_pcgen/src/core/pc_check.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/pc_template.dart';
import 'package:flutter_pcgen/src/core/pc_stat.dart';
import 'package:flutter_pcgen/src/core/race.dart';
import 'package:flutter_pcgen/src/core/size_adjustment.dart';
import 'package:flutter_pcgen/src/core/skill.dart';
import 'package:flutter_pcgen/src/core/spell/spell.dart';
import 'package:flutter_pcgen/src/core/weapon_prof.dart';
import 'package:flutter_pcgen/src/core/character/companion_mod.dart';
import 'package:flutter_pcgen/src/core/armor_prof.dart';
import 'package:flutter_pcgen/src/core/shield_prof.dart';

// Holds all the data loaded from data sources for a given game mode.
class DataSet {
  final List<Race> races = [];
  final List<PCClass> classes = [];
  final List<Deity> deities = [];
  final List<Skill> skills = [];
  final List<PCTemplate> templates = [];
  final List<PCAlignment> alignments = [];
  final List<Kit> kits = [];
  final List<PCStat> stats = [];
  final List<PCCheck> checks = [];
  final List<Campaign> campaigns = [];
  final List<Equipment> equipment = [];
  final List<Domain> domains = [];
  final List<Language> languages = [];
  final List<WeaponProf> weaponProfs = [];
  final List<CompanionMod> companionMods = []; // FP-63: COMPANIONMOD lines
  final List<ArmorProf> armorProfs = []; // FP-85
  final List<ShieldProf> shieldProfs = []; // FP-85
  final List<SizeAdjustment> sizeAdjustments = [];

  /// FP-186 R1 F1: the global modifiers files' MODIFY values
  /// (`Face|SET|5,0|PRIORITY=5`).
  final List<String> globalModifies = [];
  final List<Spell> spells = [];
  final Map<AbilityCategory, List<Ability>> abilities = {};

  /// FP-158: the game mode's ability categories, then the data's (Java
  /// gameMode.getAllAbilityCategories). Before, the Feats tab took the
  /// categories that had abilities made in them, so a child category such as
  /// 3.5e's Fighter Feat (CATEGORY:FEAT, TYPE:Fighter) never showed.
  final List<AbilityCategory> abilityCategories = [];

  /// FP-158: Java DataSet's ability map keys: the categories visible to
  /// display (YES or QUALIFY), in Java's AbilityCategoryComparator order:
  /// display location FEATS, RACIAL ABILITIES, TRAITS, CLASS ABILITIES
  /// first, then the other locations by name; within one, by key.
  List<AbilityCategory> displayAbilityCategories() {
    const order = ['FEATS', 'RACIAL ABILITIES', 'TRAITS', 'CLASS ABILITIES'];
    int rank(String loc) {
      final i = order.indexOf(loc);
      return i < 0 ? order.length : i;
    }
    final out = [for (final c in abilityCategories) if (c.isVisible()) c];
    out.sort((a, b) {
      final la = a.getDisplayLocation().toUpperCase(), lb = b.getDisplayLocation().toUpperCase();
      if (la != lb) {
        final r = rank(la).compareTo(rank(lb));
        return r != 0 ? r : la.compareTo(lb);
      }
      return a.getKeyName().compareTo(b.getKeyName());
    });
    return out;
  }
  final List<String> xpTableNames = [];
  final List<String> characterTypes = [];

  Skill? speakLanguageSkill;
  String gameModeStr = '';
  /// FP-128: the game mode's bio set with the sources' BIOSET files (age
  /// sets and their bonuses, the races' BASEAGE lists). Null when the data
  /// set was not made by a source load: the game mode's own is used then.
  BioSet? bioSet;

  /// The game mode's GAMEMODEKEY (e.g. Pathfinder_RPG for the Pathfinder
  /// folder), empty if it has none. Java's GAMEMODEKEY token sets the game
  /// mode's name, which is what Java writes as GAMEMODE in a .pcg file.
  String gameModeKey = '';

  /// FP-156 D3: DEFAULTVARIABLEVALUE:DEITY (Java's DEITYINPUT channel
  /// default): the deity a character with none, or an unknown one, has.
  String defaultDeityKey = '';

  /// The GAMEMODE value for a .pcg file: the key, else the name (as
  /// GameMode.getGameModeKey falls back).
  String get pcgGameMode => gameModeKey.isNotEmpty ? gameModeKey : gameModeStr;

  // Add helpers
  void addRace(Race race) => races.add(race);
  void addClass(PCClass cls) => classes.add(cls);
  void addDeity(Deity deity) => deities.add(deity);
  void addSkill(Skill skill) => skills.add(skill);
  void addTemplate(PCTemplate template) => templates.add(template);
  void addAlignment(PCAlignment alignment) => alignments.add(alignment);
  void addKit(Kit kit) => kits.add(kit);
  void addStat(PCStat stat) => stats.add(stat);
  void addEquipment(Equipment eq) => equipment.add(eq);
  void addDomain(Domain domain) => domains.add(domain);
  void addLanguage(Language lang) => languages.add(lang);
  void addWeaponProf(WeaponProf prof) => weaponProfs.add(prof);
  void addSizeAdjustment(SizeAdjustment size) => sizeAdjustments.add(size);

  /// The shown name of the size with the letter [abbr] (the size line's
  /// DISPLAYNAME, as Java shows it), or [abbr] when the data has no such
  /// size (FP-175b2 review F1: the summary had a fixed English list).
  String sizeName(String abbr) {
    for (final z in sizeAdjustments) {
      if (z.getKeyName().toUpperCase() == abbr.toUpperCase()) return z.getDisplayName();
    }
    return abbr;
  }
  void addSpell(Spell spell) => spells.add(spell);

  void addAbility(AbilityCategory category, Ability ability) {
    abilities.putIfAbsent(category, () => []).add(ability);
  }

  // Adds an Ability using its own embedded category (from getCDOMCategory()).
  void addAbilityFlat(Ability ability) {
    final cat = (ability.getCDOMCategory() as AbilityCategory?) ??
        AbilityCategory(ability.getCategory().isNotEmpty ? ability.getCategory() : 'General');
    abilities.putIfAbsent(cat, () => []).add(ability);
  }

  List<Ability> getAbilitiesInCategory(AbilityCategory category) {
    return List.unmodifiable(abilities[category] ?? []);
  }

  // Returns all abilities across all categories as a flat list.
  List<Ability> getAllAbilities() =>
      abilities.values.expand((l) => l).toList();

  /// The abilities in [category]'s list, as Java's manufacturer for that
  /// category holds them: for a parent category the abilities made in it; for
  /// a child category (CATEGORY: on its ABILITYCATEGORY line) the parent's
  /// abilities it takes by TYPE or ABILITYLIST (AbilityCategory.includesAbility).
  List<Ability> abilitiesInCategory(AbilityCategory category) {
    final parent = category.getParentCategory();
    final made = abilities[parent] ?? const <Ability>[];
    if (parent == category) return List.unmodifiable(made);
    return made.where(category.includesAbility).toList();
  }

  // Returns the abilities of the category named [catName] (case-insensitive),
  // a child category's included (abilitiesInCategory).
  List<Ability> getAbilitiesByCategoryName(String catName) {
    final category = _categoryNamed(catName);
    return category == null ? <Ability>[] : abilitiesInCategory(category);
  }

  /// The category whose key is [name], case ignored: the game mode's, else
  /// one the loaded abilities were made in.
  AbilityCategory? _categoryNamed(String name) {
    final registered = AbilityCategory.get(name);
    if (registered != null) return registered;
    final lower = name.toLowerCase();
    for (final c in abilities.keys) {
      if (c.getKeyName().toLowerCase() == lower) return c;
    }
    return null;
  }

  /// The port's own name for class-granted abilities before FP-46; not a
  /// category in any game mode. Files the port saved may still hold it.
  static const legacyClassAbilityBucket = 'Class Ability';

  /// The ability with [key] in the category named [category], as Java looks
  /// an ability up: by category and key, case ignored, in that category's
  /// list (abilitiesInCategory). An unknown category finds nothing (Java:
  /// "Ability Category not found"). The one exception is the port's own
  /// legacy bucket [legacyClassAbilityBucket]: there the key is found only if
  /// exactly one loaded ability has it. Never "the first one found".
  Ability? findAbility(String category, String key) {
    final upper = key.toUpperCase();
    final cat = _categoryNamed(category);
    if (cat != null) {
      for (final a in abilitiesInCategory(cat)) {
        if (a.getKeyName().toUpperCase() == upper) return a;
      }
      return null;
    }
    if (category.toLowerCase() == legacyClassAbilityBucket.toLowerCase()) {
      final found = getAllAbilities()
          .where((a) => a.getKeyName().toUpperCase() == upper)
          .toList();
      return found.length == 1 ? found.single : null;
    }
    return null;
  }

  /// [findAbility] for a key as the character stores it, "Key" or
  /// "Key|Choice" (the choice is dropped).
  Ability? findSelectedAbility(String category, String storedKey) {
    final sep = storedKey.indexOf('|');
    return findAbility(category, sep >= 0 ? storedKey.substring(0, sep) : storedKey);
  }

  /// FP-189: an ABILITY grant's item as Java's AbilityLst (228-252) and
  /// AbilitySelection.decodeFeatSelectionChoice (121-138) read it: the
  /// ability of that very key (a key may hold brackets, "Naturally
  /// Something (comment)"), else the key before its last bracket group with
  /// that group's comma-separated choices ("GivingThingy(NoChooseFeat)",
  /// "Feat(Choice(Ride))"). Null if neither is an ability of [category].
  (Ability, List<String>)? findDecoratedAbility(String category, String key) {
    final a = findAbility(category, key);
    if (a != null) return (a, const <String>[]);
    if (!key.contains('(')) return null;
    final choices = <String>[];
    final String base;
    try {
      base = undecoratedName(key, choices);
    } catch (_) {
      return null; // Java: GroupingMismatchException
    }
    final b = findAbility(category, base);
    return b == null ? null : (b, List<String>.unmodifiable(choices));
  }

  /// Java AbilityUtilities.getUndecoratedName: "foo (bar, baz)" is "foo",
  /// with [specifics] ["bar", "baz"] (CoreUtility.split: by comma,
  /// trimmed). The port's AbilityUtilities brings in code that is not
  /// built, so the few lines are here.
  static String undecoratedName(String name, List<String> specifics) {
    final lgs = LastGroupSeparator(name);
    final sub = lgs.process();
    specifics.clear();
    if (sub != null) specifics.addAll(sub.split(',').map((s) => s.trim()));
    return lgs.getRoot().trim();
  }

  /// [autoGrants] without the choices.
  List<Ability> autoGrantedAbilities(dynamic obj, [Set<String>? seen,
          bool Function(List<String> grantPres, Ability ability)? qualifies, bool virtual = false]) =>
      [for (final g in autoGrants(obj, seen, qualifies, virtual)) g.ability];

  /// The abilities [obj] grants with `ABILITY:<category>|AUTOMATIC|<key>`,
  /// each looked up in its own category (`<category>|<key>` entries of
  /// AUTO_ABILITY_REFS, generic_loader). Missing ones are skipped.
  /// [seen] (of those entries) stops a chain that loops.
  ///
  /// FP-21: with [qualifies], a grant is taken only when it returns true for
  /// the grant's own PRE tokens (from the ABILITY: line) and the ability, as
  /// Java applies a grant only when its prerequisites pass. A grant that does
  /// not qualify is not marked as [seen], so another path may still grant it.
  ///
  /// FP-130: with [virtual], the grants of `ABILITY:<category>|VIRTUAL|...`
  /// tokens instead (VIRTUAL_ABILITY_REFS).
  ///
  /// FP-189: each with the choices its item names ([findDecoratedAbility]).
  List<({Ability ability, List<String> choices})> autoGrants(dynamic obj, [Set<String>? seen,
      bool Function(List<String> grantPres, Ability ability)? qualifies, bool virtual = false]) {
    final out = <({Ability ability, List<String> choices})>[];
    List? refs;
    List? presList;
    try {
      refs = (obj as dynamic).getSafeListFor(
          ListKey.getConstant<String>(virtual ? 'VIRTUAL_ABILITY_REFS' : 'AUTO_ABILITY_REFS')) as List?;
      presList = (obj as dynamic).getSafeListFor(
          ListKey.getConstant<String>(virtual ? 'VIRTUAL_ABILITY_REF_PRES' : 'AUTO_ABILITY_REF_PRES')) as List?;
    } catch (_) {
      return out;
    }
    // Each grant of a key has its own PREs (FP-21 F2): the key is granted
    // if any one of its grants passes, as each ABILITY: token is its own
    // conditional grant in Java.
    final grantsOf = <String, List<List<String>>>{};
    for (final e in presList ?? const []) {
      if (e is! String) continue;
      final parts = e.split('\t');
      (grantsOf[parts.first] ??= []).add(parts.skip(1).toList());
    }
    final done = <String>{};
    for (final ref in refs ?? const []) {
      if (ref is! String) continue;
      if (!done.add(ref)) continue;
      if (seen != null && seen.contains(ref)) continue;
      final sep = ref.indexOf('|');
      if (sep < 0) continue;
      final cat = ref.substring(0, sep), key = ref.substring(sep + 1);
      final grants = grantsOf[ref] ?? const [<String>[]];
      // FP-68: `ABILITY:<cat>|AUTOMATIC|TYPE=a.b` grants every ability of
      // the category that has all those TYPEs (Java's TYPE reference).
      final ku = key.toUpperCase();
      if (ku.startsWith('TYPE=') || ku.startsWith('TYPE.')) {
        final want = key.substring(5).split('.').map((t) => t.trim().toLowerCase()).where((t) => t.isNotEmpty).toSet();
        if (want.isEmpty) continue;
        // FP-94: the category's own list, as Java's manufacturer for it
        // holds it: a child category (Starfinder's "ACE PILOT Theme Benefit",
        // CATEGORY:Theme) takes its parent's abilities (abilitiesInCategory).
        // Before, only abilities made in a category of that very name were
        // looked at, so a theme's benefits (Ace Pilot's DEX +1) were lost.
        final category = _categoryNamed(cat);
        final pool = category != null
            ? abilitiesInCategory(category)
            : [for (final a in getAllAbilities()) if (a.getCategory().toLowerCase() == cat.toLowerCase()) a];
        for (final a in pool) {
          final types = {for (final t in a.getTypes()) t.toLowerCase()};
          if (!types.containsAll(want)) continue;
          final aRef = '$cat|${a.getKeyName()}';
          if (seen != null && seen.contains(aRef)) continue;
          if (qualifies != null && !grants.any((g) => qualifies(g, a))) continue;
          seen?.add(aRef);
          out.add((ability: a, choices: const <String>[]));
        }
        continue;
      }
      final found = findDecoratedAbility(cat, key);
      if (found == null) continue;
      final a = found.$1;
      if (qualifies != null && !grants.any((g) => qualifies(g, a))) continue;
      seen?.add(ref);
      out.add((ability: a, choices: found.$2));
    }
    return out;
  }

  /// The TYPEs of ability [key] (in [category], else in any category), for
  /// PREABILITY's TYPE.x entries (FP-21).
  List<String> abilityTypes(String key, [String? category]) {
    Ability? a;
    if (category != null) {
      a = findAbility(category, key);
    } else {
      final lower = key.toLowerCase();
      a = getAllAbilities().where((x) => x.getKeyName().toLowerCase() == lower).firstOrNull;
    }
    return a?.getTypes() ?? const [];
  }

  // Lookup helpers
  Race? findRace(String key) => _find(races, key);
  PCClass? findClass(String key) => _find(classes, key);
  Skill? findSkill(String key) => _find(skills, key);
  Deity? findDeity(String key) => _find(deities, key);
  PCStat? findStat(String key) => _find(stats, key);
  PCAlignment? findAlignment(String key) => _find(alignments, key);

  T? _find<T extends dynamic>(List<T> list, String key) {
    for (final item in list) {
      if ((item as dynamic).getKeyName().toLowerCase() == key.toLowerCase()) {
        return item;
      }
    }
    return null;
  }
}
