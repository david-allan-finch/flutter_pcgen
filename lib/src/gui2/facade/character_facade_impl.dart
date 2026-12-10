// Copyright 2009 (C) James Dempsey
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
// Translation of pcgen.gui2.facade.CharacterFacadeImpl

import 'package:flutter_pcgen/src/core/analysis/output_name_formatting.dart';
import 'package:flutter_pcgen/src/core/description.dart';
import 'package:flutter_pcgen/src/core/qualified_object.dart';
import 'package:flutter_pcgen/src/core/qualified_domain.dart';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/core/settings_handler.dart';
import 'package:flutter_pcgen/src/core/spell/prepared_spells.dart' as prep;
import 'package:flutter_pcgen/src/io/equip_sets.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/gender.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/integer_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/gear_buy_sell_scheme.dart';
import 'package:flutter_pcgen/src/core/analysis/eq_mod_choice.dart';
import 'package:flutter_pcgen/src/core/analysis/eq_mod_spell_choice.dart';
import 'package:flutter_pcgen/src/core/analysis/item_cost.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/skill.dart';
import 'package:flutter_pcgen/src/core/domain.dart';
import 'package:flutter_pcgen/src/core/language.dart';
import 'package:flutter_pcgen/src/core/pc_stat.dart';
import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/core/deity.dart';
import 'package:flutter_pcgen/src/io/entity_encoder.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/substitution_class.dart';
import 'package:flutter_pcgen/src/cdom/inst/pc_class_level.dart';
import 'package:flutter_pcgen/src/core/hit_die_lock.dart';
import 'package:flutter_pcgen/src/cdom/helper/follower_limit.dart';
import 'package:flutter_pcgen/src/core/character/companion_mod.dart';
import 'package:flutter_pcgen/src/core/weapon_prof.dart';
import 'package:flutter_pcgen/src/core/pc_template.dart';
import 'package:flutter_pcgen/src/core/race.dart';
import 'package:flutter_pcgen/src/core/sub_class.dart';
import 'package:flutter_pcgen/src/core/special_ability.dart';
import 'package:flutter_pcgen/src/core/spell/spell.dart';
import 'package:flutter_pcgen/src/core/spell/spell_lists.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_pcgen/src/rules/parsed_choose.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/formula_key.dart';
import 'package:flutter_pcgen/src/rules/bonus_accumulator.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/rules/formula_evaluator.dart';
import 'package:flutter_pcgen/src/facade/core/character_facade.dart';
import 'package:flutter_pcgen/src/facade/core/character_levels_facade.dart';
import 'package:flutter_pcgen/src/facade/core/description_facade.dart';
import 'package:flutter_pcgen/src/facade/core/equipment_list_facade.dart';
import 'package:flutter_pcgen/src/facade/core/equipment_set_facade.dart';
import 'package:flutter_pcgen/src/facade/core/companion_support_facade.dart';
import 'package:flutter_pcgen/src/facade/core/spell_support_facade.dart';
import 'package:flutter_pcgen/src/facade/core/temp_bonus_facade.dart';
import 'package:flutter_pcgen/src/facade/util/list_facade.dart';
import 'package:flutter_pcgen/src/facade/util/default_reference_facade.dart';
import 'package:flutter_pcgen/src/facade/util/reference_facade.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_abilities.dart';
import 'package:flutter_pcgen/src/system/language_bundle.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_levels_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/facade/description_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/facade/equipment_list_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/facade/equipment_set_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/facade/companion_support_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/facade/spell_support_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/facade/temp_bonus_facade_impl.dart';
import 'package:flutter_pcgen/src/core/eq_mod_equipment.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart' show ACType, ACControl, GameMode, UnitSet;
import 'package:flutter_pcgen/src/core/age_set.dart';
import 'package:flutter_pcgen/src/core/bio_set.dart';
import 'package:flutter_pcgen/src/core/rolling_methods.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/core/system/load_info.dart';
import 'package:flutter_pcgen/src/core/analysis/spell_level_entry.dart';
import 'package:flutter_pcgen/src/core/analysis/spell_like_ability.dart';

/// Main implementation of CharacterFacade — the primary model object for an
/// open character in the GUI. Wraps all character data and provides accessors
/// for every aspect of the character (stats, levels, equipment, spells, etc.).
///
/// This is a translation of the 4000-line Java CharacterFacadeImpl. The Dart
/// version centralises all character data in a `Map<String, dynamic>` and lazily
/// constructs sub-facades on first access.
class CharacterFacadeImpl extends ChangeNotifier implements CharacterFacade {
  final Map<String, dynamic> _data;

  // Sub-facades (lazily initialised)
  CharacterAbilities? _abilities;
  CharacterLevelsFacadeImpl? _levels;
  DescriptionFacadeImpl? _description;
  EquipmentListFacadeImpl? _equipmentList;
  CompanionSupportFacadeImpl? _companionSupport;
  SpellSupportFacadeImpl? _spellSupport;
  TempBonusFacadeImpl? _tempBonus;

  // Equipment sets
  final List<EquipmentSetFacadeImpl> _equipmentSets = [];
  int _activeEquipSetIndex = 0;
  bool _noGameModeReported = false;

  // ---- Rules engine --------------------------------------------------------
  BonusAccumulator _bonusAcc = BonusAccumulator();
  bool _bonusDirty = true; // rebuild on next access
  dynamic _dataset; // cached dataset reference for incremental rebuilds

  /// The data set this character was loaded or made with (FP-47: each
  /// character keeps its own, as Java's PlayerCharacter does).
  DataSet? get dataSet => _dataset is DataSet ? _dataset as DataSet : null;

  /// Maps stat abbreviation (e.g. 'STR') → stat key name (e.g. 'Strength').
  /// Built from dataset.stats in rebuildBonuses so _statModByAbb can resolve.
  final Map<String, String> _abbToStatKey = {};

  /// The dataset's stats by abbreviation (FP-94), so [_statModByAbb] can
  /// take the modifier of the total as Java does (non-ability, lock, bounds).
  final Map<String, PCStat> _statByAbb = {};

  /// Class skill names for this character (populated during rebuildBonuses).
  List<String> classSkillNames = const [];
  /// FP-112: the CCSKILL skills that are not class skills (lower case).
  List<String> crossClassSkillNames = const [];

  // Reference facades
  late final DefaultReferenceFacade<Object> _raceRef;
  late final DefaultReferenceFacade<Object> _alignmentRef;
  late final DefaultReferenceFacade<Object> _deityRef;
  late final DefaultReferenceFacade<String> _nameRef;
  late final DefaultReferenceFacade<String> _tabNameRef;
  late final DefaultReferenceFacade<String?> _fileRef;

  CharacterFacadeImpl(this._data) {
    // Race/alignment/deity are stored only as key strings; live objects are
    // reconstructed after load via restoreFromDataset().
    _raceRef = DefaultReferenceFacade(null);
    _alignmentRef = DefaultReferenceFacade(null);
    _deityRef = DefaultReferenceFacade(null);
    _nameRef = DefaultReferenceFacade(_data['name'] as String? ?? '');
    _tabNameRef = DefaultReferenceFacade(_data['tabName'] as String? ?? '');
    _fileRef = DefaultReferenceFacade(_data['fileName'] as String?);
    _loadEquipmentSets();
  }

  /// The set list from the character's EQUIPSET lines (FP-45); a character
  /// without any has the port's one default set.
  void _loadEquipmentSets() {
    _equipmentSets.clear();
    for (final e in EquipSets.topLevel(_data)) {
      _equipmentSets.add(_setFacade(e['slot'] as String? ?? '', e['id'] as String));
    }
    if (_equipmentSets.isEmpty) _equipmentSets.add(_setFacade('Default Set', '0.1'));
    final active = _equipmentSets.indexWhere((s) => s.id == EquipSets.activeId(_data));
    _activeEquipSetIndex = active < 0 ? 0 : active;
  }

  EquipmentSetFacadeImpl _setFacade(String name, String id) => EquipmentSetFacadeImpl(name,
      id: id, onRename: (n) {
    EquipSets.ensureSets(_data);
    EquipSets.rename(_data, id, n);
  });

  // ---- Identity -----------------------------------------------------------

  @override
  String getDisplayName() => _str('name');

  @override
  String getName() => _str('name');

  @override
  ReferenceFacade<String> getNameRef() => _nameRef;

  @override
  String getTabName() => _str('tabName').isNotEmpty ? _str('tabName') : getDisplayName();

  @override
  ReferenceFacade<String> getTabNameRef() => _tabNameRef;

  @override
  void setName(String name) {
    _set('name', name);
    _nameRef.set(name);
  }

  @override
  String getPlayersName() => _str('playerName');

  String getPlayerName() => _str('playerName');

  @override
  void setPlayersName(String name) => _set('playerName', name);

  void setPlayerName(String name) => _set('playerName', name);

  @override
  String? getFilePath() => _data['fileName'] as String?;

  String getFileName() => _str('fileName');

  @override
  void setFilePath(String? path) {
    _set('fileName', path ?? '');
    _fileRef.set(path);
  }

  void setFileName(String path) => setFilePath(path);

  @override
  ReferenceFacade<String?> getFileRef() => _fileRef;

  @override
  bool isDirty() => _data['modified'] as bool? ?? false;

  @override
  bool isModified() => isDirty();

  void setModified(bool modified) {
    _data['modified'] = modified;
    notifyListeners();
  }

  // ---- Prepared spells (FP-68 point 3, review N3) -------------------------

  /// Prepares [name] (a [level] spell of [cls]) once more on the prepared
  /// list [book] (Java SpellSupportFacadeImpl.addPreparedSpell), and marks
  /// the character changed.
  void prepareSpell({required String name, String? key, required String cls,
      required int level, String book = prep.defaultPreparedBook}) {
    prep.prepareSpell(_data, name: name, key: key, cls: cls, level: level, book: book);
    setModified(true);
  }

  /// Takes one preparation off (Java removePreparedSpell); marks changed.
  void unprepareSpell({required String name, required String cls,
      required int level, String book = prep.defaultPreparedBook}) {
    prep.unprepareSpell(_data, name: name, cls: cls, level: level, book: book);
    setModified(true);
  }

  /// The prepared lists (SPELLBOOK TYPE:2 only, review F1) as list → class
  /// → spell level → entries.
  Map<String, Map<String, Map<int, List<Map<String, dynamic>>>>> getPreparedTree() =>
      prep.preparedTree(_data);

  /// How many [level] spells of [cls] are prepared on [book] (TIMES summed).
  int getPreparedCount({required String cls, required int level,
      String book = prep.defaultPreparedBook}) =>
      prep.preparedCount(_data, cls: cls, level: level, book: book);

  /// The spells per day of the class [classKeyOrName] by spell level: its
  /// CAST row at its level, plus the bonus spells of its SPELLSTAT (D&D's
  /// rule: at spell level L ≥ 1, one more when the modifier is at least L,
  /// and one more per 4 over that). Moved here from the spell tab (review
  /// N3). Empty for a class not taken or with no CAST row.
  /// FP-129: [limitByStat] as Java's getCastForLevel: the export's count
  /// (SPELLLISTCAST, [getCastString]) passes false, so the MAXLEVELSTAT
  /// limit does not apply there (a Cleric 1 with WIS 10 shows 1 first-level
  /// slot); the "+1" and the Spells tab keep it.
  List<int> getSpellsPerDay(String classKeyOrName, {bool limitByStat = true}) {
    final ds = _dataset;
    if (ds is! DataSet) return const [];
    PCClass? cls;
    for (final c in ds.classes) {
      if (c.getKeyName() == classKeyOrName || c.getDisplayName() == classKeyOrName) cls = c;
    }
    if (cls == null) return const [];
    final lvl = spellTableLevel(cls);
    if (lvl <= 0) return const [];
    final table = cls.getSpellsPerDayAt(lvl);
    // FP-86 review F2: as Java's getCastForLevel, the stat for bonus spells
    // is the score plus bonusStat (BONUS:STAT CAST.<stat>, BASESPELLSTAT,
    // BASESPELLSTAT;CLASS=<class>), the same stat the DC uses.
    final stat = _spellStatOf(cls);
    final bonusStat = _spellStatBonus(cls, stat);
    final mod = stat == null ? 0 : _modForScore(stat, getEffectiveScore(stat) + bonusStat); // FP-151 review F1
    int bonusSpells(int sl) => sl >= 1 && mod >= sl ? (mod - sl) ~/ 4 + 1 : 0;
    // limitByStat: MAXLEVELSTAT=<stat> + bonusStat below the spell level
    // gives only the SPELLCAST bonuses (a Wizard 5 with INT 12 casts no
    // third-level spells). No limit when the game mode defines no such
    // variable.
    final maxLevelStat = stat == null ? null : _variableOrNull('MAXLEVELSTAT=${stat.getKeyName()}');
    // FP-86 (cause 4): BONUS:SPELLCAST and SPELLCASTMULT as Java's
    // getCastForLevel. Data writes `CLASS=Wizard;LEVEL=1`; Java's SpellCast
    // bonus reads it as `CLASS.Wizard;LEVEL.1`. A Ring of Wizardry's
    // SPELLCASTMULT doubles the table's number (not the stat's bonus).
    final key = cls.getKeyName().toUpperCase();
    var type = cls.getSpellType().trim().toUpperCase();
    if (type == 'NONE') type = '';
    int spellBonus(String category, Set<String> wanted) {
      var total = 0;
      for (final t in _bonusAcc.targetsOf(category)) {
        if (wanted.contains(t.replaceAll('=', '.').toUpperCase())) {
          total += _bonusAcc.totalInt(category, t);
        }
      }
      return total;
    }
    final out = <int>[];
    for (var sl = 0; sl < table.length; sl++) {
      final t = table[sl];
      final ownLevel = 'CLASS.$key;LEVEL.$sl';
      if (t < 0) {
        // Java: a level the class cannot cast still gets its own
        // SPELLCAST slots (and then the stat's bonus).
        final extra = spellBonus('SPELLCAST', {ownLevel});
        out.add(extra > 0 ? extra + bonusSpells(sl) : -1);
        continue;
      }
      final cast = spellBonus('SPELLCAST', {
        ownLevel, 'CLASS.ANY;LEVEL.$sl', 'CLASS.$key;LEVEL.ALL', 'CLASS.ANY;LEVEL.ALL',
        if (type.isNotEmpty) ...['TYPE.$type;LEVEL.$sl', 'TYPE.$type;LEVEL.ALL'],
      });
      if (limitByStat && maxLevelStat != null && maxLevelStat + bonusStat < sl) {
        out.add(cast);
        continue;
      }
      var mult = spellBonus('SPELLCASTMULT', {ownLevel, if (type.isNotEmpty) 'TYPE.$type;LEVEL.$sl'});
      if (mult < 1) mult = 1;
      out.add(cast + t * mult + bonusSpells(sl));
    }
    return out;
  }

  /// The PCStat of [cls]'s SPELLSTAT (by key or abbreviation), or null.
  PCStat? _spellStatOf(PCClass cls) {
    final ds = _dataset;
    if (ds is! DataSet) return null;
    final abb = cls.getSpellStat().toUpperCase();
    if (abb.isEmpty) return null;
    for (final s in ds.stats) {
      if (s.getKeyName().toUpperCase() == abb || s.getAbb().toUpperCase() == abb) return s;
    }
    return null;
  }

  /// Java's bonusStat for [cls] (getCastForLevel, PCBaseSpellStatTerm-
  /// Evaluator): BONUS:STAT to `CAST.<stat>`, `BASESPELLSTAT` and
  /// `BASESPELLSTAT;CLASS=<class>`. Added to the score for both the bonus
  /// spells and the DC (FP-86 review F2).
  int _spellStatBonus(PCClass cls, PCStat? stat) =>
      (stat == null ? 0 : _bonusAcc.totalInt('STAT', 'CAST.${stat.getKeyName()}')) +
      _bonusAcc.totalInt('STAT', 'BASESPELLSTAT') +
      _bonusAcc.totalInt('STAT', 'BASESPELLSTAT;CLASS=${cls.getKeyName()}');

  /// The character variable [name] (case ignored), or null if it has none.
  int? _variableOrNull(String name) {
    final vars = _data['charVariables'];
    if (vars is! Map) return null;
    final want = name.toUpperCase();
    for (final e in vars.entries) {
      if (e.key.toString().toUpperCase() == want && e.value is num) return (e.value as num).toInt();
    }
    return null;
  }

  /// FP-129: [value] split at the bars outside brackets (as
  /// PCGCharacterIO.splitTopLevel): `ADD:[SPELLCASTER:a|CHOICE:a]` stays one.
  static List<String> _splitTopLevel(String value) {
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

  /// FP-129: the levels (`<class>|<level>`) whose ADD:SPELLCASTER choice or
  /// saved bonuses the file has; the guess in _applySpellcasterAdvancements
  /// skips them.
  final Set<String> _savedSpellcasterLevels = {};

  /// FP-129: the classes a saved ADD:SPELLCASTER chose that the character
  /// has no level in: Java adds them at level 0 (SpellCasterToken.
  /// applyChoice, incrementClassLevel(0, ...)), so they have a spell block.
  /// The race's first (Java restores the race before the classes).
  final List<String> spellcasterZeroLevelClasses = [];

  /// FP-129: the bonuses Java's PCGVer2Parser restores for saved choices:
  /// - `RACE:<race>|ADD:[SPELLCASTER:<list>|CHOICE:<class>]`: BONUS:PCLEVEL
  ///   `|<class>|1` per choice (SpellCasterToken.applyChoice), when the race
  ///   has that ADD (parseAddTokenInfo matches the data's list);
  /// - a CLASSABILITIESLEVEL line: each saved `SAVES:[SAVE:BONUS|...]`
  ///   bonus, one of equal ones (SaveableBonusFacet). Its ADD choice adds
  ///   nothing (restoreChoice returns for a class level, review N1); it only
  ///   stops the guess on that level.
  /// Before, the race's choice was not read and a class level's was guessed
  /// (the caster class with most levels; none at level 0).
  List<ParsedBonus> _savedSpellcasterGrants(dynamic dataset) {
    _savedSpellcasterLevels.clear();
    spellcasterZeroLevelClasses.clear();
    final out = <ParsedBonus>[];
    if (dataset is! DataSet) return out;
    final taken = <String>{
      for (final l in (_data['classLevels'] as List? ?? const []))
        if (l is Map) l['classKey'].toString(),
    };
    String norm(String v) {
      // `1|Sorcerer` -> `Sorcerer` (the count is not part of the list)
      final bar = v.indexOf('|');
      return bar > 0 && int.tryParse(v.substring(0, bar).trim()) != null ? v.substring(bar + 1).trim() : v.trim();
    }
    // The choices of each ADD:[SPELLCASTER:<list>|CHOICE:..] in [parts]
    // whose list is one of [lists].
    List<String> choices(List<String> parts, List<String> lists) {
      final want = {for (final l in lists) norm(l)};
      final found = <String>[];
      for (final p in parts) {
        if (!p.toUpperCase().startsWith('ADD:[') || !p.endsWith(']')) continue;
        final inner = _splitTopLevel(p.substring(5, p.length - 1));
        if (inner.isEmpty || !inner.first.toUpperCase().startsWith('SPELLCASTER:')) continue;
        if (!want.contains(inner.first.substring(12).trim())) continue;
        for (final c in inner.skip(1)) {
          if (c.toUpperCase().startsWith('CHOICE:')) found.add(c.substring(7).trim());
        }
      }
      return found;
    }
    void choose(String cls) {
      if (!taken.contains(cls) && !spellcasterZeroLevelClasses.contains(cls)) {
        spellcasterZeroLevelClasses.add(cls);
      }
    }
    // The race line.
    final race = _raceRef.get();
    final rest = _data['raceLineRest'];
    if (race is Race && rest is String && rest.isNotEmpty) {
      final lists = race.getSafeListFor(ListKey.getConstant<String>('SPELLCASTER_TYPE'));
      final seen = <String>{};
      for (final c in choices(_splitTopLevel(rest.substring(1)), lists)) {
        if (!seen.add(c.toUpperCase())) continue;
        final b = ParsedBonus.parse('PCLEVEL|$c|1');
        if (b != null) out.add(b);
        choose(c);
      }
    }
    // The class levels.
    final classByKey = {for (final c in dataset.classes) c.getKeyName(): c};
    final levelOf = <String, int>{};
    for (final l in (_data['classLevels'] as List? ?? const [])) {
      if (l is! Map) continue;
      final key = l['classKey'].toString();
      final lv = levelOf[key] = (levelOf[key] ?? 0) + 1;
      final parts = (l['extraParts'] as List?)?.map((e) => e.toString()).toList() ?? const <String>[];
      if (parts.isEmpty) continue;
      final cls = classByKey[key];
      final bonuses = <String>{}; // one of equal bonuses (upper case)
      // FP-129 N1: Java's SpellCasterToken.restoreChoice returns at once for
      // a class level (PCClassLevel owner): the level's ADD choice adds no
      // bonus and no level-0 class; its saved SAVE:BONUS is what counts. The
      // choice still marks the level as saved, so the guess skips it.
      // FP-170a: the level's own line (a substitution level's when swapped).
      final picked = cls is! PCClass ? const <String>[] : choices(parts, levelOwner(cls, lv).spellcasterAdvancementsAt(lv));
      for (final p in parts) {
        if (!p.toUpperCase().startsWith('SAVES:[') || !p.endsWith(']')) continue;
        for (final sv in _splitTopLevel(p.substring(7, p.length - 1))) {
          final text = sv.replaceAll('&pipe;', '|');
          if (!text.toUpperCase().startsWith('SAVE:BONUS|')) continue;
          var b = text.substring(11);
          // Java: a level number may come first (BONUS|<level>|...).
          final bar = b.indexOf('|');
          if (bar > 0 && int.tryParse(b.substring(0, bar)) != null) b = b.substring(bar + 1);
          bonuses.add(b.toUpperCase());
        }
      }
      if (picked.isNotEmpty || bonuses.any((b) => b.startsWith('PCLEVEL|'))) {
        _savedSpellcasterLevels.add('$key|$lv');
      }
      for (final b in bonuses) {
        final pb = ParsedBonus.parse(b);
        if (pb != null) out.add(pb);
      }
    }
    return out;
  }

  /// The level [cls]'s CAST and KNOWN tables are read at, as Java's
  /// SpellSupportForPCClass (getCastForLevel, getKnownForLevel): the class
  /// level plus BONUS:PCLEVEL to the class and to `TYPE.<spell type>` (a
  /// prestige class's "+1 spellcasting level"). Not the caster level
  /// (FP-86: the export read the table at the caster level, so a Sorcerer 19
  /// with caster level 38 got the level-20 row). 0 when not taken.
  ///
  /// FP-129: a class at level 0 that a saved ADD:SPELLCASTER chose (Java's
  /// SpellCasterToken.applyChoice adds it at level 0) reads the table at its
  /// PCLEVEL bonuses alone: an Aranea's Sorcerer. Before, 0: no block.
  int spellTableLevel(PCClass cls) {
    var lvl = 0;
    for (final l in (_data['classLevels'] as List? ?? const [])) {
      if (l is Map && l['classKey'] == cls.getKeyName()) lvl++;
    }
    if (lvl == 0 && !spellcasterZeroLevelClasses.contains(cls.getKeyName())) return 0;
    lvl += _bonusAcc.totalInt('PCLEVEL', cls.getKeyName());
    final type = cls.getSpellType().trim();
    if (type.isNotEmpty && type.toUpperCase() != 'NONE') {
      lvl += _bonusAcc.totalInt('PCLEVEL', 'TYPE.$type');
    }
    return lvl;
  }

  // ---- Race ---------------------------------------------------------------

  @override
  DefaultReferenceFacade<Object> getRaceRef() => _raceRef;

  /// Assign a race. Stores only the key name in the serialisable data map;
  /// the live object is kept in [_raceRef] for in-session use.
  @override
  void setRace(Object race) {
    _keptAvailableDomains = null; // FP-156 D2: Java refreshRaceRelatedFields rebuilds the domain list
    // FP-64: the old race's automatic languages go with it, as in Java (a
    // Dwarf turned Halfling no longer speaks Dwarven). Those the new race
    // also grants are added back below.
    final old = _raceRef.get();
    if (old != null && !identical(old, race)) {
      final oldAuto = <String>{};
      try {
        _collectChainLanguages(old, _dataset, oldAuto, <String>{}, {});
      } catch (_) {}
      final langKeys = _data['languageKeys'];
      if (langKeys is List && oldAuto.isNotEmpty) langKeys.removeWhere(oldAuto.contains);
    }
    final newKey = (race as dynamic).getKeyName() as String? ?? '';
    // FP-68: the old race's CHOOSE choice (`|APPLIEDTO:`) goes with it.
    if (newKey != _data['raceKey']) _data.remove('raceLineRest');
    _data['raceKey'] = newKey;
    _raceRef.set(race);
    _applyRaceTraits(race);
    _rebuild();
    notifyListeners();
  }

  /// Grant automatic languages and store size/speed from the race object.
  void _applyRaceTraits(dynamic race) {
    try {
      // Size
      final size = (race as dynamic).getSize() as String? ?? '';
      if (size.isNotEmpty) _data['raceSize'] = size;

      // Movement speeds
      final speeds = (race as dynamic).getMoveSpeeds() as Map<String, int>?;
      if (speeds != null && speeds.isNotEmpty) _data['raceSpeeds'] = speeds;

      // Auto languages + bonus languages — walk full ability chain
      final autoLangs = <String>{};
      final bonusLangs = <String>{};
      _collectChainLanguages(race, _dataset, autoLangs, bonusLangs, {});
      if (autoLangs.isNotEmpty) {
        final langKeys = (_data['languageKeys'] ??= <String>[]) as List;
        for (final lang in autoLangs) {
          if (!langKeys.contains(lang)) langKeys.add(lang);
        }
      }
      _data['raceBonusLanguages'] = bonusLangs.toList();
    } catch (_) {}
  }

  String getRaceKey() => _data['raceKey'] as String? ?? '';

  // ---- Alignment ----------------------------------------------------------

  @override
  DefaultReferenceFacade<Object> getAlignmentRef() => _alignmentRef;

  @override
  void setAlignment(Object? alignment) {
    // Store only the key name; object kept in ref for in-session use.
    if (alignment != null) {
      _data['alignmentKey'] = (alignment as dynamic).getKeyName() as String? ?? '';
    }
    _alignmentRef.set(alignment);
    notifyListeners();
  }

  // ---- Deity --------------------------------------------------------------

  @override
  DefaultReferenceFacade<Object> getDeityRef() => _deityRef;

  @override
  void setDeity(Object? deity) {
    _keptAvailableDomains = null; // FP-156 D2: Java setDeity rebuilds the domain list
    if (deity != null) {
      _data['deityKey'] = (deity as dynamic).getKeyName() as String? ?? '';
      // FP-167a: the deity's weapons are no longer granted here: Java gives
      // them only with an AUTO:WEAPONPROF|DEITYWEAPONS ([getWeaponProficiencies]).
    }
    _deityRef.set(deity);
    notifyListeners();
  }

  // ---- Gender / Age -------------------------------------------------------

  /// FP-164: Java's GenderFacet.getGender: the GENDERLOCK of the
  /// character's templates (the last one), else the gender set, else
  /// Gender.getDefaultValue(), Male. Never empty (a new character is Male;
  /// before, '' and the PCG got an empty GENDER line Java warns about).
  Gender getGenderObject() {
    final lock = genderLock();
    if (lock != null) return lock;
    return Gender.byJavaName(_str('gender')) ?? Gender.getDefaultValue();
  }

  /// The GENDERLOCK of the character's templates, the last one (Java
  /// GenderFacet.findTemplateGender, in TemplateFacet's order: the order
  /// the templates were added), or null. Here: the applied templates in the
  /// character's order, then the granted ones.
  Gender? genderLock() {
    final ds = _dataset;
    if (ds is! DataSet) return null;
    String bare(String k) => (k.contains('|') ? k.substring(0, k.indexOf('|')) : k).trim().toLowerCase();
    final byKey = {for (final t in ds.templates) t.getKeyName().toLowerCase(): t};
    final ordered = [
      for (final k in getAppliedTemplateKeys())
        if (byKey[bare(k)] != null) byKey[bare(k)]!,
      ...getGrantedTemplates(),
    ];
    Gender? g;
    for (final o in ordered) {
      final lock = o.getSafeObject(CDOMObjectKey.getConstant<String>('GENDER_LOCK'));
      if (lock is String) g = Gender.byJavaName(lock) ?? g;
    }
    return g;
  }

  /// Java's getGenderString: the gender's shown name.
  @override
  String getGender() => getGenderObject().javaName;

  /// Java's setGender(String) from the gender list: one of the genders by
  /// its name; other text changes nothing. Stored even under a template's
  /// lock (Java genderFacet.set); [getGender] gives the lock.
  @override
  void setGender(String gender) {
    final g = Gender.byJavaName(gender.trim());
    if (g != null) _set('gender', g.javaName);
  }

  @override
  int getAge() => (_data['age'] as num?)?.toInt() ?? 0;

  /// FP-128: the bio set: the data set's (the game mode's with the sources'
  /// BIOSET files), else the game mode's own.
  BioSet? _bioSetOf(dynamic dataset) {
    if (dataset is DataSet && dataset.bioSet != null) return dataset.bioSet;
    return SystemCollections.getGameModeNamed(getGameMode())?.getBioSet();
  }

  /// FP-128: the character's region (the PCG's REGION line; Java
  /// RegionFacet). "None" is a region of its own in Java, with no bio set
  /// entries, so the lookups fall back to those with no region. The
  /// templates' REGION is not read.
  String? get _bioRegion {
    final r = (_data['pcgSettings'] as Map?)?['REGION'];
    return r is String && r.isNotEmpty ? r : null;
  }

  /// FP-128: Java AgeSetFacet.getAgeSetIndex: from the race's BASEAGE list
  /// and the age. Before, always 0.
  int _ageSetIndex(dynamic dataset) =>
      _bioSetOf(dataset)?.ageSetIndexFor(_bioRegion, _bioRaceKey, getAge()) ?? 0;

  String get _bioRaceKey {
    final r = _raceRef.get();
    return r is Race ? r.getKeyName() : getRaceKey();
  }

  /// FP-128: the character's age set (AgeSetFacet), or null.
  AgeSet? _ageSet(dynamic dataset) =>
      _bioSetOf(dataset)?.getAgeSet(_bioRegion, _ageSetIndex(dataset));

  @override
  void setAge(int age) {
    _data['age'] = age;
    notifyListeners();
  }

  @override
  String getAgeCategory() => _str('ageCategory');

  // ---- Abilities (stats) --------------------------------------------------

  CharacterAbilities get abilities =>
      _abilities ??= CharacterAbilities(_data);

  // ---- Levels -------------------------------------------------------------

  @override
  CharacterLevelsFacade getLevels() =>
      _levels ??= CharacterLevelsFacadeImpl(_data);

  @override
  int getTotalLevels() {
    if (_data['classLevels'] is List) {
      return (_data['classLevels'] as List).length;
    }
    return 0;
  }

  @override
  int getXP() => (_data['xp'] as num?)?.toInt() ?? 0;

  @override
  void setXP(int xp) {
    _data['xp'] = xp;
    notifyListeners();
  }

  void adjustXP(int delta) {
    _data['xp'] = ((_data['xp'] as num?)?.toInt() ?? 0) + delta;
    notifyListeners();
  }

  @override
  /// FP-92 (A9): Java's minXPForNextECL, the game mode's level table at
  /// the next level. It read a field nothing set (0), and the Summary had a
  /// fixed table of its own. ECL is the class levels: the facade has no
  /// level adjustment yet.
  int getXPForNextLevel() => minXPForLevel(getTotalCharacterLevel() + 1);

  /// Java LevelTableFacet.minXPForLevel: the MINXP of [level]'s line in the
  /// character's XP table (EXPERIENCETABLE, else the mode's first), with
  /// the line's LEVEL value replaced by [level] (getMinXPVariable); 0 when
  /// the mode has no level table.
  int minXPForLevel(int level) {
    final gm = SystemCollections.getGameModeNamed(getGameMode());
    if (gm == null) return 0;
    final info = gm.getLevelInfoFor(_xpTableIn(gm), level);
    if (info == null) return 0;
    final f = info.minXPString.replaceAll(info.levelString, '$level');
    try {
      return FormulaEvaluator.evaluate(f, const FormulaContext()).toInt();
    } catch (_) {
      return 0;
    }
  }

  /// The character's XP table (PCG EXPERIENCETABLE). FP-84: the reader's
  /// key is xpTableName; before, this read 'xpTable', which nothing sets, so
  /// the rank caps always took the default table.
  @override
  String getXPTableName() => _str('xpTableName');

  // ---- Description --------------------------------------------------------

  @override
  DescriptionFacade getDescription() =>
      _description ??= DescriptionFacadeImpl(
          (_data['description'] as Map<String, dynamic>?) ?? <String, dynamic>{});

  // ---- Equipment ----------------------------------------------------------

  @override
  EquipmentListFacade getEquipmentList() =>
      _equipmentList ??= EquipmentListFacadeImpl(_data);

  @override
  List<EquipmentSetFacade> getEquipmentSets() =>
      List.unmodifiable(_equipmentSets);

  @override
  EquipmentSetFacade getEquippedItems() =>
      _equipmentSets[_activeEquipSetIndex.clamp(0, _equipmentSets.length - 1)];

  /// A new, empty set, saved with the character (Java createEquipmentSet).
  @override
  void addEquipmentSet(String name) {
    final id = EquipSets.add(_data, name);
    _equipmentSets.add(_setFacade(name, id));
    notifyListeners();
  }

  /// Removes a set and its items from the character. The last set stays.
  @override
  void removeEquipmentSet(EquipmentSetFacade set) {
    if (_equipmentSets.length <= 1 || set is! EquipmentSetFacadeImpl) return;
    EquipSets.ensureSets(_data);
    if (identical(getEquippedItems(), set)) {
      // Switch away first; the removed set's state goes with it.
      _switchEquipSet(_equipmentSets.firstWhere((s) => !identical(s, set)).id);
    }
    EquipSets.remove(_data, set.id);
    _equipmentSets.remove(set);
    _activeEquipSetIndex = _equipmentSets.indexWhere((s) => s.id == EquipSets.activeId(_data));
    notifyListeners();
  }

  /// The weight carried in the active set (Java TotalWeightFacet, FP-45
  /// review W1); without set lines, every gear item at its quantity.
  double getCarriedWeight() {
    // FP-105: containers' constant / reduced weight, and the first worn
    // clothing free unless the game mode's CLOTHINGENCUMBRANCE rule is on.
    final w = EquipSets.carriedWeight(_data,
        info: _itemWeightInfo, firstClothingFree: !checkRule('CLOTHINGENCUMBRANCE'));
    if (w != null) return w;
    var total = 0.0;
    for (final g in (_data['gear'] as List?) ?? const []) {
      if (g is! Map) continue;
      total += ((g['weight'] as num?)?.toDouble() ?? 0) * ((g['qty'] as num?)?.toDouble() ?? 1);
    }
    return total;
  }

  // ---- Carried load, FP-105 (Java LoadFacet) ------------------------------

  /// Java Globals.checkRule for this character's game mode (FP-180 R1:
  /// the mode's own default unless the user chose otherwise).
  bool checkRule(String key) {
    GameMode? gm;
    try {
      gm = SystemCollections.getGameModeNamed(getGameMode());
    } catch (_) {}
    return Globals.checkRule(key, gm);
  }

  /// The data set's items by key and by name, lower-cased (FP-105).
  Map<String, dynamic> _eqIndex = const {};
  int _eqIndexFor = 0;

  /// What the data says about an item line's weight (FP-105): its
  /// CONTAINS's constant weight ('*') or weight reduction ("n%"), and
  /// whether it is CLOTHING. A customized item is its base item's. Null
  /// when the item is not in the data set.
  ({bool constant, int reduce, bool clothing})? _itemWeightInfo(String value) {
    final ds = _dataset;
    if (ds == null) return null;
    if (_eqIndexFor != identityHashCode(ds)) {
      final idx = <String, dynamic>{};
      for (final item in ((ds as dynamic).equipment as List? ?? const [])) {
        if (item is! Equipment) continue;
        idx.putIfAbsent(item.getKeyName().toLowerCase(), () => item);
        idx.putIfAbsent(item.getDisplayName().toLowerCase(), () => item);
      }
      _eqIndex = idx;
      _eqIndexFor = identityHashCode(ds);
    }
    final lv = value.toLowerCase();
    Map? g;
    for (final e in (_data['gear'] as List?) ?? const []) {
      if (e is Map && (e['name'] as String? ?? '').toLowerCase() == lv) {
        g = e;
        break;
      }
    }
    Equipment? item;
    for (final k in [g?['dsKey'], g?['key'], g?['baseItem'], value]) {
      if (k is String && k.isNotEmpty) item = _eqIndex[k.toLowerCase()] as Equipment?;
      if (item != null) break;
    }
    if (item == null) return null;
    var constant = false, reduce = 0;
    final contains = item.getSafeListFor(ListKey.getConstant<String>('CONTAINS_LIST'));
    if (contains.isNotEmpty) {
      // Java ContainsToken: "*n" constant weight, "r%n" r per cent.
      final w = contains.last.split('|').first.trim();
      if (w.startsWith('*')) {
        constant = true;
      } else {
        final p = w.indexOf('%');
        if (p > 0) reduce = int.tryParse(w.substring(0, p)) ?? 0;
      }
    }
    return (constant: constant, reduce: reduce, clothing: item.isType('CLOTHING'));
  }

  /// The game mode's load.lst (Java SettingsHandler.getGameAsProperty()
  /// .getLoadInfo()); null when the game mode is not loaded.
  LoadInfo? get _loadInfo {
    try {
      return SystemCollections.getGameModeNamed(getGameMode())?.loadInfo;
    } catch (_) {
      return null;
    }
  }

  /// Java keeps these as Float: rounded so "1/3" of 300 is 100, not 99.
  static double _f32(double v) => (Float32List(1)..[0] = v)[0];

  /// The most the character can carry times [mult], as Java's
  /// LoadFacet.getMaxLoad: the load.lst value for the LOADSCORE variable
  /// (BONUS:VAR|LOADSCORE|STRSCORE in the stats), times the current size's
  /// SIZEMULT plus BONUS:LOADMULT|TYPE=SIZE (the size lines' quadruped
  /// legs), through the game mode's MODIFIER formula if it has one. 0
  /// without the game mode's load.lst. Before, the sheet guessed it from
  /// the STR modifier (STR x 3.33 / 6.67 / 10).
  double getMaxLoad([double mult = 1.0]) {
    final info = _loadInfo;
    if (info == null) return 0;
    final score = getVariable('LOADSCORE').toInt();
    final value = info.getLoadScoreValue(score);
    final sizeMult = info.sizeMultFor(getRaceSize()) + _bonusAcc.total('LOADMULT', 'TYPE=SIZE');
    final f = info.getModifyFormula();
    if (f != null && f.isNotEmpty) {
      final formula = f.replaceAll(r'$$SCORE$$', (value * mult * sizeMult).toString());
      try {
        return FormulaEvaluator.evaluate(formula, _buildFormulaCtx()).toDouble().truncateToDouble();
      } catch (_) {
        return 0;
      }
    }
    return _f32(value * mult * sizeMult);
  }

  /// Java CharacterDisplay.getLoadToken (WEIGHT.LIGHT and the like): the
  /// max load times the load's multiplier, whole pounds; 0 for a load the
  /// game mode does not name.
  int loadLimit(String type) {
    final m = _loadInfo?.getLoadMultiplier(type);
    return m == null ? 0 : getMaxLoad(m).toInt();
  }

  /// The load the weight carried puts the character in, as Java's
  /// LoadFacet.getLoadType: LIGHT, MEDIUM, HEAVY or OVERLOAD, by the
  /// weight's share of the max load against the game mode's ENCUMBRANCE
  /// multipliers; LIGHT when the "Apply Load Penalty to AC and Skills" rule
  /// (SYS_LDPACSK) is off. As Java, nothing carried with a max load of 0 is
  /// OVERLOAD (0/0). Before, always light.
  String getLoadType() {
    final info = _loadInfo;
    if (info == null) return 'LIGHT';
    final ratio = getCarriedWeight() / getMaxLoad();
    if (!checkRule('SYS_LDPACSK')) return 'LIGHT';
    for (final t in const ['LIGHT', 'MEDIUM', 'HEAVY']) {
      final m = info.getLoadMultiplier(t);
      if (m != null && ratio <= m) return t;
    }
    return 'OVERLOAD';
  }

  /// A weight in pounds in the game mode's unit set, as Java's
  /// displayWeightInUnitSet (pattern "#.##"), with the unit ("98 lbs.") when
  /// [unit] is set, as getWeightUnit.
  String weightText(num lbs, {bool unit = false}) {
    // FP-186: the unit set's own pattern (Java displayWeightInUnitSet).
    final us = unitSet();
    if (us != null) return unit ? '${us.displayWeightInUnitSet(lbs)}${us.getWeightUnit()}' : us.displayWeightInUnitSet(lbs);
    const factor = 1.0, u = 'lbs.';
    final v = lbs * factor;
    final n = v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
    if (!unit) return n;
    final shown = u == 'ftin' ? u : u.startsWith('~') ? u.substring(1) : ' $u';
    return '$n$shown';
  }

  /// How many top-level equipment sets the character has.
  int get equipmentSetCount => _equipmentSets.length;

  /// Makes [set] the active set: the equipped items, AC, weapons, weight and
  /// bonuses come from it from now on (Java setCalcEquipSetId, FP-45).
  @override
  void setActiveEquipmentSet(EquipmentSetFacade set) {
    if (set is! EquipmentSetFacadeImpl || !_equipmentSets.contains(set)) return;
    if (set.id == EquipSets.activeId(_data) && EquipSets.entries(_data).isNotEmpty) return;
    // Unsaved edits of the set left stay in memory until save (review F1).
    _switchEquipSet(set.id);
    notifyListeners();
  }

  void _switchEquipSet(String id) {
    EquipSets.switchTo(_data, id);
    _activeEquipSetIndex = _equipmentSets.indexWhere((s) => s.id == id);
    if (_dataset != null) rebuildBonuses(_dataset);
  }

  /// Runs [body] once per top-level set, with that set active, then puts
  /// the character back exactly as it was (Java EquipSetLoopDirective). An
  /// export never changes the open character (review F1).
  void forEachEquipmentSet(void Function() body) {
    if (EquipSets.entries(_data).isEmpty) {
      body(); // the port's one default set, already active
      return;
    }
    final snap = EquipSets.snapshot(_data);
    final index = _activeEquipSetIndex;
    try {
      for (final s in List.of(_equipmentSets)) {
        _switchEquipSet(s.id);
        body();
      }
    } finally {
      EquipSets.restore(_data, snap);
      _activeEquipSetIndex = index;
      if (_dataset != null) rebuildBonuses(_dataset);
    }
  }

  // ---- Companions ---------------------------------------------------------

  @override
  CompanionSupportFacade getCompanionSupport() =>
      _companionSupport ??= CompanionSupportFacadeImpl(_data);

  // ---- Spells -------------------------------------------------------------

  @override
  SpellSupportFacade getSpellSupport() =>
      _spellSupport ??= SpellSupportFacadeImpl(_data);

  // ---- Temp bonuses -------------------------------------------------------

  @override
  TempBonusFacade getTempBonusFacade() =>
      _tempBonus ??= TempBonusFacadeImpl(_data, []);

  // ---- HP -----------------------------------------------------------------

  /// Current hit points (may be less than max due to damage).
  @override
  int getHP() => (_data['hp'] as num?)?.toInt() ?? getMaxHP();

  /// Maximum hit points — sum of per-level HP plus CON modifier per level
  /// plus BONUS:HP bonuses (Toughness feat, temporary effects, etc.).
  @override
  int getMaxHP() {
    // FP-63 B2: Java's hitPoints: with an open master and a COPYMASTERHP,
    // the formula with MASTER as the master's hit points.
    final copyHp = _copyMasterFormula(StringKey.masterHpFormula);
    if (copyHp != null) return _copyMasterValue(copyHp, masterCharacter!.getMaxHP());
    final levels = _data['classLevels'] as List? ?? [];
    // FP-65 D1: Java's hitPoints: each level's HP plus the stat lines'
    // BONUS:HP|BONUS (Constitution's CON), at least 1 a level, then
    // BONUS:HP|CURRENTMAX. The port added its own CON per level, every
    // HP|BONUS and WOUNDPOINTS (a separate pool in Java).
    // FP-151 G1: CURRENTMAX is always added, also when no level has rolled
    // HP (Fantasy Craft: HITPOINTS:0, all HP is BONUS:HP|CURRENTMAX on the
    // class; was 0) and with no class levels (review N4). One path, so the
    // old "only with rolled HP" rule has no branch left to come back in.
    final perLevel = _statLineAcc.totalInt('HP', 'BONUS');
    var total = 0;
    for (final l in levels) {
      if (l is! Map) continue;
      final hp = (l['hp'] as num?)?.toInt() ?? 0;
      if (hp > 0) total += hp + perLevel < 1 ? 1 : hp + perLevel;
    }
    return total + _bonusAcc.totalInt('HP', 'CURRENTMAX');
  }

  @override
  void setHP(int hp) {
    _data['hp'] = hp;
    notifyListeners();
  }

  // ---- Sheet input variables -----------------------------------------------
  // These are persisted in the character file so editable fields on the sheet
  // (current HP, ammo checkboxes, etc.) survive save/load.

  /// Read a sheet input variable. 'PC.HP' maps to current HP; all others go
  /// to a generic string map stored under 'sheetVars'.
  String getSheetVar(String key) {
    if (key == 'PC.HP') return (_data['hp'] as num?)?.toInt().toString() ?? '';
    final vars = _data['sheetVars'] as Map?;
    return vars?[key]?.toString() ?? '';
  }

  /// Write a sheet input variable.  Does NOT call notifyListeners so that
  /// typing in an input field does not trigger a full sheet rebuild.
  void setSheetVar(String key, String value) {
    if (key == 'PC.HP') {
      final n = int.tryParse(value.trim());
      if (n != null) _data['hp'] = n;
    } else {
      ((_data['sheetVars'] ??= <String, String>{}) as Map)[key] = value;
    }
  }

  /// All sheet vars for PCG serialisation, including PC.HP if set.
  Map<String, String> getSheetVars() {
    final result = <String, String>{};
    final hp = (_data['hp'] as num?)?.toInt();
    if (hp != null) result['PC.HP'] = hp.toString();
    final m = _data['sheetVars'];
    if (m is Map) {
      m.forEach((k, v) => result[k.toString()] = v.toString());
    }
    return result;
  }

  /// Set the HP gained at level [levelIndex] (0-based).
  void setLevelHP(int levelIndex, int hp) {
    final levels = _data['classLevels'] as List? ?? [];
    if (levelIndex >= 0 && levelIndex < levels.length) {
      if (levels[levelIndex] is Map) {
        (levels[levelIndex] as Map)['hp'] = hp.clamp(1, 999);
        notifyListeners();
      }
    }
  }

  /// Roll random HP for level [levelIndex] using the class's HD.
  /// Returns the rolled value.
  int rollLevelHP(int levelIndex, int hdSize) {
    // Simple pseudo-random using current time — no dart:math import needed.
    final roll = (DateTime.now().microsecondsSinceEpoch % hdSize) + 1;
    setLevelHP(levelIndex, roll);
    return roll;
  }

  // ---- Saving throws -------------------------------------------------------

  @override
  int getFortSave() {
    final acc = _bonusAcc;
    final copied = _copiedBaseCheck('FORTITUDE'); // FP-63 B2
    // totalIntWithAll already includes the SAVE|ALL bucket — don't add it again.
    // FP-87: Java's getTotalCheck, the base plus SAVE|Fortitude (SAVE|ALL once;
    // it was added to the BASE term as well, so twice).
    final base = acc.totalIntWithAll('SAVE', 'Fortitude') +
                 acc.totalInt('SAVE', 'BASE.FORTITUDE') + acc.totalInt('SAVE', 'BASE.ALL') +
                 acc.totalIntWithAll('CHECKS', 'Fortitude');
    // FP-65 D1: the stat is the check line's own BONUS:SAVE|Fortitude|CON.
    if (base == 0 && copied == 0) return (_data['fortSave'] as num?)?.toInt() ?? 0;
    return base + copied;
  }

  @override
  int getRefSave() {
    final acc = _bonusAcc;
    final copied = _copiedBaseCheck('REFLEX'); // FP-63 B2
    // FP-87: Java's getTotalCheck, the base plus SAVE|Reflex (SAVE|ALL once;
    // it was added to the BASE term as well, so twice).
    final base = acc.totalIntWithAll('SAVE', 'Reflex') +
                 acc.totalInt('SAVE', 'BASE.REFLEX') + acc.totalInt('SAVE', 'BASE.ALL') +
                 acc.totalIntWithAll('CHECKS', 'Reflex');
    // FP-65 D1: the stat is the check line's own BONUS:SAVE|Reflex|DEX.
    if (base == 0 && copied == 0) return (_data['refSave'] as num?)?.toInt() ?? 0;
    return base + copied;
  }

  @override
  int getWillSave() {
    final acc = _bonusAcc;
    final copied = _copiedBaseCheck('WILL'); // FP-63 B2
    // FP-87: Java's getTotalCheck, the base plus SAVE|Will (SAVE|ALL once;
    // it was added to the BASE term as well, so twice).
    final base = acc.totalIntWithAll('SAVE', 'Will') +
                 acc.totalInt('SAVE', 'BASE.WILL') + acc.totalInt('SAVE', 'BASE.ALL') +
                 acc.totalIntWithAll('CHECKS', 'Will');
    // FP-65 D1: the stat is the check line's own BONUS:SAVE|Will|WIS.
    if (base == 0 && copied == 0) return (_data['willSave'] as num?)?.toInt() ?? 0;
    return base + copied;
  }

  int _statModByAbb(String abb) {
    final upper = abb.toUpperCase();
    // Resolve the stat's key name in _data['statScores'] via the abbreviation map.
    // E.g. 'STR' → 'Strength', then look up _data['statScores']['Strength'].
    // FP-94: Java's stat modifier is the modifier of the total
    // (StatCalcFacet.getTotalStatFor): a non-ability is 10, a lock and the
    // MINVALUE / MAXVALUE bounds count.
    final stat = _statByAbb[upper];
    if (stat != null) return getModTotal(stat);
    final statKeyName = _abbToStatKey[upper];
    try {
      final scores = _data['statScores'];
      if (scores is Map) {
        // Try abbreviation key first (set by setAbb), then full-name key.
        final rawScore = scores[statKeyName] ?? scores[upper];
        if (rawScore != null) {
          final base = (rawScore as num?)?.toInt() ?? 10;
          // FP-75: no level gains (PRESTAT): the score already has them.
          final itemBonus = _bonusAcc.totalIntWithAll('STAT', upper);
          return _modForScore(_statByAbb[upper], base + itemBonus); // FP-151 review F1
        }
      }
    } catch (_) {}
    return 0;
  }

  // ---- Initiative ---------------------------------------------------------

  @override
  int getInitiative() {
    // FP-65 B: as Java's InitiativeFacet.getInitiative, BONUS:COMBAT|
    // Initiative plus the variable INITCOMP, and nothing else. DEX comes in
    // through the data: the Dexterity stat has `DEFINE:INITCOMP|0` and
    // `BONUS:VAR|INITCOMP|DEX` (3.5e, 3e, Pathfinder and others). Before,
    // the port added the DEX modifier as well, so once the stats' bonuses
    // counted (FP-64), DEX counted twice.
    // Review D3: INITCOMP is a variable (DEFINE plus BONUS:VAR, the bonus
    // only when it is defined, as Java getVariable).
    return _bonusAcc.totalInt('COMBAT', 'INITIATIVE') +
        getVariable('INITCOMP').toInt();
  }

  // ---- AC -----------------------------------------------------------------

  // Bonus types excluded from touch AC when the game mode has no Touch line.
  static const _touchACExclude = {'ARMOR', 'ARMORENHANCEMENT', 'NATURALARMOR', 'SHIELD', 'SHIELDENHANCEMENT'};

  /// Every COMBAT|AC bonus: ACTYPE's TOTAL. FP-65 D1: AC 10 and DEX are the
  /// Dexterity line's bonuses (Base and Ability), as Java.
  int _acAllBonuses() => _bonusAcc.totalIntWithAll('COMBAT', 'AC');

  /// The game mode's ACTYPE line [name] (Total, Touch, Flatfooted), or null.
  ACType? _acTypeLine(String name) {
    final ds = _dataset;
    final gm = ds is DataSet ? SystemCollections.getGameModeNamed(ds.gameModeStr) : null;
    for (final e in (gm?.getAllACTypes() ?? const <String, ACType>{}).entries) {
      if (e.key.toLowerCase() == name.toLowerCase()) return e.value;
    }
    return null;
  }

  int _acOfTypeLine(ACType line) {
    final ds = _dataset;
    return acOfControls(line, ds is DataSet ? _acTypePrereqCtx(ds) : null);
  }

  /// FP-87: as Java's AC token, the game mode's ACTYPE:Total line
  /// (ArmorClassFacet.calcACOfType): in Pathfinder every bonus less
  /// TouchMisc and CMD, which the port counted. Every COMBAT|AC bonus when
  /// the game mode has no Total line.
  @override
  int getAC() {
    final line = _acTypeLine('Total');
    return line == null ? _acAllBonuses() : _acOfTypeLine(line);
  }

  /// FP-87: the game mode's ACTYPE:Touch line, as Java: the total less
  /// armour, shield and natural armour (and Pathfinder's CMD), with the
  /// shield back when ShieldAddsToTouchAC is 1 or more. Before, the port's
  /// own exclusions plus COMBAT|ALL. Without a Touch line, those exclusions.
  @override
  int getTouchAC() {
    final line = _acTypeLine('Touch');
    if (line != null) return _acOfTypeLine(line);
    return _bonusAcc.totalIntExcluding('COMBAT', 'AC', _touchACExclude);
  }

  /// Flat-footed AC as Java (FP-106): the game mode's ACTYPE:Flatfooted
  /// line through ArmorClassFacet.calcACOfType. In 3.5e and Pathfinder that
  /// is the total, less the Ability bonus (DEX) when DEX is 10 or more, and
  /// less Dodge, both unless the character has `Retain Dex To AC ~
  /// Flat-footed`; armour, shield and natural armour stay. Before, it left
  /// those out (the touch exclusions) and took DEX off a sum that never had
  /// it. A game mode with no Flatfooted line gives 0, as Java (calcACOfType
  /// logs "Invalid ACType" and returns 0; review P1: Killshot, default).
  /// FP-87: Java's `AC.<name>` token, ArmorClassFacet.calcACOfType(name):
  /// the game mode's ACTYPE line of that name (Misc, Base, CMD...); null
  /// when it has none.
  int? acOfTypeNamed(String name) {
    final line = _acTypeLine(name);
    return line == null ? null : _acOfTypeLine(line);
  }

  @override
  int getFlatFootedAC() {
    final line = _acTypeLine('Flatfooted');
    return line == null ? 0 : _acOfTypeLine(line);
  }

  /// Java's calcACOfType over [line]'s ADD and REMOVE tokens (FP-106): each
  /// counts only when its PREs pass against [ctx] (all pass without one).
  /// TOTAL is every COMBAT|AC bonus ([getAC]); any other type is the
  /// bonuses of that type (Ability holds the Dexterity line's DEX, FP-65 D1).
  @visibleForTesting
  int acOfControls(ACType line, PrereqContext? ctx) {
    bool passes(ACControl c) =>
        ctx == null ||
        c.pres.every((t) => ParsedPrereq.parse(t)?.evaluate(ctx) ?? true);
    int value(String type) {
      final u = type.toUpperCase();
      if (u == 'TOTAL') return _acAllBonuses(); // FP-87: getAC is the Total line
      final typed = _bonusAcc.totalIntOfType('COMBAT', 'AC', u);
      return typed; // FP-65 D1 (review P2): DEX is the Ability bonus itself
    }
    var total = 0;
    for (final c in line.addControls) {
      if (passes(c)) for (final t in c.types) { total += value(t); }
    }
    for (final c in line.removeControls) {
      if (passes(c)) for (final t in c.types) { total -= value(t); }
    }
    return total;
  }

  /// The context ACTYPE PREs are judged in (FP-106): the abilities the
  /// character has, chosen and granted, its stat scores (PRESTAT) and
  /// variables (PREVAR, FP-87).
  PrereqContext _acTypePrereqCtx(DataSet ds) {
    final granted = <String, Set<String>>{};
    for (final a in _bonusGrantedAbilities) {
      (granted[a.getCategory()] ??= <String>{}).add(a.getKeyName());
    }
    // FP-87: and its variables, for the Touch line's
    // PREVARGTEQ:ShieldAddsToTouchAC,1.
    final vars = _data['charVariables'] as Map? ?? const {};
    return _grantCtxWith(ds, granted, statScores: {
      for (final st in ds.stats) st.getAbb().toUpperCase(): getEffectiveScore(st),
    }, variables: {
      for (final e in vars.entries)
        if (e.value is num) e.key.toString().toUpperCase(): (e.value as num).toDouble(),
    });
  }

  /// The stat lines' own bonuses (FP-65 D1), for Java's getStatBonusTo.
  BonusAccumulator _statLineAcc = BonusAccumulator();

  /// FP-87: the equipped weapons by Java's EquipmentLocation (EquipSet's
  /// slot names: Primary Hand and Natural-Primary are PRIMARY, Secondary
  /// Hand... and Natural-Secondary SECONDARY, Both Hands BOTH, Double Weapon
  /// and Two Weapons TWO_HANDS; the app's Off Hand counts as SECONDARY for
  /// a weapon that is not a shield). Only items of TYPE Weapon have one, as
  /// in Java: EquipSet.equipItem puts any other equipped item, a shield or a
  /// torch in a hand too, at EQUIPPED_NEITHER (FP-87 review R4, checked).
  /// The result looks a location up; it is built once per call.
  List<EquippedWeapon> Function(String location) _weaponLocations() {
    final at = <String, List<EquippedWeapon>>{};
    try {
      final dataset = _dataset;
      final byKey = <String, Equipment>{};
      for (final e in ((dataset as dynamic)?.equipment as List? ?? const [])) {
        if (e is Equipment && e is! EqModEquipment) byKey[e.getKeyName()] = e;
      }
      final gearOf = <String, Map>{
        for (final g in (_data['gear'] as List? ?? const []))
          if (g is Map && g['key'] is String) g['key'] as String: g,
      };
      final slots = _data['equippedSlots'] as Map? ?? const {};
      // FP-151 G11: 'ANY' is every equipped item, weapon or not, for
      // PREEQUIP (Java PreEquipTester: getEquippedEquipmentSet).
      final anySeen = <String>{};
      for (final key in [...slots.values, ...?(_data['equippedOther'] as List?)]) {
        if (key is! String || !anySeen.add(key)) continue;
        final g = gearOf[key];
        final eq = byKey[g?['dsKey'] as String? ?? key];
        if (eq == null) continue;
        (at['ANY'] ??= []).add((
          name: (g?['name'] as String?)?.isNotEmpty == true ? g!['name'] as String : eq.getDisplayName(),
          baseItem: eq.getKeyName(),
          types: eq.getSafeListFor<String>(ListKey.getConstant<String>('TYPE')),
        ));
      }
      for (final e in slots.entries) {
        final slot = e.key.toString();
        final key = e.value;
        if (key is! String) continue;
        final g = gearOf[key];
        final eq = byKey[g?['dsKey'] as String? ?? key];
        if (eq == null || !eq.isWeapon()) continue;
        final loc = switch (slot) {
          'Primary Hand' || 'Natural-Primary' => 'PRIMARY',
          'Natural-Secondary' => 'SECONDARY',
          'Both Hands' => 'BOTH',
          'Double Weapon' || 'Two Weapons' => 'TWO_HANDS',
          _ when slot.startsWith('Secondary Hand') => 'SECONDARY',
          _ when slot.startsWith('Off Hand') && !eq.isShield() => 'SECONDARY',
          _ => null,
        };
        if (loc == null) continue;
        (at[loc] ??= []).add((
          name: (g?['name'] as String?)?.isNotEmpty == true ? g!['name'] as String : eq.getDisplayName(),
          baseItem: eq.getKeyName(),
          types: eq.getSafeListFor<String>(ListKey.getConstant<String>('TYPE')),
        ));
      }
    } catch (_) {}
    return (location) => at[location] ?? const [];
  }

  /// FP-87: [_modEquipMaxDex] for the export's MAXDEX (Java MaxDexToken;
  /// FP-105: with the load's cap, as Java's processOldMaxDex).
  int equipmentMaxDex() => _modEquipMaxDex();

  /// Java's MODEQUIPMAXDEX term (processOldMaxDex; FP-65 D1, review P2: it
  /// replaces the port's own DEX-to-AC cap): the lowest MAXDEX of the
  /// equipped items that have one, else 100; plus BONUS:MISC|MAXDEX from
  /// other than the stats; 0 to 100. FP-105: the load carried caps it as
  /// Java: medium 3, heavy 1, overloaded 0, an item's lower MAXDEX still
  /// counting (before, always light).
  int _modEquipMaxDex() {
    const maxMaxDex = 100;
    int? cap;
    try {
      final dataset = _dataset;
      if (dataset != null) {
        final equippedKeys = _equippedDatasetKeys(); // FP-22
        final equipment = (dataset as dynamic).equipment as List? ?? [];
        for (final item in equipment) {
          final key = (item as dynamic).getKeyName() as String? ?? '';
          if (!equippedKeys.contains(key)) continue;
          // FP-87: armour and shields are in [_itemMaxDexes], with bonuses.
          if (((item as dynamic).isArmor() as bool? ?? false) || ((item as dynamic).isShield() as bool? ?? false)) continue;
          final maxDex = (item as dynamic).getMaxDex() as int?;
          if (maxDex != null && maxDex < maxMaxDex) {
            cap = cap == null ? maxDex : maxDex < cap ? maxDex : cap;
          }
        }
      }
    } catch (_) {}
    for (final m in _itemMaxDexes) {
      if (m < maxMaxDex) cap = cap == null ? m : min(cap, m);
    }
    final byLoad = switch (getLoadType()) {
      'MEDIUM' => 3,
      'HEAVY' => 1,
      'OVERLOAD' => 0,
      _ => null,
    };
    final base = byLoad == null
        ? (cap ?? maxMaxDex)
        : (cap != null && cap < byLoad ? cap : byLoad);
    final v = base +
        _bonusAcc.totalInt('MISC', 'MAXDEX') - _statLineAcc.totalInt('MISC', 'MAXDEX');
    return v.clamp(0, maxMaxDex);
  }

  // ---- BAB ----------------------------------------------------------------

  @override
  String getBAB() {
    final bab = _babTotal(); // FP-63 B2
    if (bab == 0) return _str('bab');
    if (bab < 6) return '+$bab';

    // Check for a non-standard attack cycle (e.g. Monk: 5|5|2 instead of 5|5|5).
    List<int> cycles = [5, 5, 5, 5, 5];
    try {
      final dataset = _dataset;
      if (dataset != null) {
        final classes = (dataset as dynamic).classes as List? ?? [];
        final classLevels = _data['classLevels'] as List? ?? [];
        final usedKeys = <String>{};
        for (final l in classLevels) {
          if (l is! Map) continue;
          final key = l['classKey'] as String? ?? '';
          if (!usedKeys.add(key)) continue;
          for (final cls in classes) {
            if ((cls as dynamic).getKeyName() != key) continue;
            final cycle = (cls as dynamic).getString(StringKey.attackCycle) as String?;
            if (cycle != null && cycle.isNotEmpty) {
              final parts = cycle.split('|')
                  .map((s) => int.tryParse(s.trim()) ?? 5).toList();
              if (parts.isNotEmpty) { cycles = parts; break; }
            }
            break;
          }
        }
      }
    } catch (_) {}

    final attacks = <String>[];
    int cur = bab;
    int ci = 0;
    while (cur > 0) {
      attacks.add('${cur >= 0 ? '+' : ''}$cur');
      cur -= cycles[ci < cycles.length ? ci : cycles.length - 1];
      ci++;
      if (ci > 8) break; // safety
    }
    return attacks.join('/');
  }

  /// Raw integer BAB (before attack sequence expansion). Use getBAB() for display.
  /// FP-132: each class's levels among the character's first levels up to
  /// the game mode's MAXNONEPICLEVEL, in the order taken (the PCG's
  /// CLASSABILITIESLEVEL order): Java PlayerCharacter.getLevelBefore with
  /// BEFORELEVEL = MAXNONEPICLEVEL + 1, for classlevel("APPLIEDAS=NONEPIC").
  /// A Sorcerer 19 / Rogue 4 who took the Rogue levels early has 16
  /// non-epic Sorcerer levels, so BAB 8 + 3 = 11, not 9 + 3. Java adds 1
  /// ("the game mode is inclusive, BEFORELEVEL is not"): 35e's 19 counts
  /// the first 20 levels. A game mode without MAXNONEPICLEVEL has no limit
  /// (Java refuses the formula there); then the map is empty and the whole
  /// class level is used, as before.
  Map<String, int> nonEpicClassLevels() {
    final gmMax = SystemCollections.getGameModeNamed(getGameMode())?.getMaxNonEpicLevel() ?? 0x7fffffff;
    if (gmMax >= 0x7fffffff) return const {};
    final max = gmMax + 1;
    final out = <String, int>{};
    var n = 0;
    for (final l in (_data['classLevels'] as List?) ?? const []) {
      if (l is! Map) continue;
      final k = l['classKey'] as String? ?? '';
      if (k.isEmpty) continue;
      out.putIfAbsent(k, () => 0);
      if (n < max) out[k] = out[k]! + 1;
      n++;
    }
    return out;
  }

  /// FP-132 R1: Java's HD (LevelFacet.getMonsterLevelCount): the levels of
  /// the character's monster classes (PCClass.isMonster), 0 for a PC race.
  int monsterLevelCount() {
    final ds = dataSet;
    if (ds is! DataSet) return -1;
    final gm = SystemCollections.getGameModeNamed(getGameMode());
    var n = 0;
    for (final l in (_data['classLevels'] as List?) ?? const []) {
      if (l is! Map) continue;
      final cls = ds.findClass(l['classKey'] as String? ?? '');
      if (cls != null && cls.isMonster(gm)) n++;
    }
    return n;
  }

  int getBABInt() => _babTotal();

  /// FP-63 B2: Java's baseAttackBonus: with an open master and a
  /// COPYMASTERBAB, the formula with MASTER as the master's BAB (it
  /// replaces the character's own); else COMBAT|BASEAB.
  int _babTotal() {
    final copy = _copyMasterFormula(StringKey.masterBabFormula);
    if (copy != null) return _copyMasterValue(copy, masterCharacter!._babTotal());
    return _bonusAcc.totalInt('COMBAT', 'BASEAB');
  }

  /// FP-63 B2: the first COPYMASTER formula ([key]) of the companion mods
  /// this character gets from its open master (Java MasterFacet
  /// getCopyMasterBAB/Check/HP); null without a master or a formula.
  String? _copyMasterFormula(StringKey key) {
    final ds = _dataset;
    if (masterCharacter == null || ds is! DataSet) return null;
    for (final m in masterCompanionMods(ds)) {
      final f = m.getString(key);
      if (f != null && f.isNotEmpty) return f;
    }
    return null;
  }

  /// FP-63 B2: Java's replaceMasterString (each MASTER is [masterValue]),
  /// then the formula worked out for this character.
  int _copyMasterValue(String formula, int masterValue) =>
      FormulaEvaluator.evaluate(formula.replaceAll('MASTER', '$masterValue'), _buildFormulaCtx()).toInt();

  /// FP-63 B2: what Java's getBaseCheck adds for a COPYMASTERCHECK: the
  /// base is max(own, the formula with MASTER as the master's base), so
  /// this is how much the copy raises it (0 without one).
  int _copiedBaseCheck(String check) {
    final copy = _copyMasterFormula(StringKey.masterCheckFormula);
    if (copy == null) return 0;
    final n = check.toUpperCase();
    final own = _bonusAcc.totalInt('SAVE', 'BASE.$n') + _bonusAcc.totalInt('SAVE', 'BASE.ALL');
    final m = masterCharacter!;
    final masterBase = m._bonusAcc.totalInt('SAVE', 'BASE.$n') + m._bonusAcc.totalInt('SAVE', 'BASE.ALL') +
        m._copiedBaseCheck(n);
    final v = _copyMasterValue(copy, masterBase);
    return v > own ? v - own : 0;
  }

  /// Universal to-hit bonus (BONUS:COMBAT|TOHIT — applies to all attacks).
  int getTohitBonus() => _bonusAcc.totalInt('COMBAT', 'TOHIT');

  /// Each equipped item's own BONUS:WEAPON (FP-75 rework), by gear key.
  Map<String, BonusAccumulator> _itemWeaponAcc = {};

  /// The weapon [gearKey]'s own BONUS:WEAPON|[target] (TOHIT, DAMAGE), from
  /// the item and its EQMODs: Java Equipment.bonusTo(pc, "WEAPON", target).
  /// Only that weapon's lines add it.
  int getItemWeaponBonus(String gearKey, String target) =>
      _itemWeaponAcc[gearKey]?.totalInt('WEAPON', target.toUpperCase()) ?? 0;

  /// FP-117: the item's own BONUS:EQMWEAPON|[target] (Java Equipment.bonusTo
  /// "EQMWEAPON": RANGEADD, RANGEMULT ... from its EQMODs).
  /// FP-121: the item's own BONUS:WEAPON|[target] without truncating.
  double getItemWeaponBonusDouble(String gearKey, String target) =>
      _itemWeaponAcc[gearKey]?.total('WEAPON', target.toUpperCase()) ?? 0;

  int getItemEqmWeaponBonus(String gearKey, String target) =>
      _itemWeaponAcc[gearKey]?.totalInt('EQMWEAPON', target.toUpperCase()) ?? 0;

  /// Melee-specific to-hit. Includes COMBAT|TOHIT, COMBAT|TOHIT.MELEE, and
  /// WEAPON|TOHIT from abilities and templates. An item's own WEAPON bonus is
  /// not here (FP-75 rework): see [getItemWeaponBonus].
  int getTohitBonusMelee() =>
      _bonusAcc.totalInt('COMBAT', 'TOHIT') +
      _bonusAcc.totalInt('COMBAT', 'TOHIT.MELEE') +
      _bonusAcc.totalInt('WEAPON', 'TOHIT');

  /// FP-87 W1: the attack total's bonus for [type] (MELEE, RANGED, UNARMED,
  /// GRAPPLE), as Java's AttackInfo.getTotalToken: TOHIT|TOHIT, `TOHIT|TYPE.<type>`,
  /// COMBAT|TOHIT and `COMBAT|TOHIT.<type>`. The weapon lines have their own.
  int attackTotalBonus(String type) {
    final t = type.toUpperCase();
    return _bonusAcc.totalInt('TOHIT', 'TOHIT') + _bonusAcc.totalInt('TOHIT', 'TYPE.$t') +
        _bonusAcc.totalInt('COMBAT', 'TOHIT') + _bonusAcc.totalInt('COMBAT', 'TOHIT.$t');
  }

  /// Ranged-specific to-hit. Includes WEAPON|TOHIT for enchanted ranged weapons.
  int getTohitBonusRanged() =>
      _bonusAcc.totalInt('COMBAT', 'TOHIT') +
      _bonusAcc.totalInt('COMBAT', 'TOHIT.RANGED') +
      _bonusAcc.totalInt('WEAPON', 'TOHIT');

  /// Universal damage bonus (BONUS:COMBAT|DAMAGE — applies to all attacks).
  int getDamageBonus() => _bonusAcc.totalInt('COMBAT', 'DAMAGE');

  /// Melee-specific damage. Includes WEAPON|DAMAGE (EQMOD enhancement bonuses).
  int getDamageBonusMelee() =>
      _bonusAcc.totalInt('COMBAT', 'DAMAGE') +
      _bonusAcc.totalInt('COMBAT', 'DAMAGE.MELEE') +
      _bonusAcc.totalInt('WEAPON', 'DAMAGE');

  /// Ranged-specific damage. Includes WEAPON|DAMAGE for enchanted ranged weapons.
  int getDamageBonusRanged() =>
      _bonusAcc.totalInt('COMBAT', 'DAMAGE') +
      _bonusAcc.totalInt('COMBAT', 'DAMAGE.RANGED') +
      _bonusAcc.totalInt('WEAPON', 'DAMAGE');

  /// Short-range (≤30ft) to-hit bonus — Point Blank Shot etc.
  int getShortRangeTohitBonus() =>
      _bonusAcc.totalInt('COMBAT', 'TOHIT-SHORTRANGE');

  /// Short-range (≤30ft) damage bonus — Point Blank Shot etc.
  int getShortRangeDamageBonus() =>
      _bonusAcc.totalInt('COMBAT', 'DAMAGE-SHORTRANGE');

  /// Weapon-type-specific to-hit bonus (e.g. Bracers of Archery give +2 to Longbow).
  /// [weaponType] should be a TYPE string from the weapon (e.g. 'Longbow', 'Shortbow').
  int getWeaponTypeTohitBonus(String weaponType) {
    final cat = 'WEAPONPROF=${weaponType.toUpperCase()}';
    return _bonusAcc.totalInt(cat, 'TOHIT');
  }

  /// FP-87 R2: BONUS:WEAPONPROF=<[prof]>|<[target]> (WEAPONBAB), as Java's
  /// pc.getTotalBonusTo("WEAPONPROF=" + prof, target).
  int weaponProfBonus(String prof, String target) =>
      _bonusAcc.totalInt('WEAPONPROF=${prof.toUpperCase()}', target.toUpperCase());

  /// Weapon-type-specific damage bonus (e.g. Bracers of Archery give +1 damage to Longbow).
  int getWeaponTypeDamageBonus(String weaponType) {
    final cat = 'WEAPONPROF=${weaponType.toUpperCase()}';
    return _bonusAcc.totalInt(cat, 'DAMAGE');
  }

  // ---- Skills -------------------------------------------------------------

  /// FP-84 (review N2): Java's skill TOTAL: the ranks (whole) plus
  /// [getSkillModifier], for a Skill, or a skill named by key or name. The
  /// Skills tab and the export use it. Before, a stored map nothing filled.
  /// FP-107: the total rank ([getSkillTotalRank]: SKILLRANK bonuses, capped),
  /// the skill found by key first.
  @override
  int getSkillTotal(Object skill) {
    Skill? sk = skill is Skill ? skill : null;
    if (sk == null) {
      final name = (skill is Map ? skill['name'] : skill).toString();
      sk = _skillByKeyOrName(name);
    }
    if (sk == null) return 0;
    return getSkillTotalRank(sk).toInt() + getSkillModifier(sk);
  }

  @override
  int getSkillRanks(Object skill) {
    if (_data['skillRanks'] is Map) {
      final key = skill is Map ? skill['name'] as String? : skill.toString();
      return (_data['skillRanks'][key] as num?)?.toInt() ?? 0;
    }
    return 0;
  }

  @override
  void setSkillRanks(Object skill, int ranks) {
    final key = skill is Map ? skill['name'] as String? : skill.toString();
    (_data['skillRanks'] ??= <String, dynamic>{})[key] = ranks;
    _skillsVersion++; // FP-91 review R4: [_skillLedger]'s cache
    notifyListeners();
  }

  /// FP-91 (FP-84 app check S2): why [skill] cannot go to [newRanks], as
  /// Java's SkillRankControl.modRanks, or null if it can. Raising needs a
  /// class level, a cost above 0 (an exclusive skill that is not a class
  /// skill cannot be bought) and enough points: Java compares the class's
  /// pool with the cost; the port has one pool for the ranks bought in the
  /// app, so it compares the points left. Lowering is refused as Java's
  /// investSkillPoints when no level can take the points back
  /// ([_skillLedger], review N5). Before, a rank was bought with 1 point
  /// left at cost 2 (-1 left).
  /// FP-91 ac-check (breakage 20): what the Skills tab calls. [skill] goes
  /// to [newRanks] unless [rankChangeRefusal] refuses; the refusal is
  /// returned for the tab to show, and nothing changes. Before, the tab
  /// asked and set the ranks itself, and no test held that it stopped.
  String? changeSkillRanks(String skill, int newRanks) {
    final refusal = rankChangeRefusal(skill, newRanks);
    if (refusal != null) return refusal;
    setSkillRanks(skill, newRanks < 0 ? 0 : newRanks);
    return null;
  }

  String? rankChangeRefusal(String skill, int newRanks) {
    final now = getSkillRanks(skill);
    if (newRanks < 0) return 'Cannot lower rank below 0';
    if (newRanks == now) return null;
    if (newRanks < now) {
      // FP-91 review N5: Java's investSkillPoints, when no level whose class
      // has ranks in the skill has spent points to take them back.
      final before = _skillLedger().refused.contains(skill);
      if (!before && _skillLedger(skill: skill, rank: newRanks.toDouble()).refused.contains(skill)) {
        return 'No ranks in $skill remain that were bought with skill points.';
      }
      return null;
    }
    final levels = _data['classLevels'];
    if (levels is! List || levels.isEmpty) {
      return 'You must be at least level one before you can purchase skills.';
    }
    final cost = skillCostFor(skill).cost;
    if (cost == 0) return 'You cannot purchase this exclusive skill.';
    if (getSkillPointsRemaining() < cost * (newRanks - now)) return 'You do not have enough skill points.';
    return null;
  }

  /// Java's AC.Armor: the game mode's ACTYPE:Armor (Armor and
  /// ArmorEnhancement bonuses), not every AC bonus (FP-22).
  int getArmorBonus() => acOfType('Armor');

  /// The ACTYPE lines of 3.5e and Pathfinder (miscinfo.lst), used when the
  /// character's game mode has none: type -> (ADD, REMOVE) bonus types.
  static const Map<String, (List<String>, List<String>)> _defaultACTypes = {
    'Armor': (['Armor', 'ArmorEnhancement'], []),
    'ArmorEnhancement': (['ArmorEnhancement'], []),
    'Shield': (['Shield', 'ShieldEnhancement'], []),
    'ShieldEnhancement': (['ShieldEnhancement'], []),
    'NaturalArmor': (['NaturalArmor', 'NaturalArmorEnhancement'], []),
    'NaturalArmorEnhancement': (['NaturalArmorEnhancement'], []),
  };

  /// The bonus types the game mode's ACTYPE:[type] adds and removes.
  (List<String>, List<String>) _acTypeParts(String type) {
    try {
      final mode = _dataset == null ? null : (_dataset as dynamic).gameModeStr as String?;
      final gm = mode == null ? null : SystemCollections.getGameModeNamed(mode);
      final all = gm?.getAllACTypes() ?? const {};
      for (final e in all.entries) {
        if (e.key.toLowerCase() == type.toLowerCase()) return (e.value.add, e.value.remove);
      }
    } catch (_) {}
    return _defaultACTypes[type] ?? ([type], const <String>[]);
  }

  /// One AC component as Java's ArmorClassFacet.calcACOfType: the sum of the
  /// COMBAT|AC bonuses of each type its ACTYPE line adds, less those it
  /// removes (FP-22). For the component types only; the total, touch and
  /// flat-footed AC are [getAC], [getTouchAC] and [getFlatFootedAC]. (The
  /// PRE conditions on ACTYPE lines are not checked.)
  int acOfType(String type) {
    final (add, remove) = _acTypeParts(type);
    var total = 0;
    for (final t in add) {
      if (t.toUpperCase() != 'TOTAL') total += _bonusAcc.totalIntOfType('COMBAT', 'AC', t);
    }
    for (final t in remove) {
      if (t.toUpperCase() != 'TOTAL') total -= _bonusAcc.totalIntOfType('COMBAT', 'AC', t);
    }
    return total;
  }
  int getBonusTo(String category, String target) =>
      _bonusAcc.totalInt(category, target);

  /// FP-121: [getBonusTo] without truncating (DAMAGEMULT:0 is 0.5).
  double getBonusToDouble(String category, String target) => _bonusAcc.total(category, target);

  /// FP-121: Java's getSizeAdjustmentBonusTo: the size line's bonuses (the
  /// data types them Size).
  int getSizeAdjustmentBonusTo(String category, String target) =>
      _bonusAcc.totalIntOfType(category, target, 'Size');

  /// Total point-buy cost for the character's ability scores.
  /// Uses standard 3.5e/Pathfinder purchase costs where score 10 = 0 pts.
  int getStatBuyCost() {
    const costs = {7: -4, 8: -2, 9: -1, 10: 0, 11: 1, 12: 2, 13: 3, 14: 5, 15: 7, 16: 10, 17: 13, 18: 17};
    final scores = _data['statScores'] as Map? ?? {};
    var total = 0;
    for (final v in scores.values) {
      final score = (v as num?)?.toInt() ?? 10;
      total += costs[score] ?? (score < 7 ? -4 : 17);
    }
    return total;
  }

  int getNaturalArmorBonus()        => acOfType('NaturalArmor');
  int getShieldBonus()              => acOfType('Shield');
  int getShieldBaseBonus()          => _bonusAcc.totalIntOfType('COMBAT', 'AC', 'SHIELD');
  int getShieldEnhancementBonus()   => _bonusAcc.totalIntOfType('COMBAT', 'AC', 'SHIELDENHANCEMENT');
  int getArmorBaseBonus()           => _bonusAcc.totalIntOfType('COMBAT', 'AC', 'ARMOR');
  int getArmorEnhancementBonus()    => _bonusAcc.totalIntOfType('COMBAT', 'AC', 'ARMORENHANCEMENT');
  int getDeflectionBonus()          => _bonusAcc.totalIntOfType('COMBAT', 'AC', 'DEFLECTION');
  int getDodgeBonus()               => _bonusAcc.totalIntOfType('COMBAT', 'AC', 'DODGE');
  int getSacredBonus()              => _bonusAcc.totalIntOfType('COMBAT', 'AC', 'SACRED') +
                                       _bonusAcc.totalIntOfType('COMBAT', 'AC', 'PROFANE');

  /// Miscellaneous stat bonus (magic items, temp bonuses — not base score).
  int getStatMiscBonus(String abb) => _bonusAcc.totalIntWithAll('STAT', abb.toUpperCase());

  BonusAccumulator _saveEquipAcc = BonusAccumulator();
  BonusAccumulator _saveCheckAcc = BonusAccumulator();
  BonusAccumulator _featAcc = BonusAccumulator();
  BonusAccumulator _templateAcc = BonusAccumulator();

  /// FP-87 W3: the FEAT abilities' BONUS:[cat]|[target] (Java getFeatBonusTo).
  int featBonusTo(String cat, String target) => _featAcc.totalInt(cat.toUpperCase(), target.toUpperCase());

  /// FP-87 W3: the templates' BONUS:[cat]|[target] (Java getTemplateBonusTo).
  int templateBonusTo(String cat, String target) =>
      _templateAcc.totalInt(cat.toUpperCase(), target.toUpperCase());
  BonusAccumulator _saveRaceAcc = BonusAccumulator();

  /// FP-87: a part of the save [saveName] (Fortitude, Reflex, Will) as Java's
  /// calculateSaveBonus token parts, each from its source:
  /// - BASE: `SAVE|BASE.<save>` (getBaseCheck);
  /// - MISC: `SAVE|<save>`, with SAVE|ALL (getTotalBonusTo);
  /// - MAGIC: the equipped items' `SAVE|<save>` (getEquipmentBonusTo: the name
  ///   on the equipment only);
  /// - STATMOD: the check line's own (CheckBonusFacet: `SAVE|<save>|CON`);
  /// - FEATS: the FEAT abilities' (getFeatBonusTo); RACE: the race's
  ///   `SAVE|BASE.<save>` and `SAVE|<save>` (calculateSaveBonusRace);
  /// - EPIC: `SAVE|<save>` of type EPIC.
  /// Java's SAVE token makes ALL (and BASE.ALL) a bonus to every check at
  /// load, so each part takes the ALL ones too. The legacy BONUS:CHECKS
  /// counts as SAVE. Null for an unknown part.
  int? savePart(String saveName, String part) {
    final n = saveName.toUpperCase();
    int both(BonusAccumulator a, String cat) => a.totalInt(cat, n) + a.totalInt(cat, 'ALL');
    switch (part.toUpperCase()) {
      case 'BASE':
        return _bonusAcc.totalInt('SAVE', 'BASE.$n') + _bonusAcc.totalInt('SAVE', 'BASE.ALL') +
            _copiedBaseCheck(n); // FP-63 B2
      case 'MISC':
        return both(_bonusAcc, 'SAVE') + both(_bonusAcc, 'CHECKS');
      case 'MAGIC':
        return both(_saveEquipAcc, 'SAVE');
      case 'STATMOD':
      case 'STAT':
        return both(_saveCheckAcc, 'SAVE');
      case 'FEATS':
        return both(_featAcc, 'SAVE');
      case 'RACE':
        return _saveRaceAcc.totalInt('SAVE', 'BASE.$n') + _saveRaceAcc.totalInt('SAVE', 'BASE.ALL') +
            both(_saveRaceAcc, 'SAVE');
      case 'EPIC':
        return _bonusAcc.totalIntOfType('SAVE', n, 'EPIC') + _bonusAcc.totalIntOfType('SAVE', 'ALL', 'EPIC');
    }
    return null;
  }

  /// Magic (Resistance-typed) bonus to a named save.
  /// PCGen stores these as `BONUS:CHECKS|<saveName>|N|TYPE=Resistance`.
  int getSaveMagicBonus(String saveName) =>
      _bonusAcc.totalIntOfType('CHECKS', saveName, 'Resistance') +
      _bonusAcc.totalIntOfType('SAVE',   saveName, 'Resistance') +
      _bonusAcc.totalIntOfType('CHECKS', 'ALL',    'Resistance') +
      _bonusAcc.totalIntOfType('SAVE',   'ALL',    'Resistance');

  /// Miscellaneous save bonus = total − base − stat modifier − magic bonus.
  int getSaveMiscBonus(String saveName, int total, int base, int statMod) {
    final magic = getSaveMagicBonus(saveName);
    return total - base - statMod - magic;
  }

  /// Total accumulated bonus for [saveName] across all BONUS:SAVE and
  /// BONUS:CHECKS sources.  Returns 0 if nothing has been accumulated yet
  /// (e.g. 3.5e characters whose save bonuses come from class progression).
  int getSaveTotal(String saveName) =>
      _bonusAcc.totalIntWithAll('SAVE',   saveName) +
      _bonusAcc.totalIntWithAll('CHECKS', saveName);

  /// The size modifier to AC: the COMBAT|AC bonuses of type Size (the
  /// current size line's, 3.5e S.MOD `BONUS:COMBAT|AC|1|TYPE=Size`), as
  /// Java's AC.Size. FP-105: before, a 3.5e table, for every game mode.
  int getSizeACModifier() => _bonusAcc.totalIntOfType('COMBAT', 'AC', 'SIZE');

  /// FP-105: the character's legs, as Java LegsFacet: the race's LEGS (2 if
  /// it does not say), a template's LEGS in its place.
  int getLegs() {
    final race = _raceRef.get();
    var legs = 2;
    if (race != null) {
      final l = (race as dynamic).getSafeObject(CDOMObjectKey.getConstant<int>('LEGS'));
      if (l is int) legs = l;
    }
    final ds = _dataset;
    if (ds is DataSet) {
      final byKey = {for (final t in ds.templates) t.getKeyName(): t};
      final templates = _walkedTemplates ??
          [for (final k in getAppliedTemplateKeys()) if (byKey[k] case final PCTemplate t) t];
      for (final t in templates) {
        final l = t.getSafeObject(CDOMObjectKey.getConstant<int>('LEGS'));
        if (l is int) legs = l;
      }
    }
    return legs;
  }

  /// Lowest MAXDEX cap from all equipped armor/shield items.
  /// Returns null if no cap applies (no armor, or armor has no MAXDEX entry).
  int? getMaxDexCapFromArmor() {
    try {
      final dataset = _dataset;
      if (dataset == null) return null;
      final equippedKeys = _equippedDatasetKeys(); // FP-22
      final equipment = (dataset as dynamic).equipment as List? ?? [];
      int? cap;
      for (final item in equipment) {
        final key = (item as dynamic).getKeyName() as String? ?? '';
        if (!equippedKeys.contains(key)) continue;
        final md = (item as dynamic).getMaxDex() as int?;
        if (md != null) cap = cap == null ? md : (md < cap ? md : cap);
      }
      return cap;
    } catch (_) { return null; }
  }

  /// Sum of spell failure percentages from all equipped armor/shield items.
  int getSpellFailureTotal() {
    try {
      final dataset = _dataset;
      if (dataset == null) return 0;
      final equippedKeys = _equippedDatasetKeys(); // FP-22
      final equipment = (dataset as dynamic).equipment as List? ?? [];
      int total = 0;
      for (final item in equipment) {
        final key = (item as dynamic).getKeyName() as String? ?? '';
        if (!equippedKeys.contains(key)) continue;
        final sf = (item as dynamic).getSpellFailure() as int? ?? 0;
        total += sf;
      }
      return total;
    } catch (_) { return 0; }
  }

  /// Returns true if [skillName] is a class skill for this character.
  bool isClassSkill(String skillName) {
    final lower = skillName.toLowerCase();
    return classSkillNames.any((s) => s.toLowerCase() == lower);
  }

  /// FP-112: a skill made cross-class by a CCSKILL (Java SkillCost
  /// CROSS_CLASS): an exclusive skill so named can be bought at the
  /// cross-class cost and is listed.
  bool isCrossClassSkill(String skillName) {
    final lower = skillName.toLowerCase();
    return crossClassSkillNames.any((s) => s == lower);
  }

  /// FP-84: each equipped armour and shield's armour check penalty, from
  /// the last bonus pass (Java EqToken.getAcCheckTokenInt).
  List<int> _itemAcChecks = const [];

  /// FP-87: each equipped armour and shield's MAXDEX with its EQMARMOR
  /// bonuses, from the last bonus pass (Java EqToken.getMaxDexTokenInt).
  List<int> _itemMaxDexes = const [];

  /// FP-151 G11: the MODEQUIPMAXDEX the last pass's BONUS:VAR rounds read
  /// (from the items of the pass before); the passes repeat while it
  /// differs from the new one.
  int? _maxDexForPass;

  /// Total armor check penalty from all equipped armor and shields (FP-84:
  /// each item's own, its EQMODs' BONUS:EQMARMOR|ACCHECK counted, as Java
  /// SkillArmorCheck.calculateMaxOld).
  int getArmorCheckPenalty() => _itemAcChecks.fold(0, (a, b) => a + b);

  /// FP-121: the equipped armour and shields, in [_itemAcChecks]' order.
  List<dynamic> _itemAcCheckItems = const [];
  Map<String, Set<String>>? _armorProfCache;

  /// FP-121: Java WeaponToken.modFromArmorOnWeaponRolls: each equipped
  /// armour and shield the character is not proficient with puts its armour
  /// check penalty on every weapon's to-hit (a psion with a buckler: -1).
  int armorNonProficiencyToHit() {
    var sum = 0;
    for (var i = 0; i < _itemAcCheckItems.length && i < _itemAcChecks.length; i++) {
      if (!isProficientWithArmor(_itemAcCheckItems[i])) sum += _itemAcChecks[i];
    }
    return sum;
  }

  /// FP-121: Java PlayerCharacter.isProficientWith for armour and shields.
  /// FP-150 (review N1): FP-85's [isProficientWithArmorOrShield]; an item
  /// that is not a data object counts as proficient, as before.
  bool isProficientWithArmor(dynamic item) =>
      item is CDOMObject ? isProficientWithArmorOrShield(item) : true;

  /// FP-158: the armour or shield proficiency grants for a PRE, upper case;
  /// null while they are being worked out (their grant walk judges PREs
  /// too), so a PRE met then passes, as before. The grants are FP-150's
  /// [getArmorProficiencies] / [getShieldProficiencies].
  Set<String>? _profGrantsForPre(bool shield) {
    if (_profGrantsBusy) return null;
    _profGrantsBusy = true;
    try {
      return {for (final p in shield ? getShieldProficiencies() : getArmorProficiencies()) p.toUpperCase()};
    } finally {
      _profGrantsBusy = false;
    }
  }

  bool _profGrantsBusy = false;

  /// FP-158 review N1: the item keyed [key] (case ignored, as Java's
  /// reference lookup), as its proficiency key and types, upper case: the
  /// proficiency is PROFICIENCY:ARMOR|x / SHIELD|x, else the item's own key
  /// (as [isProficientWithArmorOrShield]).
  ({String prof, Set<String> types})? _equipmentForPre(String key, bool shield) {
    final ds = _dataset;
    if (ds is! DataSet) return null;
    final k = key.toLowerCase();
    for (final e in ds.equipment) {
      if (e.getKeyName().toLowerCase() != k) continue;
      var prof = e.getString(StringKey.targetArea) ?? '';
      if (prof.isEmpty) prof = e.getKeyName();
      return (
        prof: prof.toUpperCase(),
        types: {for (final t in e.getSafeListFor(ListKey.getConstant<String>('TYPE'))) t.toString().toUpperCase()},
      );
    }
    return null;
  }

  /// The armour check penalty [skill] takes (FP-22; FP-84 as Java
  /// SkillArmorCheck.calculateBonus): ACHECK:YES gives min(the load's check
  /// penalty, the items' penalty + BONUS:MISC|ACCHECK), DOUBLE twice that,
  /// else 0. The load's and the items' count only with the game mode's
  /// SYS_WTPSK rule ("Apply Weight Penalty to Skills"), the load's only with
  /// SYS_LDPACSK (getLoadType; calculateMin: the game mode's ENCUMBRANCE penalty, heavy
  /// for overloaded). FP-105: before, no load penalty. [skill] is a Skill
  /// or anything with getArmorCheckKind().
  int getSkillArmorCheck(Object? skill) {
    String kind;
    try {
      kind = ((skill as dynamic).getArmorCheckKind() as String?) ?? 'NO';
    } catch (_) {
      return 0;
    }
    // FP-151 G5: WEIGHT (3e and Spycraft Swim) as Java: multiplier 1, its
    // max is minus the weight carried / 5. Before, no case: 0.
    // FP-151: NONPROF as Java: multiplier 1, no load part (calculateMin 0),
    // and only the armour and shields the character is not proficient with
    // (useEquipment). Before, no case: 0.
    final mult = switch (kind) { 'YES' || 'WEIGHT' || 'NONPROF' => 1, 'DOUBLE' => 2, _ => 0 };
    if (mult == 0) return 0;
    var low = 0, high = 0;
    if (checkRule('SYS_WTPSK')) {
      final load = getLoadType(); // LIGHT without SYS_LDPACSK
      low = kind == 'NONPROF' ? 0 : _loadInfo?.getCheckPenalty(load == 'OVERLOAD' ? 'HEAVY' : load) ?? 0;
      high = switch (kind) {
        'WEIGHT' => -(getCarriedWeight() / 5).truncate(),
        'NONPROF' => armorNonProficiencyToHit(),
        _ => getArmorCheckPenalty(),
      };
    }
    return mult * min(low, high + _bonusAcc.totalInt('MISC', 'ACCHECK'));
  }

  /// Java processOldAcCheck, the ACCHECK token and the MODEQUIPACCHECK
  /// term (FP-105): the equipped items' penalty, no more than the load's
  /// (medium -3, heavy -6, with SYS_LDPACSK; Java's own numbers, overloaded
  /// 0), plus BONUS:MISC|ACCHECK. Before, the token was the items' only.
  int processOldAcCheck() {
    final load = getLoadType(); // LIGHT without SYS_LDPACSK
    final forLoad = switch (load) { 'MEDIUM' => -3, 'HEAVY' => -6, _ => 0 };
    return min(getArmorCheckPenalty(), forLoad) + _bonusAcc.totalInt('MISC', 'ACCHECK');
  }

  /// BONUS:SKILL total for a skill (from feats, racial traits, items, etc.)
  /// Includes SKILL|Name, SKILL|ALL, SKILL|TYPE.X, CSKILL|Name, CCSKILL|Name,
  /// and CHOOSE-based LIST bonuses.
  int getSkillBonus(String displayName, String keyName) {
    final acc = _bonusAcc;
    // FP-84: as Java SkillModifier.modifier, each target once. Before, the
    // name's and the key's totals were both added (each with ALL), so for a
    // skill whose name is its key every bonus counted twice.
    // FP-107: the skill is found by its key first; a bonus counts by the
    // skill's key only, as Java's getTotalBonusTo("SKILL", key). Before,
    // the name counted too, so a display skill "Craft (Alchemy)" (KEY
    // "Craft ~ Alchemy") took the real Craft (Alchemy)'s bonuses as well.
    final skill = _skillByKeyOrName(keyName, displayName);
    final names = skill != null
        ? <String>{skill.getKeyName().toUpperCase()}
        : <String>{displayName.toUpperCase(), keyName.toUpperCase()};
    final types = <String>{
      for (final t in skill?.getSafeListFor(ListKey.getConstant<String>('TYPE')) ?? const [])
        if (t is String && t.isNotEmpty) t.toUpperCase(),
    };
    int sum(String category) {
      var t = 0;
      for (final n in names) {
        t += acc.totalInt(category, n);
      }
      for (final ty in types) {
        t += acc.totalInt(category, 'TYPE.$ty');
      }
      return t;
    }

    // SKILL|<key>, SKILL|TYPE.<type>, SKILL|ALL, SKILL|STAT.<key stat>.
    int total = sum('SKILL') + acc.totalInt('SKILL', 'ALL');
    final abb = skill?.getKeyStatAbb().toUpperCase() ?? '';
    if (abb.isNotEmpty) {
      final statKeys = <String>{abb, (_abbToStatKey[abb] ?? abb).toUpperCase()};
      for (final k in statKeys) {
        total += acc.totalInt('SKILL', 'STAT.$k');
      }
    }
    // CSKILL for a class skill, CCSKILL for a cross-class one not exclusive.
    if (isClassSkill(displayName) || isClassSkill(keyName)) {
      total += sum('CSKILL');
    } else if (!(skill?.isExclusive() ?? false) || isCrossClassSkill(keyName)) {
      total += sum('CCSKILL');
    }

    // FP-112: a chosen ability's BONUS:SKILL|%LIST is in the bonuses, once
    // per choice ([bonusForChoice]); FP-91's own count here is gone.
    return total;
  }

  /// FP-112: [b] for one choice of its ability, as Java's
  /// BonusManager.getStringListFromBonus: `%LIST` in the bonus name, in a
  /// target and in the value becomes [choice], a target `LIST` is [choice],
  /// an empty value is 0. Without a `%LIST` or `LIST`, [b] itself.
  static ParsedBonus bonusForChoice(ParsedBonus b, String choice) {
    const token = '%LIST';
    final inName = b.category.contains(token);
    final inTargets = b.targets.any((t) => t.contains(token) || t == 'LIST');
    final inValue = b.formula.contains(token);
    if (!inName && !inTargets && !inValue) return b;
    final value = b.formula.replaceAll(token, choice);
    return ParsedBonus(
      category: b.category.replaceAll(token, choice),
      targets: [for (final t in b.targets) t == 'LIST' ? choice : t.replaceAll(token, choice)],
      formula: value.trim().isEmpty ? '0' : value,
      bonusType: b.bonusType,
      stack: b.stack,
      prereqs: b.prereqs,
    );
  }

  FormulaContext _buildFormulaCtx({bool statTotals = false}) {
    final rawScores = _data['statScores'] as Map? ?? {};
    final statScores = <String, int>{};
    rawScores.forEach((k, v) {
      statScores[k.toString().toUpperCase()] = (v as num?)?.toInt() ?? 10;
    });
    for (final entry in _abbToStatKey.entries) {
      // FP-185: [statTotals] gives the stats' totals (Java's stat terms, as
      // a SPELLS DC "19+CHA" reads them), not the base scores.
      final st = _statByAbb[entry.key];
      final score = statTotals && st != null
          ? getEffectiveScore(st)
          : (rawScores[entry.value] as num?)?.toInt() ?? 10;
      statScores[entry.key] = score;
    }
    final statMods = statScores.map((k, v) => MapEntry(k, _modForScore(_statByAbb[k], v))); // FP-151 G12
    final classLevelList = _data['classLevels'] as List? ?? [];
    final counts = <String, int>{};
    for (final l in classLevelList) {
      if (l is Map) {
        final k = l['classKey'] as String? ?? '';
        counts[k] = (counts[k] ?? 0) + 1;
      }
    }
    return FormulaContext(
      statMods: statMods,
      statScores: statScores,
      totalLevel: classLevelList.length,
      monsterLevels: monsterLevelCount(),
      classLevels: counts,
      variables: Map<String, double>.from(_data['charVariables'] as Map? ?? {}),
      charbonusto: (category, target) =>
          _bonusAcc.totalWithAll(category, target),
      countFn: (what) {
        final w = what.toUpperCase();
        if (w == 'CLASSES') return counts.length.toDouble();
        if (w.startsWith('ABILITIES') || w.startsWith('FEATS')) {
          final selected = _data['selectedAbilities'] as Map? ?? {};
          int total = 0;
          for (final cat in selected.values) {
            if (cat is List) total += cat.length;
          }
          return total.toDouble();
        }
        return 0.0;
      },
      skillinfo: (skillName) {
        // Returns total skill modifier for the named skill
        return getSkillBonus(skillName, skillName).toDouble();
      },
      skillinfo2: (prop, skill) => skillInfo(prop, skill), // FP-107
      termFn: (term) => _skillTerm(term), // FP-107: SKILL.<skill>.<prop>
    );
  }

  /// FP-84 (review N4): the points left, as Java keeps them: each level's
  /// SKILLSREMAINING as read (Java stores a counter per level and never
  /// works it out again from the ranks), plus the points of the levels added
  /// in the app, less what the ranks cost now beyond what they cost as read.
  /// For a file whose counters agree with its ranks this is gained - spent;
  /// for one whose counters don't (Java saved them so), Java's own value.
  @override
  int getSkillPointsRemaining() {
    final levels = _data['classLevels'];
    var remaining = 0;
    if (levels is List) {
      var n = 0;
      final classLevel = <String, int>{};
      for (final l in levels) {
        n++;
        if (l is! Map) continue;
        final key = l['classKey']?.toString() ?? '';
        final k = classLevel[key] = (classLevel[key] ?? 0) + 1;
        if (levelRead(l)) {
          remaining += (l['skillsRemaining'] as num?)?.toInt() ?? 0;
        } else {
          remaining += skillPointsForNewLevel(key, n, k);
        }
      }
    }
    return remaining - (getSkillPointsSpent() - getSkillPointsSpentAsRead());
  }

  /// FP-84 (review N4): what the ranks cost as read: every CLASSBOUGHT
  /// group's RANKS x COST.
  int getSkillPointsSpentAsRead() {
    final groups = _data['skillClassGroups'];
    if (groups is! Map) return 0;
    var spent = 0.0;
    for (final raws in groups.values) {
      if (raws is List) spent += _groupRanksAndCost(raws).cost;
    }
    return spent.round();
  }

  /// FP-91: each class's skill pool for the sheet (SKILLPOINTS), as Java's
  /// PCClass.getSkillPool(pc), in class order: the sum of its levels' points
  /// left ([skillRemainingByLevel]). Not the SKILLPOOL read: that is Java's
  /// other pool (PlayerCharacter.getSkillPool), which the save writes
  /// (35e_Bob reads SKILLPOOL 5 and 4, its levels have 5 and 0; Java's sheet
  /// has 5 unused, its save writes 5 and 4; 31 of the 32 sheets).
  Map<String, int> skillPoolsNow() {
    final pools = <String, int>{};
    final left = skillRemainingByLevel();
    final levels = _data['classLevels'];
    if (levels is List) {
      var i = 0;
      for (final l in levels) {
        if (l is! Map) continue;
        final key = l['classKey']?.toString() ?? '';
        pools[key] = (pools[key] ?? 0) + left[i++];
      }
    }
    return pools;
  }

  /// FP-91: each level's skill points left (Java PCLevelInfo
  /// getSkillPointsRemaining), in level order: a level read from the file
  /// starts from its SKILLSREMAINING, one added in the app from the points
  /// it gives. The ranks bought and given back in the app move them as
  /// Java's Skills tab does ([_skillLedger]). The save writes these as SKILLSREMAINING, and the sheet's pool of a
  /// class (SKILLPOINTS.UNUSED.n) is its levels' sum, so the two agree; the
  /// save's SKILLPOOL moves with them. Before, the save took the points from
  /// the last levels and the sheet's pools from the last level's class.
  List<int> skillRemainingByLevel() => List.of(_skillLedger().left);

  /// FP-91 review F1: each level's points left after the rank changes made
  /// in the app, the class whose level pays for each skill's ranks bought in
  /// the app (N1), and the skills whose lowered ranks found no level to go
  /// back to (N5). With [skill] and [rank], as if [skill] had [rank] ranks.
  ///
  /// As Java's Skills tab (CharacterLevelsFacadeImpl), whose selected level
  /// is the first with points left as read (else the last) and stays there:
  /// - Per skill, the ranks taken off the read CLASSBOUGHT groups (the last
  ///   groups first, as [skillGroupsNow]) give their points back, point by
  ///   point, to a level whose class has ranks in the skill and that has
  ///   spent points (left below its SKILLSGAINED), so never above its gain:
  ///   the selected level, else the first such level of the selected
  ///   level's class, else the first such level of any class
  ///   (findNextLevelForSkill, scanForLevelToRefundSkill). With none, Java
  ///   refuses ("No ranks in x remain that were bought with skill points");
  ///   points the file still lost that way go to the last level.
  /// - Then per skill, the ranks above the read groups are bought from the
  ///   selected level onward, then from the first level with points, any
  ///   still owed off the last level; the class of the first level that
  ///   pays names the new CLASSBOUGHT group.
  /// Buys and refunds are not netted: a rank bought and another given back
  /// move two levels. Before, the net points spent came off the first
  /// levels with points, and a refund went to the first level with points.
  ({List<int> left, Map<String, String> buyClass, Set<String> refused}) _skillLedger(
      {String? skill, double? rank}) {
    // FP-91 review R4: kept until the next bonus pass, rank change or level
    // change ([skillGroupsNow] asks for it once per skill, the save and
    // SKILLPOINTS.USED.n once per class). A "what if" call is not kept.
    if (skill != null) return _skillLedgerFor(skill: skill, rank: rank);
    final levels = _data['classLevels'];
    final sig = '$_passGen|$_skillsVersion|${identityHashCode(_data['skillRanks'])}'
        '|${identityHashCode(_data['skillClassGroups'])}|${identityHashCode(levels)}'
        '|${levels is List ? levels.length : -1}';
    final cached = _ledgerCache;
    if (cached != null && sig == _ledgerSig) return cached;
    final out = _skillLedgerFor();
    _ledgerSig = sig;
    _ledgerCache = out;
    return out;
  }

  ({List<int> left, Map<String, String> buyClass, Set<String> refused})? _ledgerCache;
  String? _ledgerSig;

  /// Bumped by [setSkillRanks], so [_skillLedger] is worked out again.
  int _skillsVersion = 0;

  ({List<int> left, Map<String, String> buyClass, Set<String> refused}) _skillLedgerFor(
      {String? skill, double? rank}) {
    final left = <int>[], gained = <int>[], cls = <String>[];
    final buyClass = <String, String>{};
    final refused = <String>{};
    final levels = _data['classLevels'];
    if (levels is List) {
      var n = 0;
      final classLevel = <String, int>{};
      for (final l in levels) {
        if (l is! Map) continue;
        n++;
        final key = l['classKey']?.toString() ?? '';
        final k = classLevel[key] = (classLevel[key] ?? 0) + 1;
        final fresh = skillPointsForNewLevel(key, n, k);
        final read = levelRead(l);
        final g = l['skillsGained'];
        left.add(read ? ((l['skillsRemaining'] as num?)?.toInt() ?? 0) : fresh);
        gained.add(read && g is num ? g.toInt() : fresh);
        cls.add(key);
      }
    }
    if (left.isEmpty) return (left: left, buyClass: buyClass, refused: refused);
    final last = left.length - 1;
    final firstLeft = left.indexWhere((p) => p > 0);
    final sel = firstLeft < 0 ? last : firstLeft;
    final ranks = Map<String, dynamic>.of(
        ((_data['skillRanks'] as Map?) ?? const {}).map((k, v) => MapEntry(k.toString(), v)));
    if (skill != null) ranks[skill] = rank ?? 0;
    final groups = (_data['skillClassGroups'] as Map?) ?? const {};
    final names = <String>{for (final k in groups.keys) k.toString(), ...ranks.keys};
    final buys = <String, int>{};
    for (final s in names) {
      final now = (ranks[s] as num?)?.toDouble() ?? 0;
      final raws = groups[s] as List? ?? const [];
      final has = <String>{};
      var keep = now < 0 ? 0.0 : now, read = 0.0, back = 0.0, removed = 0.0;
      for (final raw in raws) {
        final g = _groupRanksAndCost([raw]);
        if (g.ranks <= 0) continue;
        read += g.ranks;
        has.add(RegExp(r'CLASS:([^|\]]*)').firstMatch(raw.toString())?.group(1) ?? '');
        final kept = keep >= g.ranks ? g.ranks : keep;
        keep -= kept;
        removed += g.ranks - kept;
        back += (g.ranks - kept) * g.cost / g.ranks;
      }
      if (now > read) buys[s] = ((now - read) * skillCostFor(s).cost).round();
      if (removed <= 0) continue;
      bool spentAt(int i) => has.contains(cls[i]) && left[i] < gained[i];
      var pts = back.round();
      if (pts == 0 && !List.generate(left.length, spentAt).contains(true)) refused.add(s);
      while (pts > 0) {
        var i = spentAt(sel) ? sel : -1;
        if (i < 0) {
          for (var j = 0; j < left.length; j++) {
            if (cls[j] == cls[sel] && spentAt(j)) { i = j; break; }
          }
        }
        if (i < 0) {
          for (var j = 0; j < left.length; j++) {
            if (spentAt(j)) { i = j; break; }
          }
        }
        if (i < 0) {
          refused.add(s);
          left[last] += pts;
          break;
        }
        left[i]++;
        pts--;
      }
    }
    for (final e in buys.entries) {
      var owed = e.value;
      int? payer;
      for (final i in [for (var j = sel; j < left.length; j++) j, for (var j = 0; j < sel; j++) j]) {
        if (owed <= 0) break;
        if (left[i] <= 0) continue;
        payer ??= i;
        final take = left[i] < owed ? left[i] : owed;
        left[i] -= take;
        owed -= take;
      }
      left[last] -= owed;
      buyClass[e.key] = cls[payer ?? sel];
    }
    return (left: left, buyClass: buyClass, refused: refused);
  }

  /// FP-91 (FP-84 review R1): the class whose level the ranks bought in the
  /// app go to, as Java's Skills tab: it selects the first level with skill
  /// points left (else the last level), and a rank is bought at the selected
  /// level (CharacterLevelsFacadeImpl.findNextLevelForSkill), so its
  /// CLASSBOUGHT group names that level's class and its pool pays. Before,
  /// the class the skill was first bought with (or the first class).
  /// The levels that pay, and so a new group's class, are [_skillLedger]'s
  /// (review N1); this is the fallback for a skill it has no buy for.
  String skillBuyClass() {
    final levels = _data['classLevels'];
    if (levels is! List) return '';
    var n = 0;
    var last = '';
    final classLevel = <String, int>{};
    for (final l in levels) {
      n++;
      if (l is! Map) continue;
      final key = l['classKey']?.toString() ?? '';
      last = key;
      final k = classLevel[key] = (classLevel[key] ?? 0) + 1;
      final left = levelRead(l)
          ? ((l['skillsRemaining'] as num?)?.toInt() ?? 0)
          : skillPointsForNewLevel(key, n, k);
      if (left > 0) return key;
    }
    return last;
  }

  /// FP-91 (FP-84 review R3): whether a level was read from the file (its
  /// skill points are the counters read; a missing SKILLSREMAINING is 0, as
  /// Java's PCGVer2Parser) or added in the app (its points are worked out).
  /// Before, a level read with SKILLSGAINED and no SKILLSREMAINING (PCGen
  /// 5.x files) counted as added.
  static bool levelRead(Map l) =>
      l['fromFile'] == true || (l['skillsGained'] is num && l.containsKey('skillsRemaining'));

  /// FP-91: the points the ranks bought in class [classKey] cost (every
  /// CLASSBOUGHT group of [skillGroupsNow] in that class, RANKS x COST).
  int getSkillPointsSpentFor(String classKey) {
    final ranks = _data['skillRanks'];
    if (ranks is! Map) return 0;
    var spent = 0.0;
    for (final k in ranks.keys) {
      final mine = [
        for (final g in skillGroupsNow(k.toString()))
          if (RegExp(r'CLASS:([^|\]]*)').firstMatch(g)?.group(1) == classKey) g,
      ];
      spent += _groupRanksAndCost(mine).cost;
    }
    return spent.round();
  }

  /// The ranks and the points of a skill's CLASSBOUGHT groups as read.
  static ({double ranks, double cost}) _groupRanksAndCost(List raws) {
    var sum = 0.0, cost = 0.0;
    for (final raw in raws) {
      final r = RegExp(r'RANKS:(-?[0-9.]+)').firstMatch(raw.toString());
      final c = RegExp(r'COST:(-?[0-9.]+)').firstMatch(raw.toString());
      final n = r == null ? 0.0 : double.tryParse(r.group(1)!) ?? 0.0;
      sum += n;
      cost += n * (c == null ? 1.0 : double.tryParse(c.group(1)!) ?? 1.0);
    }
    return (ranks: sum, cost: cost);
  }

  /// FP-84: the skill points the levels gave, as Java's sum of
  /// PCLevelInfo.getSkillPointsGained: each level's SKILLSGAINED as read;
  /// for a level with none (one the port added), [skillPointsForNewLevel].
  /// Before, the Skills tab worked every level as the class's points + INT
  /// and never multiplied the first.
  int getSkillPointsGained() {
    final levels = _data['classLevels'];
    if (levels is! List) return 0;
    var total = 0;
    var n = 0;
    final classLevel = <String, int>{};
    for (final l in levels) {
      n++;
      if (l is! Map) continue;
      final key = l['classKey']?.toString() ?? '';
      final k = classLevel[key] = (classLevel[key] ?? 0) + 1;
      // Java PCLevelInfo.getSkillPointsGained: as saved, else worked out
      // (a level read with no SKILLSGAINED too); a level added in the app
      // is worked out.
      final saved = l['skillsGained'];
      if (levelRead(l) && saved is num) {
        total += saved.toInt();
        continue;
      }
      total += skillPointsForNewLevel(key, n, k);
    }
    return total;
  }

  /// Whether the class [classKey] can cast (Java
  /// SpellSupportForPCClass.canCastSpells: a CAST row with a spell at some
  /// level). FP-109: the writer leaves SPELLBASE off such a class's line, as
  /// Java does.
  bool classCastsSpells(String classKey) {
    final ds = _dataset;
    if (ds is! DataSet) return false;
    final cls = ds.classes.where((c) => c.getKeyName() == classKey).firstOrNull;
    if (cls == null) return false;
    return cls.definedCastLevels.any((l) => cls.getCastSlotsAt(l).any((n) => n > 0));
  }

  /// FP-84 (review F1): the points a level gives, as Java's
  /// PlayerCharacter.recalcSkillPointMod with updateBaseSkillMod, plus
  /// PCLevelInfo's SKILLPOOL bonuses:
  /// - the class's STARTSKILLPTS, plus BONUS:SKILLPOINTS|NUMBER;
  /// - a monster class: BONUS:MONSKILLPTS|LOCKNUMBER, else at level 1
  ///   MONSKILLPTS|NUMBER; 0 up to BONUS:MONNONSKILLHD|NUMBER after level 1;
  /// - with MODTOSKILLS (the default) BONUS:MODSKILLPOINTS, at least 1.
  ///   INT comes in there, from the Intelligence line's own
  ///   BONUS:MODSKILLPOINTS|NUMBER|INT, as in Java (FP-65 D1, M1: the INT
  ///   term FP-84 had here would count it twice);
  /// - the race's XTRASKILLPTSPERLVL; at least 1 (0 for a class with none);
  /// - each template's BONUSSKILLPOINTS; BONUS:MINCLASSSKILLPOINTS|NUMBER;
  /// - times the race's SKILLMULT at level 1 (the game mode's first
  ///   multiplier when it has none), the game mode's for later levels;
  /// - plus BONUS:SKILLPOOL|CLASS.x (class level 1), CLASS.x;LEVEL.n and
  ///   LEVEL.n. Not done: a class's own SKILLPOOL by level and the point-buy
  ///   method's.
  /// A 3.5e Human Fighter 1 with INT 10: (2 + 0 + 1) x 4 = 12.
  /// FP-143 part 4: Java's class FormulaKey.START_SKILL_POINTS resolved for
  /// the character (STARTSKILLPTS may be a formula, as Pathfinder's
  /// FighterSkillPoints). Before, a formula counted as 2.
  int _startSkillPoints(PCClass cls) {
    final text = cls.getSafeObject(CDOMObjectKey.getConstant<String>('START_SKILL_PTS_FORMULA'));
    if (text is! String) return cls.getSkillPtsPerLevel();
    final n = int.tryParse(text.trim());
    if (n != null) return n;
    try {
      return FormulaEvaluator.evaluate(text, _buildFormulaCtx()).toInt();
    } catch (_) {
      return cls.getSkillPtsPerLevel();
    }
  }

  int skillPointsForNewLevel(String classKey, int characterLevel, int classLevel) {
    final ds = _dataset;
    final gm = SystemCollections.getGameModeNamed(_str('gameMode'));
    PCClass? cls;
    if (ds is DataSet) cls = ds.classes.where((c) => c.getKeyName() == classKey).firstOrNull;
    int bonus(String cat, String target) => _bonusAcc.totalInt(cat, target);
    var sp = cls == null ? 0 : _startSkillPoints(cls);
    final classSp = sp;
    sp += bonus('SKILLPOINTS', 'NUMBER');
    final raceSp = sp - classSp;
    if (cls != null && cls.isMonster()) {
      final locked = bonus('MONSKILLPTS', 'LOCKNUMBER');
      if (locked > 0) {
        sp = locked;
      } else if (characterLevel == 1) {
        final mon = bonus('MONSKILLPTS', 'NUMBER');
        if (mon != 0) sp = mon;
      }
      if (characterLevel != 1 && characterLevel <= bonus('MONNONSKILLHD', 'NUMBER')) sp = 0;
    }
    // updateBaseSkillMod
    final skillMin = sp > 0 ? 1 : 0;
    final modToSkills = cls?.getSafeObject(CDOMObjectKey.getConstant<bool>('MOD_TO_SKILLS')) ?? true;
    if (modToSkills) {
      sp += getSkillPointBonus();
      if (sp < 1) sp = 1;
    }
    final raceRef = _raceRef.get();
    final race = raceRef is CDOMObject ? raceRef : null;
    if (race != null) {
      sp += race.getSafeObject(CDOMObjectKey.getConstant<int>('XTRA_SKILL_PTS')) ?? 0;
      // FP-91 (R2): a formula (`ExtraSkillPoint`), as Java's resolve.
      final f = race.getSafeObject(CDOMObjectKey.getConstant<String>('XTRA_SKILL_PTS_FORMULA'));
      if (f is String && f.isNotEmpty) {
        try {
          sp += FormulaEvaluator.evaluate(f, _buildFormulaCtx()).toInt();
        } catch (_) {}
      }
    }
    sp = max(skillMin, sp);
    if (ds is DataSet) {
      final byKey = {for (final t in ds.templates) t.getKeyName(): t};
      final templates = _walkedTemplates ??
          [for (final k in getAppliedTemplateKeys()) if (byKey[k] case final PCTemplate t) t];
      for (final t in templates) {
        sp += t.getSafeObject(CDOMObjectKey.getConstant<int>('BONUS_CLASS_SKILL_POINTS')) ?? 0;
      }
    }
    final otherSp = sp - classSp - raceSp;
    final classSpMin = bonus('MINCLASSSKILLPOINTS', 'NUMBER');
    if (classSpMin > 0 && classSp + otherSp < classSpMin) {
      sp = max(classSpMin, classSp + otherSp) + raceSp;
    }
    if (characterLevel == 1) {
      final raceMult = race?.getSafeObject(CDOMObjectKey.getConstant<int>('SKILL_MULT'));
      sp *= raceMult ?? gm?.getSkillMultiplierForLevel(1) ?? 1;
    } else {
      sp *= gm?.getSkillMultiplierForLevel(characterLevel) ?? 1;
    }
    // FP-170a: Java PCClass.getSkillPointsForLevel: none for a level object
    // ([levelOwner]: a substitution level when swapped) with
    // DONOTADD:SKILLPOINTS.
    if (cls != null) {
      final owner = levelOwner(cls, classLevel);
      if (owner.hasOriginalClassLevel(classLevel) &&
          owner.getOriginalClassLevel(classLevel).getObject(CDOMObjectKey.getConstant<dynamic>('DONTADD_SKILLPOINTS')) != null) {
        sp = 0;
      }
    }
    // PCLevelInfo.getBonusSkillPool
    if (classLevel == 1) sp += bonus('SKILLPOOL', 'CLASS.$classKey');
    sp += bonus('SKILLPOOL', 'CLASS.$classKey;LEVEL.$classLevel');
    sp += bonus('SKILLPOOL', 'LEVEL.$characterLevel');
    return sp;
  }

  /// FP-84 (review N2): Java SkillModifier.modifier for [skill]: its key
  /// stat's modifier (0 with none, as SkillModifier.getStatMod), its
  /// bonuses and its armour check penalty. The Skills tab and the export
  /// both use it.
  int getSkillModifier(Skill skill) {
    final abb = skill.getKeyStatAbb().toUpperCase();
    return (abb.isEmpty ? 0 : _statModByAbb(abb)) +
        getSkillBonus(skill.getDisplayName(), skill.getKeyName()) +
        getSkillArmorCheck(skill);
  }

  /// FP-107: [skill]'s situations (its SITUATION lists, `.MOD` lines too),
  /// each once, sorted (Java ListKey.SITUATION, sorted by SkillSitToken).
  List<String> getSkillSituations(Skill skill) {
    final out = <String>{};
    for (final v in skill.getSafeListFor(ListKey.getConstant<String>('SITUATION_LIST'))) {
      for (final s in v.toString().split('|')) {
        if (s.trim().isNotEmpty) out.add(s.trim());
      }
    }
    return out.toList()..sort();
  }

  /// FP-107: the BONUS:SITUATION total to [situation] of [skill] (Java
  /// getTotalBonusTo("SITUATION", key + '=' + situation)).
  double getSituationBonus(Skill skill, String situation) =>
      _bonusAcc.total('SITUATION', '${skill.getKeyName()}=$situation');

  /// FP-107: the data set's skill whose key is [key] (case ignored), else
  /// the first whose name is [name] (or [key]).
  Skill? _skillByKeyOrName(String key, [String? name]) {
    final ds = _dataset;
    if (ds is! DataSet) return null;
    final k = key.toLowerCase();
    for (final s in ds.skills) {
      if (s.getKeyName().toLowerCase() == k) return s;
    }
    final n = (name ?? key).toLowerCase();
    for (final s in ds.skills) {
      if (s.getDisplayName().toLowerCase() == n) return s;
    }
    return null;
  }

  /// FP-107: the ranks bought in [skill]: the PCG's SKILL lines are keyed
  /// by the skill's key (Java writes the key). A name counts only when no
  /// skill has it as its key, so the display skill "Craft (Alchemy)" (KEY
  /// "Craft ~ Alchemy") does not take the real Craft (Alchemy)'s ranks.
  double getSkillBaseRank(Skill skill) {
    final own = _ownSkillBaseRank(skill);
    // FP-63 B5: Java setMaster with USEMASTERSKILL: the master's total rank
    // when its whole number is above the companion's own (modRanks with no
    // class: no points spent; not saved here).
    final copied = _masterSkillRanks()[skill.getKeyName()];
    if (copied != null && copied.toInt() > own.toInt()) return copied;
    return own;
  }

  double _ownSkillBaseRank(Skill skill) {
    final ranks = _data['skillRanks'];
    if (ranks is! Map) return 0;
    final byKey = ranks[skill.getKeyName()];
    if (byKey is num) return byKey.toDouble();
    final byName = ranks[skill.getDisplayName()];
    if (byName is num && !_skillKeysLower().contains(skill.getDisplayName().toLowerCase())) {
      return byName.toDouble();
    }
    return 0;
  }

  Map<String, double> _masterRanks = const {};
  String? _masterRanksSig;
  bool _masterRanksBusy = false;

  /// FP-63 B5: the open master's total ranks by skill key (Java
  /// SkillRankControl.getTotalRank on getMasterPC), when one of this
  /// character's companion mods has USEMASTERSKILL:YES; else none.
  Map<String, double> _masterSkillRanks() {
    final m = masterCharacter;
    final ds = _dataset;
    if (m == null || ds is! DataSet || _masterRanksBusy) return const {};
    final sig = '${identityHashCode(m)}|${m._passGen}|${m._skillsVersion}';
    if (sig == _masterRanksSig) return _masterRanks;
    _masterRanksBusy = true;
    try {
      final use = masterCompanionMods(ds)
          .any((mod) => mod.getSafeObject(CompanionMod.useMasterSkillKey) == true);
      final out = <String, double>{};
      if (use) {
        final mds = m._dataset;
        for (final s in mds is DataSet ? mds.skills : const <Skill>[]) {
          final r = m.getSkillTotalRank(s);
          if (r > 0) out[s.getKeyName()] = r;
        }
      }
      _masterRanks = out;
      _masterRanksSig = sig;
      return out;
    } finally {
      _masterRanksBusy = false;
    }
  }

  Object? _skillKeysFor;
  Set<String> _skillKeys = const {};

  /// FP-107: every skill key in the data set, lower case (kept per data set).
  Set<String> _skillKeysLower() {
    final ds = _dataset;
    if (ds is! DataSet) return const {};
    if (!identical(_skillKeysFor, ds)) {
      _skillKeys = {for (final s in ds.skills) s.getKeyName().toLowerCase()};
      _skillKeysFor = ds;
    }
    return _skillKeys;
  }

  /// FP-107: Java SkillRankControl.getTotalRank: the ranks bought plus
  /// BONUS:SKILLRANK to the skill's key and to each of its types; with a
  /// class (the SKILLMAX rule off, its default), at most the skill's max
  /// rank or the ranks bought, whichever is more. The display skills "Craft
  /// ~ X" take their ranks so, from the real Craft (X)'s TOTALRANK.
  double getSkillTotalRank(Skill skill) {
    final base = getSkillBaseRank(skill);
    var bonus = _bonusAcc.total('SKILLRANK', skill.getKeyName());
    for (final t in skill.getSafeListFor(ListKey.getConstant<String>('TYPE'))) {
      if (t.isNotEmpty) bonus += _bonusAcc.total('SKILLRANK', 'TYPE.$t');
    }
    var ranks = base + bonus;
    final levels = _data['classLevels'];
    if (bonus != 0 && levels is List && levels.isNotEmpty) {
      final cap = isClassSkill(skill.getKeyName())
          ? getMaxClassSkillRank().toDouble()
          : getMaxCrossClassSkillRank().toDouble();
      ranks = min(max(cap, base), ranks);
    }
    return ranks;
  }

  /// FP-107: Java's skillinfo(prop, skill) (SkillInfoCommand, [mustHave]:
  /// 0 for a skill the character does not have) and the export token
  /// `SKILL.<skill>.<prop>` that var("SKILL.x.MISC") reads (any skill). Props:
  /// MODIFIER/MOD, RANK, TOTALRANK, TOTAL, STAT/ABMOD, MISC. The values are
  /// the last bonus pass's; the passes run again while they change.
  double skillInfo(String prop, String skillName, {bool mustHave = true}) {
    final s = _skillByKeyOrName(skillName);
    if (s == null) return 0;
    // Java pc.getDisplay().hasSkill: SkillFacet, as [_skillsForBonuses].
    if (mustHave &&
        !((s.isUntrained() && (!s.isExclusive() || isClassSkill(s.getKeyName()))) ||
            getSkillBaseRank(s) > 0)) {
      return 0;
    }
    final abb = s.getKeyStatAbb().toUpperCase();
    final stat = abb.isEmpty ? 0 : _statModByAbb(abb);
    switch (prop.trim().toUpperCase()) {
      case 'MODIFIER':
      case 'MOD':
        return getSkillModifier(s).toDouble();
      case 'RANK':
        return getSkillBaseRank(s);
      case 'TOTALRANK':
        return getSkillTotalRank(s);
      case 'TOTAL':
        return (getSkillTotalRank(s).toInt() + getSkillModifier(s)).toDouble();
      case 'STAT':
      case 'ABMOD':
        return stat.toDouble();
      case 'MISC':
        return (getSkillModifier(s) - stat).toDouble();
    }
    return 0;
  }

  /// FP-107: the term `SKILL.<skill>.<prop>` (var("SKILL.Craft
  /// (Alchemy).MISC")); null for any other term. Each value given is kept,
  /// so the passes can run again while one changes.
  double? _skillTerm(String term) {
    // FP-91: Java's SKILLRANK=<skill> (PCSkillRankTermEvaluator): the ranks
    // of a skill the character has, else 0; {} in the name stand for ().
    final r = RegExp(r'^SKILLRANK[.=](.+)$', caseSensitive: false).firstMatch(term.trim());
    if (r != null) {
      return _skillInfoForPass('RANK', r.group(1)!.trim().replaceAll('{', '(').replaceAll('}', ')'));
    }
    final m = RegExp(r'^SKILL\.(.+)\.([A-Za-z]+)$', caseSensitive: false).firstMatch(term.trim());
    if (m == null) return null;
    final v = skillInfo(m.group(2)!, m.group(1)!, mustHave: false);
    _skillTermsUsed['T|${m.group(2)!.toUpperCase()}|${m.group(1)!}'] = v;
    return v;
  }

  /// FP-107: skillinfo(prop, skill) in a bonus formula; the value is kept as
  /// for [_skillTerm].
  double _skillInfoForPass(String prop, String skill) {
    final v = skillInfo(prop, skill);
    _skillTermsUsed['I|${prop.toUpperCase()}|$skill'] = v;
    return v;
  }

  /// FP-115: the ranks PRESKILL judges, as Java's PreSkillTester
  /// (SkillRankControl.getTotalRank): the total rank, bonus ranks
  /// (BONUS:SKILLRANK) and all, of a skill the character has by them too
  /// (TotalSkillRankFacet). As the last pass left them; kept, so the passes
  /// run again while one changes. Before, the ranks bought only: pf_Cleric's
  /// Knowledge (Planes), one bonus rank, missed its class-skill +3
  /// (PRESKILL:1,Knowledge (Planes)=1).
  double _prereqTotalRank(String skill) {
    final v = skillInfo('TOTALRANK', skill, mustHave: false);
    _skillTermsUsed['T|TOTALRANK|$skill'] = v;
    return v;
  }

  /// FP-107: the skill values the last bonus pass used, to run it again
  /// while they change (as the speeds, FP-84).
  final Map<String, double> _skillTermsUsed = {};

  bool _skillTermsChanged() {
    for (final e in _skillTermsUsed.entries) {
      final p = e.key.split('|');
      final now = p[0] == 'T'
          ? skillInfo(p[1], p.sublist(2).join('|'), mustHave: false)
          : skillInfo(p[1], p.sublist(2).join('|'));
      if (now != e.value) return true;
    }
    return false;
  }

  /// FP-84 (review F2): what a rank of [skillName] costs, as Java's
  /// SkillCostFacet: a class skill the game mode's class cost, a cross-class
  /// one its cross-class cost, an exclusive skill that is not a class skill
  /// its exclusive cost. The save writes these for ranks changed in the app.
  ({int cost, bool classSkill}) skillCostFor(String skillName) {
    final gm = SystemCollections.getGameModeNamed(_str('gameMode'));
    if (isClassSkill(skillName)) return (cost: gm?.skillCostClass ?? 1, classSkill: true);
    final ds = _dataset;
    final exclusive = ds is DataSet &&
        ds.skills.any((s) =>
            (s.getKeyName().toLowerCase() == skillName.toLowerCase() ||
                s.getDisplayName().toLowerCase() == skillName.toLowerCase()) &&
            s.isExclusive()) &&
        !isCrossClassSkill(skillName); // FP-112: CCSKILL
    return exclusive
        ? (cost: gm?.skillCostExclusive ?? 0, classSkill: false)
        : (cost: gm?.skillCostCrossClass ?? 2, classSkill: false);
  }

  /// FP-84: the points the ranks cost, as Java: every CLASSBOUGHT group of
  /// [skillGroupsNow], its RANKS x COST.
  int getSkillPointsSpent() {
    final ranks = _data['skillRanks'];
    if (ranks is! Map) return 0;
    var spent = 0.0;
    for (final k in ranks.keys) {
      spent += _groupRanksAndCost(skillGroupsNow(k.toString())).cost;
    }
    return spent.round();
  }

  /// FP-84 (review N4): a skill's CLASSBOUGHT groups for its ranks now, as
  /// Java keeps them: the groups as read; ranks taken off in the app come
  /// off the last groups; ranks added in the app are one more group at the
  /// skill's cost now ([skillCostFor]), in the class they were bought in
  /// (else the first class). Points spent and the save both use these, so a
  /// saved file reloads with the same points.
  List<String> skillGroupsNow(String skill) {
    final rank = ((_data['skillRanks'] as Map?)?[skill] as num?)?.toDouble() ?? 0;
    if (rank <= 0) return const [];
    final raws = (_data['skillClassGroups'] as Map?)?[skill] as List? ?? const [];
    final out = <String>[];
    var left = rank;
    for (final raw in raws) {
      if (left <= 0) break;
      final r = _groupRanksAndCost([raw]).ranks;
      if (r <= 0) continue;
      if (r <= left) {
        out.add(raw.toString());
        left -= r;
      } else {
        out.add(raw.toString().replaceFirst(
            RegExp(r'RANKS:-?[0-9.]+'), 'RANKS:${left.toStringAsFixed(1)}'));
        left = 0;
      }
    }
    if (left > 0) {
      // FP-91 review N1: the class of the level that pays.
      final cls = _skillLedger().buyClass[skill] ?? skillBuyClass();
      final c = skillCostFor(skill);
      out.add('CLASSBOUGHT:[CLASS:$cls|RANKS:${left.toStringAsFixed(1)}'
          '|COST:${c.cost}|CLASSSKILL:${c.classSkill ? 'Y' : 'N'}]');
    }
    return out;
  }

  /// FP-84: the most ranks a class skill and a cross-class skill can have,
  /// as Java SkillUtilities.maxClassSkillForLevel / maxCrossClassSkillForLevel:
  /// the game mode's level.lst CSKILLMAX / CCSKILLMAX at the character's
  /// level (3.5e: LEVEL+ClassSkillMax+3 and half that). Before, the sheet
  /// gave the level and half of it.
  double getMaxClassSkillRank() => _maxSkillRank(cross: false);
  double getMaxCrossClassSkillRank() => _maxSkillRank(cross: true);

  /// The character's XP table in [gm]'s level tables (FP-84): its own,
  /// else the mode's default, else the first. FP-92's XP for the next level
  /// uses the same table.
  String _xpTableIn(GameMode gm) {
    var table = getXPTableName();
    if (!gm.levelInfoByTable.containsKey(table)) table = gm.getDefaultXPTableName();
    if (!gm.levelInfoByTable.containsKey(table) && gm.levelInfoByTable.isNotEmpty) {
      table = gm.levelInfoByTable.keys.first;
    }
    return table;
  }

  double _maxSkillRank({required bool cross}) {
    final gm = SystemCollections.getGameModeNamed(_str('gameMode'));
    if (gm == null) return 0;
    final level = getTotalLevels();
    final info = gm.getLevelInfoFor(_xpTableIn(gm), level);
    if (info == null) return 0;
    double eval(String f) => FormulaEvaluator.evaluate(f, _buildFormulaCtx()).toDouble();
    return cross
        ? info.maxCrossClassSkillRankFor(level, eval)
        : info.maxClassSkillRankFor(level, eval);
  }

  // ---- Languages ----------------------------------------------------------

  /// FP-153 point 4: Java getLanguages: the character's languages, sorted
  /// (refreshLanguageList). Before, always empty.
  @override
  List<Language> getLanguages() {
    final ds = _dataset;
    if (ds is! DataSet) return const [];
    final out = <Language>[
      for (final k in _knownLanguages())
        if (ds.languages.where((l) => l.getKeyName() == k).firstOrNull case final Language l) l,
    ]..sort((a, b) => a.getKeyName().compareTo(b.getKeyName()));
    return out;
  }

  @override
  bool isAutomatic(Language language) => automaticLanguages().contains(language.getKeyName());

  @override
  bool isRemovable(Language language) => isLanguageRemovable(language.getKeyName());

  @override
  void removeLanguage(Language lang) => removeLanguageKey(lang.getKeyName());

  // ---- Funds / wealth -----------------------------------------------------

  @override
  double getFunds() => (_data['funds'] as num?)?.toDouble() ?? 0.0;

  @override
  void setFunds(double funds) {
    _data['funds'] = funds;
    notifyListeners();
  }

  // ---- Buying and selling (FP-96, Java CharacterFacadeImpl) ---------------

  /// Java DataSet.createGearBuySellSchemes: buy, sell and cash-sell rates in
  /// percent.
  static const gearBuySellSchemes = [
    GearBuySellScheme('Market price', 100, 50, 100),
    GearBuySellScheme('Character build', 100, 100, 100),
    GearBuySellScheme('Cashless', 0, 0, 0),
    GearBuySellScheme('Crafting', 50, 50, 100),
    GearBuySellScheme('Starfinder', 100, 10, 100),
  ];

  GearBuySellScheme? _gearBuySell;

  /// Java findGearBuySellRate: the scheme whose rates are the preferences'
  /// (GearTab buy and sell rate), else a "Custom" one with those rates.
  @override
  GearBuySellScheme getGearBuySellScheme() {
    final buy = SettingsHandler.getGearTab_BuyRate(), sell = SettingsHandler.getGearTab_SellRate();
    return _gearBuySell ??= gearBuySellSchemes
            .where((g) => g.buyRate.toInt() == buy && g.sellRate.toInt() == sell)
            .firstOrNull ??
        GearBuySellScheme('Custom', buy.toDouble(), sell.toDouble(), 100);
  }

  /// Java setGearBuySellRef: the scheme, and its rates become the
  /// preferences' buy and sell rate.
  @override
  void setGearBuySellScheme(GearBuySellScheme scheme) {
    _gearBuySell = scheme;
    SettingsHandler.setGearTab_BuyRate(scheme.buyRate.toInt());
    SettingsHandler.setGearTab_SellRate(scheme.sellRate.toInt());
    notifyListeners();
  }

  /// Whether a purchase may take the funds below 0. Kept in the PCG's
  /// ALLOWDEBT setting (Java PlayerCharacter.isAllowDebt, written back as
  /// ALLOWDEBT:Y/N). Java's facade keeps the Allow Debt box in a field of
  /// its own that starts unticked; here the box and the saved setting are
  /// one, so a saved ALLOWDEBT:Y is honoured. With no ALLOWDEBT read (a new
  /// character), the preference GearTab.allowDebt, as Java's isAllowDebt.
  @override
  bool isAllowDebt() {
    final read = (_data['pcgSettings'] as Map?)?['ALLOWDEBT'] as String?;
    return read == null ? SettingsHandler.getGearTab_AllowDebt() : read.toUpperCase() == 'Y';
  }

  @override
  void setAllowDebt(bool allowed) {
    ((_data['pcgSettings'] ??= <String, String>{}) as Map)['ALLOWDEBT'] = allowed ? 'Y' : 'N';
    notifyListeners();
  }

  /// Java adjustFunds: the funds plus [modVal] (the Add/Subtract buttons).
  @override
  void adjustFunds(double modVal) => setFunds(getFunds() + modVal);

  /// Java totalValue: each carried item's cost times its quantity.
  @override
  double getWealth() {
    var total = 0.0;
    for (final g in _data['gear'] as List? ?? const []) {
      if (g is! Map) continue;
      total += ((g['cost'] as num?)?.toDouble() ?? 0) * ((g['qty'] as num?)?.toDouble() ?? 0);
    }
    return total;
  }

  /// The price of one [item], as Java's Equipment.getCost: its COST with
  /// its EQMODs' costs (FP-96 part 2).
  double itemCost(Equipment item) => _itemCostCalc()?.getCost(item) ??
      double.tryParse(item.getString(StringKey.cost) ?? '') ?? 0;

  ItemCost? _itemCost;
  Object? _itemCostFor;

  /// The price calculator for the data set (its modifiers and the game
  /// mode's PLUSCOST), made again when the data set changes.
  ItemCost? _itemCostCalc() {
    final ds = _dataset;
    if (ds is! DataSet) return null;
    if (!identical(_itemCostFor, ds)) {
      _itemCostFor = ds;
      final gm = SystemCollections.getGameModeNamed(getGameMode());
      _itemCost = ItemCost.of(ds, plusCosts: gm?.getAllPlusCosts() ?? const {});
    }
    return _itemCost;
  }

  /// Java's message for an item with MODS:REQUIRED bought as it is.
  static const mustCustomizeMessage = "You cannot buy this item as is, you must 'customize' it first.";

  /// Java calcItemCost: [qty] (negative for a sale) times the buy or sell
  /// rate (the cash-sell rate for a coin, gem or trade good) times the
  /// price of one.
  double calcItemCost(double unitCost, double qty, {bool sellAsCash = false}) {
    final g = getGearBuySellScheme();
    final rate = qty > 0 ? g.buyRate : (sellAsCash ? g.cashSellRate : g.sellRate);
    return qty * rate * 0.01 * unitCost;
  }

  static bool _sellAsCash(Equipment item) => item.isType('Coin') || item.isType('Gem') || item.isType('Trade');

  /// Java addPurchasedEquipment (not customised): buy [quantity] of [item].
  /// Unless [free] or debt is allowed, a purchase the funds do not cover is
  /// refused, and the message to show is returned ("Insufficient funds for
  /// purchase of 2 Longsword"); null when bought. An item already carried
  /// (by name, case ignored, as getEquipmentNamed) gains the quantity.
  String? buyEquipment(Equipment item, int quantity, {bool free = false}) {
    if (quantity <= 0) return null;
    // Java: an item with MODS:REQUIRED is bought only once customised (a
    // modifier other than its material).
    final calc = _itemCostCalc();
    if (item.getSafeObject(CDOMObjectKey.getConstant<dynamic>('MOD_CONTROL')) == 'REQUIRED' &&
        calc != null &&
        !calc.hasBeenAdjusted(item)) {
      return mustCustomizeMessage;
    }
    final unit = itemCost(item);
    final cost = calcItemCost(unit, quantity.toDouble());
    // Java compares BigDecimals, which are exact: here whole cents (review
    // F1: at 0.30 gp, a third 0.1 gp item was refused at 0.0999...).
    if (!free && !isAllowDebt() && _cents(cost) > _cents(getFunds())) {
      return 'Insufficient funds for purchase of $quantity ${item.getName()}';
    }
    final gear = (_data['gear'] ??= <Map<String, dynamic>>[]) as List;
    // FP-96 app check P1: the item's own name, as Java's gear (getName),
    // not its OUTPUTNAME as written.
    final name = item.getPlainName();
    final existing = gear.whereType<Map>().where((g) => '${g['name']}'.toLowerCase() == name.toLowerCase()).firstOrNull;
    if (existing != null) {
      existing['qty'] = ((existing['qty'] as num?)?.toInt() ?? 0) + quantity;
      existing.remove('qtyText');
    } else {
      gear.add(<String, dynamic>{
        'name': name,
        'key': item.getKeyName(),
        'dsKey': item.getKeyName(),
        'qty': quantity,
        'cost': unit,
        'weight': item.getSafeObject(CDOMObjectKey.getConstant<double>('WEIGHT')) ?? 0.0,
      });
    }
    if (!free) _data['funds'] = (_cents(getFunds()) - _cents(cost)) / 100;
    equipmentChanged();
    return null;
  }

  /// An amount of gold in whole cents (MONEY is saved to 2 places).
  static int _cents(double gp) => (gp * 100).round();

  // ---- The composite bow's strength rating (FP-96 part 2 review N1) ------
  //
  // David's choice, brought forward from FP-159 (the customiser): a
  // composite bow (MODS:REQUIRED) is bought with its strength rating, the
  // one choice Java's customiser asks for it (the EQMOD BOWSTR, CHOOSE:
  // NUMBER). Every other MODS:REQUIRED item stays refused until FP-159.

  /// The data's strength rating modifier for [item]: BOWSTR with a
  /// CHOOSE:NUMBER, when [item] is a Composite item that must be
  /// customised and has not been. Null otherwise.
  EqModEquipment? strengthRatingModFor(Equipment item) {
    final ds = _dataset;
    final calc = _itemCostCalc();
    if (ds is! DataSet || calc == null) return null;
    if (item.getSafeObject(CDOMObjectKey.getConstant<dynamic>('MOD_CONTROL')) != 'REQUIRED') return null;
    if (calc.hasBeenAdjusted(item) || !item.isType('Composite')) return null;
    final mod = calc.eqMods['BOWSTR'];
    if (mod is! EqModEquipment) return null;
    final choose = mod.getSafeObject(CDOMObjectKey.getConstant<ParsedChoose>('PARSED_CHOOSE'));
    return choose?.type == ChooseType.number ? mod : null;
  }

  /// The highest strength rating offered. David's decision Q28
  /// (2026-12-08), Q28 follow-up: +20, anything based on a stat modifier.
  /// Java lists to the data's MAX (+100 for 3.5e BOWSTR, Pathfinder's
  /// Composite Bow Strength Rating and the spear-sling's Spear Sling
  /// Strength Rating, rtt_equipmods 12). A deliberate difference from Java,
  /// for every strength rating. It caps every path:
  /// [strengthRatingChoices] and the customiser ([customChoiceFor], so
  /// [customChoiceMods] and [buyCustomised] too).
  static const int strengthRatingMax = 20;

  /// Whether [mod] is a strength rating (Q28): the 3.5e BOWSTR, or any
  /// modifier with ITYPE:StrengthRating (Pathfinder's "Special Quality ~
  /// Composite Bow Strength Rating" and "Special Quality ~ Spear Sling
  /// Strength Rating").
  static bool isStrengthRatingMod(Equipment mod) =>
      mod.getKeyName().toUpperCase() == 'BOWSTR' ||
      mod
          .getSafeListFor<String>(ListKey.getConstant<String>('ITYPE_LIST'))
          .any((t) => t.toUpperCase() == 'STRENGTHRATING');

  /// The strength ratings [item] can be bought with, as Java's number
  /// choice lists them (EquipmentChoice with SignedInteger): MIN to MAX,
  /// "+4", "0", "-1", but no higher than [strengthRatingMax] (Q28). Empty
  /// when [item] has no such choice.
  List<String> strengthRatingChoices(Equipment item) {
    final mod = strengthRatingModFor(item);
    final c = mod?.getSafeObject(CDOMObjectKey.getConstant<ParsedChoose>('PARSED_CHOOSE'));
    if (c == null) return const [];
    final max = c.numberMax < strengthRatingMax ? c.numberMax : strengthRatingMax;
    return [for (var j = c.numberMin; j <= max; j++) j > 0 ? '+$j' : '$j'];
  }

  /// Java Equipment.getItemNameFromModifiers for a base item with one
  /// modifier choice in the parentheses (BOWSTR is NAMEOPT:NONAME, so its
  /// part is just the choice): "Longbow (Composite)" with "+4" is
  /// "Longbow (Composite/+4)", "Club" with "+4" would be "Club (+4)".
  static String strengthRatedName(String baseName, String rating) {
    final b = baseName.trim();
    final i = b.indexOf('(');
    var name = i >= 0 ? '${b.substring(0, i).trim()} ${b.substring(i)}' : b;
    final close = name.lastIndexOf(')');
    name = close >= 0 ? '${name.substring(0, close)}/' : '$name (';
    return '$name$rating)';
  }

  /// Java PCGVer2Creator's CUSTOMIZATION part with EntityEncoder: the
  /// base item's key, then NAME and EQMOD (Java's getEqModifierString:
  /// the modifiers in the order added, "KEY|choice" each, joined by ".").
  static String _customization(String baseKey, String name, List<String> eqModInfo) {
    String enc(String s) {
      final b = StringBuffer();
      for (final ch in s.split('')) {
        b.write(switch (ch) {
          '\n' => '&nl;',
          '\r' => '&cr;',
          '\f' => '&lf;',
          ':' => '&colon;',
          '|' => '&pipe;',
          '[' => '&lbracket;',
          ']' => '&rbracket;',
          '&' => '&amp;',
          _ => ch,
        });
      }
      return b.toString();
    }

    return 'BASEITEM:${enc(baseKey)}|DATA:${enc('NAME=$name\$EQMOD=${eqModInfo.join('.')}')}';
  }

  /// Buy [quantity] of composite bow [item] with strength rating [rating]
  /// (one of [strengthRatingChoices]), as Java's customiser then
  /// addPurchasedEquipment: the item gains BOWSTR|rating after its own
  /// modifiers, is named from them ("Longbow (Composite/+4)"), and costs
  /// Java's getCost with them (100 + 100 x 4 = 500 gp). It is kept as a
  /// customised item (base item, EQMOD with the choice), so it saves as
  /// Java's CUSTOMIZATION and its modifiers' bonuses apply. Null when
  /// bought, else why not (the funds, or no such rating).
  String? buyWithStrengthRating(Equipment item, String rating, int quantity, {bool free = false}) {
    if (quantity <= 0) return null;
    final mod = strengthRatingModFor(item);
    if (mod == null || _itemCostCalc() == null) return mustCustomizeMessage;
    if (!strengthRatingChoices(item).contains(rating)) return 'No strength rating $rating for ${item.getDisplayName()}';
    // FP-159 phase 2: the bow is one case of the customiser's one choice.
    return buyCustomised(item, mod, rating, quantity, free: free);
  }

  // ---- FP-159 phase 2: the one choice a MODS:REQUIRED item needs ---------
  //
  // Java's customiser (EquipmentBuilderFacadeImpl) offers the modifiers of
  // TYPE ALL or of one of the item's types that are visible on it; adding
  // one asks for its CHOOSE (EquipmentChoiceDriver); the item is then named
  // from its modifiers and bought (addPurchasedEquipment). An item with
  // MODS:REQUIRED is bought once a modifier other than its material is on
  // it (hasBeenAdjusted). Here the purchase asks for that one modifier and
  // its choice. Phase 2b: EQBUILDER.SPELL and the other CHOOSE kinds.

  bool _mustCustomise(Equipment item, ItemCost calc) =>
      item.getSafeObject(CDOMObjectKey.getConstant<dynamic>('MOD_CONTROL')) == 'REQUIRED' &&
      !calc.hasBeenAdjusted(item);

  static String _choiceString(Equipment mod) =>
      mod.getSafeObject(CDOMObjectKey.getConstant<String>('CHOICE_STRING')) ?? '';

  /// The modifiers that make [item] (MODS:REQUIRED, not yet customised)
  /// buyable: Java's customiser list ([ItemCost.availableMods]) less the
  /// base materials (they do not count as customising, hasBeenAdjusted)
  /// and less those whose choice is not handled yet (phase 2b). Empty for
  /// any other item. Sorted by name, as the customiser's table.
  List<EqModEquipment> customChoiceMods(Equipment item) {
    final calc = _itemCostCalc();
    if (calc == null || !_mustCustomise(item, calc)) return const [];
    final mods = [
      for (final m in calc.availableMods(item))
        if (m is EqModEquipment && _offerable(m)) m,
    ];
    mods.sort((a, b) => a.getDisplayName().toLowerCase().compareTo(b.getDisplayName().toLowerCase()));
    return mods;
  }

  /// A modifier the customise step can offer: not a base material, and
  /// its choice (if any) handled.
  bool _offerable(EqModEquipment m) =>
      !m.getSafeListFor<String>(ListKey.getConstant<String>('TYPE')).any((t) => t.toUpperCase() == 'BASEMATERIAL') &&
      (_choiceString(m).isEmpty || customChoiceFor(m) != null || _isSpellMod(m));

  /// FP-159 2b app check S1: the modifiers the next step offers once
  /// [picks] (modifier, association) are on [item]: those the last pick
  /// made available and not available before it (Java's customiser list
  /// refreshed after each added modifier: a scroll's Arcane (ITYPE:Arcane)
  /// shows Minor, Medium and Major (PRETYPE:1,Arcane,Divine), and Minor the
  /// "|Spell Effect (Single Use/Completion)" (PRETYPE:3,Scroll,Arcane,Minor)).
  /// With no picks, [customChoiceMods]. Empty: nothing more is needed.
  List<EqModEquipment> customStepMods(Equipment item, List<(EqModEquipment, String)> picks) {
    if (picks.isEmpty) return customChoiceMods(item);
    final calc = _itemCostCalc();
    if (calc == null || !_mustCustomise(item, calc)) return const [];
    Set<EqModEquipment> offered(List<(EqModEquipment, String)> p) => {
          for (final m in calc.availableMods(item, eqModInfo: _customInfoAll(item, p)))
            if (m is EqModEquipment && _offerable(m)) m,
        };
    final before = offered(picks.sublist(0, picks.length - 1));
    final chosen = {for (final p in picks) p.$1};
    final mods = [
      for (final m in offered(picks))
        if (!before.contains(m) && !chosen.contains(m)) m,
    ];
    mods.sort((a, b) => a.getDisplayName().toLowerCase().compareTo(b.getDisplayName().toLowerCase()));
    return mods;
  }

  /// FP-159 2b app check S5 (leader's decision B, 2026-12-07): whether
  /// [item] can be bought with [picks] as they are (the customiser's OK).
  /// Java's OK is always on (EquipCustomizerDialog.doOK) and
  /// addPurchasedEquipment (~3005) asks only for one modifier that is not a
  /// base material, so Java buys a scroll with no spell ("Scroll (Arcane)",
  /// 0 gp; JB entry in pcgen-bugs.md). Here: once a pick with a choice (a
  /// spell, a bonus) is on the item, every later step is optional (a
  /// scroll's Intelligent Item); before that, OK is withheld only while
  /// EVERY next step leads to a modifier with a choice (re-review F1: a
  /// scroll's Arcane leads only to Minor, Minor only to the spell). Where
  /// some next step does not (a +1 composite bow: Flaming and others, not
  /// only Bane), Java's rule for MODS:REQUIRED items holds: any one
  /// modifier, then OK.
  bool customCanFinish(Equipment item, List<(EqModEquipment, String)> picks) {
    if (picks.isEmpty) return false;
    if (picks.any((p) => _choiceString(p.$1).isNotEmpty)) return true;
    return !_choiceRequired(item, picks, 4);
  }

  /// Whether every step after [picks] leads to a modifier with a choice
  /// (up to [depth] steps on): false when there is no next step.
  bool _choiceRequired(Equipment item, List<(EqModEquipment, String)> picks, int depth) {
    if (depth == 0) return false;
    final next = customStepMods(item, picks);
    if (next.isEmpty) return false;
    return next.every((m) => _choiceString(m).isNotEmpty || _choiceRequired(item, [...picks, (m, '')], depth - 1));
  }

  /// FP-159 2b app check S3: [g]'s name in the gear list, as Java's
  /// Equipment.toString(true): with "(n)" for the charges left when there
  /// are some but fewer than the most (getRemainingCharges: CHARGES[n] in
  /// the association of the modifier with MIN charges above 0;
  /// getMaxCharges: its MAX). "Wand (Magic Missile/Wizard/1st)(25)".
  String gearListName(Map g) {
    final name = '${g['name'] ?? ''}';
    final calc = _itemCostCalc();
    if (calc == null) return name;
    final args = (g['eqmodArgs'] as Map?) ?? const {};
    for (final k in (g['eqmods'] as List?) ?? const []) {
      final mod = calc.eqMods['$k'.toUpperCase()];
      if (mod is! EqModEquipment) continue;
      final range = chargesRange(mod);
      if (range == null) continue;
      final m = RegExp(r'CHARGES\[(\d+)\]').firstMatch('${args['$k'.toUpperCase()] ?? ''}');
      final rem = m == null ? 0 : int.parse(m.group(1)!);
      return rem > 0 && rem < range.$2 ? '$name($rem)' : name;
    }
    return name;
  }

  static bool _isSpellMod(Equipment mod) => _choiceString(mod).startsWith('EQBUILDER.SPELL');

  /// Phase 2b: the spell choice of [mod] (CHOOSE:EQBUILDER.SPELL) for
  /// [item], as Java's SpellBuilderFacadeImpl: the casters, the spell
  /// levels (a potion's and a wand's capped by the settings), the spells
  /// each can put in the item and the caster levels. Null for any other
  /// modifier.
  EqModSpellChoice? spellChoiceFor(Equipment item, EqModEquipment mod) {
    final ds = _dataset;
    if (!_isSpellMod(mod) || ds is! DataSet) return null;
    return EqModSpellChoice.parse(_choiceString(mod), item.getSafeListFor<String>(ListKey.getConstant<String>('TYPE')).toList(),
        classes: ds.classes,
        domains: ds.domains,
        spells: ds.spells,
        maxPotionLevel: SettingsHandler.maxPotionSpellLevel(),
        maxWandLevel: SettingsHandler.maxWandSpellLevel());
  }

  /// Phase 2b: the charges [mod] asks for (Java getNumCharges: CHARGES
  /// MIN to MAX when MIN is above 0, the default MAX); null when none.
  /// The loader keeps them as Java's IntegerKey.MIN_CHARGES and
  /// MAX_CHARGES (FP-143 part 4).
  (int, int)? chargesRange(EqModEquipment mod) {
    final min = mod.getSafeInt(IntegerKey.minCharges);
    final max = mod.getSafeInt(IntegerKey.maxCharges);
    return min > 0 ? (min, max) : null;
  }

  /// Whether [association] is a spell [spellChoiceFor] offers for [item]
  /// with [mod]: a spell of that caster at that level the item can hold,
  /// a caster level offered, the charges within [chargesRange].
  bool _spellAssociationOk(Equipment item, EqModEquipment mod, String association) {
    final sc = spellChoiceFor(item, mod);
    if (sc == null) return false;
    String tag(String t) {
      final i = association.indexOf('$t[');
      final j = i < 0 ? -1 : association.indexOf(']', i);
      return j < 0 ? '' : association.substring(i + t.length + 1, j);
    }

    final caster = sc.casters().where((c) => c.key == tag('CASTER')).firstOrNull;
    final level = int.tryParse(tag('SPELLLEVEL'));
    final cl = int.tryParse(tag('CASTERLEVEL'));
    if (caster == null || level == null || cl == null || !sc.levels().contains(level)) return false;
    if (!sc.spellsFor(caster, level).any((s) => s.getKeyName() == tag('SPELLNAME'))) return false;
    if (!sc.casterLevels(caster, level).contains(cl) || tag('SPELLTYPE') != caster.spellType) return false;
    final range = chargesRange(mod);
    final charges = int.tryParse(tag('CHARGES'));
    if (range == null) return charges == null;
    return charges != null && charges >= range.$1 && charges <= range.$2;
  }

  /// Whether [association] is a choice [mod] offers on [item]: a spell
  /// ([spellChoiceFor]), one of its choice's entries, or nothing when it
  /// has no choice.
  bool customChoiceAccepts(Equipment item, EqModEquipment mod, String association) {
    if (_isSpellMod(mod)) return _spellAssociationOk(item, mod, association);
    final choice = customChoiceFor(mod);
    return choice == null ? association.isEmpty : choice.accepts(association);
  }

  /// [mod]'s choice as Java's EquipmentChoice builds it (the stats and
  /// skills of the data set); null when it has none, or a kind not handled.
  EqModChoice? customChoiceFor(EqModEquipment mod) {
    final cs = _choiceString(mod);
    if (cs.isEmpty) return null;
    final ds = _dataset;
    final choice = EqModChoice.parse(cs,
        stats: ds is DataSet ? [for (final s in ds.stats) s.getKeyName()] : const [],
        skills: ds is DataSet
            ? [
                for (final sk in ds.skills)
                  (sk.getKeyName(), sk.getSafeListFor<String>(ListKey.getConstant<String>('TYPE')).toList()),
              ]
            : const [],
        // Phase 2b: EquipmentChoice.addSelectableEquipment (the items, by
        // name) and addSelectableAbilities (default visibility, no CHOOSE
        // of their own, by key).
        equipment: ds is DataSet
            ? [
                for (final e in ds.equipment)
                  if (e is! EqModEquipment)
                    (e.getName(), e.getSafeListFor<String>(ListKey.getConstant<String>('TYPE')).toList()),
              ]
            : const [],
        abilities: ds is DataSet
            ? [
                for (final a in ds.getAllAbilities())
                  if ((a.getSafeObject(CDOMObjectKey.getConstant<String>('VISIBLE')) ?? 'YES') == 'YES' &&
                      a.getSafeObject(CDOMObjectKey.getConstant<ParsedChoose>('PARSED_CHOOSE')) == null)
                    (a.getKeyName(), a.getCategory(), a.getSafeListFor<String>(ListKey.getConstant<String>('TYPE')).toList()),
              ]
            : const []);
    if (choice == null || choice.kind != 'NUMBER' || !isStrengthRatingMod(mod)) return choice;
    // Q28: a strength rating stops at [strengthRatingMax].
    return EqModChoice(choice.kind, choice.title, [
      for (final o in choice.options)
        if ((int.tryParse(o.startsWith('+') ? o.substring(1) : o) ?? 0) <= strengthRatingMax) o,
    ], choice.numbers);
  }

  /// Java EqModNameOpt.returnName for [mod] with its [assocs]: the
  /// associations joined by ", " (NORMAL: "Name (a, b)", NONAME: the list,
  /// NOLIST: the name, NOTHING: "", TEXT=x: x), every '|' as a space.
  static String _modNamePart(Equipment mod, List<String> assocs) {
    final opt = mod.getSafeObject(CDOMObjectKey.getConstant<String>('NAME_OPT')) ?? 'NORMAL';
    final list = assocs.join(', ');
    final name = mod.getDisplayName();
    final s = switch (opt) {
      'NOTHING' => '',
      'SPELL' => assocs.map(EqModSpellChoice.namePart).join(', '),
      'NONAME' => list,
      'NOLIST' => name,
      'TEXT' => mod.getSafeObject(CDOMObjectKey.getConstant<String>('EQMOD_NAME_TEXT')) ?? '',
      _ => list.isEmpty ? name : '$name ($list)',
    };
    return s.replaceAll('|', ' ').trim();
  }

  /// Java Equipment.getItemNameFromModifiers for [baseName] (a one-headed
  /// item of its base size) with the added [mods] (each with its
  /// associations): the FRONT parts, the name less its parentheses, the
  /// MIDDLE parts, its parentheses, then the PARENS parts after a '/'
  /// (FORMATCAT, PARENS when not given). Modifiers with VISIBLE:NO are
  /// left out. FP-159 2b app check S6: as Java's buildEqModDesc for a
  /// one-headed item, each part is the head's own modifiers, then '/', then
  /// the ASSIGNTOALL ones (extractListFromCommon); each list is sorted by
  /// KEY, case ignored (getNameFromModifiers: Globals.sortPObjectList,
  /// CDOMObject.P_OBJECT_COMP), and joined by '/'. A scroll's spell
  /// (A_1USEMI) comes before Arcane (SCROLL_ARCANE) and Minor
  /// (SCROLL_MINOR): "Scroll (Alarm/Wizard/1st/Arcane/Minor)".
  static String customisedNameFor(String baseName, List<(Equipment, List<String>)> mods) {
    String names(List<(Equipment, List<String>)> list) {
      list.sort((a, b) => a.$1.getKeyName().toLowerCase().compareTo(b.$1.getKeyName().toLowerCase()));
      final b = StringBuffer();
      for (final (mod, assocs) in list) {
        final part = _modNamePart(mod, assocs);
        if (b.isNotEmpty && part.isNotEmpty) b.write('/');
        b.write(part);
      }
      return b.toString();
    }

    bool toAll(Equipment m) => m.getSafeObject(CDOMObjectKey.assignToAll) == true;

    String desc(String cat) {
      final these = [
        for (final m in mods)
          if (m.$1.getSafeObject(CDOMObjectKey.getConstant<String>('VISIBLE')) != 'NO' &&
              (m.$1.getSafeObject(CDOMObjectKey.getConstant<String>('FORMAT')) ?? 'PARENS') == cat)
            m,
      ];
      final own = [for (final m in these) if (!toAll(m.$1)) m];
      final common = [for (final m in these) if (toAll(m.$1)) m];
      if (own.isEmpty) return names(common);
      return '${names(own)}${common.isEmpty ? '' : '/'}${names(common)}';
    }

    final name = StringBuffer(desc('FRONT'));
    if (name.isNotEmpty) name.write(' ');
    final base = baseName.trim();
    final idx = base.indexOf('(');
    name.write(idx > 0 ? base.substring(0, idx - 1).trim() : base);
    final middle = desc('MIDDLE');
    if (middle.isNotEmpty) name.write(' $middle');
    if (idx > 0) name.write(' ${base.substring(idx)}');
    var s = name.toString();
    final close = s.lastIndexOf(')');
    s = close >= 0 ? '${s.substring(0, close)}/' : '$s (';
    s += desc('PARENS');
    if (s.endsWith('/') || s.endsWith(';')) s = s.substring(0, s.length - 1);
    s += ')';
    final empty = s.indexOf(' ()');
    return empty >= 0 ? s.substring(0, empty) : s;
  }

  /// The name [item] has once [mod] is added with [association].
  String customisedName(Equipment item, EqModEquipment mod, String association) =>
      customisedNameAll(item, [(mod, association)]);

  /// FP-159 2b app check S1: the name [item] has once every one of [picks]
  /// is added.
  String customisedNameAll(Equipment item, List<(EqModEquipment, String)> picks) => customisedNameFor(
      item.getName(), [for (final (m, a) in picks) (m, a.isEmpty ? const <String>[] : [a])]);

  /// Java's saved form of one association (getEqModifierString): each '|'
  /// in it as '=' ("STR|+2" is "STR=+2"); the associations of a modifier
  /// follow its key, joined by '|'. The gear's eqmodArgs keep this form, as
  /// a loaded CUSTOMIZATION does (the bonuses turn '=' back into '|').
  static String _savedAssociation(String association) => association.replaceAll('|', '=');

  List<String> _customInfoAll(Equipment item, List<(EqModEquipment, String)> picks) => [
        for (final s in item.getSafeListFor<String>(ListKey.getConstant<String>('EQMOD_INFO'))) s,
        for (final (mod, a) in picks) a.isEmpty ? mod.getKeyName() : '${mod.getKeyName()}|${_savedAssociation(a)}',
      ];

  /// Java getCost for [item] once [mod] is added with [association].
  double customisedCost(Equipment item, EqModEquipment mod, String association) =>
      customisedCostAll(item, [(mod, association)]);

  /// FP-159 2b app check S1: Java getCost once every one of [picks] is on
  /// [item].
  double customisedCostAll(Equipment item, List<(EqModEquipment, String)> picks) {
    final calc = _itemCostCalc();
    if (calc == null) return itemCost(item);
    // ItemCost reads a modifier's arguments with '=' for the '|' inside one
    // (as the data's EQMOD:BNS_ENHC_AB|CHA=+2).
    return calc.getCost(item, eqModInfo: _customInfoAll(item, picks));
  }

  /// Buy [quantity] of [item] customised with [mod] (one of
  /// [customChoiceMods]) and [association] (Java's association: one of its
  /// choice's options, or "option|number" after a second step; empty when
  /// it has no choice), as Java's customiser then addPurchasedEquipment:
  /// named from its modifiers, at Java's cost, kept as a customised item
  /// (base item, EQMOD with the choice; saved as Java's CUSTOMIZATION).
  /// Null when bought, else why not.
  String? buyCustomised(Equipment item, EqModEquipment mod, String association, int quantity, {bool free = false}) =>
      buyCustomisedAll(item, [(mod, association)], quantity, free: free);

  /// FP-159 2b app check S1: buy [item] with every one of [picks], each
  /// offered at its step ([customStepMods]) with a choice it accepts, once
  /// [customCanFinish] (a scroll: Arcane, Minor, then its spell; Intelligent
  /// Item after it is optional).
  String? buyCustomisedAll(Equipment item, List<(EqModEquipment, String)> picks, int quantity, {bool free = false}) {
    if (quantity <= 0) return null;
    final calc = _itemCostCalc();
    if (calc == null || picks.isEmpty) return mustCustomizeMessage;
    for (var i = 0; i < picks.length; i++) {
      final (mod, association) = picks[i];
      if (!customStepMods(item, picks.sublist(0, i)).contains(mod)) return mustCustomizeMessage;
      if (!customChoiceAccepts(item, mod, association)) {
        return 'No choice $association for ${mod.getDisplayName()}';
      }
    }
    if (!customCanFinish(item, picks)) return mustCustomizeMessage;
    final info = _customInfoAll(item, picks);
    final unit = customisedCostAll(item, picks);
    final cost = calcItemCost(unit, quantity.toDouble());
    final name = customisedNameAll(item, picks);
    if (!free && !isAllowDebt() && _cents(cost) > _cents(getFunds())) {
      return 'Insufficient funds for purchase of $quantity $name';
    }
    final gear = (_data['gear'] ??= <Map<String, dynamic>>[]) as List;
    final existing = gear.whereType<Map>().where((g) => '${g['name']}'.toLowerCase() == name.toLowerCase()).firstOrNull;
    if (existing != null) {
      existing['qty'] = ((existing['qty'] as num?)?.toInt() ?? 0) + quantity;
      existing.remove('qtyText');
    } else {
      final keys = [for (final s in info) s.split('|').first];
      gear.add(<String, dynamic>{
        'name': name,
        'key': name,
        'dsKey': item.getKeyName(),
        'qty': quantity,
        'cost': unit,
        'weight': item.getSafeObject(CDOMObjectKey.getConstant<double>('WEIGHT')) ?? 0.0,
        'baseItem': item.getKeyName(),
        'customName': name,
        'eqmods': keys,
        'eqmodArgs': {
          for (final (mod, association) in picks)
            if (association.isNotEmpty) mod.getKeyName().toUpperCase(): _savedAssociation(association),
        },
        'customization': _customization(item.getKeyName(), name, info),
      });
    }
    if (!free) _data['funds'] = (_cents(getFunds()) - _cents(cost)) / 100;
    equipmentChanged();
    return null;
  }

  /// Java removePurchasedEquipment: [quantity] (at most what is carried) of
  /// the gear entry at [index] leave; unless [free] (Remove), the funds
  /// gain them at the sell rate (Sell). The entry goes when none is left.
  void sellGearAt(int index, int quantity, {bool free = false}) {
    final gear = _data['gear'] as List?;
    if (gear == null || index < 0 || index >= gear.length || quantity <= 0) return;
    final g = gear[index];
    if (g is! Map) return;
    final prev = (g['qty'] as num?)?.toDouble() ?? 0;
    final removed = min(quantity.toDouble(), prev < 0 ? 0.0 : prev);
    if (!free) {
      final ds = _dataset;
      final k = '${g['dsKey'] ?? g['key']}'.toLowerCase();
      final item = ds is DataSet ? ds.equipment.where((e) => e.getKeyName().toLowerCase() == k).firstOrNull : null;
      final cash = item != null && _sellAsCash(item);
      final unit = (g['cost'] as num?)?.toDouble() ?? 0;
      _data['funds'] = (_cents(getFunds()) - _cents(calcItemCost(unit, -removed, sellAsCash: cash))) / 100;
    }
    if (prev - removed <= 0) {
      removeGearAt(index);
      return;
    }
    g['qty'] = (prev - removed).toInt();
    g.remove('qtyText');
    equipmentChanged();
  }

  // ---- Notes --------------------------------------------------------------

  @override
  String getNotes() => _str('notes');

  @override
  void setNotes(String notes) => _set('notes', notes);

  // ---- Serialization hints ------------------------------------------------

  @override
  String toString() => getDisplayName();

  // ---- Helpers ------------------------------------------------------------

  String _str(String key) => (_data[key] as String?) ?? '';

  void _set(String key, dynamic value) {
    if (_data[key] == value) return;
    _data[key] = value;
    notifyListeners();
  }

  // ---- Stats (ability scores) -----------------------------------------------

  @override
  int getScoreBase(PCStat stat) {
    final scores = _data['statScores'];
    if (scores is Map) return (scores[stat.getKeyName()] as num?)?.toInt() ?? 10;
    return 10;
  }

  @override
  void setScoreBase(PCStat stat, int score) {
    (_data['statScores'] ??= <String, dynamic>{})[stat.getKeyName()] = score;
    notifyListeners();
  }

  // ---- FP-153 point 2: ability scores, as Java ----------------------------
  // The method comes from the game mode (Java GameMode: rollMethod,
  // purchaseMethodName, the active RollMethod, allStatsValue and the
  // point-buy table of pointbuymethods*.lst). Before, the Summary tab had its
  // own point-buy costs, a 25-point pool, 4d6 and a standard array.

  GameMode? _statGameMode() {
    try {
      return SystemCollections.getGameModeNamed(getGameMode());
    } catch (_) {
      return null;
    }
  }

  List<PCStat> _statList() {
    final ds = _dataset;
    return ds is DataSet ? ds.stats : const [];
  }

  static bool _rolled(PCStat s) => s.getSafeObject(CDOMObjectKey.getConstant<bool>('ROLLED')) != false;

  /// The game mode's stat method (GameMode.statMethod*), its roll methods and
  /// its purchase methods, for the Summary tab's choice.
  int statMethod() => _statGameMode()?.getRollMethod() ?? GameMode.statMethodUser;
  List<String> rollMethodNames() => [for (final r in _statGameMode()?.getRollMethods() ?? const []) r.name];
  List<({String name, String points})> purchaseMethods() => _statGameMode()?.getPurchaseMethods() ?? const [];
  String currentRollMethodName() => _statGameMode()?.getCurrentRollingMethod()?.name ?? '';
  String currentPurchaseMethodName() => _statGameMode()?.getPurchaseModeMethodName() ?? '';
  int allStatsValue() => _statGameMode()?.getAllStatsValue() ?? 10;

  /// FP-202: the scores "all the same" may take, the game mode's STATMIN to
  /// STATMAX (statsandchecks.lst), as Java's Preferences > Character > Stats
  /// (CharacterStatsController 798: 119). The mode is Java's there too:
  /// SettingsHandler's (105), the loaded sources' mode, never null (before
  /// any load its "default" mode, 3 to 18). FP-202 check backlog: before,
  /// the character's own mode, or 3 to 18 with none.
  ({int min, int max}) statRange() {
    final gm = SettingsHandler.getGameAsProperty();
    return (min: gm.getStatMin(), max: gm.getStatMax());
  }

  /// Choose how the scores are made (Java's Preferences > Character > Stats,
  /// which sets the game mode): user-entered, all the same [value], rolled
  /// with the roll method [name], or the purchase method [name].
  void chooseStatMethod(int method, {String name = '', int? value}) {
    final gm = _statGameMode();
    if (gm == null) return;
    if (method == GameMode.statMethodRolled) {
      gm.setRollMethodExpressionByName(name);
    } else if (method == GameMode.statMethodPurchase) {
      gm.setPurchaseMethodName(name);
    } else {
      gm.setRollMethod(method);
      if (value != null) gm.setAllStatsValue(value);
    }
    _data.remove('pointBuyPoints');
    notifyListeners();
  }

  /// Java getStatGenerationAction: none once the character has class levels;
  /// 'ROLL' when rolling with a roll method, 'SET' for all the same, else none.
  String statGenerationAction() {
    if (((_data['classLevels'] as List?) ?? const []).isNotEmpty) return 'DISABLED';
    final gm = _statGameMode();
    if (gm == null) return 'DISABLED';
    return switch (gm.getRollMethod()) {
      GameMode.statMethodRolled => gm.getCurrentRollingMethod() != null ? 'ROLL' : 'DISABLED',
      GameMode.statMethodAllTheSame => 'SET',
      _ => 'DISABLED',
    };
  }

  /// Java CharacterFacadeImpl.rollStats / PlayerCharacter.rollStats: every
  /// stat set to 0, then each rolled stat (ROLLED) to the purchase table's
  /// base score, the all-the-same value or a roll of the roll method,
  /// bounded by its STATRANGE. User-entered rolls as all the same.
  void rollStats() {
    final gm = _statGameMode();
    if (gm == null) return;
    var method = gm.getRollMethod();
    if (method == GameMode.statMethodRolled && gm.getCurrentRollingMethod() == null) return;
    if (method == GameMode.statMethodUser) method = GameMode.statMethodAllTheSame;
    // (Java's purchase-mode switch is here already: choosing a purchase method sets it.)
    final stats = _statList();
    final rolls = [
      for (var i = 0; i < stats.length; i++)
        switch (method) {
          GameMode.statMethodPurchase => gm.getPurchaseModeBaseStatScore(),
          GameMode.statMethodAllTheSame => gm.getAllStatsValue(),
          GameMode.statMethodRolled => RollingMethods.roll(gm.getCurrentRollingMethod()!.method),
          _ => 0,
        },
    ];
    final scores = (_data['statScores'] ??= <String, dynamic>{}) as Map;
    var i = rolls.length - 1;
    for (final s in stats) {
      scores[s.getKeyName()] = 0;
      if (!_rolled(s)) continue;
      var roll = rolls[i--];
      final lo = s.getSafeInt(IntegerKey.minValue), hi = s.getSafeInt(IntegerKey.maxValue);
      if (roll < lo) roll = lo;
      if (roll > hi) roll = hi;
      scores[s.getKeyName()] = roll;
    }
    _rebuild();
    notifyListeners();
  }

  /// Java setScoreBase's validateNewStatBaseScore, then the score: null when
  /// set; else Java's message (a non-ability; below or above the stat's
  /// STATRANGE; outside the purchase table below 2 levels in purchase mode).
  String? trySetScoreBase(PCStat stat, int score) {
    if (isNonAbilityStat(stat)) return 'Cannot modify a nonability';
    final lo = stat.getSafeInt(IntegerKey.minValue), hi = stat.getSafeInt(IntegerKey.maxValue);
    if (score < lo) return 'Cannot lower stat below $lo';
    if (score > hi) return 'Cannot raise stat above $hi';
    final gm = _statGameMode();
    final levels = getTotalCharacterLevel() - monsterLevelCount();
    if (gm != null && levels < 2 && gm.isPurchaseStatMode()) {
      if (score > gm.getPurchaseScoreMax()) return 'Cannot raise stat above ${gm.getPurchaseScoreMax()} in Purchase Mode';
      if (score < gm.getPurchaseScoreMin()) return 'Cannot lower stat below  ${gm.getPurchaseScoreMin()} in Purchase Mode';
    }
    setScoreBase(stat, score);
    _rebuild();
    notifyListeners();
    return null;
  }

  /// Java getPurchaseCostForStat: the table's cost of [score] (the highest
  /// score's above it, 0 below the lowest).
  int purchaseCostFor(int score) {
    final gm = _statGameMode();
    if (gm == null) return 0;
    // Above the table: GameMode.getAbilityScoreCost gives the highest cost.
    final lo = gm.getPurchaseScoreMin();
    return score >= lo ? gm.getAbilityScoreCost(score - lo) : 0;
  }

  /// Java getUsedStatPool: the cost of every rolled stat's base score plus
  /// BONUS:POINTBUY|SPENT.
  int usedStatPool() {
    var used = 0;
    for (final s in _statList()) {
      if (_rolled(s)) used += purchaseCostFor(getBaseStatFor(s));
    }
    return used + _bonusAcc.totalInt('POINTBUY', 'SPENT');
  }

  /// Java getPointBuyPoints: the purchase method's POINTS (rolled once when
  /// it is a dice formula); -1 when not in purchase mode.
  int pointBuyPoints() {
    final gm = _statGameMode();
    if (gm == null || !gm.isPurchaseStatMode()) return -1;
    final f = gm.getPurchaseModeMethodPoolFormula();
    return int.tryParse(f.trim()) ?? ((_data['pointBuyPoints'] ??= RollingMethods.roll(f)) as int);
  }

  bool isPurchaseStatMode() => _statGameMode()?.isPurchaseStatMode() ?? false;

  /// Java updateScorePurchasePool's labels: in purchase mode
  /// "'method' Points Spent:" and " spent of pool"; else "Ability Points
  /// Used:" with the rolled stats' base total and " Total Mods:" with their
  /// modifiers. [over] is Java's StatPurchaseBudget.isOver.
  ({String label, String text, String modLabel, String modText, bool over}) statTotals() {
    final used = usedStatPool();
    final pool = pointBuyPoints();
    if (isPurchaseStatMode() && pool != 0) {
      return (
        label: LanguageBundle.getFormattedString('in_sumStatCost', [currentPurchaseMethodName()]),
        text: LanguageBundle.getFormattedString('in_sumStatPurchaseDisplay', ['$used', pool]),
        modLabel: '',
        modText: '',
        over: used > pool,
      );
    }
    var statTotal = 0, modTotal = 0;
    for (final s in _statList()) {
      if (isNonAbilityStat(s) || !_rolled(s)) continue;
      statTotal += getBaseStatFor(s);
      modTotal += getModTotal(s);
    }
    return (
      label: LanguageBundle.getString('in_sumStatTotalLabel'),
      text: LanguageBundle.getFormattedString('in_sumStatTotal', ['$statTotal']),
      modLabel: LanguageBundle.getString('in_sumModTotalLabel'),
      modText: LanguageBundle.getFormattedString('in_sumModTotal', ['$modTotal']),
      over: false,
    );
  }

  /// Racial (and template) bonus to [stat] from BONUS:STAT tokens.
  /// Reads from the cached bonus map (populated by restoreFromDataset) which
  /// includes bonuses from the full auto-ability chain (e.g. Gnome ~ Rock).
  int getRacialBonus(PCStat stat) => getScoreRaceBonus(stat);

  /// The race's own stat bonuses, from the last rebuild (FP-75).
  final Map<String, int> _statRaceBonus = {};

  /// Java CharacterFacadeImpl.getScoreRaceBonus (the Summary's Race column):
  /// the race's own BONUS:STAT plus every stat bonus of type RACIAL. FP-75:
  /// it was every stat bonus (Fria's items showed as +6 +2 +4 +4 +6).
  @override
  int getScoreRaceBonus(PCStat stat) {
    final key = stat.getKeyName().toUpperCase();
    if (_nonAbilityStats.contains(key)) return 0; // FP-94, as Java
    return (_statRaceBonus[key] ?? 0) + _bonusAcc.totalIntOfType('STAT', key, 'RACIAL');
  }

  /// Java getScoreOtherBonus (the Summary's Other column): total minus base
  /// minus the race column.
  @override
  int getScoreOtherBonus(PCStat stat) => isNonAbilityStat(stat)
      ? 0 // FP-94, as Java
      : getEffectiveScore(stat) - getBaseStatFor(stat) - getScoreRaceBonus(stat);

  /// Total stat gains from level-up ability score increases (PRESTAT in PCG).
  /// FP-75: history only, as Java's PCLevelInfo stat mods: the stored score
  /// already has them (Java StatCalcFacet.getTotalStatFor never adds them;
  /// they serve STAT.x.LEVEL.n). Never add this to a total.
  int getLevelStatGains(PCStat stat) {
    int total = 0;
    final levels = _data['classLevels'] as List? ?? [];
    for (final l in levels) {
      if (l is Map) {
        final gains = l['statGains'] as Map?;
        if (gains != null) {
          total += (gains[stat.getKeyName().toUpperCase()] as num?)?.toInt() ?? 0;
        }
      }
    }
    return total;
  }

  /// Base score + all BONUS:STAT contributions (Java getTotalStatFor).
  /// Reads from the bonus accumulator so racial, enhancement, inherent, etc.
  /// bonuses are all included regardless of data source (3.5e, PF2e, 5e).
  /// FP-75: level-up gains are already in the base score (as Java).
  int getEffectiveScore(PCStat stat) {
    final key = stat.getKeyName().toUpperCase();
    if (_nonAbilityStats.contains(key)) return 10;
    // Java getTotalStatFor: a locked stat is its lock plus LOCKEDSTAT
    // bonuses; otherwise the bounded base plus the STAT bonuses; both
    // bounded again.
    final lock = _statLock(key);
    if (lock != null) {
      return _bound(key, lock + _bonusAcc.totalIntWithAll('LOCKEDSTAT', key));
    }
    return _bound(key, getBaseStatFor(stat) + _bonusAcc.totalIntWithAll('STAT', key));
  }

  /// FP-75/FP-94: DEFINESTAT of the race, templates, abilities, items and
  /// companion mods, from the last rebuild. NONSTAT (not undone by a
  /// DEFINESTAT:STAT) makes the stat a non-ability; LOCK (not undone by
  /// UNLOCK) sets the base; MINVALUE / MAXVALUE bound base and total. The
  /// values are formulas, worked out when asked (Java FormulaResolvingFacet).
  Set<String> _nonAbilityStats = {};
  Set<String> _unlockedStats = {};
  Map<String, List<String>> _statMinF = {}, _statMaxF = {}, _statLockF = {};

  /// A DEFINESTAT value: a number, a variable or a formula (FP-94 D2).
  int? _statFormula(String f) {
    final t = f.trim();
    final n = num.tryParse(t);
    if (n != null) return n.toInt();
    try {
      if (RegExp(r'^[A-Za-z_][A-Za-z0-9_.]*$').hasMatch(t)) return getVariable(t).toInt();
      // FP-63 B4: a companion's DEFINESTAT may read MASTERVAR (the 3.5e
      // familiar's INT minimum); stats are read after the bonus pass.
      return _withMasterVars(() => FormulaEvaluator.evaluate(t, _buildFormulaCtx()).toInt());
    } catch (_) {
      return null;
    }
  }

  /// The highest ([highest]) or lowest value of [fs], or null.
  int? _pick(List<String>? fs, {required bool highest}) {
    int? out;
    for (final f in fs ?? const <String>[]) {
      final v = _statFormula(f);
      if (v == null) continue;
      if (out == null || (highest ? v > out : v < out)) out = v;
    }
    return out;
  }

  /// Java StatLockFacet.getLockedStat (the highest lock), unless unlocked.
  int? _statLock(String key) =>
      _unlockedStats.contains(key) ? null : _pick(_statLockF[key], highest: true);

  /// At most the lowest MAXVALUE, at least the highest MINVALUE (Java
  /// StatMaxValueFacet / StatMinValueFacet; min wins when they cross).
  int _bound(String key, int y) {
    final max = _pick(_statMaxF[key], highest: false);
    final min = _pick(_statMinF[key], highest: true);
    if (max != null && y > max) y = max;
    if (min != null && y < min) y = min;
    return y;
  }

  /// Java StatCalcFacet.getBaseStatFor (FP-94 F1): 10 for a non-ability;
  /// else the lock, or the BASE.x variable when not 0, or the stored score;
  /// bounded by MINVALUE / MAXVALUE. Totals, partial scores, BASE,
  /// BASEMOD and the Summary use it.
  int getBaseStatFor(PCStat stat) {
    final key = stat.getKeyName().toUpperCase();
    if (_nonAbilityStats.contains(key)) return 10;
    final lock = _statLock(key);
    if (lock != null) return _bound(key, lock);
    try {
      final z = getVariable('BASE.$key').toInt();
      if (z != 0) return _bound(key, z);
    } catch (_) {}
    return _bound(key, getScoreBase(stat));
  }

  /// Java getPartialStatFor(id, stat, bonus): the bounded base plus
  /// [bonus], bounded again (a non-ability is 10).
  int _partialStat(PCStat stat, int bonus) {
    final key = stat.getKeyName().toUpperCase();
    if (_nonAbilityStats.contains(key)) return 10;
    return _bound(key, getBaseStatFor(stat) + bonus);
  }

  /// Whether [stat] is a non-ability (Java isNonAbility; FP-75).
  bool isNonAbilityStat(PCStat stat) => _nonAbilityStats.contains(stat.getKeyName().toUpperCase());

  @override
  int getModTotal(PCStat stat) => _modForScore(stat, getEffectiveScore(stat));

  /// FP-151 G12: Java StatCalcFacet.getStatModFor: the stat's STATMOD with
  /// SCORE as the score, as an int (Java intValue). With no STATMOD, or the
  /// d20 one, (score - 10) / 2 floored, as before. Killshot's is SCORE.
  int _modForScore(PCStat? stat, int score) {
    final f = _statModFormula(stat);
    if (f == null) return ((score - 10) / 2).floor();
    return FormulaEvaluator.evaluate(f.replaceAll('SCORE', '$score'), const FormulaContext()).toInt();
  }

  /// FP-151 review F1/N3: the modifier of [score] for [stat], by its STATMOD
  /// (Java StatCalcFacet.getModFornumber), for the export and the widgets.
  int modForScore(PCStat? stat, int score) => _modForScore(stat, score);

  /// [modForScore] for the stat with abbreviation [abb].
  int modForAbbScore(String abb, int score) => _modForScore(_statByAbb[abb.toUpperCase()], score);

  String? _statModFormula(PCStat? stat) {
    if (stat == null) return null;
    final v = stat.getSafeObject(CDOMObjectKey.getConstant<String>('STATMOD'));
    if (v is! String || v.isEmpty || v.replaceAll(' ', '').toUpperCase() == 'FLOOR(SCORE/2)-5') return null;
    return v;
  }

  /// The stat bonuses before temporary bonuses, from the last rebuild.
  final Map<String, int> _statBonusNoTemp = {};

  /// The score without temporary bonuses (FP-64; Java STAT.x.NOTEMP): base,
  /// racial and every other bonus (level gains are in the base, FP-75). Equipment bonuses are
  /// still in it (Java's NOEQUIP leaves them out too; not separated yet).
  int getScoreNoTemp(PCStat stat) {
    final key = stat.getKeyName().toUpperCase();
    final bonus = _statBonusNoTemp[key] ?? _bonusAcc.totalIntWithAll('STAT', key);
    return _partialStat(stat, bonus);
  }

  /// The stat bonuses before temporary bonuses and without the equipment's,
  /// from the last rebuild (FP-75).
  final Map<String, int> _statBonusNoTempNoEquip = {};

  /// Java's PlayerCharacter.getPartialStatFor(stat, useTemp, useEquip): the
  /// score with the temporary bonuses only when [useTemp] and the bonuses of
  /// equipped items and their EQMODs only when [useEquip] (FP-75; the
  /// sheet's STAT.x.NOTEMP / .NOEQUIP / .NOTEMP.NOEQUIP). With temporary
  /// bonuses but no equipment, the temporary part is added on top (the
  /// port does not re-stack the two).
  int getPartialScore(PCStat stat, {required bool useTemp, required bool useEquip}) {
    if (useEquip) return useTemp ? getEffectiveScore(stat) : getScoreNoTemp(stat);
    final key = stat.getKeyName().toUpperCase();
    final all = _bonusAcc.totalIntWithAll('STAT', key);
    final noTemp = _statBonusNoTemp[key] ?? all;
    final noEquip = _statBonusNoTempNoEquip[key] ?? noTemp;
    return _partialStat(stat, noEquip + (useTemp ? all - noTemp : 0));
  }

  // ---- Class levels ---------------------------------------------------------

  @override
  void addCharacterLevels(List<PCClass> classes) {
    _keptAvailableDomains = null; // FP-156 D2: Java addCharacterLevels rebuilds the domain list
    final levels = (_data['classLevels'] ??= <dynamic>[]) as List;
    for (final cls in classes) {
      final hd = int.tryParse(cls.getHD()) ?? 8;

      levels.add({
        'className': cls.getDisplayName(),
        'classKey':  cls.getKeyName(),
        'hp': hd,
      });
      // FP-89 review R1: Java PCClass.addLevel: a level that opens a domain
      // slot (BONUS:DOMAIN|NUMBER over the domains chosen) becomes the
      // default domain source, once.
      if (_data['defaultDomainSource'] == null) {
        _rebuild();
        final open = _bonusAcc.totalInt('DOMAIN', 'NUMBER') -
            ((_data['selectedDomains'] as List?)?.length ?? 0);
        if (open > 0) {
          _data['defaultDomainSource'] = {'class': cls.getKeyName(), 'level': getClassLevel(cls)};
        }
      }

      // FP-79 review F1: the level's AUTOMATIC abilities are not copied into
      // the chosen abilities. The granted-abilities walk grants them (up to
      // the class level), as Java's GrantedAbilityFacet; a copy made them
      // NORMAL too, so the export listed them twice and the PCG wrote them
      // as TYPE:NORMAL (Java reads those as chosen, from the pool).

      // FP-146: Java PCClass.addLevel: DomainApplication.addDomainsUpToLevel.
      _rebuild();
      _addClassDomainsUpToLevel(cls, getClassLevel(cls));
    }
    _rebuild();
    notifyListeners();
  }

  @override
  void removeCharacterLevels(int count) {
    final list = _data['classLevels'];
    if (list is! List) return;
    final ds = _dataset;
    for (int i = 0; i < count && list.isNotEmpty; i++) {
      final last = list.removeLast();
      // FP-146: Java PCClass.subLevel: DomainApplication.removeDomainsForLevel.
      final cls = ds is DataSet && last is Map ? ds.findClass(last['classKey'] as String? ?? '') : null;
      if (cls != null) {
        _rebuild();
        _removeClassDomainsForLevel(cls, getClassLevel(cls) + 1);
      }
      _validateCharacterDomains();
    }
    _keptAvailableDomains = null; // FP-156 review F1: Java postLevellingUpdates rebuilds the domain list
    _rebuild();
    notifyListeners();
  }

  // ---- FP-153 point 1: races and classes to choose from, as Java ----------

  /// Java Visibility.isVisibleTo(View.VISIBLE_DISPLAY): no VISIBLE, YES or
  /// DISPLAY; NO and EXPORT are hidden from the tabs.
  static bool _visibleToDisplay(CDOMObject o) {
    final v = (o.getSafeObject(CDOMObjectKey.getConstant<String>('VISIBLE')) ?? '').toString().toUpperCase();
    return v.isEmpty || v == 'YES' || v == 'DISPLAY';
  }

  /// FP-196: the items the Purchase list offers, as Java DataSet.initLists
  /// (798: 207-212): the Equipment objects only, not the equipment
  /// modifiers (Java's EquipmentModifier is another class; the port keeps
  /// its EQMODs in [DataSet.equipment] as [EqModEquipment], FP-22), and only
  /// those visible to display (VISIBLE:NO and EXPORT hidden).
  static List<Equipment> purchasableEquipment(DataSet ds) =>
      [for (final e in ds.equipment) if (e is! EqModEquipment && _visibleToDisplay(e)) e];

  /// Java DataSet.initLists: the races the Race tab lists (visible to display).
  List<Race> availableRaces() {
    final ds = _dataset;
    if (ds is! DataSet) return const [];
    return [for (final r in ds.races) if (_visibleToDisplay(r)) r];
  }

  /// Java DataSet.initLists: the classes the Class tab lists (visible to display).
  List<PCClass> availableClasses() {
    final ds = _dataset;
    if (ds is! DataSet) return const [];
    return [for (final c in ds.classes) if (_visibleToDisplay(c)) c];
  }

  /// Whether every PRE of [o] passes for this character (Java
  /// ConcretePrereqObject.qualifies: PrereqHandler.passesAll; a PRE that
  /// throws fails, as Java's PrereqHandler.passes).
  bool _objectQualifies(CDOMObject o) {
    final pres = o.getSafeListFor(ListKey.getConstant<ParsedPrereq>('PARSED_PREREQ'));
    if (pres.isEmpty) return true;
    final ds = _dataset;
    if (ds is! DataSet) return true;
    final ctx = _grantPrereqCtx(ds);
    for (final p in pres) {
      try {
        if (!judgePre(p, ctx, _operand())) return false;
      } catch (_) {
        return false;
      }
    }
    return true;
  }

  /// Java InfoFactory.getNumMonsterClassLevels(race): the level count of the
  /// race's MONSTERCLASS:class:n, 0 without one (the Race tab's "No Racial
  /// HD" filter).
  int raceMonsterLevels(Race race) {
    final v = race.getSafeString(StringKey.monsterClass);
    final i = v.lastIndexOf(':');
    return i < 0 ? 0 : int.tryParse(v.substring(i + 1).trim()) ?? 0;
  }

  /// FP-158: Java CharacterFacadeImpl.isQualifiedFor(InfoFacade) for an
  /// ability: PlayerCharacter.isQualified, every PRE of it judged.
  bool isQualifiedForAbility(Ability ability) => _objectQualifies(ability);

  /// Java CharacterFacadeImpl.isQualifiedFor(Race): race.qualifies.
  bool isQualifiedForRace(Race race) => _objectQualifies(race);

  /// Java CharacterFacadeImpl.isQualifiedFor(PCClass) -> PCClass.qualifies:
  /// always when the game mode's CLASSPRE rule is on, else the class's PREs.
  bool isQualifiedForClass(PCClass cls) => checkRule('CLASSPRE') || _objectQualifies(cls);

  /// Java CharacterFacadeImpl.addCharacterLevels' validateAddLevel, then
  /// the level: null when added, else Java's message (not qualified; the
  /// class's MAXLEVEL reached unless the LEVELCAP rule is on).
  String? addClassLevel(PCClass cls) {
    if (!isQualifiedForClass(cls)) return 'You are not qualified to take the class';
    if (!checkRule('LEVELCAP') && cls.hasMaxLevel() && getClassLevel(cls) + 1 > cls.getLevelLimit()) {
      return 'Maximum level is ${cls.getLevelLimit()}';
    }
    addCharacterLevels([cls]);
    return null;
  }

  /// FP-146 review N1: Java PlayerCharacter.validateCharacterDomains (run by
  /// PCClass.subLevel): a domain whose source class level is now above the
  /// character's level in that class (or whose class is gone) is removed.
  /// A domain with no SOURCE is kept (Java would have one).
  void _validateCharacterDomains() {
    final rest = (_data['domainLineRest'] as Map?) ?? const {};
    final levels = (_data['classLevels'] as List?) ?? const [];
    final re = RegExp(r'NAME:([^|\]]+)\|LEVEL:(\d+)');
    for (final key in [...getSelectedDomainKeys()]) {
      final m = re.firstMatch((rest[key] ?? '').toString());
      if (m == null) continue;
      final name = m.group(1)!.toUpperCase();
      final need = int.parse(m.group(2)!);
      final have = levels.where((l) => l is Map && (l['classKey'] ?? '').toString().toUpperCase() == name).length;
      if (have < need) removeDomainKey(key);
    }
  }

  @override
  int getClassLevel(PCClass c) {
    final list = _data['classLevels'];
    if (list is! List) return 0;
    return list.where((l) => l is Map && l['classKey'] == c.getKeyName()).length;
  }

  /// Compute total levels across all classes.
  int getTotalCharacterLevel() {
    final list = _data['classLevels'];
    return list is List ? list.length : 0;
  }

  /// Get the class level list as a display string e.g. "Fighter 2 / Wizard 1".
  String getClassLevelSummary() {
    final list = _data['classLevels'];
    if (list is! List || list.isEmpty) return '';
    final counts = <String, int>{};
    for (final l in list) {
      if (l is Map) {
        final name = l['className'] as String? ?? '?';
        counts[name] = (counts[name] ?? 0) + 1;
      }
    }
    return counts.entries.map((e) => '${e.key} ${e.value}').join(' / ');
  }

  // ---- Ability / Feat selection -------------------------------------------

  // Selected abilities stored as: _data['selectedAbilities'] = Map<String, List<String>>
  // category key → [abilityKeyName, ...]

  List<String> getSelectedAbilityKeys(String categoryKey) {
    final map = _data['selectedAbilities'];
    if (map is! Map) return [];
    final list = map[categoryKey];
    return list is List ? list.cast<String>() : [];
  }

  bool isAbilitySelected(String categoryKey, String abilityKey) =>
      getSelectedAbilityKeys(categoryKey).contains(abilityKey);

  void addSelectedAbility(String categoryKey, String abilityKey) {
    _keptAvailableDomains = null; // FP-156 D2: Java addAbility rebuilds the domain list
    final map = (_data['selectedAbilities'] ??= <String, dynamic>{}) as Map;
    final list = (map[categoryKey] ??= <String>[]) as List;
    if (!list.contains(abilityKey)) {
      list.add(abilityKey);
      _rebuild();
      notifyListeners();
    }
  }

  void removeSelectedAbility(String categoryKey, String abilityKey) {
    final map = _data['selectedAbilities'];
    if (map is! Map) return;
    final list = map[categoryKey];
    if (list is List && list.remove(abilityKey)) {
      _rebuild();
      notifyListeners();
    }
  }

  // ---- Game mode ----------------------------------------------------------

  String getGameMode() => _str('gameMode');
  void setGameMode(String mode) => _set('gameMode', mode);

  // ── Flutter-PCGen extension identity fields ─────────────────────────────

  /// Returns the character's UUID, generating one if it doesn't exist yet.
  /// Call this just before writing so new characters get a UUID on first save.
  String ensureUuid() {
    final existing = _data['charUuid'] as String? ?? '';
    if (existing.isNotEmpty) return existing;
    final uuid = _generateUuid();
    _data['charUuid'] = uuid;
    return uuid;
  }

  /// Increment and return the save version counter.
  /// Version 1 is the first save of a newly created character.
  int incrementSaveVersion() {
    final next = ((_data['saveVersion'] as int?) ?? 0) + 1;
    _data['saveVersion'] = next;
    return next;
  }

  String getCharUuid()   => _data['charUuid']   as String? ?? '';
  int    getSaveVersion() => _data['saveVersion'] as int?    ?? 0;
  String getSavedAt()    => _data['savedAt']     as String? ?? '';

  /// Assign a brand-new UUID — call when duplicating/copying a character
  /// so the copy is tracked independently from the original.
  void resetUuid() => _data['charUuid'] = _generateUuid();

  static String _generateUuid() {
    // RFC 4122 v4 UUID using dart:math Random.secure()
    final rng = Random.secure();
    final b   = List<int>.generate(16, (_) => rng.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    String h(int v) => v.toRadixString(16).padLeft(2, '0');
    return '${b.sublist(0,4).map(h).join()}'
        '-${b.sublist(4,6).map(h).join()}'
        '-${b.sublist(6,8).map(h).join()}'
        '-${b.sublist(8,10).map(h).join()}'
        '-${b.sublist(10,16).map(h).join()}';
  }

  /// Names of all campaigns active when this character was loaded / created.
  /// Used by write() to reproduce the full CAMPAIGN: header section on save.
  List<String> getActiveCampaignNames() =>
      (_data['campaignNames'] as List?)?.cast<String>() ?? [];

  void setActiveCampaignNames(List<String> names) =>
      _data['campaignNames'] = List<String>.from(names);

  /// An explicit change of sources by the user (FP-53): the character is
  /// rebuilt with [dataset], and its saved campaigns and game mode become
  /// that data set's. Missing or fallback sources found on open never do
  /// this; the character keeps the list its file has.
  void useSources(DataSet dataset) {
    restoreFromDataset(dataset);
    setActiveCampaignNames([
      for (final c in dataset.campaigns)
        if (c.getKeyName().isNotEmpty) c.getKeyName(),
    ]);
    if (dataset.pcgGameMode.isNotEmpty) setGameMode(dataset.pcgGameMode);
    notifyListeners();
  }

  // ---- Alignment string ---------------------------------------------------

  String getAlignmentKey() => _str('alignmentKey');
  void setAlignmentKey(String key) => _set('alignmentKey', key);

  // ---- Deity key ----------------------------------------------------------

  String getDeityKey() {
    final raw = _str('deityKey');
    // PCG stores full deity LST record (name|DEITYDOMAINS:...) — return only the name part
    final pipeIdx = raw.indexOf('|');
    return pipeIdx > 0 ? raw.substring(0, pipeIdx) : raw;
  }
  void setDeityKey(String key) => _set('deityKey', key);

  // ---- Domain keys --------------------------------------------------------

  /// FP-89 5c: the level of [spell] on [domainKey]'s list: its own DOMAINS
  /// token, or a SPELLLEVEL:DOMAIN on one of the character's domains (Java
  /// adds those to the domain list while the character has the object;
  /// 35e_Bob's Bar Ball: SPELLLEVEL:DOMAIN|Bar Ball=1|Fireball).
  int? domainSpellLevel(Spell spell, String domainKey) {
    final own = spellLevelForDomain(spell, domainKey, spellEntryQualifies);
    if (own != null) return own;
    final ds = _dataset;
    if (ds is! DataSet) return null;
    final want = domainKey.toUpperCase();
    final key = spell.getKeyName().toUpperCase(), name = spell.getDisplayName().toUpperCase();
    for (final dk in getSelectedDomainKeys()) {
      final d = ds.domains.where((x) => x.getKeyName() == dk).firstOrNull;
      if (d == null) continue;
      for (final s in d.getSafeListFor(ListKey.getConstant<String>('SPELLLEVEL_DOMAIN'))) {
        final e = SpellLevelEntry.parse(s);
        if (e == null || e.owner.toUpperCase() != want) continue;
        final sp = e.spell.toUpperCase();
        // FP-165: only when its PREs pass (Java ConditionallyAvailableSpellFacet).
        if ((sp == key || sp == name) && e.qualifies(spellEntryQualifies)) return e.level;
      }
    }
    // FP-165b: a SPELLLEVEL:DOMAIN on any other object the character has
    // (a class or class level, an ability, ...) adds to that domain's list
    // too (Java SpelllevelLst on any CDOMObject).
    for (final e in objectSpellEntries('SPELLLEVEL_DOMAIN')) {
      if (e.owner.toUpperCase() != want) continue;
      final sp = e.spell.toUpperCase();
      if (sp == key || sp == name) return e.level;
    }
    return null;
  }

  // ---- FP-146: domains as Java (CharacterFacadeImpl / DomainApplication) ----

  /// The class keys the character has levels in, in the order first taken,
  /// with their level (Java charDisplay.getClassList and getLevel).
  Map<String, int> _classLevelCounts() {
    final out = <String, int>{};
    for (final l in (_data['classLevels'] as List?) ?? const []) {
      if (l is! Map) continue;
      final k = l['classKey'] as String? ?? '';
      if (k.isNotEmpty) out[k] = (out[k] ?? 0) + 1;
    }
    return out;
  }

  Domain? _domainNamed(DataSet ds, String key) {
    final up = key.toUpperCase();
    for (final d in ds.domains) {
      if (d.getKeyName().toUpperCase() == up) return d;
    }
    return null;
  }

  bool _passAll(List<ParsedPrereq> pres, DataSet ds) {
    if (pres.isEmpty) return true;
    final ctx = _grantPrereqCtx(ds);
    for (final p in pres) {
      try {
        if (!judgePre(p, ctx, _operand())) return false;
      } catch (_) {
        return false; // Java PrereqHandler.passes
      }
    }
    return true;
  }

  /// Java Domain.qualifies: the domain's own PREs.
  bool _domainOwnPresPass(Domain d, DataSet ds) =>
      _passAll(d.getSafeListFor(ListKey.getConstant<ParsedPrereq>('PARSED_PREREQ')).toList(), ds);

  /// Java CharacterFacadeImpl.buildAvailableDomainsList: the deity's
  /// DOMAINS (with their PREs), then per class its class-line DOMAIN and
  /// ADDDOMAINS, then each level up to the class level (ADDDOMAINS, then
  /// DOMAIN), each domain once (the first entry's PREs); then the
  /// character's domains not yet listed. Empty without a data set.
  List<({Domain domain, List<ParsedPrereq> prereqs})> availableDomains() {
    final ds = _dataset;
    if (ds is! DataSet) return const [];
    final out = _buildAvailableDomains(ds);
    // FP-156 D2: Java removeDomain takes the domain from the selected list
    // only; the available list (availDomains) keeps it, unticked, until
    // buildAvailableDomainsList runs again (initForCharacter, addAbility,
    // addCharacterLevels, refreshRaceRelatedFields, setDeity, addKit).
    final kept = _keptAvailableDomains;
    if (kept != null) {
      for (var i = 0; i < kept.length; i++) {
        if (out.any((e) => e.domain.getKeyName() == kept[i])) continue;
        final d = _domainNamed(ds, kept[i]);
        if (d != null) out.insert(i < out.length ? i : out.length, (domain: d, prereqs: const []));
      }
    }
    return out;
  }

  /// FP-156 D3: Java's DEITYINPUT channel: the character's deity when the
  /// data has it; else (none chosen, or a file's deity not in the sources:
  /// PCGVer2Parser.parseDeityLine leaves the channel unset) the channel's
  /// default, DEFAULTVARIABLEVALUE:DEITY ("None", whose DOMAINS:ANY lists
  /// every domain). Null when neither is in the data.
  @override
  Deity? effectiveDeity() {
    final ds = _dataset;
    if (ds is! DataSet) return null;
    Deity? find(String key) {
      if (key.isEmpty) return null;
      final up = key.toUpperCase();
      return ds.deities.where((x) => x.getKeyName().toUpperCase() == up).firstOrNull;
    }
    return find(getDeityKey()) ?? find(ds.defaultDeityKey);
  }

  /// FP-156 D2: the available list's keys when the Domain tab last removed
  /// a domain (null: none kept; the list is built afresh).
  List<String>? _keptAvailableDomains;

  /// FP-156 D2: Java CharacterFacadeImpl.removeDomain, from the Domain tab:
  /// the domain leaves the character; the available list stays as it was.
  void removeChosenDomain(String key) {
    _keptAvailableDomains ??= [for (final e in availableDomains()) e.domain.getKeyName()];
    removeDomainKey(key);
  }

  @override
  void removeDomain(QualifiedObject<Domain> domain) => removeChosenDomain(domain.getRawObject().getKeyName());

  List<({Domain domain, List<ParsedPrereq> prereqs})> _buildAvailableDomains(DataSet ds) {
    final out = <({Domain domain, List<ParsedPrereq> prereqs})>[];
    bool listed(Domain d) => out.any((e) => identical(e.domain, d));
    void add(Domain? d, List<ParsedPrereq> pres) {
      if (d != null && !listed(d)) out.add((domain: d, prereqs: pres));
    }

    {
      final deity = effectiveDeity();
      if (deity != null) {
        for (final e in deity.getSafeListFor(deityDomainsKey)) {
          if (e.isAll) {
            for (final d in ds.domains) {
              add(d, e.prereqs);
            }
          } else {
            add(_domainNamed(ds, e.key), e.prereqs);
          }
        }
      }
    }
    for (final c in _classLevelCounts().entries) {
      final cls = ds.findClass(c.key);
      if (cls == null) continue;
      final doms = cls.getSafeListFor(classDomainsKey);
      final adds = cls.getSafeListFor(allowedDomainsKey);
      for (final e in doms.where((e) => e.level == 0)) {
        add(_domainNamed(ds, e.key), e.prereqs);
      }
      for (final e in adds.where((e) => e.level == 0)) {
        add(_domainNamed(ds, e.key), e.prereqs);
      }
      for (var lvl = 1; lvl <= c.value; lvl++) {
        for (final e in adds.where((e) => e.level == lvl)) {
          add(_domainNamed(ds, e.key), e.prereqs);
        }
        for (final e in doms.where((e) => e.level == lvl)) {
          add(_domainNamed(ds, e.key), e.prereqs);
        }
      }
    }
    for (final k in getSelectedDomainKeys()) {
      add(_domainNamed(ds, k), const []);
    }
    return out;
  }

  /// Java CharacterFacadeImpl.isQualifiedFor(QualifiedObject<Domain>): the
  /// entry's PREs and the domain's own.
  bool isDomainQualified(({Domain domain, List<ParsedPrereq> prereqs}) entry) {
    final ds = _dataset;
    if (ds is! DataSet) return true;
    return _passAll(entry.prereqs, ds) && _domainOwnPresPass(entry.domain, ds);
  }

  /// Java PlayerCharacter.getMaxCharacterDomains: BONUS:DOMAIN|NUMBER.
  int maxDomains() => _bonusAcc.totalInt('DOMAIN', 'NUMBER');

  /// Java remainingDomains: the limit less the domains the character has.
  int remainingDomains() => maxDomains() - getSelectedDomainKeys().length;

  /// Java CharacterFacadeImpl.addDomain, from the Domain tab: refused when
  /// the domain is not in [availableDomains], not qualified, or no slot is
  /// left. Returns null when added, else Java's message.
  String? chooseDomain(String key) {
    final ds = _dataset;
    if (ds is! DataSet) return 'No data loaded.';
    final up = key.toUpperCase();
    if (getSelectedDomainKeys().any((k) => k.toUpperCase() == up)) return null;
    final entry = availableDomains().where((e) => e.domain.getKeyName().toUpperCase() == up).firstOrNull;
    if (entry == null || !isDomainQualified(entry)) {
      final name = entry?.domain.getDisplayName() ?? key;
      return 'You do not meet the requirements for $name.'; // in_qualifyMess
    }
    if (getSelectedDomainKeys().length >= maxDomains()) {
      return 'You cannot select any more domains.'; // in_errorNoMoreDomains
    }
    addDomainKey(entry.domain.getKeyName());
    return null;
  }

  /// Java DomainApplication.addDomainsUpToLevel (PCClass.addLevel, not
  /// while importing): the class line's DOMAIN entries and each level's up
  /// to [level] whose PREs pass add their domain, when the domain's own
  /// PREs pass (addDomain: Domain.qualifies), with the class and its level
  /// as the source (ClassSource(cl, getLevel(cl))).
  void _addClassDomainsUpToLevel(PCClass cls, int level) {
    final ds = _dataset;
    if (ds is! DataSet) return;
    for (final e in cls.getSafeListFor(classDomainsKey)) {
      if (e.level > level || !_passAll(e.prereqs, ds)) continue;
      final d = _domainNamed(ds, e.key);
      if (d == null || !_domainOwnPresPass(d, ds)) continue;
      addDomainKey(d.getKeyName(), sourceClass: cls.getKeyName(), sourceLevel: getClassLevel(cls));
    }
  }

  /// Java DomainApplication.removeDomainsForLevel (PCClass.subLevel): a
  /// class-line DOMAIN whose PREs no longer pass, and a level DOMAIN on the
  /// removed level or whose PREs no longer pass, take their domain away.
  void _removeClassDomainsForLevel(PCClass cls, int removedLevel) {
    final ds = _dataset;
    if (ds is! DataSet) return;
    for (final e in cls.getSafeListFor(classDomainsKey)) {
      if (e.level > removedLevel) continue;
      final drop = e.level == removedLevel && e.level > 0 || !_passAll(e.prereqs, ds);
      if (!drop) continue;
      final d = _domainNamed(ds, e.key);
      final k = d?.getKeyName() ?? e.key;
      final has = getSelectedDomainKeys().where((x) => x.toUpperCase() == k.toUpperCase()).firstOrNull;
      if (has != null) removeDomainKey(has);
    }
  }

  List<String> getSelectedDomainKeys() {
    final list = _data['selectedDomains'];
    return list is List ? list.cast<String>() : [];
  }

  /// [sourceClass] / [sourceLevel]: FP-146, a class DOMAIN grant's source
  /// (Java ClassSource(cl, level)); else the default domain source.
  void addDomainKey(String key, {String? sourceClass, int? sourceLevel}) {
    final list = (_data['selectedDomains'] ??= <String>[]) as List;
    if (!list.contains(key)) {
      list.add(key);
      if (sourceClass != null) {
        ((_data['domainSources'] ??= <String, dynamic>{}) as Map)[key] = sourceClass;
        ((_data['domainLineRest'] ??= <String, dynamic>{}) as Map)[key] =
            'SOURCE:[TYPE:PCClass|NAME:$sourceClass|LEVEL:${sourceLevel ?? 1}]';
      } else {
        // FP-89 review R1: the domain's source is the default domain source
        // (Java CharacterFacadeImpl.addDomain: when there is none, the last
        // class level added), saved as Java's PCGVer2Creator writes it.
        final levels = (_data['classLevels'] as List?) ?? const [];
        if (_data['defaultDomainSource'] == null && levels.isNotEmpty && levels.last is Map) {
          final k = ((levels.last as Map)['classKey'] ?? '').toString();
          _data['defaultDomainSource'] = {
            'class': k,
            'level': levels.where((l) => l is Map && l['classKey'] == k).length,
          };
        }
        final src = _data['defaultDomainSource'];
        if (src is Map) {
          ((_data['domainSources'] ??= <String, dynamic>{}) as Map)[key] = src['class'];
          final rest = (_data['domainLineRest'] ??= <String, dynamic>{}) as Map;
          rest[key] ??= 'SOURCE:[TYPE:PCClass|NAME:${src['class']}|LEVEL:${src['level']}]';
        }
      } // FP-146 review F1: only a chosen domain takes the default source.
      _grantDomainBenefits(key);
      _rebuild();
      notifyListeners();
    }
  }

  /// FP-89: the class [domainKey] is from (Java getDomainSource): the
  /// class its PCG SOURCE names, or, for a domain chosen here, the default
  /// domain source (review R1); else, for a file with no SOURCE, the
  /// character's first divine class. Null when there is none.
  PCClass? domainSourceClass(String domainKey) {
    final ds = _dataset;
    if (ds is! DataSet) return null;
    final named = (_data['domainSources'] as Map?)?[domainKey];
    final keys = <String>[
      for (final l in (_data['classLevels'] as List?) ?? const [])
        if (l is Map && l['classKey'] is String) l['classKey'] as String,
    ];
    final mine = [
      for (final k in {...keys})
        if (ds.classes.where((c) => c.getKeyName() == k).firstOrNull case final PCClass c) c,
    ];
    if (named is String) {
      // Java writes the key, in upper case (NAME:CLERIC).
      final n = named.toUpperCase();
      for (final c in mine) {
        if (c.getKeyName().toUpperCase() == n || c.getDisplayName().toUpperCase() == n) return c;
      }
      return null;
    }
    return mine.where((c) => c.getSpellType().trim().toUpperCase() == 'DIVINE').firstOrNull;
  }

  /// FP-89: Java's SpellSupportForPCClass.getBonusCastForLevelString: when
  /// the class has slots at [level] (limited by the stat), "+1" for a
  /// divine class at level 1 or more with a domain from it. ("+n" for a
  /// specialty is not done yet.) Empty otherwise.
  String getBonusCastString(String classKey, int level) {
    final slots = getSpellsPerDay(classKey);
    if (level < 0 || level >= slots.length || slots[level] <= 0) return '';
    final ds = _dataset;
    if (ds is! DataSet) return '';
    final cls = ds.classes.where((c) => c.getKeyName() == classKey || c.getDisplayName() == classKey).firstOrNull;
    if (cls == null) return '';
    // A class with a specialty: "+" and the specialty slots (Java: even 0).
    if (getSpecialtyOf(cls) != null) return '+${_specialtyKnownForLevel(cls, level)}';
    if (level == 0 || cls.getSpellType().trim().toUpperCase() != 'DIVINE') return '';
    for (final d in getSelectedDomainKeys()) {
      if (domainSourceClass(d)?.getKeyName() == cls.getKeyName()) return '+1';
    }
    return '';
  }

  /// FP-89: the specialty the character took in [cls] (Java's
  /// AssociationKey.SPECIALTY): the PCG's `SPECIALTIES:[SPECIALTY:x]`, or
  /// the chosen subclass's CHOICE (SubClassApplication: CHOICE:SCHOOL|x
  /// gives x). Null when none.
  String? getSpecialtyOf(PCClass cls) {
    final saved = (_data['classSpecialty'] as Map?)?[cls.getKeyName()];
    if (saved is String && saved.isNotEmpty) return saved;
    final sub = getSubClassOf(cls);
    if (sub == null) return null;
    for (final c in sub.getSafeListFor(ListKey.getConstant<String>('CHOICE_LIST'))) {
      final bar = c.indexOf('|');
      final v = bar >= 0 ? c.substring(bar + 1) : c;
      if (v.trim().isNotEmpty) return v.trim();
    }
    return null;
  }

  /// Java's SpellSupportForPCClass.getSpecialtyKnownForLevel, for the
  /// class's subclass when it has one (Java asks the subclass): the
  /// BONUS:SPECIALTYSPELLKNOWN bonuses (CLASS.x;LEVEL.n and TYPE.x;LEVEL.n)
  /// plus the subclass's KNOWNSPELLSFROMSPECIALTY. FP-143 part 4: plus the
  /// class's SPECIALTYKNOWN row at its spell table level (none above the
  /// MAXLEVELSTAT of its spell stat, as Java). The domain spell count is not
  /// done.
  int _specialtyKnownForLevel(PCClass cls, int level) {
    final target = getSubClassOf(cls) ?? cls;
    final key = target.getKeyName().toUpperCase();
    var type = target.getSpellType().trim().toUpperCase();
    if (type == 'NONE') type = '';
    var total = 0;
    for (final t in _bonusAcc.targetsOf('SPECIALTYSPELLKNOWN')) {
      final n = t.replaceAll('=', '.').toUpperCase();
      if (n == 'CLASS.$key;LEVEL.$level' || (type.isNotEmpty && n == 'TYPE.$type;LEVEL.$level')) {
        total += _bonusAcc.totalInt('SPECIALTYSPELLKNOWN', t);
      }
    }
    final stat = _spellStatOf(cls);
    final maxLevelStat = stat == null ? null : _variableOrNull('MAXLEVELSTAT=${stat.getKeyName()}');
    if (maxLevelStat != null && level > maxLevelStat) return total;
    final row = cls.specialtyKnownFor(spellTableLevel(cls));
    if (row != null && row.length > level) {
      final f = row[level];
      total += int.tryParse(f) ??
          (() {
            try {
              return FormulaEvaluator.evaluate(f, _buildFormulaCtx()).toInt();
            } catch (_) {
              return 0;
            }
          })();
    }
    return total + target.getSafeInt(IntegerKey.knownSpellsFromSpecialty);
  }

  /// FP-89: Java's SPELLLISTCAST: the spells per day at [level] (0 when the
  /// class has none there) followed by [getBonusCastString], e.g. "3+1".
  String getCastString(String classKey, int level) {
    final slots = getSpellsPerDay(classKey, limitByStat: false);
    final n = level >= 0 && level < slots.length && slots[level] > 0 ? slots[level] : 0;
    return '$n${getBonusCastString(classKey, level)}';
  }

  // ---- FP-89: spells a class knows from its whole list ---------------------

  List<Map<String, dynamic>>? _autoKnownCache;

  /// FP-89 5c: [objectSpellEntries] by list, until the next bonus rebuild.
  final Map<String, List<({String owner, int level, String spell})>> _objectSpellCache = {};

  /// FP-89 5c: the `Class|level|Spell` entries of [listKey]
  /// (SPELLLEVEL_CLASS, SPELLKNOWN_CLASS) on the objects the character has:
  /// race, templates, deity, domains, classes, chosen and granted abilities
  /// (Java's SPELLLEVEL and SPELLKNOWN apply while the character has them).
  List<({String owner, int level, String spell})> objectSpellEntries(String listKey) {
    final cached = _objectSpellCache[listKey];
    if (cached != null) return cached;
    final out = <({String owner, int level, String spell})>[];
    final ds = _dataset;
    if (ds is DataSet) {
      final seen = <Object>{};
      // FP-165b: and each class's level objects up to the character's level
      // in it (Java: the PCClassLevels 1..n; a level line's SPELLLEVEL counts
      // from that level on). A class line's tokens are on the class itself.
      final levels = [
        // FP-170a (trap M2): the swapped levels' objects, as Java.
        for (final e in _saClassLevels(ds).entries) ...classLevelsUpTo(e.key, e.value),
      ];
      for (final o in [..._grantRoots(ds), ...getShownGrantedAbilities(), ...levels]) {
        if (o is! CDOMObject || !seen.add(o)) continue;
        for (final s in o.getSafeListFor(ListKey.getConstant<String>(listKey))) {
          // FP-165: an entry whose PREs fail is not on the list (Java
          // ConditionallyAvailableSpellFacet.getQualifiedSet).
          final e = SpellLevelEntry.parse(s);
          if (e != null && e.qualifies(spellEntryQualifies)) {
            out.add((owner: e.owner, level: e.level, spell: e.spell));
          }
        }
      }
    }
    return _objectSpellCache[listKey] = out;
  }

  /// FP-89 5c: the level of [spell] on [cls]'s list: its CLASSES token, or a
  /// SPELLLEVEL:CLASS on an object the character has. FP-169: or a
  /// SPELLKNOWN:CLASS, which Java also puts on the class's spell list
  /// (SpellknownLst adds to the ClassSpellList with SPELL_LEVEL and KNOWN;
  /// AvailableSpellInputFacet.processList ignores KNOWN).
  int? classSpellLevel(Spell spell, PCClass cls) {
    final own = spellLevelForClass(spell, cls.getKeyName(), cls.getDisplayName(), spellEntryQualifies);
    if (own != null) return own;
    final ck = cls.getKeyName().toUpperCase(), cn = cls.getDisplayName().toUpperCase();
    final sk = spell.getKeyName().toUpperCase(), sn = spell.getDisplayName().toUpperCase();
    for (final e in [...objectSpellEntries('SPELLLEVEL_CLASS'), ...objectSpellEntries('SPELLKNOWN_CLASS')]) {
      final o = e.owner.toUpperCase(), sp = e.spell.toUpperCase();
      if ((o == ck || o == cn) && (sp == sk || sp == sn)) return e.level;
    }
    return null;
  }

  /// FP-169: every level [spell] has on [cls]'s list (Java
  /// PlayerCharacter.getSpellLevelInfo: one per entry of the list), sorted:
  /// its CLASSES level, then the SPELLLEVEL:CLASS and SPELLKNOWN:CLASS ones.
  List<int> classSpellLevels(Spell spell, PCClass cls) {
    final out = <int>{};
    final own = spellLevelForClass(spell, cls.getKeyName(), cls.getDisplayName(), spellEntryQualifies);
    if (own != null) out.add(own);
    final ck = cls.getKeyName().toUpperCase(), cn = cls.getDisplayName().toUpperCase();
    final sk = spell.getKeyName().toUpperCase(), sn = spell.getDisplayName().toUpperCase();
    for (final e in [...objectSpellEntries('SPELLLEVEL_CLASS'), ...objectSpellEntries('SPELLKNOWN_CLASS')]) {
      final o = e.owner.toUpperCase(), sp = e.spell.toUpperCase();
      if ((o == ck || o == cn) && (sp == sk || sp == sn)) out.add(e.level);
    }
    return out.toList()..sort();
  }

  /// FP-89: the spells Java adds as known for each class with KNOWNSPELLS
  /// (PlayerCharacter.calculateKnownSpellsForClassLevel, run after a load
  /// and at each level): every spell on the class's list at a level up to
  /// the highest it can cast, when that level has slots, the spell is not
  /// prohibited (PROHIBITSPELL) and a KNOWNSPELLS filter matches; then the
  /// spells of each domain from that class (DomainApplication
  /// .addSpellsToClassForLevels), up to the same level. A Cleric knows its
  /// whole list; a Wizard (KNOWNSPELLS:LEVEL=0) its cantrips. Worked out,
  /// not stored: the PCG is not changed. Spell CLASSES entries with a PRE
  /// are not on the lists yet (spellLevelForClass).
  List<Map<String, dynamic>> autoKnownSpells() {
    final cached = _autoKnownCache;
    if (cached != null) return cached;
    final out = <Map<String, dynamic>>[];
    final ds = _dataset;
    if (ds is DataSet) {
      final seen = <String>{};
      for (final l in (_data['classLevels'] as List?) ?? const []) {
        if (l is! Map || l['classKey'] is! String || !seen.add(l['classKey'] as String)) continue;
        final cls = ds.classes.where((c) => c.getKeyName() == l['classKey']).firstOrNull;
        if (cls == null) continue;
        final filters = cls.getSafeListFor(ListKey.getConstant<String>('KNOWN_SPELL_FILTERS'));
        final slots = getSpellsPerDay(cls.getKeyName());
        var maxLevel = -1;
        for (var i = 0; i < slots.length; i++) {
          if (slots[i] > 0) maxLevel = i;
        }
        // 5c: Java DomainApplication.applyDomain (on every load and when a
        // domain is added) gives the source class its domains' spells up to
        // the level before the first one it can't cast, KNOWNSPELLS or not
        // (35e_Bob: MonKee knows Bar Ball's Fireball).
        var domainMax = -1;
        while (domainMax + 1 < slots.length && slots[domainMax + 1] > 0) {
          domainMax++;
        }
        if (filters.isNotEmpty && maxLevel > domainMax) domainMax = maxLevel;
        if (domainMax < 0) continue;
        final have = <String>{};
        // A domain spell is its own entry (Java: a CharacterSpell owned by
        // the domain), so a spell on both lists is known twice, as in
        // Java's sheets (3e_CleElf: Sanctuary, Protection from Chaos).
        void add(Spell s, int level, [String? domain]) {
          if (!have.add('${s.getKeyName().toLowerCase()}|$level|${domain ?? ''}')) return;
          out.add({
            'name': s.getDisplayName(), 'key': s.getKeyName(), 'class': cls.getKeyName(),
            'level': level, 'auto': true, 'domain': ?domain,
          });
        }
        final prohibited = _spellProhibition(cls, ds);
        for (final s in filters.isEmpty ? const <Spell>[] : ds.spells) {
          final level = classSpellLevel(s, cls);
          if (level == null || level > maxLevel || slots[level] <= 0) continue;
          if (prohibited(s) && !_isSpecialtySpell(cls, s)) continue;
          if (filters.any((f) => _knownFilterMatches(f, s, level))) add(s, level);
        }
        // FP-89 5c: SPELLKNOWN:CLASS on an object the character has: known
        // at that level (Java addBonusKnownSpellsToList; 35e_Alice).
        final ck = cls.getKeyName().toUpperCase(), cn = cls.getDisplayName().toUpperCase();
        for (final e in objectSpellEntries('SPELLKNOWN_CLASS')) {
          final o = e.owner.toUpperCase();
          if (o != ck && o != cn) continue;
          final sp = e.spell.toUpperCase();
          final s = ds.spells
              .where((x) => x.getKeyName().toUpperCase() == sp || x.getDisplayName().toUpperCase() == sp)
              .firstOrNull;
          if (s != null) add(s, e.level);
        }
        for (final d in getSelectedDomainKeys()) {
          if (domainSourceClass(d)?.getKeyName() != cls.getKeyName()) continue;
          for (final s in ds.spells) {
            final level = domainSpellLevel(s, d);
            if (level != null && level <= domainMax) add(s, level, d);
          }
        }
      }
    }
    return _autoKnownCache = out;
  }

  /// FP-89: whether the character meets the PRE of a spell's CLASSES or
  /// DOMAINS entry (`Cleric=5[PREDEITY:1,Cadic]`), judged in the grant
  /// context. A PRE the port cannot judge passes, as elsewhere.
  bool spellEntryQualifies(String prereq) {
    final ds = _dataset;
    if (ds is! DataSet) return false;
    final pre = ParsedPrereq.parse(prereq);
    return pre == null || pre.evaluate(_grantPrereqCtx(ds));
  }

  /// FP-89: the known spells: the character's own (its PCG `BOOK:Known
  /// Spells` lines and those added here), then [autoKnownSpells] not among
  /// them (same class, spell and level).
  List<Map<String, dynamic>> getKnownSpellEntries() {
    final own = [
      for (final s in (_data['knownSpells'] as List?) ?? const [])
        if (s is Map) Map<String, dynamic>.from(s),
    ];
    String id(Map s) => '${(s['class'] ?? '').toString().toLowerCase()}|'
        '${(s['name'] ?? '').toString().toLowerCase()}|${(s['level'] as num?)?.toInt() ?? 0}'
        '|${(s['domain'] ?? '').toString().toLowerCase()}';
    final ownIds = {for (final s in own) id(s)};
    final ds = _dataset;
    String classKeyOf(String c) => ds is DataSet
        ? ds.classes.where((k) => k.getKeyName() == c || k.getDisplayName() == c).firstOrNull?.getKeyName() ?? c
        : c;
    final ownByKey = {
      for (final s in own) '${classKeyOf((s['class'] ?? '').toString()).toLowerCase()}|'
          '${(s['name'] ?? '').toString().toLowerCase()}|${(s['level'] as num?)?.toInt() ?? 0}'
          '|${(s['domain'] ?? '').toString().toLowerCase()}',
    };
    return [
      ...own,
      for (final a in autoKnownSpells())
        if (!ownIds.contains(id(a)) && !ownByKey.contains(id(a))) a,
    ];
  }

  /// Java's KnownSpellIdentifier.matchesFilter for one KNOWNSPELLS part:
  /// `LEVEL=n` and a spell reference (a key, `TYPE=x`, ALL), each optional.
  static bool _knownFilterMatches(String filter, Spell s, int level) {
    for (final part in filter.split(',')) {
      final p = part.trim();
      if (p.isEmpty) continue;
      if (p.toUpperCase().startsWith('LEVEL=')) {
        if (int.tryParse(p.substring(6)) != level) return false;
      } else if (p.toUpperCase() == 'ALL') {
        continue;
      } else if (p.toUpperCase().startsWith('TYPE=')) {
        final types = {for (final t in s.getType().split('.')) if (t.isNotEmpty) t.toUpperCase()};
        if (!p.substring(5).split('.').every((t) => types.contains(t.toUpperCase()))) return false;
      } else if (s.getKeyName().toUpperCase() != p.toUpperCase()) {
        return false;
      }
    }
    return true;
  }

  /// FP-89: Java's SpellCountCalc.isProhibited for [cls]'s PROHIBITSPELL
  /// entries (SpellProhibitor): a spell is prohibited when an entry whose
  /// PREs pass names all of its values among the spell's (ALIGNMENT and
  /// DESCRIPTOR: its descriptors; SCHOOL; SUBSCHOOL; SPELL: its key). The
  /// game modes' PROHIBITSPELLS rule is on by default. PREALIGN and
  /// PREDEITYALIGN are judged here on the character's and its deity's
  /// alignment; other PREs as the grant context does. FP-89 part 2: the
  /// specialist's chosen prohibited schools (the PCG's PROHIBITED) count
  /// too, each as a SCHOOL and a SUBSCHOOL rule, as Java's PCGVer2Parser.
  bool Function(Spell) _spellProhibition(PCClass cls, DataSet ds) {
    final align = getAlignmentKey().toUpperCase();
    final deityKey = _str('deityKey');
    final deity = deityKey.isEmpty
        ? null
        : ds.deities.where((d) => d.getKeyName() == deityKey).firstOrNull;
    final deityAlign = deity == null
        ? ''
        : (deity.getSafeListFor(ListKey.getConstant<String>('ALIGN_ALLOWED')).firstOrNull ?? '').toUpperCase();
    final ctx = _grantPrereqCtx(ds);
    final rules = <({String type, List<String> values})>[];
    for (final raw in cls.getSafeListFor(ListKey.getConstant<String>('PROHIBIT_SPELLS'))) {
      final parts = raw.split('|');
      final dot = parts.first.indexOf('.');
      if (dot <= 0) continue;
      var applies = true;
      for (final pre in parts.skip(1)) {
        final up = pre.toUpperCase();
        if (up.startsWith('PREALIGN:')) {
          applies = pre.substring(9).split(',').any((a) => a.trim().toUpperCase() == align);
        } else if (up.startsWith('PREDEITYALIGN:')) {
          applies = deityAlign.isNotEmpty &&
              pre.substring(14).split(',').any((a) => a.trim().toUpperCase() == deityAlign);
        } else {
          applies = ParsedPrereq.parse(pre)?.evaluate(ctx) ?? true;
        }
        if (!applies) break;
      }
      if (!applies) continue;
      final type = parts.first.substring(0, dot).toUpperCase();
      final values = [
        for (final v in parts.first.substring(dot + 1).split(type == 'SPELL' ? ',' : RegExp(r'[.,]')))
          if (v.trim().isNotEmpty) v.trim().toUpperCase(),
      ];
      if (values.isNotEmpty) rules.add((type: type, values: values));
    }
    for (final school in prohibitedSchoolsOf(cls)) {
      rules
        ..add((type: 'SCHOOL', values: [school.toUpperCase()]))
        ..add((type: 'SUBSCHOOL', values: [school.toUpperCase()]));
    }
    if (rules.isEmpty) return (_) => false;
    List<String> split(String? v) => [
          for (final x in (v ?? '').split(RegExp(r'[|,]')))
            if (x.trim().isNotEmpty) x.trim().toUpperCase(),
        ];
    return (s) {
      for (final r in rules) {
        final have = switch (r.type) {
          'ALIGNMENT' || 'DESCRIPTOR' => split(s.getString(StringKey.dataFormat)),
          'SCHOOL' => split(s.getString(StringKey.genre)),
          'SUBSCHOOL' => split(s.getString(StringKey.setting)),
          'SPELL' => [s.getKeyName().toUpperCase()],
          _ => const <String>[],
        };
        final needed = r.type == 'SPELL' ? 1 : r.values.length;
        if (r.values.where(have.contains).length >= needed) return true;
      }
      return false;
    };
  }

  /// FP-89 part 2: [cls]'s chosen prohibited schools (the PCG's
  /// CLASS PROHIBITED, None left out).
  List<String> prohibitedSchoolsOf(PCClass cls) {
    final m = _data['classProhibited'] as Map? ?? const {};
    final raw = (m[cls.getKeyName()] ?? m[cls.getDisplayName()] ?? '').toString();
    return [
      for (final v in raw.split(','))
        if (v.trim().isNotEmpty && v.trim().toUpperCase() != 'NONE') v.trim(),
    ];
  }

  /// Java SpellCountCalc.isSpecialtySpell: the class's specialty is among
  /// the spell's schools, subschools or descriptors. Such a spell is kept
  /// even when prohibited (SpellSupportForPCClass.isAutoKnownSpell).
  bool _isSpecialtySpell(PCClass cls, Spell s) {
    final spec = getSpecialtyOf(cls);
    if (spec == null || spec.isEmpty) return false;
    final up = spec.toUpperCase();
    bool has(StringKey k) =>
        (s.getString(k) ?? '').split(RegExp(r'[|,]')).any((x) => x.trim().toUpperCase() == up);
    return has(StringKey.genre) || has(StringKey.setting) || has(StringKey.dataFormat);
  }

  void removeDomainKey(String key) {
    final list = _data['selectedDomains'];
    if (list is List && list.remove(key)) {
      (_data['domainLineRest'] as Map?)?.remove(key);
      (_data['domainSources'] as Map?)?.remove(key);
      _revokeDomainBenefits(key);
      _rebuild();
      notifyListeners();
    }
  }

  /// Auto-grant abilities and domain spells when a domain is selected.
  void _grantDomainBenefits(String domainKey) {
    try {
      final dataset = _dataset;
      if (dataset == null) return;
      final domains = (dataset as dynamic).domains as List? ?? [];
      for (final d in domains) {
        if ((d as dynamic).getKeyName() != domainKey) continue;

        // Grant ABILITY:<category>|AUTOMATIC|<key> entries from the domain,
        // each into its own category (FP-46; before, all into Special Ability).
        final autoAbilities = (d as Domain).getAutoGrantedAbilityRefs();
        if (autoAbilities.isNotEmpty) {
          final selectedAbilities =
              (_data['selectedAbilities'] ??= <String, dynamic>{}) as Map;
          for (final ref in autoAbilities) {
            // The port saved domain grants under Special Ability before
            // FP-46; one in another category moves there (this runs again on
            // every load). Only when no Special Ability has that key: a real
            // one (e.g. from a Java file) stays.
            if (ref.category != 'Special Ability' &&
                dataset is DataSet &&
                dataset.findAbility('Special Ability', ref.key) == null) {
              (selectedAbilities['Special Ability'] as List?)?.remove(ref.key);
            }
            // A key still holding %LIST needs the domain's CHOOSE (e.g. War:
            // "Weapon Focus(%LIST)" for the deity's weapon), which the port
            // does not make. Java grants the resolved key; granting the raw
            // one would add an ability that exists nowhere, so it is skipped.
            if (ref.key.contains('%LIST')) continue;
            final catList = (selectedAbilities[ref.category] ??= <String>[]) as List;
            if (!catList.contains(ref.key)) catList.add(ref.key);
          }
        }

        // Store domain spells in domainSpells map: domainKey → {level: spellName}
        // FP-165: the entries whose PREs pass now.
        final spellMap = (d as dynamic).getDomainSpellMap(spellEntryQualifies)
            as Map<int, String>? ?? {};
        if (spellMap.isNotEmpty) {
          final domainSpells =
              (_data['domainSpells'] ??= <String, dynamic>{}) as Map;
          domainSpells[domainKey] = {
            for (final e in spellMap.entries) '${e.key}': e.value,
          };
        }
        break;
      }
    } catch (_) {}
  }

  /// Remove auto-granted abilities when a domain is removed.
  void _revokeDomainBenefits(String domainKey) {
    try {
      final dataset = _dataset;
      if (dataset == null) return;
      final domains = (dataset as dynamic).domains as List? ?? [];
      for (final d in domains) {
        if ((d as dynamic).getKeyName() != domainKey) continue;

        final autoAbilities = (d as Domain).getAutoGrantedAbilityRefs();
        if (autoAbilities.isNotEmpty) {
          final selectedAbilities = _data['selectedAbilities'] as Map? ?? {};
          for (final ref in autoAbilities) {
            // Files saved before FP-46 hold domain grants under Special Ability.
            (selectedAbilities[ref.category] as List?)?.remove(ref.key);
            (selectedAbilities['Special Ability'] as List?)?.remove(ref.key);
          }
        }

        // Remove domain spells
        (_data['domainSpells'] as Map?)?.remove(domainKey);
        break;
      }
    } catch (_) {}
  }

  /// All domain spells for selected domains: list of {domain, level, spell}.
  List<Map<String, dynamic>> getDomainSpells() {
    final result = <Map<String, dynamic>>[];
    final domainSpells = _data['domainSpells'] as Map? ?? {};
    for (final entry in domainSpells.entries) {
      final domainKey = entry.key as String;
      final spells = entry.value as Map? ?? {};
      for (final se in spells.entries) {
        final level = int.tryParse(se.key.toString()) ?? 0;
        result.add({
          'domain': domainKey,
          'level': level,
          'spell': se.value as String? ?? '',
        });
      }
    }
    result.sort((a, b) => (a['level'] as int).compareTo(b['level'] as int));
    return result;
  }

  // ---- Template keys -------------------------------------------------------

  List<String> getAppliedTemplateKeys() {
    final list = _data['appliedTemplates'];
    return list is List ? list.cast<String>() : [];
  }

  void applyTemplateKey(String key) {
    final list = (_data['appliedTemplates'] ??= <String>[]) as List;
    if (!list.contains(key)) { list.add(key); _rebuild(); notifyListeners(); }
  }

  void removeTemplateKey(String key) {
    final list = _data['appliedTemplates'];
    if (list is List && list.remove(key)) { _rebuild(); notifyListeners(); }
  }

  // ---- DR / SR ------------------------------------------------------------

  List<String> getDRList() {
    try {
      final raceObj = _raceRef.get();
      if (raceObj == null) return const [];
      final list = (raceObj as dynamic)
          .getSafeListFor(ListKey.getConstant<String>('DR_LIST')) as List?;
      return list?.cast<String>() ?? const [];
    } catch (_) { return const []; }
  }

  int getSR() {
    final fromAcc = _bonusAcc.totalInt('SAVE', 'SR');
    if (fromAcc > 0) return fromAcc;
    try {
      final raceObj = _raceRef.get();
      if (raceObj == null) return 0;
      final srStr = (raceObj as dynamic)
          .getSafeObject(CDOMObjectKey.getConstant<String>('SR_FORMULA')) as String?;
      return int.tryParse(srStr ?? '') ?? 0;
    } catch (_) { return 0; }
  }

  // ---- Race traits --------------------------------------------------------

  /// The character's size letter (FP-90), as Java's SizeFacet: the race's
  /// SIZE, the last applied template's SIZE, BONUS:SIZEMOD|NUMBER and the
  /// race's hit dice advancement. Before, the race's SIZE only. The name is
  /// kept for its callers (sheet, export SIZE, AC, attacks, CMB).
  String getRaceSize() => _sizeNow ?? _raceSizeLetter();

  /// The race's own SIZE as stored (FP-64), 'M' if none.
  String _raceSizeLetter() {
    final s = _str('raceSize');
    return s.isEmpty ? 'M' : s;
  }

  /// FP-90: the sizes the last bonus passes used: Java's racialSizeInt
  /// (race and templates; PREBASESIZE) and the current size (PRESIZE, AC,
  /// attacks). Null until the first rebuild.
  String? _sizeBase;
  String? _sizeNow;

  /// The size letters by Java's SIZEORDER (3.5e and Pathfinder sizeAdjustment.lst).
  static const sizeLetters = ['F', 'D', 'T', 'S', 'M', 'L', 'H', 'G', 'C'];

  /// FP-116: Java's getNonProficiencyPenalty: the game mode's
  /// WEAPONNONPROFPENALTY (-4).
  int nonProficiencyPenalty() {
    try {
      return SystemCollections.getGameModeNamed(getGameMode())?.nonProfPenalty ?? -4;
    } catch (_) {
      return -4;
    }
  }

  /// FP-116: the game mode's WEAPONCATEGORY names (Simple, Martial ...).
  List<String> weaponCategoryNames() {
    try {
      return SystemCollections.getGameModeNamed(getGameMode())?.getWeaponCategoryNames() ?? const [];
    } catch (_) {
      return const [];
    }
  }

  /// FP-87: Java's Globals.adjustDamage: [dice] moved [sizeDiff] sizes up
  /// (or down) the game mode's BASEDICE steps ("1d3" one up is "1d4"); a
  /// roll the table does not list goes by its "`1d<sides>`" line, its dice
  /// multiplied ("2d4"... as "1d4" times 2). Past the last step, the last.
  /// Unchanged when no line fits or [sizeDiff] is 0.
  String adjustDamage(String dice, int sizeDiff) {
    if (dice.isEmpty || sizeDiff == 0) return dice;
    final table = <String, ({List<String> up, List<String> down})>{};
    try {
      for (final raw in SystemCollections.getGameModeNamed(getGameMode())?.getBaseDice() ?? const <String>[]) {
        String? key;
        var up = const <String>[], down = const <String>[];
        for (final f in raw.split('\t')) {
          final t = f.trim();
          if (t.startsWith('BASEDICE:')) key = t.substring(9).trim();
          if (t.startsWith('UP:')) up = t.substring(3).split(',').map((e) => e.trim()).toList();
          if (t.startsWith('DOWN:')) down = t.substring(5).split(',').map((e) => e.trim()).toList();
        }
        if (key != null) table[key] = (up: up, down: down);
      }
    } catch (_) {}
    var mult = 1;
    var bd = table[dice];
    if (bd == null) {
      final m = RegExp(r'^(\d+)d(\d+)$').firstMatch(dice.trim());
      if (m == null) return dice;
      bd = table['1d${m.group(2)}'];
      if (bd == null) return dice;
      mult = int.parse(m.group(1)!);
    }
    final steps = sizeDiff > 0 ? bd.up : bd.down;
    if (steps.isEmpty) return dice;
    final d = sizeDiff.abs();
    var bi = steps[d < steps.length ? d - 1 : steps.length - 1];
    if (mult > 1) {
      final m = RegExp(r'^(\d+)d(\d+)$').firstMatch(bi);
      if (m != null) bi = '${int.parse(m.group(1)!) * mult}d${m.group(2)}';
    }
    return bi;
  }

  /// Java getBestUDamString: [b] when its die has more sides than [a]'s.
  static String _bestUDam(String a, String? b) {
    int sides(String d) => int.tryParse(RegExp(r'd(\d+)').firstMatch(d)?.group(1) ?? '') ?? 0;
    if (b == null || b.length < 2) return a;
    return sides(b) > sides(a) ? b : a;
  }

  /// An object's UDAM list (the loader keeps it as its DAMAGE string), the
  /// entry for size [sizeIdx] (one entry: that one), or null.
  static String? _udamAt(Object? o, int sizeIdx) {
    if (o is! CDOMObject) return null;
    final raw = o.getString(StringKey.damage);
    if (raw == null || raw.trim().isEmpty) return null;
    final l = raw.split(',').map((e) => e.trim()).toList();
    if (l.length == 1) return l.first;
    return sizeIdx >= 0 && sizeIdx < l.length ? l[sizeIdx] : null;
  }

  /// FP-87: Java's UnarmedDamageDisplay.getUnarmedDamageString(pc, false,
  /// [adjustForPCSize]): the best (most sides) of 1d2; each class's UDAM at
  /// its level (Java getUdamForLevel: the level plus `BONUS:UDAM|CLASS.<key>`;
  /// the last level line with a UDAM, else the class line's, else 1d3 moved
  /// to the size); the race's and the templates' UDAM; and the race's 1d3
  /// moved to its size. A UDAM list is by size (Fine first).
  String unarmedDamageDice({required bool adjustForPCSize}) {
    final sizeInt = sizeLetters.indexOf(getRaceSize().toUpperCase());
    final racialInt = sizeLetters.indexOf(_raceBaseSize().toUpperCase());
    final pcSize = adjustForPCSize ? sizeInt : racialInt;
    const medium = 4;
    var best = '1d2';
    final ds = _dataset;
    if (ds is DataSet) {
      final counts = <String, int>{};
      for (final l in _data['classLevels'] as List? ?? const []) {
        if (l is Map) counts[l['classKey'] as String? ?? ''] = (counts[l['classKey'] as String? ?? ''] ?? 0) + 1;
      }
      for (final c in ds.classes) {
        final n = counts[c.getKeyName()] ?? 0;
        if (n == 0) continue;
        final lvl = n + _bonusAcc.totalInt('UDAM', 'CLASS.${c.getKeyName().toUpperCase()}');
        var dmg = adjustForPCSize ? adjustDamage('1d3', pcSize - medium) : '1d3';
        final levels = [for (final l in classLevelsUpTo(c, lvl)) l].reversed;
        for (final o in [...levels, c]) {
          final u = _udamAt(o, pcSize);
          if (u != null) { dmg = u; break; }
        }
        best = _bestUDam(best, dmg);
      }
      final byKey = {for (final t in ds.templates) t.getKeyName(): t};
      final templates = _walkedTemplates ??
          [for (final k in getAppliedTemplateKeys()) if (byKey[k] case final PCTemplate t) t];
      for (final o in [_raceRef.get(), ...templates]) {
        best = _bestUDam(best, _udamAt(o, pcSize));
      }
    }
    final raceOwn = sizeLetters.indexOf(_raceSizeLetter().toUpperCase());
    return _bestUDam(best, adjustDamage('1d3', raceOwn - medium));
  }

  /// FP-87: the dice of Java's WEAPONH damage (WeaponToken.getMonkUnarmed
  /// on the made-up 1d1 unarmed strike): [unarmedDamageDice], sized for the
  /// character when it is its race's size, then moved by the size less the
  /// race's (or Medium's) plus BONUS:WEAPONPROF=Unarmed Strike|DAMAGESIZE and
  /// COMBAT|DAMAGESIZE.
  String weaponHDamageDice() {
    final sizeInt = sizeLetters.indexOf(getRaceSize().toUpperCase());
    var eqSize = sizeLetters.indexOf(_raceSizeLetter().toUpperCase());
    final applySize = eqSize == sizeInt;
    final u = unarmedDamageDice(adjustForPCSize: applySize);
    final dmg = _bestUDam('1d1', u);
    final iMod = sizeInt + _bonusAcc.totalInt('WEAPONPROF=UNARMED STRIKE', 'DAMAGESIZE') +
        _bonusAcc.totalInt('COMBAT', 'DAMAGESIZE');
    if (!applySize) eqSize = 4;
    return adjustDamage(dmg, iMod - eqSize);
  }

  /// The base and current size letters, as Java SizeFacet.calcRacialSizeInt
  /// and update (pcgen-java 798dca368e). A SIZE value is a size letter or a
  /// formula giving the size order (Pathfinder's `SIZE:DragonSizeTracker`).
  /// Without a race the size is Medium.
  @visibleForTesting
  ({String base, String current}) workOutSize(DataSet dataset) {
    final race = _raceRef.get();
    if (race is! Race) return (base: 'M', current: 'M');
    final vars = <String, double>{
      for (final e in ((_data['charVariables'] as Map?) ?? const {}).entries)
        e.key.toString(): (e.value as num).toDouble(),
    };
    int order(String raw) {
      final s = raw.trim();
      final i = sizeLetters.indexOf(s.toUpperCase());
      if (i >= 0) return i;
      return FormulaEvaluator.evaluate(s, FormulaContext(variables: vars)).truncate();
    }

    final raceSize = race.getSize();
    var size = raceSize.isEmpty ? 4 : order(raceSize);
    // Review F1: every template the character has (Java templateFacet),
    // granted ones too, as the grant walk found them; before the first walk,
    // the applied list. Before, the applied list only, so a race's
    // TEMPLATE:Ogre Large Size made in the app stayed Medium.
    final byKey = {for (final t in dataset.templates) t.getKeyName(): t};
    final templates = _walkedTemplates ??
        [for (final k in getAppliedTemplateKeys()) if (byKey[k] case final PCTemplate t) t];
    for (final t in templates) {
      final s = t.getSafeObject(CDOMObjectKey.getConstant<String>('RACE_SIZE'));
      if (s is String && s.trim().isNotEmpty) size = order(s);
    }
    final last = sizeLetters.length - 1;
    final base = size.clamp(0, last);
    var current = size + _bonusAcc.totalInt('SIZEMOD', 'NUMBER');
    current += sizesToAdvance(race, _monsterLevelCount(dataset));
    return (base: sizeLetters[base], current: sizeLetters[current.clamp(0, last)]);
  }

  /// Java SizeFacet.sizesToAdvance: one step for each HITDICEADVANCEMENT
  /// entry below the last that [monsterLevels] is past.
  @visibleForTesting
  static int sizesToAdvance(Race race, int monsterLevels) {
    final hda = race.getSafeListFor<int>(ListKey.getConstant<int>('HITDICE_ADVANCEMENT'));
    if (hda.isEmpty) return 0;
    final limit = hda.last;
    var steps = 0;
    for (final hd in hda) {
      if (monsterLevels <= hd) break;
      if (hd < limit) steps++;
    }
    return steps;
  }

  /// Levels in Monster-type classes (Java LevelFacet.getMonsterLevelCount).
  int _monsterLevelCount(DataSet dataset) {
    final monster = {for (final c in dataset.classes) if (c.isMonster()) c.getKeyName()};
    var n = 0;
    for (final l in (_data['classLevels'] as List? ?? const [])) {
      if (l is Map && monster.contains(l['classKey'])) n++;
    }
    return n;
  }

  Map<String, int> getRaceSpeeds() {
    final m = _data['raceSpeeds'];
    if (m is Map) return Map<String, int>.from(m);
    return const {'Walk': 30};
  }

  List<String> getRaceBonusLanguages() {
    final l = _data['raceBonusLanguages'];
    if (l is List) return l.cast<String>();
    return const [];
  }

  // ---- Physical appearance ------------------------------------------------

  int getHeight() => (_data['height'] as num?)?.toInt() ?? 0;
  void setHeight(int h) { _data['height'] = h; notifyListeners(); }

  int getWeight() => (_data['weight'] as num?)?.toInt() ?? 0;
  void setWeight(int w) { _data['weight'] = w; notifyListeners(); }

  String getEyeColor() => _str('eyeColor');
  void setEyeColor(String v) => _set('eyeColor', v);

  String getHairColor() => _str('hairColor');
  void setHairColor(String v) => _set('hairColor', v);

  String getSkinColor() => _str('skinColor');
  void setSkinColor(String v) => _set('skinColor', v);

  // ---- Biography ----------------------------------------------------------

  String getBiography() => _str('biography');
  void setBiography(String text) => _set('biography', text);

  String getAppearance() => _str('appearance');
  void setAppearance(String text) => _set('appearance', text);

  String getPersonalityTrait(int n) =>
      _str(n == 1 ? 'personalityTrait1' : 'personalityTrait2');

  // ---- Serialise / deserialise to Map (for save / load) -------------------

  /// Returns the live data map directly so callers can mutate lists in-place.
  Map<String, dynamic> toJson() => _data;

  /// FP-133: the keys a PCG file names, in the data's own case. Java's
  /// PCGVer2Parser looks every one up through the reference context
  /// (`silentlyGetConstructedCDOMObject`, `getManufacturerId(..)`
  /// `.getActiveObject`), whose keys ignore case, and then holds the object:
  /// "CLASS:Monstrous humanoid" is the data's "Monstrous Humanoid" class and
  /// is written back with that key. The port compares many keys as written,
  /// so 35e_JimDop's four Monstrous Humanoid levels gave no BAB. A key the
  /// data does not have is left as it is.
  void canonicalizeKeys(DataSet ds) {
    String cls(String k) => ds.findClass(k)?.getKeyName() ?? k;
    // FP-133 R1 F1: a map keyed by the name as the file wrote it moves its
    // entry with the name (an entry already under the new key wins).
    void move(Object? m, String from, String to) {
      if (from == to || m is! Map || !m.containsKey(from)) return;
      final v = m.remove(from);
      if (!m.containsKey(to)) m[to] = v;
    }
    final levels = _data['classLevels'];
    if (levels is List) {
      for (final l in levels) {
        if (l is! Map) continue;
        final k = l['classKey'] as String? ?? '';
        final c = cls(k);
        if (c == k) continue;
        l['classKey'] = c;
        if ((l['className'] as String? ?? '').toLowerCase() == k.toLowerCase()) l['className'] = c;
      }
    }
    for (final f in ['classSpellPart', 'classSkillPool', 'classSubClass', 'classProhibited', 'classSpecialty',
        'classSpellBase', 'classSpellSlots']) {
      final m = _data[f];
      if (m is! Map || m.isEmpty) continue;
      // In place: the maps are typed (Map<String, String>, <String, int>).
      for (final k in m.keys.toList()) {
        final c = cls(k.toString());
        if (c != k && !m.containsKey(c)) m[c] = m.remove(k);
      }
    }
    for (final f in ['knownSpells', 'preparedSpells', 'bookSpells']) {
      final l = _data[f];
      if (l is! List) continue;
      for (final s in l) {
        if (s is Map && s['class'] is String) s['class'] = cls(s['class'] as String);
      }
    }
    final fav = _data['favoredClass'];
    if (fav is String && fav.isNotEmpty) _data['favoredClass'] = cls(fav);
    String keep(String k, Object? found) {
      try {
        return found == null ? k : (found as dynamic).getKeyName() as String;
      } catch (_) {
        return k;
      }
    }
    for (final (f, find) in <(String, Object? Function(String))>[
      ('raceKey', ds.findRace),
      ('deityKey', ds.findDeity),
      ('alignmentKey', ds.findAlignment),
    ]) {
      final k = _data[f];
      if (k is String && k.isNotEmpty) _data[f] = keep(k, find(k));
    }
    T? byKey<T>(List<T> list, String k) {
      final lower = k.toLowerCase();
      for (final o in list) {
        if (((o as dynamic).getKeyName() as String).toLowerCase() == lower) return o;
      }
      return null;
    }
    // A template may be stored with its choice ("Name|..."): the key part.
    final templates = _data['appliedTemplates'];
    if (templates is List) {
      for (var i = 0; i < templates.length; i++) {
        final t = templates[i];
        if (t is! String) continue;
        final bar = t.indexOf('|');
        final k = bar < 0 ? t : t.substring(0, bar);
        final found = byKey(ds.templates, k.trim());
        if (found != null && found.getKeyName() != k.trim()) {
          final to = found.getKeyName() + (bar < 0 ? '' : t.substring(bar));
          templates[i] = to;
          // The line as read (CHOSENTEMPLATE, APPLIEDTO), with its NAME.
          final lines = _data['templateLines'];
          move(lines, t, to);
          if (lines is Map && lines[to] is String) {
            final line = lines[to] as String;
            final pre = 'NAME:${k.trim()}';
            if (line.startsWith(pre)) lines[to] = 'NAME:${found.getKeyName()}${line.substring(pre.length)}';
          }
        }
      }
    }
    final domains = _data['selectedDomains'];
    if (domains is List) {
      for (var i = 0; i < domains.length; i++) {
        final d = domains[i];
        if (d is! String) continue;
        final to = keep(d, byKey(ds.domains, d));
        domains[i] = to;
        move(_data['domainLineRest'], d, to);
        move(_data['domainSources'], d, to);
      }
    }
    final domainSources = _data['domainSources'];
    if (domainSources is Map) {
      for (final k in domainSources.keys.toList()) {
        final v = domainSources[k];
        if (v is String) domainSources[k] = cls(v);
      }
    }
    String skill(String k) => keep(k, ds.findSkill(k));
    for (final f in ['skillRanks', 'skillOutputOrder', 'skillClassGroups', 'skillClassBought', 'skillAssociations']) {
      final m = _data[f];
      if (m is! Map) continue;
      for (final k in m.keys.toList()) {
        final c = skill(k.toString());
        if (c != k && !m.containsKey(c)) m[c] = m.remove(k);
      }
    }
    final bought = _data['skillClassBought'];
    if (bought is Map) {
      for (final k in bought.keys.toList()) {
        final v = bought[k];
        if (v is String) bought[k] = cls(v);
      }
    }
    final skillList = _data['skillList'];
    if (skillList is List) {
      for (var i = 0; i < skillList.length; i++) {
        final k = skillList[i];
        if (k is String) skillList[i] = skill(k);
      }
    }
    // An ability is stored as "Key" or "Key (choice)" / with its choice
    // after a separator; findSelectedAbility knows the split.
    final selected = _data['selectedAbilities'];
    if (selected is Map) {
      for (final e in selected.entries) {
        final list = e.value;
        if (list is! List) continue;
        for (var i = 0; i < list.length; i++) {
          final stored = list[i];
          if (stored is! String) continue;
          final a = ds.findSelectedAbility(e.key.toString(), stored);
          if (a == null) continue;
          final key = a.getKeyName();
          if (stored.length >= key.length && stored.substring(0, key.length) != key &&
              stored.substring(0, key.length).toLowerCase() == key.toLowerCase()) {
            final to = key + stored.substring(key.length);
            list[i] = to;
            // The nature, saved bonuses, repeats and applied-empty mark are
            // kept by "category|stored"; TYPE and DESC by the key alone.
            final cat = e.key.toString();
            for (final f in ['abilityNatures', 'abilitySaves', 'abilityRepeats', 'abilityPools']) {
              move(_data[f], '$cat|$stored', '$cat|$to');
            }
            final empty = _data['abilityAppliedEmpty'];
            if (empty is List) {
              final j = empty.indexOf('$cat|$stored');
              if (j >= 0) empty[j] = '$cat|$to';
            }
            final oldKey = stored.substring(0, key.length);
            for (final f in ['abilityTypes', 'abilityDescs']) {
              move(_data[f], oldKey, key);
            }
          }
        }
      }
    }
  }

  /// Reconstruct live object references (race, alignment, deity) from
  /// [dataset] after loading a character from disk.
  void restoreFromDataset(dynamic dataset) {
    if (dataset == null) return;
    _keptAvailableDomains = null; // FP-156 D2: Java initForCharacter builds the domain list
    if (dataset is DataSet) canonicalizeKeys(dataset);
    try {
      final raceKey = _data['raceKey'] as String? ?? '';
      if (raceKey.isNotEmpty) {
        final race = (dataset as dynamic).findRace(raceKey);
        if (race != null) {
          _raceRef.set(race);
          // Restore size/speed/language data without re-adding duplicate languages
          // (they're already in _data from the saved PCG file). Size and
          // speed come from the race, as in Java, not from the file: older
          // saves hold the Medium / 30 ft the port gave every race (FP-64).
          try {
            final size = (race as dynamic).getSize() as String? ?? '';
            if (size.isNotEmpty) _data['raceSize'] = size;
            final speeds = (race as dynamic).getMoveSpeeds() as Map<String, int>?;
            if (speeds != null && speeds.isNotEmpty) _data['raceSpeeds'] = speeds;
            _data['raceBonusLanguages'] =
                (race as dynamic).getBonusLanguageChoices() as List<String>? ?? [];
          } catch (_) {}
        }
      }
    } catch (_) {}
    try {
      final alignKey = _data['alignmentKey'] as String? ?? '';
      if (alignKey.isNotEmpty) {
        final align = (dataset as dynamic).findAlignment(alignKey);
        if (align != null) _alignmentRef.set(align);
      }
    } catch (_) {}
    try {
      final deityKey = _data['deityKey'] as String? ?? '';
      if (deityKey.isNotEmpty) {
        final deity = (dataset as dynamic).findDeity(deityKey);
        if (deity != null) _deityRef.set(deity);
      }
    } catch (_) {}

    // Cache dataset and rebuild the bonus accumulator with all loaded data.
    _dataset = dataset;

    // For each gear item find its dataset key and store it as 'dsKey'.
    // We deliberately do NOT replace item['key'] (which is the display-name-
    // derived unique key used in equippedSlots/carriedItems) because two
    // custom items can share the same base type (e.g. "+3 Moonbow" and
    // "Masterwork Longbow" both resolve to "Longbow (Composite)") and
    // replacing would cause collisions. The sheet uses 'dsKey' for dataset
    // lookups and 'key' for all identity/slot references.
    try {
      final allEquip = (dataset as dynamic).equipment as List? ?? [];
      // FP-22: gear is never an EQMOD (an EQMOD "Leather" must not stand in
      // for Leather armour), and an item's own key wins over another's name.
      final byKey = <String, String>{}, byName = <String, String>{};
      for (final e in allEquip) {
        if (e is EqModEquipment) continue;
        final n = (e as dynamic).getDisplayName() as String? ?? '';
        final k = (e as dynamic).getKeyName()     as String? ?? '';
        if (k.isEmpty) continue;
        byKey[k.toLowerCase()] = k;
        if (n.isNotEmpty) byName.putIfAbsent(n.toLowerCase(), () => k);
      }
      String? lookup(String s) => byKey[s] ?? byName[s];
      final gear = _data['gear'] as List? ?? [];
      for (final item in gear) {
        if (item is! Map) continue;
        final name     = (item['name']     as String? ?? '').toLowerCase();
        final baseItem = (item['baseItem'] as String? ?? '').toLowerCase();
        final dsKey = lookup(name) ?? lookup(baseItem);
        if (dsKey != null) item['dsKey'] = dsKey;
      }
    } catch (_) {}

    // Re-grant domain benefits (abilities + spell lists) that were persisted.
    // _grantDomainBenefits is idempotent for already-stored ability keys.
    try {
      final savedDomains = _data['selectedDomains'] as List? ?? [];
      for (final d in savedDomains) {
        if (d is String && d.isNotEmpty) _grantDomainBenefits(d);
      }
    } catch (_) {}

    // Rebuild abilityChoices from stored "Key|Choice" entries so LIST bonuses
    // resolve correctly after loading a saved character.
    _rebuildChoicesMap();

    rebuildBonuses(dataset);
  }

  void _rebuildChoicesMap() {
    final selectedAbilities = _data['selectedAbilities'] as Map? ?? {};
    final choices = (_data['abilityChoices'] ??= <String, String>{}) as Map;
    choices.clear();
    for (final cat in selectedAbilities.values) {
      if (cat is! List) continue;
      for (final stored in cat) {
        final s = stored.toString();
        final pipe = s.indexOf('|');
        if (pipe > 0) {
          choices[s] = s.substring(pipe + 1);
        }
      }
    }
  }

  /// Called after any mutation that could affect bonus totals.
  void _rebuild() {
    if (_dataset != null) rebuildBonuses(_dataset);
  }

  // ---- Equipment changes (FP-22) -----------------------------------------

  Map _equippedMap() => (_data['equippedSlots'] ??= <String, String>{}) as Map;
  List _carriedList() => (_data['carriedItems'] ??= <String>[]) as List;

  /// The data set keys of the equipped items (FP-22). A slot holds the gear
  /// entry's own key, made from its name (e.g. "Shield, Heavy Metal"); the
  /// item in the data set may have another key ("Shield (Heavy/Metal)"),
  /// which restoreFromDataset stores in the entry as 'dsKey'. Comparing the
  /// slot with the data set key directly lost every such item's AC, armour
  /// check penalty, MAXDEX and spell failure.
  Set<String> _equippedDatasetKeys() {
    final slots = _data['equippedSlots'] as Map? ?? const {};
    final gear = _data['gear'] as List? ?? const [];
    final dsKeyOf = <String, String>{};
    for (final g in gear) {
      if (g is! Map) continue;
      final k = g['key'] as String?;
      final ds = g['dsKey'] as String?;
      if (k != null && ds != null && ds.isNotEmpty) dsKeyOf[k] = ds;
    }
    return {
      for (final v in [...slots.values, ...?(_data['equippedOther'] as List?)])
        if (v is String) dsKeyOf[v] ?? v,
    };
  }

  /// The one call every change to what is equipped or carried ends in: the
  /// bonuses are rebuilt (Java recalculates its BonusManager on every
  /// change), so AC, attacks and skills follow at once, then listeners are
  /// told.
  void equipmentChanged() {
    _rebuild();
    notifyListeners();
  }

  /// Equip the item [key] in [slot] (it is no longer only carried).
  void equipItem(String slot, String key) {
    (_data['equippedOther'] as List?)?.remove(key); // FP-75
    _equippedMap()[slot] = key;
    _carriedList().remove(key);
    equipmentChanged();
  }

  /// Empty [slot].
  void unequipSlot(String slot) {
    _equippedMap().remove(slot);
    equipmentChanged();
  }

  /// Take the item [key] out of every slot; with [carry], it is carried.
  void unequipItem(String key, {bool carry = false}) {
    _equippedMap().removeWhere((_, v) => v == key);
    (_data['equippedOther'] as List?)?.remove(key); // FP-75
    if (carry && !_carriedList().contains(key)) _carriedList().add(key);
    equipmentChanged();
  }

  /// Carry the item [key].
  void carryItem(String key) {
    if (!_carriedList().contains(key)) _carriedList().add(key);
    equipmentChanged();
  }

  /// Stop carrying the item [key].
  void uncarryItem(String key) {
    _carriedList().remove(key);
    equipmentChanged();
  }

  /// Remove the gear entry at [index]; an item no longer owned is no longer
  /// equipped or carried either.
  void removeGearAt(int index) {
    final gear = _data['gear'] as List?;
    if (gear == null || index < 0 || index >= gear.length) return;
    final removed = gear.removeAt(index);
    final key = removed is Map ? removed['key'] as String? : null;
    if (key != null && !gear.any((g) => g is Map && g['key'] == key)) {
      _equippedMap().removeWhere((_, v) => v == key);
      _carriedList().remove(key);
    }
    equipmentChanged();
  }

  /// Whether the named variable is defined (DEFINE or BONUS:VAR), whatever
  /// its value; Java PlayerCharacter.hasVariable (FP-9 review).
  bool hasVariable(String name) {
    final vars = _data['charVariables'];
    return vars is Map &&
        (vars.containsKey(name) || vars.containsKey(name.toUpperCase()));
  }

  /// Named variable resolved from DEFINE/BONUS:VAR processing.
  double getVariable(String name) {
    final vars = _data['charVariables'];
    if (vars is Map) {
      return (vars[name] as num?)?.toDouble() ??
             (vars[name.toUpperCase()] as num?)?.toDouble() ?? 0.0;
    }
    return 0.0;
  }

  /// The combat maneuver bonus and defence the last pass worked out (its CMB
  /// and CMD variables), for every widget that shows them (FP-65 D1 N5).
  int getCMB() => getVariable('CMB').toInt();
  int getCMD() => getVariable('CMD').toInt();

  /// Extra feats from BONUS:ABILITYPOOL|FEAT|N (e.g. from feats or race).
  int getFeatPoolBonus() => _bonusAcc.totalInt('ABILITYPOOL', 'FEAT');

  // ---- FP-153 point 3: the feat pool, as Java -----------------------------
  // PlayerCharacter.getTotalAbilityPool(FEAT) = the category's POOL formula
  // (0 for 35e's FEAT) + floor(getBonusFeatPool()) + the user's pool bonus
  // (the .pcg FEATPOOL line); getAvailableAbilityPool takes off
  // getAbilityPoolSpent. Before, the abilities tab had its own 3.5e rule
  // (1 + level/3, +1 for a race named Human, Fighter and Wizard by name).

  static double _epsilonFloor(double d) => (d + 0.0001).floorToDouble();

  /// Java getBonusFeatPool: the game mode's BONUSFEATLEVELSTARTINTERVAL
  /// (start|range) with BONUS:FEAT|POOL (the race's STARTFEATS is one),
  /// FEAT|PCPOOL (PCClass.addFeatPoolBonus gives each class without
  /// LEVELSPERFEAT max(CL[-start+range for the first level's class],0)/range),
  /// FEAT|MONSTERPOOL, ABILITYPOOL|FEAT and getNumFeatsFromLevels.
  double _bonusFeatPool() {
    final ds = _dataset;
    if (ds is! DataSet) return 0;
    var start = 9999, range = 0;
    final levels = _statGameMode()?.bonusFeatLevels ?? const <String>[];
    if (levels.isNotEmpty) {
      final p = levels.first.split('|');
      start = int.tryParse(p.first.trim()) ?? 9999;
      range = p.length > 1 ? int.tryParse(p[1].trim()) ?? 0 : 0;
    }
    final lpfKey = CDOMObjectKey.getConstant<int>('LEVELS_PER_FEAT');
    final classLevels = [for (final l in (_data['classLevels'] as List?) ?? const []) if (l is Map) l['classKey'] as String? ?? ''];
    final counts = <String, int>{};
    for (final k in classLevels) {
      counts[k] = (counts[k] ?? 0) + 1;
    }
    var pcpool = 0.0;
    final byLevelType = <String?, double>{};
    for (final e in counts.entries) {
      final cls = ds.findClass(e.key);
      if (cls == null) continue;
      final lpf = cls.getSafeObject(lpfKey);
      if (lpf == null) {
        if (range > 0) {
          final first = classLevels.isNotEmpty && classLevels.first == e.key;
          pcpool += max(e.value - (first ? start - range : 0), 0) / range;
        }
      } else if (lpf != 0) {
        final t = cls.getString(StringKey.levelType);
        byLevelType[t] = (byLevelType[t] ?? 0) + e.value / lpf;
      }
    }
    var fromLevels = 0.0;
    for (final v in byLevelType.values) {
      fromLevels += _epsilonFloor(v);
    }
    final race = ds.findRace(getRaceKey());
    var pool = _bonusAcc.total('FEAT', 'POOL');
    // Java StartfeatsToken: BONUS:FEAT|POOL|n with
    // PREMULT:1,[PREHD:MIN=1],[PRELEVEL:MIN=1]: only once there is a level
    // or a hit die (review F1).
    if (getTotalCharacterLevel() >= 1 || monsterLevelCount() >= 1) {
      pool += race?.getStartFeats() ?? 0;
    }
    pcpool += _bonusAcc.total('FEAT', 'PCPOOL');
    final startAdjust = range == 0 ? 0 : start ~/ range;
    final nonMonster = getTotalCharacterLevel() - max(monsterLevelCount(), 0);
    final adjust = nonMonster >= start ? 1.0 + pcpool - startAdjust : pcpool;
    pool += _epsilonFloor(adjust);
    pool += _epsilonFloor(_bonusAcc.total('FEAT', 'MONSTERPOOL'));
    pool += _epsilonFloor(_bonusAcc.total('ABILITYPOOL', 'FEAT'));
    pool += _epsilonFloor(fromLevels);
    return pool;
  }

  /// Java getUserPoolBonus(FEAT): the .pcg FEATPOOL line.
  double _userFeatPool() =>
      double.tryParse(((_data['pcgSettings'] as Map?)?['FEATPOOL'] as String?) ?? '') ?? 0;

  /// Java getTotalAbilityPool(FEAT) as CharacterAbilities.getTotalSelections:
  /// the whole number of feats the character may have.
  int totalFeatSelections() => (_bonusFeatPool().floorToDouble() + _userFeatPool()).truncate();

  /// Java getAbilityPoolSpent(FEAT).
  int featPoolSpent() => abilityPoolSpent('FEAT');

  /// Java getAbilityPoolSpent(category): the cost of each NORMAL ability
  /// chosen in [poolKey]'s pool (the category it was taken in; Ability COST,
  /// 1 by default), each ability's choices rounded up.
  int abilityPoolSpent(String poolKey) {
    final ds = _dataset;
    final pools = _data['abilityPools'] as Map? ?? const {};
    final natures = _data['abilityNatures'] as Map? ?? const {};
    final selected = _data['selectedAbilities'] as Map? ?? const {};
    final perAbility = <(String, String), int>{};
    for (final e in selected.entries) {
      final cat = '${e.key}';
      if (e.value is! List) continue;
      for (final s in (e.value as List).map((x) => '$x')) {
        final pool = pools['$cat|$s'] as String? ?? cat;
        if (pool.toUpperCase() != poolKey.toUpperCase()) continue;
        if ((natures['$cat|$s'] as String? ?? 'NORMAL') != 'NORMAL') continue;
        final k = (cat, s.split('|').first);
        perAbility[k] = (perAbility[k] ?? 0) + 1;
      }
    }
    var spent = 0.0;
    for (final e in perAbility.entries) {
      final a = ds is DataSet ? ds.findAbility(e.key.$1, e.key.$2) : null;
      spent += (e.value * (a?.getCost() ?? 1.0)).ceilToDouble();
    }
    return spent.ceil();
  }

  /// Java getTotalAbilityPool(category) for any category: FEAT as
  /// [totalFeatSelections]; else the category's POOL formula (a whole number
  /// unless FRACTIONALPOOL) plus BONUS:ABILITYPOOL|key, rounded down.
  int totalAbilitySelections(AbilityCategory cat) {
    if (cat.getKeyName().toUpperCase() == 'FEAT') return totalFeatSelections();
    final f = cat.getPoolVarName().trim();
    var base = 0.0;
    if (f.isNotEmpty) {
      try {
        base = FormulaEvaluator.evaluate(f, _buildFormulaCtx()).toDouble();
      } catch (_) {}
    }
    if (!cat.isFractionalPool()) base = base.truncateToDouble();
    final bonus = _bonusAcc.total('ABILITYPOOL', cat.getKeyName()).floorToDouble();
    return (base + bonus).truncate();
  }

  /// Java getAvailableAbilityPool(category): the total less the spent.
  int remainingAbilitySelections(AbilityCategory cat) =>
      cat.getKeyName().toUpperCase() == 'FEAT'
          ? remainingFeatSelections()
          : totalAbilitySelections(cat) - abilityPoolSpent(cat.getKeyName());

  // ---- FP-158: the Feats tab's categories and pools, as Java --------------
  // CharacterAbilities.rebuildAbilityLists (the active categories),
  // AbilityCategory.isVisibleTo(pc, view), DataSet's ability lists and
  // AbilityChooserTab's selection in a pool.

  /// The pool an ability chosen as [storeKey] in its own category [cat] was
  /// taken in (abilityPools; the category itself when not given).
  String _poolOfSelected(String cat, String storeKey) =>
      ((_data['abilityPools'] as Map?)?['$cat|$storeKey'] as String?) ?? cat;

  /// Java PlayerCharacter.hasAbilityInPool: an ability chosen in [cat]'s
  /// pool, or granted into it.
  bool hasAbilityInPool(AbilityCategory cat) {
    final key = cat.getKeyName().toLowerCase();
    final selected = _data['selectedAbilities'] as Map? ?? const {};
    for (final e in selected.entries) {
      if (e.value is! List) continue;
      for (final s in (e.value as List)) {
        if (_poolOfSelected('${e.key}', '$s').toLowerCase() == key) return true;
      }
    }
    final prefix = '$key|';
    return _grantedPoolRefs.any((r) => r.startsWith(prefix));
  }

  /// Java CharacterAbilities.getActiveAbilityCategories: the data set's
  /// categories ([DataSet.displayAbilityCategories]) this character sees: a
  /// VISIBLE:QUALIFY one only with a pool (getTotalAbilityPool != 0) or an
  /// ability in its pool. Before, the Feats tab listed the categories that
  /// had abilities made in them, so 3.5e's Fighter Feat (CATEGORY:FEAT,
  /// TYPE:Fighter) was never shown, nor its pool.
  List<AbilityCategory> activeAbilityCategories() {
    final ds = _dataset;
    if (ds is! DataSet) return const [];
    return [
      for (final c in ds.displayAbilityCategories())
        if (!c.isQualifyVisible() || totalAbilitySelections(c) != 0 || hasAbilityInPool(c)) c,
    ];
  }

  /// Java DataSet's list for [cat]: its abilities (a child category's from
  /// its parent, by TYPE or ABILITYLIST), without those hidden from display
  /// (VISIBLE:NO or EXPORT), sorted by name (Globals.sortPObjectListByName).
  List<Ability> abilitiesForCategory(AbilityCategory cat) {
    final ds = _dataset;
    if (ds is! DataSet) return const [];
    final out = [
      for (final a in ds.abilitiesInCategory(cat))
        if (!{'NO', 'EXPORT'}.contains(
            (a.getSafeObject(CDOMObjectKey.getConstant<String>('VISIBLE')) ?? '').toString().toUpperCase()))
          a,
    ]..sort(CDOMObject.pObjectNameComp);
    return out;
  }

  /// The chosen abilities taken in [cat]'s pool, as (own category, stored
  /// key) (Java CharacterAbilities' list for the category).
  List<(String, String)> selectedInPool(AbilityCategory cat) {
    final key = cat.getKeyName().toLowerCase();
    final selected = _data['selectedAbilities'] as Map? ?? const {};
    return [
      for (final e in selected.entries)
        if (e.value is List)
          for (final s in (e.value as List))
            if (_poolOfSelected('${e.key}', '$s').toLowerCase() == key) ('${e.key}', '$s'),
    ];
  }

  /// The abilities granted into [cat]'s pool (the last grant walk; the
  /// ABILITY token's category), shown ones as [getShownGrantedByCategory].
  List<Ability> grantedInPool(AbilityCategory cat) {
    final prefix = '${cat.getKeyName().toLowerCase()}|';
    return [
      for (final a in getShownGrantedAbilities())
        if (_grantedPoolRefs.contains('$prefix${a.getKeyName().toLowerCase()}') &&
            !{'NO', 'EXPORT'}.contains(
                (a.getSafeObject(CDOMObjectKey.getConstant<String>('VISIBLE')) ?? '').toString().toUpperCase()))
          a,
    ];
  }

  /// Java AbilityChooserTab's add in a category: the ability is kept in its
  /// own category (the parent's, for Fighter Feat it is FEAT) with [pool]
  /// as the pool it was taken in, as a .pcg's ABILITY line has it.
  void addAbilityInPool(AbilityCategory pool, String abilityKey) {
    final own = pool.getParentCategory().getKeyName();
    final map = (_data['selectedAbilities'] ??= <String, dynamic>{}) as Map;
    final list = (map[own] ??= <String>[]) as List;
    if (list.contains(abilityKey) && _poolOfSelected(own, abilityKey).toLowerCase() == pool.getKeyName().toLowerCase()) {
      return;
    }
    if (!list.contains(abilityKey)) list.add(abilityKey);
    final pools = (_data['abilityPools'] ??= <String, String>{}) as Map;
    if (own.toLowerCase() == pool.getKeyName().toLowerCase()) {
      pools.remove('$own|$abilityKey');
    } else {
      pools['$own|$abilityKey'] = pool.getKeyName();
    }
    _rebuild();
    notifyListeners();
  }

  // ---- FP-153 point 7: pending choices, as Java's to-do list --------------
  // CharacterFacadeImpl's todoManager items (initTodoList, updateLevelTodo,
  // updateDomainTodo, refreshLanguageList, updateScorePurchasePool),
  // CharacterLevelsFacadeImpl.updateSkillsTodo and
  // CharacterAbilities.updateAbilityCategoryTodo (a class level's choices,
  // such as 35e's Favored Enemy, are ability categories with a POOL), in
  // Java's order (TodoFacadeImpl.compareTo: tab, then priority, then field)
  // with LanguageBundle's texts. Not ported: the spells-known item
  // (SpellSupportFacadeImpl) and the equipment-slot items.

  static const _todoTabs = ['Summary', 'Race', 'Templates', 'Class', 'Skills', 'Feats', 'Domains'];

  /// What remains to be chosen: (tab, field, message), in Java's order.
  List<({String tab, String field, String message})> pendingChoices() {
    final out = <({String tab, String field, int order, String message})>[];
    void add(String tab, String field, int order, String key, [List<Object?> args = const []]) =>
        out.add((tab: tab, field: field, order: order, message: LanguageBundle.getFormattedString(key, args)));
    final name = getName();
    if (name.isEmpty || name.startsWith('Unnamed')) add('Summary', 'Name', 1, 'in_sumTodoName');
    final race = getRaceKey();
    if (race.isEmpty || race.toLowerCase() == 'none' || race == '<none selected>') {
      add('Summary', 'Race', 100, 'in_irTodoRace');
    }
    if (getXP() >= getXPForNextLevel()) add('Summary', 'Class', 120, 'in_clTodoLevelUp');
    // Ability scores (updateScorePurchasePool).
    final totals = statTotals();
    if (totals.over) {
      add('Summary', 'Ability Scores', 50, 'in_sumTodoStatsOverBudget');
    } else if (getTotalCharacterLevel() == 0 &&
        (_statList().every((s) => getScoreBase(s) == 0) ||
            (isPurchaseStatMode() && pointBuyPoints() != usedStatPool()))) {
      add('Summary', 'Ability Scores', 50, 'in_sumTodoStats');
    }
    // Languages (refreshLanguageList).
    if (bonusLanguagesRemaining() > 0) {
      add('Summary', 'Languages', 110,
          checkRule('INTBONUSLANG')
              ? 'in_sumTodoBonusLanguage'
              : 'in_sumTodoBonusLanguageFirstOnly');
    }
    final skillLangs = skillLanguagesRemaining();
    if (skillLangs > 0) add('Summary', 'Languages', 112, 'in_sumTodoSkillLanguage');
    if (skillLangs < 0) add('Summary', 'Languages', 112, 'in_sumTodoSkillLanguageTooMany');
    // Skills (updateSkillsTodo).
    final sp = getSkillPointsRemaining();
    if (sp < 0) add('Skills', 'Skills', 1, 'in_iskTodoTooMany');
    if (sp > 0) add('Skills', 'Skills', 1, 'in_iskTodoRemain');
    // Ability categories (updateAbilityCategoryTodo; a hidden one has none).
    for (final cat in AbilityCategory.all()) {
      if (!cat.isVisible()) continue;
      if (cat.getKeyName().toUpperCase() != 'FEAT' && cat.getPoolVarName().trim().isEmpty &&
          _bonusAcc.total('ABILITYPOOL', cat.getKeyName()) == 0) {
        continue;
      }
      final n = remainingAbilitySelections(cat);
      final shown = cat.getDisplayName();
      if (n < 0) add('Feats', shown, 1, 'in_featTodoTooMany', [shown]);
      if (n > 0) add('Feats', shown, 1, 'in_featTodoRemain', [shown]);
    }
    // Domains (updateDomainTodo).
    final domainsLeft =
        _bonusAcc.totalInt('DOMAIN', 'NUMBER') - ((_data['selectedDomains'] as List?)?.length ?? 0);
    if (domainsLeft > 0) add('Domains', 'Domains', 120, 'in_domTodoDomainsLeft');
    if (domainsLeft < 0) add('Domains', 'Domains', 120, 'in_domTodoTooManyDomains');
    out.sort((a, b) {
      final t = _todoTabs.indexOf(a.tab).compareTo(_todoTabs.indexOf(b.tab));
      if (t != 0) return t;
      final o = a.order.compareTo(b.order);
      return o != 0 ? o : a.field.compareTo(b.field);
    });
    return [for (final t in out) (tab: t.tab, field: t.field, message: t.message)];
  }

  // ---- FP-153 point 5: alignment and deity, as Java -----------------------
  // CharacterFacadeImpl.setAlignment / validateAlignmentChange /
  // setDeity / isQualifiedFor(Deity), LegalDeityFacet.allows and
  // PlayerCharacter.makeIntoExClass. Before, the Summary tab set any
  // alignment and the Domains tab any deity.

  List<String> _characterClassKeys() {
    final out = <String>[];
    for (final l in (_data['classLevels'] as List?) ?? const []) {
      final k = l is Map ? l['classKey'] as String? ?? '' : '';
      if (k.isNotEmpty && !out.contains(k)) out.add(k);
    }
    return out;
  }

  /// Java isQualifiedFor(Deity): the deity's PREs pass.
  bool isQualifiedForDeity(Deity deity) => _objectQualifies(deity);

  /// Java LegalDeityFacet.allows: with no class any deity; else some class
  /// has no DEITY list or lists [deity]; and the deity's PREs pass.
  bool canSelectDeity(Deity deity) {
    final ds = _dataset;
    final keys = _characterClassKeys();
    var allowed = keys.isEmpty;
    for (final k in keys) {
      final cls = ds is DataSet ? ds.findClass(k) : null;
      if (cls == null) continue;
      final list = cls.getSafeListFor(ListKey.getConstant<String>('DEITY'));
      if (list.isEmpty ||
          list.any((d) => d.toUpperCase() == deity.getKeyName().toUpperCase())) {
        allowed = true;
        break;
      }
    }
    return allowed && isQualifiedForDeity(deity);
  }

  /// Java setDeity: the deity only when [canSelectDeity]; true when set.
  bool selectDeity(Deity deity) {
    if (!canSelectDeity(deity)) return false;
    _keptAvailableDomains = null; // FP-156 D2: Java setDeity rebuilds the domain list
    setDeityKey(deity.getKeyName());
    _rebuild();
    notifyListeners();
    return true;
  }

  /// Java validateAlignmentChange's list: the character's classes with an
  /// EXCLASS that would not qualify under [newKey] (none when there is no
  /// alignment yet or it is the same).
  List<String> alignmentExClasses(String newKey) {
    final old = getAlignmentKey();
    if (old.isEmpty || old == newKey) return const [];
    final ds = _dataset;
    if (ds is! DataSet) return const [];
    // Review N1: only the classes with an EXCLASS can change, so with none
    // there is nothing to rebuild.
    final withEx = [
      for (final k in _characterClassKeys())
        if (ds.findClass(k) case final cls?)
          if (cls.getSafeListFor(ListKey.getConstant<String>('EX_CLASS_LIST')).isNotEmpty) (k, cls),
    ];
    if (withEx.isEmpty) return const [];
    final out = <String>[];
    _data['alignmentKey'] = newKey;
    _rebuild();
    try {
      for (final (k, cls) in withEx) {
        if (!_objectQualifies(cls)) out.add(k);
      }
    } finally {
      _data['alignmentKey'] = old;
      _rebuild();
    }
    return out;
  }

  /// Java setAlignment: when classes would become ex-classes, [confirm] is
  /// asked with their keys (Java's "This will change the following
  /// class(es) to ex-class(es):"); no: nothing changes; yes: each becomes its
  /// EXCLASS (makeIntoExClass). True when the alignment was set.
  bool chooseAlignment(String key, {bool Function(List<String> exClasses)? confirm}) {
    final ex = alignmentExClasses(key);
    if (ex.isNotEmpty && !(confirm?.call(ex) ?? false)) return false;
    for (final k in ex) {
      _makeIntoExClass(k);
    }
    _data['alignmentKey'] = key;
    _rebuild();
    notifyListeners();
    return true;
  }

  /// Java makeIntoExClass, for the port's level list: each level of
  /// [fromKey] becomes a level of its EXCLASS, its hit points kept. (Java
  /// also moves the class's skills and spells; the port keeps skill ranks
  /// by skill, not by class, so they stay.)
  void _makeIntoExClass(String fromKey) {
    final ds = _dataset;
    if (ds is! DataSet) return;
    final from = ds.findClass(fromKey);
    final exList = from?.getSafeListFor(ListKey.getConstant<String>('EX_CLASS_LIST')) ?? const [];
    final to = exList.isEmpty ? null : ds.findClass(exList.first);
    if (to == null) return;
    for (final l in (_data['classLevels'] as List?) ?? const []) {
      if (l is Map && l['classKey'] == fromKey) {
        l['classKey'] = to.getKeyName();
        l['className'] = to.getDisplayName();
      }
    }
  }

  // ---- FP-153 point 6: subclass / specialty, as Java ----------------------
  // SubClassApplication.checkForSubClass (run when level 1 of a class is
  // taken): the class itself (ALLOWBASECLASS, yes by default) and each
  // subclass whose PREs pass, only the one taken once one is; then, for a
  // subclass with a COST, that many prohibited schools from the other
  // subclasses with a prohibit cost. Before, no tab set a subclass.

  /// Java's ALLOWBASECLASS (ObjectKey default true).
  bool baseClassAllowed(PCClass cls) =>
      cls.getSafeObject(CDOMObjectKey.getConstant<bool>('ALLOW_BASE_CLASS')) ?? true;

  List<SubClass> _subClassesOf(PCClass cls) =>
      cls.getSafeListFor(ListKey.getConstant<SubClass>('SUB_CLASS')).cast<SubClass>();

  String _takenSubClassKey(PCClass cls) {
    final subs = _data['classSubClass'];
    if (subs is! Map) return '';
    for (final e in subs.entries) {
      if (e.key.toString().toLowerCase() == cls.getKeyName().toLowerCase()) return e.value?.toString() ?? '';
    }
    return '';
  }

  /// checkForSubClass's chooser list: the class first when allowed, then
  /// the subclasses whose PREs pass; only the one taken once one is. Empty
  /// for a class without subclasses.
  List<PCClass> subClassChoices(PCClass cls) {
    final subs = _subClassesOf(cls);
    if (subs.isEmpty) return const [];
    final taken = _takenSubClassKey(cls);
    final selected = taken.isNotEmpty && taken != 'None';
    final out = <PCClass>[
      for (final sc in subs)
        if (_objectQualifies(sc) && (!selected || sc.getKeyName() == taken)) sc,
    ];
    if (baseClassAllowed(cls) && (!selected || cls.getKeyName() == taken)) out.insert(0, cls);
    return out;
  }

  /// A subclass's CHOICE value (CHOICE:SCHOOL|x gives x), '' without one.
  static String _subClassChoice(SubClass sc) {
    for (final c in sc.getSafeListFor(ListKey.getConstant<String>('CHOICE_LIST'))) {
      final bar = c.indexOf('|');
      final v = (bar >= 0 ? c.substring(bar + 1) : c).trim();
      if (v.isNotEmpty) return v;
    }
    return '';
  }

  /// checkForSubClass after the choice: the class itself changes nothing; a
  /// subclass is taken (SUBCLASS:), its old specialty and prohibited schools
  /// go (removeProhibitedSchools, removeAssoc SPECIALTY; the specialty is
  /// then the subclass's CHOICE). Null when done, else why not.
  String? chooseSubClass(PCClass cls, PCClass choice) {
    if (!subClassChoices(cls).contains(choice)) return '${choice.getDisplayName()} is not a choice for ${cls.getDisplayName()}';
    if (choice is! SubClass) return null;
    ((_data['classSubClass'] ??= <String, String>{}) as Map)[cls.getKeyName()] = choice.getKeyName();
    (_data['classProhibited'] as Map?)?.remove(cls.getKeyName());
    (_data['classSpecialty'] as Map?)?.remove(cls.getKeyName());
    _rebuild();
    notifyListeners();
    return null;
  }

  /// How many schools the taken subclass must prohibit (its COST), 0 for none.
  int prohibitCount(PCClass cls) {
    final sc = getSubClassOf(cls);
    return sc == null ? 0 : sc.getSafeInt(IntegerKey.cost);
  }

  /// The second chooser: the other subclasses whose PREs pass and whose
  /// prohibit cost is not 0.
  List<SubClass> prohibitChoices(PCClass cls) {
    final sc = getSubClassOf(cls);
    if (sc == null) return const [];
    return [
      for (final sub in _subClassesOf(cls))
        if (sub.getKeyName() != sc.getKeyName() && _objectQualifies(sub) && sub.getProhibitCost() != 0) sub,
    ];
  }

  /// Java's complete selection of [prohibitCount] schools: each one's
  /// CHOICE is a prohibited SCHOOL and SUBSCHOOL (saved as Java's
  /// PROHIBITED:, sorted, comma joined). Null when set, else why not.
  String? setProhibitedSchools(PCClass cls, List<SubClass> picks) {
    final n = prohibitCount(cls);
    final allowed = prohibitChoices(cls).map((s) => s.getKeyName()).toSet();
    if (picks.length != n) return 'Choose $n';
    if (picks.any((p) => !allowed.contains(p.getKeyName()))) return 'Not a prohibited school choice';
    final schools = {for (final p in picks) _subClassChoice(p)}.where((s) => s.isNotEmpty).toList()..sort();
    ((_data['classProhibited'] ??= <String, String>{}) as Map)[cls.getKeyName()] = schools.join(',');
    _rebuild();
    notifyListeners();
    return null;
  }

  /// Java CharacterAbilities.getRemainingSelections(FEAT).
  int remainingFeatSelections() =>
      (_bonusFeatPool().floorToDouble() + _userFeatPool() - featPoolSpent()).truncate();

  // ---- FP-153 point 4: languages, as Java ---------------------------------
  // CharacterFacadeImpl.refreshLanguageList / getLanguageChoosers /
  // removeLanguage / isAutomatic / isRemovable. A bonus language is an
  // association of the virtual *LANGBONUS ability (the .pcg line
  // ABILITY:*LANGBONUS|TYPE:VIRTUAL|CATEGORY:*LANGBONUS|KEY:*LANGBONUS|
  // APPLIEDTO:<language>); a language beyond those comes from the Speak
  // Language skill (the skill whose CHOOSE is LANG). Before, the Summary tab
  // counted INT bonus slots itself (known minus the race's automatic ones)
  // and offered every language with no limit.

  static const _langBonus = '*LANGBONUS';

  List<String> _knownLanguages() => [for (final l in (_data['languageKeys'] as List?) ?? const []) '$l'];

  /// The languages the character has automatically (Java getAutoLanguages:
  /// the race's chain of LANGAUTO).
  Set<String> automaticLanguages() {
    final out = <String>{};
    final ds = _dataset;
    final race = ds is DataSet ? ds.findRace(getRaceKey()) : null;
    if (race != null) {
      try {
        _collectChainLanguages(race, ds, out, <String>{}, {});
      } catch (_) {}
    }
    return out;
  }

  /// The languages taken with the *LANGBONUS ability (Java currBonusLangs).
  List<String> bonusLanguagesTaken() {
    final known = _knownLanguages().toSet();
    return [
      for (final s in getSelectedAbilityKeys(_langBonus))
        if (s.startsWith('$_langBonus|') && known.contains(s.substring(_langBonus.length + 1)))
          s.substring(_langBonus.length + 1)
    ];
  }

  /// Java PlayerCharacter.getBonusLanguageCount: BONUS:LANG|BONUS (the
  /// Intelligence line's BONUS:LANG|BONUS|INT), at least 0, plus
  /// BONUS:LANGUAGES|NUMBER when the character has a race.
  int bonusLanguageCount() {
    var i = max(0, _bonusAcc.total('LANG', 'BONUS').truncate());
    if (getRaceKey().isNotEmpty) i += _bonusAcc.total('LANGUAGES', 'NUMBER').truncate();
    return i;
  }

  /// Java refreshLanguageList's numBonusLang: the count less those taken; 0
  /// after the first level unless the INTBONUSLANG rule is on.
  int bonusLanguagesRemaining() {
    if (!checkRule('INTBONUSLANG') && getTotalCharacterLevel() > 1) return 0;
    return bonusLanguageCount() - bonusLanguagesTaken().length;
  }

  /// The languages the bonus chooser offers: the race chain's LANGBONUS not
  /// yet known.
  List<String> bonusLanguageChoices() {
    final known = _knownLanguages().toSet();
    return [for (final l in languagesOf(getRaceBonusLanguages())) if (!known.contains(l)) l];
  }

  /// FP-153 app check A1: Java LangbonusToken's references
  /// (TokenUtilities.getReference): `ALL` is every language, `TYPE=a.b` (or
  /// `TYPE.a.b`) every language with all those types, any other entry the
  /// language of that key or name. The keys, sorted by name, each once.
  /// Before, the entries were offered as written, so 3.5e's Human offered
  /// one choice, "TYPE=Spoken", and took it as a language.
  List<String> languagesOf(Iterable<String> refs) {
    final ds = _dataset;
    if (ds is! DataSet) return [...refs];
    Set<String> typesOf(Language l) => {
          for (final t in l.getSafeListFor(ListKey.getConstant<String>('TYPE')))
            for (final p in t.toString().split('.'))
              if (p.trim().isNotEmpty) p.trim().toUpperCase(),
        };
    final out = <Language>{};
    for (final raw in refs) {
      final r = raw.trim();
      final up = r.toUpperCase();
      if (up == 'ALL') {
        out.addAll(ds.languages);
      } else if (up.startsWith('TYPE=') || up.startsWith('TYPE.')) {
        final want = up.substring(5).split('.').where((t) => t.isNotEmpty).toList();
        if (want.isEmpty) continue;
        out.addAll(ds.languages.where((l) => want.every(typesOf(l).contains)));
      } else {
        for (final l in ds.languages) {
          if (l.getKeyName().toUpperCase() == up || l.getDisplayName().toUpperCase() == up) {
            out.add(l);
            break;
          }
        }
      }
    }
    final list = out.toList()
      ..sort((a, b) => a.getDisplayName().toLowerCase().compareTo(b.getDisplayName().toLowerCase()));
    return [for (final l in list) l.getKeyName()];
  }

  /// Java DataSet.getSpeakLanguageSkill: the skill whose CHOOSE is LANG.
  Skill? speakLanguageSkill() {
    final ds = _dataset;
    if (ds is! DataSet) return null;
    Skill? found;
    for (final s in ds.skills) {
      final c = s.getSafeObject(CDOMObjectKey.getConstant<ParsedChoose>('PARSED_CHOOSE'));
      if (c is ParsedChoose && c.raw.split('|').first.trim().toUpperCase() == 'LANG') found = s;
    }
    return found;
  }

  /// The languages from the Speak Language skill: those known that are not
  /// automatic and not bonus languages (Java getLaguageOwner).
  List<String> skillLanguagesTaken() {
    final auto = automaticLanguages();
    final bonus = bonusLanguagesTaken().toSet();
    return [for (final l in _knownLanguages()) if (!auto.contains(l) && !bonus.contains(l)) l];
  }

  /// Java refreshLanguageList's numSkillLang: the skill's total rank less
  /// the languages taken with it (below 0: too many).
  int skillLanguagesRemaining() {
    final sk = speakLanguageSkill();
    if (sk == null) return 0;
    return getSkillTotalRank(sk).truncate() - skillLanguagesTaken().length;
  }

  /// Take [lang] with the bonus chooser: null when taken, else why not.
  String? addBonusLanguage(String lang) {
    if (bonusLanguagesRemaining() <= 0) return 'No bonus languages remain';
    if (!bonusLanguageChoices().contains(lang)) return '$lang is not a bonus language choice';
    _addKnownLanguage(lang);
    addSelectedAbility(_langBonus, '$_langBonus|$lang');
    ((_data['abilityNatures'] ??= <String, String>{}) as Map)['$_langBonus|$_langBonus|$lang'] = 'VIRTUAL';
    final e = (_data['abilityAppliedEmpty'] as List?);
    e?.remove('$_langBonus|$_langBonus|$lang');
    _rebuild();
    notifyListeners();
    return null;
  }

  /// Take [lang] with the Speak Language skill: null when taken, else why not.
  String? addSkillLanguage(String lang) {
    if (skillLanguagesRemaining() <= 0) return 'No Speak Language ranks remain';
    if (_knownLanguages().contains(lang)) return '$lang is already known';
    _addKnownLanguage(lang);
    _rebuild();
    notifyListeners();
    return null;
  }

  void _addKnownLanguage(String lang) {
    final list = (_data['languageKeys'] ??= <String>[]) as List;
    if (!list.contains(lang)) list.add(lang);
  }

  /// Java isRemovable: not an automatic language.
  bool isLanguageRemovable(String lang) => !automaticLanguages().contains(lang);

  /// Java removeLanguage: from its owner (the bonus ability or the skill);
  /// an automatic language stays. True when removed.
  bool removeLanguageKey(String lang) {
    if (!isLanguageRemovable(lang)) return false;
    final list = _data['languageKeys'] as List?;
    if (list == null || !list.remove(lang)) return false;
    removeSelectedAbility(_langBonus, '$_langBonus|$lang');
    _rebuild();
    notifyListeners();
    return true;
  }

  /// Bonus to skill points per level from BONUS:MODSKILLPOINTS (e.g. Pathfinder INT bonus feats).
  int getSkillPointBonus() => _bonusAcc.totalInt('MODSKILLPOINTS', 'NUMBER');

  /// Spell save DC as Java's getDC with the game mode's SPELLBASEDC
  /// `10+SPELLLEVEL+BASESPELLSTAT` (FP-86): BASESPELLSTAT is the modifier of
  /// the class's spell stat total plus BONUS:STAT to BASESPELLSTAT,
  /// `BASESPELLSTAT;CLASS=<class>` and `CAST.<stat>` (PCBaseSpellStatTerm-
  /// Evaluator); then BONUS:DC to ALLSPELLS, `CLASS.<class>` and
  /// `TYPE.<spell type>`. The per-spell DC bonuses (SPELL., SCHOOL., ...) need
  /// the spell and are not here. [classKeyOrName] by key or name; without a
  /// class the stat is INT, as before.
  int getSpellSaveDC(int spellLevel, [String? classKeyOrName]) {
    PCClass? cls;
    final ds = _dataset;
    if (ds is DataSet && classKeyOrName != null) {
      for (final c in ds.classes) {
        if (c.getKeyName() == classKeyOrName || c.getDisplayName() == classKeyOrName) cls = c;
      }
    }
    if (cls == null) return 10 + spellLevel + _statModByAbb('INT');
    final key = cls.getKeyName();
    int b(String cat, String target) => _bonusAcc.totalInt(cat, target);
    final stat = _spellStatOf(cls);
    final statMod = stat == null
        ? _statModByAbb(cls.getSpellStat().isEmpty ? 'INT' : cls.getSpellStat())
        : _modForScore(stat, getEffectiveScore(stat) + _spellStatBonus(cls, stat)); // FP-151 review F1
    var type = cls.getSpellType().trim();
    if (type.toUpperCase() == 'NONE') type = '';
    return 10 + spellLevel + statMod +
        b('DC', 'ALLSPELLS') + b('DC', 'CLASS.$key') + (type.isEmpty ? 0 : b('DC', 'TYPE.$type'));
  }

  // ---- Spell fields, FP-89 part 2 (Java SpellMemToken) --------------------

  /// [formula] worked out for a spell cast at [casterLevel] (Java
  /// getVariableValue(CharacterSpell, ...): CASTERLEVEL is the spell's
  /// caster level). 0 when it can't be worked out.
  double evalSpellFormula(String formula, int casterLevel) {
    try {
      final ctx = _buildFormulaCtx();
      ctx.variables['CASTERLEVEL'] = casterLevel.toDouble();
      // FP-139: the whole text must be a formula (Java JEP, else the legacy
      // parser): "(1 pint)" is 0, printed "[1 pint]".
      final v = FormulaEvaluator.evaluateWhole(formula, ctx);
      return v.isFinite ? v : 0;
    } catch (_) {
      return 0;
    }
  }

  /// Java PlayerCharacter.parseSpellString: each outer `(...)` is worked out
  /// at [casterLevel]; a value other than 0 (or a MIN/MAX formula) replaces
  /// it, else it becomes `[...]` ("(D)" gives "[D]"). With no spell class
  /// ([casterLevel] null) the text is kept as it is.
  String parseSpellString(String text, int? casterLevel) {
    if (casterLevel == null) return text;
    var s = text;
    while (s.lastIndexOf('(') >= 0) {
      final start = s.indexOf('(');
      var end = 0, depth = 0;
      for (var i = start; i < s.length; i++) {
        if (s[i] == '(') {
          depth++;
        } else if (s[i] == ')') {
          depth--;
          if (depth == 0) {
            end = i;
            break;
          }
        }
      }
      if (end <= start) break; // unbalanced: Java's loader refuses these
      final inner = s.substring(start + 1, end);
      final v = evalSpellFormula(inner, casterLevel);
      final up = inner.toUpperCase();
      // Java PlayerCharacter.parseSpellString 5522-5524: MIN/MAX as written
      // (upper case), or MIN(/MAX( in any case, so "(maximum 10d6)" is
      // no formula and prints [maximum 10d6] (FP-139 R1 N1).
      final found = v != 0 ||
          inner.contains('MIN') ||
          inner.contains('MAX') ||
          up.contains('MIN(') ||
          up.contains('MAX(');
      s = s.substring(0, start) + (found ? '${v.toInt()}' : '[$inner]') + s.substring(end + 1);
    }
    return s;
  }

  /// Java getSpellRange: a range the game mode has a SPELLRANGE formula for
  /// (CLOSE, MEDIUM, LONG; Java's own formulas when it has none) gets the
  /// distance after it, "Close (30 ft.)"; any other range is parsed.
  String spellRange(Spell spell, int? casterLevel) {
    final range = spell.getListString('RANGE');
    final up = range.toUpperCase();
    String? formula;
    try {
      final gm = SystemCollections.getGameModeNamed(getGameMode());
      final map = gm?.spellRangeMap ?? const <String, String>{};
      formula = map[up] ??
          [for (final e in map.entries) if (e.key.toUpperCase() == up) e.value].firstOrNull;
    } catch (_) {}
    formula ??= switch (up) {
      'CLOSE' => 'floor(CASTERLEVEL/2)*5+25',
      'MEDIUM' => '(CASTERLEVEL*10)+100',
      'LONG' => '(CASTERLEVEL*40)+400',
      _ => null,
    };
    if (formula == null) return parseSpellString(range, casterLevel);
    final feet = evalSpellFormula(formula, casterLevel ?? 0).toInt();
    return '$range (${distanceText(feet)})';
  }

  /// Java SpellMemToken's SOURCELEVEL: each spell list of the character's
  /// classes and domains the spell is on, the class abbreviation or domain
  /// key then the level (`<key><level>`), sorted (a TreeSet) and joined
  /// with ", ".
  ///
  /// FP-139: the lists are Java's (AvailableSpellFacet.getSpellLevelInfo
  /// over the character's spell lists): every class the character has,
  /// also one held at level 0 (a race's ADD:SPELLCASTER), and for a class
  /// the lists its saved `SPELLLIST:` line chose (ClassSpellListFacet
  /// .process: SPELLLIST_CHOICE's chosen lists; PCG SPELLLIST line), else
  /// its own. Each list prints its own key's abbreviation (SpellMemToken
  /// 501-513: the list's class), so the Sorcerer/Cleric (Arcane) of a gold
  /// dragon gives "Clr1, Sor1". Before, a level-0 class gave nothing.
  String spellSourceLevel(Spell spell) {
    final out = <String>{};
    final ds = _dataset;
    if (ds is DataSet) {
      final keys = <String>{
        ...spellcasterZeroLevelClasses,
        for (final l in (_data['classLevels'] as List? ?? const []))
          if (l is Map) (l['classKey'] ?? '').toString(),
      };
      final chosen = savedSpellLists();
      final lists = <PCClass>{};
      final domains = <String>{};
      for (final c in ds.classes) {
        if (!keys.contains(c.getKeyName())) continue;
        final saved = chosen[c.getKeyName().toLowerCase()];
        if (saved == null) {
          lists.add(c);
          continue;
        }
        for (final ref in saved) {
          final up = ref.toUpperCase();
          if (up.startsWith('CLASS.')) {
            final lc = ds.findClass(ref.substring(6));
            if (lc != null) lists.add(lc);
          } else if (up.startsWith('DOMAIN.')) {
            domains.add(ref.substring(7));
          } else {
            // the 5.14 form: a class list of that key, else a domain list
            final lc = ds.findClass(ref);
            if (lc != null) {
              lists.add(lc);
            } else {
              domains.add(ref);
            }
          }
        }
      }
      for (final c in lists) {
        // FP-169: each level on the list (a TreeSet of "<abb><level>").
        for (final lvl in classSpellLevels(spell, c)) {
          final abb = c.getAbbrev() ?? '';
          // Java PCClass.getAbbrev: FACT Abb, else the name's first 3 letters.
          final name = c.getDisplayName();
          out.add('${abb.isEmpty ? name.substring(0, name.length < 3 ? name.length : 3) : abb}$lvl');
        }
      }
      for (final d in domains) {
        final lvl = domainSpellLevel(spell, d);
        if (lvl != null) out.add('$d$lvl');
      }
    }
    for (final d in (_data['selectedDomains'] as List? ?? const [])) {
      final lvl = domainSpellLevel(spell, d.toString());
      if (lvl != null) out.add('$d$lvl');
    }
    return (out.toList()..sort()).join(', ');
  }

  /// FP-139: the PCG's `SPELLLIST:<class>|CLASS.x|DOMAIN.y|...` lines (Java
  /// PCGVer2Parser.parseSpellListLines 4141: the lists the class's
  /// SPELLLIST choice took), by class key lower-cased.
  Map<String, List<String>> savedSpellLists() {
    final out = <String, List<String>>{};
    final raw = (_data['pcgRaw'] as Map?)?['SPELLLIST'];
    if (raw is List) {
      for (final line in raw) {
        final parts = line.toString().split('|');
        if (parts.length < 2) continue;
        (out[parts.first.trim().toLowerCase()] ??= []).addAll(parts.skip(1).map((p) => p.trim()).where((p) => p.isNotEmpty));
      }
    }
    return out;
  }

  /// The fields of [spell] as Java's SpellMemToken prints them, for the
  /// export and the Spells tab: worked out at the caster level of
  /// [classKey] (none: the text as written). Keys are the token's labels.
  Map<String, String> spellFields(Spell spell, {String? classKey, int? casterLevel}) {
    // FP-185: [casterLevel] given for a spell with its own (an innate one).
    final cl = casterLevel ?? (classKey == null ? null : getCasterLevel(classKey));
    // FP-143: Java SpellMemToken: parseSpellString(getDescription(spell)).
    final desc = descriptionOf(spell);
    final effect = parseSpellString(desc, cl);
    final target = parseSpellString(spell.getString(StringKey.targetArea) ?? '', cl);
    final sr = spell.getListString('SPELLRES');
    return {
      'RANGE': spellRange(spell, cl),
      'COMPONENTS': spell.getListString('COMPS'),
      'CASTINGTIME': spell.getListString('CASTTIME'),
      'DURATION': parseSpellString(spell.getListString('DURATION'), cl),
      'DESC': effect,
      'EFFECT': effect,
      'TARGET': target,
      'EFFECTYPE': target,
      'SAVEINFO': spell.getListString('SAVEINFO'),
      'SR': sr,
      'SRSHORT': sr == 'No' ? 'N' : 'Y',
      'DESCRIPTION': desc,
      'SOURCELEVEL': spellSourceLevel(spell),
    };
  }

  /// Natural attacks from race (name:count:damage strings).
  /// The weapon proficiencies held, lower case, by name and by key: an
  /// item's PROFICIENCY:WEAPON names a key ("Shortsword"), and
  /// [getWeaponProficiencies] gives names ("Sword (Short)", FP-85).
  Set<String> weaponProficiencyKeysLower() {
    final out = {for (final n in getWeaponProficiencies()) n.toLowerCase()};
    final dataset = _dataset;
    if (dataset is DataSet) {
      for (final w in dataset.weaponProfs) {
        if (out.contains(w.getDisplayName().toLowerCase())) out.add(w.getKeyName().toLowerCase());
      }
    }
    return out;
  }

  /// All weapon proficiencies the character has from all sources.
  /// FP-85: as Java's WeaponProfModelFacet: AUTO:WEAPONPROF grants from the
  /// race, the classes and their level lines, the selected abilities and
  /// every ability they grant (a class's "Weapon and Armor Proficiency"
  /// grants Internal abilities by TYPE=, which hold AUTO:WEAPONPROF|TYPE=
  /// Martial). TYPE=a.b gives every weapon proficiency of those types, ALL
  /// every one, %LIST the granting ability's choices; names as the data's
  /// WEAPONPROF lines. Before, TYPE= and %LIST were dropped and the level
  /// lines' abilities not walked, so "all martial" gave nothing.
  /// FP-167b: the PCG's full WEAPONPROF list is no longer added: Java adds
  /// nothing from it (PCGVer2Parser acts only on a line with a SOURCE), and it
  /// kept stale names (35e Quasvin's old key Spells(Ray)).
  Set<String> getWeaponProficiencies() {
    final profs = <String>{};
    try {
      final dataset = _dataset;
      final grants = _autoProfGrants('AUTO_WEAPONPROF', templates: true); // FP-167a: templates too (Java AutoWeaponProfFacet: every object)
      final changes = dataset is DataSet ? _changeProfs(dataset) : const <(String, String)>[];
      // FP-167a: Java HasDeityWeaponProfFacet: an AUTO:WEAPONPROF|DEITYWEAPONS
      // on any object the character has.
      var deityWeapons = false;
      final all = dataset is DataSet ? dataset.weaponProfs : const <WeaponProf>[];
      String nameOf(String key) {
        for (final w in all) {
          if (w.getKeyName().toLowerCase() == key.toLowerCase()) return w.getDisplayName();
        }
        return key;
      }

      for (final g in grants) {
        final u = g.toUpperCase();
        if (u == 'ALL') {
          profs.addAll(all.map((w) => w.getDisplayName()));
        } else if (u.startsWith('TYPE=') || u.startsWith('TYPE.')) {
          profs.addAll(_weaponProfsInTarget(all, g.substring(5), changes).map((w) => w.getDisplayName()));
        } else if (u == 'DEITYWEAPONS') {
          deityWeapons = true; // the deity's weapons, below
        } else {
          profs.add(nameOf(g));
        }
      }
      if (dataset != null) {
        // PROFICIENCY:WEAPON|Simple etc stored in targetArea
        final classLevels = _data['classLevels'] as List? ?? [];
        final usedKeys = <String>{};
        for (final l in classLevels) {
          if (l is! Map) continue;
          final key = l['classKey'] as String? ?? '';
          if (!usedKeys.add(key)) continue;
          for (final cls in (dataset as dynamic).classes as List? ?? []) {
            if ((cls as dynamic).getKeyName() != key) continue;
            try {
              final p = (cls as dynamic).getString(StringKey.targetArea) as String?;
              if (p != null && p.isNotEmpty) profs.add(p);
            } catch (_) {}
          }
        }
      }
      // FP-167a: the bonus weapons a race, template or class chose (the PCG's
      // WEAPONPROF lines with a SOURCE), as Java's BonusWeaponProfFacet.
      profs.addAll(bonusWeaponProfChoices());
      // FP-116: what every granted ability gives (a class level's Special
      // Ability grants "Weapon Prof ~ Auto" in turn), as Java's
      // WeaponProfFacet.
      if (dataset is DataSet) {
        for (final a in walkGrantedAbilities(dataset)) {
          // FP-85 keeps ALL, DEITYWEAPONS and %LIST in the list; the grants
          // loop above works those out, so only names and TYPE= are taken here.
          for (final p in a.getSafeListFor(ListKey.getConstant<String>('AUTO_WEAPONPROF'))) {
            final u = p.toUpperCase();
            if (u == 'DEITYWEAPONS') deityWeapons = true;
            if (u == 'ALL' || u == 'DEITYWEAPONS' || u.startsWith('%')) continue;
            profs.add(u.startsWith('TYPE=') || u.startsWith('TYPE.') ? p : nameOf(p)); // FP-85: names
          }
        }
      }
      // FP-167a: the deity's weapons, as Java's WeaponProfModelFacet: the
      // DeityWeaponProfFacet (the deity's DEITYWEAP; ALL or ANY is every
      // weapon proficiency) when HasDeityWeaponProfFacet says so. Before, the
      // deity's whole DEITYWEAP text was one name, given with no grant.
      // FP-167b review N1: Java's facet skips a proficiency of TYPE Natural,
      // for ALL/ANY and for a named one alike.
      bool natural(WeaponProf w) =>
          w.getSafeListFor(ListKey.getConstant<String>('TYPE')).any((t) => t.toString().toUpperCase() == 'NATURAL');
      if (deityWeapons) {
        for (final w in deityWeaponsForPrereq() ?? const <String>[]) {
          final u = w.toUpperCase();
          if (u == '.CLEAR') continue;
          if (u == 'ALL' || u == 'ANY') {
            profs.addAll([for (final x in all) if (!natural(x)) x.getDisplayName()]);
          } else {
            final named = [for (final x in all) if (x.getKeyName().toUpperCase() == u) x];
            if (named.isNotEmpty && named.every(natural)) continue;
            profs.add(nameOf(w));
          }
        }
      }
      // FP-167a: the natural weapons' proficiencies, as Java's
      // NaturalWeaponProfFacet (fed by CDOMObjectFacet, so every object the
      // character has): NATURALATTACKS makes a WeaponProf keyed by each
      // attack's name (NaturalattacksLst), so a race's, a template's or a
      // granted ability's Bite is held.
      // FP-167b: NaturalattacksLst puts IMPLIED_WEAPONPROF on the natural
      // weapon (an Equipment), and NaturalWeaponProfFacet reads it from the
      // active equipment (FacetInitialization: equipped + natural equipment
      // -> activeEquipmentFacet -> eqObjectFacet -> cdomObjectFacet). So with
      // set lines, an attack whose item is in the gear counts only when the
      // active set holds it (any location): Java 798 gives 35e
      // CloudGiantHalfDragon's Slam (Carried) but not its Thrown Rock (in no
      // set) until it is equipped (per-auditor). See [_inactiveNaturalItems].
      final inactive = _inactiveNaturalItems();
      if (dataset is DataSet) {
        for (final o in _saSources(dataset)) {
          if (o is! CDOMObject) continue;
          for (final a in o.getSafeListFor(ListKey.getConstant<String>('NATURAL_ATTACKS'))) {
            final n = _naturalAttackName(a);
            if (n.isNotEmpty && !inactive.contains(n.toLowerCase())) profs.add(nameOf(n));
          }
        }
      }
      // FP-116: AUTO:WEAPONPROF|TYPE=x (TYPE.x) is every weapon proficiency
      // of type x, as Java's reference ("Weapon Prof ~ Auto" gives TYPE=Auto:
      // Splash Weapon, so a flask of oil takes no non-proficiency penalty).
      final byType = [for (final p in profs) if (RegExp(r'^TYPE[=.]', caseSensitive: false).hasMatch(p)) p];
      if (byType.isNotEmpty) {
        profs.removeAll(byType);
        if (dataset is DataSet) {
          for (final t in byType) {
            // FP-85: names; FP-167a: with the CHANGEPROFs.
            profs.addAll(_weaponProfsInTarget(dataset.weaponProfs, t.substring(5), changes).map((w) => w.getDisplayName()));
          }
        }
      }
    } catch (_) {}
    return profs;
  }

  /// FP-167a: the bonus weapons the PCG's sourced WEAPONPROF lines restore,
  /// as Java's PCGVer2Parser.parseWeaponProficienciesLine: the SOURCE is
  /// the character's race (TYPE RACE), a template it has (PCTEMPLATE, by
  /// key) or a class it has (PCCLASS, by key); its WEAPONBONUS choice (Java
  /// ListKey.ADD of WeaponProf, from the race, template or class
  /// WeaponbonusToken) takes each WEAPON named that is a weapon
  /// proficiency of the data (by key), into BonusWeaponProfFacet. Names, as
  /// the data's lines.
  List<String> bonusWeaponProfChoices() {
    final ds = _dataset;
    if (ds is! DataSet) return const [];
    return [
      for (final p in bonusWeaponProfPicks())
        for (final w in p.profs) w.getDisplayName(),
    ];
  }

  /// FP-167b: the bonus weapon picks per source, as Java's getBonusWeaponProfs
  /// for the race, each template and each class, in that order (Java's
  /// appendWeaponProficiencyLines): the source's tag (RACE, PCTEMPLATE or
  /// PCCLASS), its key and the weapon proficiencies picked, from the PCG's
  /// sourced lines ([bonusWeaponProfChoices]' rules). Empty without data.
  List<({String type, String key, List<WeaponProf> profs})> bonusWeaponProfPicks() {
    final ds = _dataset;
    if (ds is! DataSet) return const [];
    final lines = _data['weaponProfSourceLines'] as List? ?? const [];
    if (lines.isEmpty) return const [];
    final sources = _saSources(ds);
    final picks = <CDOMObject, List<WeaponProf>>{};
    for (final l in lines) {
      final text = '$l';
      final close = text.indexOf(']');
      if (close < 0) continue;
      final src = RegExp(r'SOURCE:\[TYPE:([^|\]]*)\|NAME:([^\]]*)\]', caseSensitive: false).firstMatch(text.substring(close));
      if (src == null) continue;
      final type = src.group(1)!.toUpperCase(), name = src.group(2)!;
      final Object? owner = switch (type) {
        'RACE' => sources.whereType<Race>().firstOrNull,
        'PCTEMPLATE' => sources.whereType<PCTemplate>().where((t) => t.getKeyName().toLowerCase() == name.toLowerCase()).firstOrNull,
        'PCCLASS' => sources.whereType<PCClass>().where((c) => c.getKeyName().toLowerCase() == name.toLowerCase()).firstOrNull,
        _ => null,
      };
      if (owner is! CDOMObject || owner.getSafeListFor(ListKey.getConstant<String>('WEAPON_BONUS_LIST')).isEmpty) continue;
      final list = picks.putIfAbsent(owner, () => <WeaponProf>[]);
      for (final m in RegExp(r'WEAPON:([^|\]]+)').allMatches(text.substring(0, close))) {
        final key = EntityEncoder.decode(m.group(1)!.trim()).toLowerCase();
        final wp = ds.weaponProfs.where((w) => w.getKeyName().toLowerCase() == key).firstOrNull;
        if (wp != null && !list.contains(wp)) list.add(wp);
      }
    }
    String tag(Object o) => o is Race ? 'RACE' : o is PCTemplate ? 'PCTEMPLATE' : 'PCCLASS';
    return [
      for (final kind in const ['RACE', 'PCTEMPLATE', 'PCCLASS'])
        for (final o in sources)
          if (o is CDOMObject && picks.containsKey(o) && tag(o) == kind && picks[o]!.isNotEmpty)
            (type: kind, key: o.getKeyName(), profs: picks[o]!),
    ];
  }

  /// FP-85: the armour proficiencies granted (AUTO:ARMORPROF): names of
  /// ARMORPROF lines, and `ARMORTYPE=x` for every armour of type x, as Java's
  /// ArmorProfProvider.
  /// FP-150: the templates' grants too (Java's ArmorProfProvider is on any
  /// object, FP-121 read them), kept until the character changes.
  Set<String> getArmorProficiencies() =>
      (_armorProfCache ??= {})['AUTO_ARMORPROF'] ??= _autoProfGrants('AUTO_ARMORPROF', templates: true);

  /// FP-85: the shield proficiencies granted (AUTO:SHIELDPROF), as
  /// [getArmorProficiencies] with `SHIELDTYPE=x`.
  Set<String> getShieldProficiencies() =>
      (_armorProfCache ??= {})['AUTO_SHIELDPROF'] ??= _autoProfGrants('AUTO_SHIELDPROF', templates: true);

  /// FP-85: whether the character is proficient with armour or a shield
  /// [eq], as Java's ArmorProfProvider / ShieldProfProvider: its
  /// PROFICIENCY (the item's key when it names none) is granted by name, or
  /// one granted ARMORTYPE= / SHIELDTYPE= types are all the item's types.
  bool isProficientWithArmorOrShield(CDOMObject eq) {
    final shield = eq.getSafeListFor(ListKey.getConstant<String>('TYPE'))
        .any((t) => t.toString().toUpperCase() == 'SHIELD');
    final grants = shield ? getShieldProficiencies() : getArmorProficiencies();
    final typePrefix = shield ? 'SHIELDTYPE=' : 'ARMORTYPE=';
    // PROFICIENCY:ARMOR|x / SHIELD|x is kept as targetArea (generic loader).
    var prof = eq.getString(StringKey.targetArea) ?? '';
    if (prof.isEmpty) prof = eq.getKeyName();
    final types = {
      for (final t in eq.getSafeListFor(ListKey.getConstant<String>('TYPE'))) t.toString().toUpperCase(),
    };
    for (final g in grants) {
      final u = g.toUpperCase();
      if (u == 'ALL') return true;
      // Java's ArmorProfToken takes ARMORTYPE= and ARMORTYPE. (FP-150).
      if (u.startsWith(typePrefix) || u.startsWith(typePrefix.replaceFirst('=', '.'))) {
        if (u.substring(typePrefix.length).split('.').every(types.contains)) return true;
      } else if (u == prof.toUpperCase()) {
        return true;
      }
    }
    return false;
  }

  /// FP-85: the `AUTO:<kind>PROF` entries ([listKey]) granted from the race,
  /// the classes, their level lines up to the level held, the selected
  /// abilities and every ability those grant (Java's ability grants on a
  /// level line included). %LIST is the granting selection's choices.
  Set<String> _autoProfGrants(String listKey, {bool templates = false}) {
    final out = <String>{};
    final dataset = _dataset;
    final seen = <String>{};
    void walk(dynamic obj, List<String> choices) {
      if (obj == null) return;
      try {
        final wp = (obj as dynamic).getSafeListFor(ListKey.getConstant<String>(listKey)) as List?;
        for (final p in wp ?? const []) {
          if (p is! String) continue;
          if (p.toUpperCase() == '%LIST') {
            out.addAll(choices);
          } else {
            out.add(p);
          }
        }
      } catch (_) {}
      try {
        if (dataset is DataSet) {
          for (final ability in _grantedAbilities(obj, dataset, seen)) {
            walk(ability, const []);
          }
        }
      } catch (_) {}
    }

    try {
      walk(_raceRef.get(), const []);
      if (dataset != null) {
        final classLevels = _data['classLevels'] as List? ?? [];
        final usedKeys = <String>{};
        for (final l in classLevels) {
          if (l is! Map) continue;
          final key = l['classKey'] as String? ?? '';
          if (!usedKeys.add(key)) continue;
          for (final cls in (dataset as dynamic).classes as List? ?? []) {
            if ((cls as dynamic).getKeyName() != key) continue;
            walk(cls, const []);
            if (cls is PCClass) {
              final lvl = classLevels.where((x) => x is Map && x['classKey'] == key).length;
              for (final cl in classLevelsUpTo(cls, lvl)) {
                walk(cl, const []);
              }
            }
          }
        }
        final selectedAbilities = _data['selectedAbilities'] as Map? ?? {};
        for (final e in selectedAbilities.entries) {
          if (e.value is! List || dataset is! DataSet) continue;
          for (final stored in e.value as List) {
            final st = stored.toString();
            final ab = dataset.findSelectedAbility(e.key as String, st);
            final bar = st.indexOf('|');
            final choices = bar < 0
                ? const <String>[]
                : [for (final c in st.substring(bar + 1).split(',')) if (c.trim().isNotEmpty) c.trim()];
            if (ab != null) walk(ab, choices);
          }
        }
        if (templates && dataset is DataSet) {
          final byKey = {for (final t in dataset.templates) t.getKeyName(): t};
          for (final k in getAppliedTemplateKeys()) {
            walk(byKey[k], const []);
          }
        }
      }
    } catch (_) {}
    return out;
  }

  /// FP-85: the proficiencies in [all] that have every type in [types]
  /// (dot-separated), as Java's TYPE= reference.
  static Iterable<CDOMObject> _ofTypes(List<CDOMObject> all, String types) {
    final want = [for (final t in types.split('.')) if (t.isNotEmpty) t.toUpperCase()];
    return all.where((w) {
      final have = {
        for (final t in w.getSafeListFor(ListKey.getConstant<String>('TYPE'))) t.toString().toUpperCase(),
      };
      return want.isNotEmpty && want.every(have.contains);
    });
  }

  /// FP-167a: the CHANGEPROFs of every object the character has (Java
  /// ChangeProfFacet), as (source, type): a source is a proficiency's key or
  /// `TYPE.x` / `TYPE=x`.
  List<(String, String)> _changeProfs(DataSet ds) => [
        for (final o in _saSources(ds))
          if (o is CDOMObject)
            for (final c in o.getSafeListFor(ListKey.getConstant<String>('CHANGE_PROF')))
              if (c.contains('=')) (c.substring(0, c.lastIndexOf('=')), c.substring(c.lastIndexOf('=') + 1)),
      ];

  /// FP-167a: Java ChangeProfFacet.getWeaponProfsInTarget for a TYPE grant
  /// ([types] as `a.b`): the proficiencies of those types, less the sources
  /// of every CHANGEPROF to another type, plus the sources of those to this
  /// one (a CHANGEPROF's type is a single type, so only a single-type grant
  /// can match it). So `CHANGEPROF:Longsword=Simple` makes AUTO:WEAPONPROF|
  /// TYPE=Simple give Longsword and TYPE=Martial not.
  static List<CDOMObject> _weaponProfsInTarget(
      List<CDOMObject> all, String types, List<(String, String)> changes) {
    final out = _ofTypes(all, types).toList();
    if (changes.isEmpty) return out;
    final want = [for (final t in types.split('.')) if (t.isNotEmpty) t.toUpperCase()];
    final added = <CDOMObject>[];
    for (final (src, type) in changes) {
      final u = src.toUpperCase();
      final contained = u.startsWith('TYPE.') || u.startsWith('TYPE=')
          ? _ofTypes(all, src.substring(5)).toList()
          : [for (final w in all) if (w.getKeyName().toLowerCase() == src.toLowerCase()) w];
      if (want.length == 1 && want.single == type.toUpperCase()) {
        added.addAll(contained);
      } else {
        out.removeWhere(contained.contains);
      }
    }
    return [...added, ...out];
  }

  /// Whether the character is proficient with [weaponTypes] (TYPE list from the item).
  bool isWeaponProficient(List<String> weaponTypes) =>
      isWeaponProficientByName(weaponTypes, '');

  /// Proficiency check that also matches by the weapon's display name.
  /// PCG WEAPONPROF lists store individual weapon names (e.g. "Greatsword"),
  /// while the dataset TYPE list has category names ("Martial", "Slashing").
  /// Both are checked so that either a matching type category or matching
  /// weapon name grants proficiency.
  bool isWeaponProficientByName(List<String> weaponTypes, String weaponName) {
    final profs = getWeaponProficiencies();
    // Check by weapon display name: strip trailing " +N" enhancement suffix.
    if (weaponName.isNotEmpty) {
      final name = weaponName.toLowerCase();
      final base = name.replaceAll(RegExp(r'\s*\+\d+\s*$'), '').trim();
      for (final p in profs) {
        final pl = p.toLowerCase();
        if (pl == name || pl == base) return true;
        // Partial prefix match: prof "Greatsword" matches weapon "Greatsword +2"
        if (name.startsWith(pl) && pl.length >= 3) return true;
      }
    }
    // Check by TYPE category (Martial, Simple, Exotic, etc.)
    for (final t in weaponTypes) {
      if (profs.contains(t)) return true;
      if (profs.any((p) => p.toLowerCase() == t.toLowerCase())) return true;
    }
    return false;
  }

  /// Caster level for a spell class (by key or name), as Java's
  /// PCCasterLevelClassTermEvaluator with getTotalCasterLevelWithSpellBonus
  /// (FP-68). The class level counts only when no BONUS:CASTERLEVEL names the
  /// class; BONUS:PCLEVEL (to the class or `TYPE.<spell type>`) adds; then the
  /// CASTERLEVEL bonuses to the class, `CLASS.<key>`, `TYPE.<spell type>` and
  /// ALLSPELLS. Before, BONUS:CASTERLEVEL|Wizard|CL was counted twice
  /// (totalInt plus totalIntWithAll, which already holds it): a Wizard 2 had
  /// CL 4. A prestige class's `CASTERLEVEL:<class>` token adds its levels as
  /// before. A name that is no class taken gets its CASTERLEVEL bonuses only.
  /// FP-197f: at least 1, as Java.
  int getCasterLevel(String classOrSchool) {
    final counts = <String, int>{};
    for (final l in (_data['classLevels'] as List? ?? const [])) {
      if (l is Map) {
        final k = l['classKey'] as String? ?? '';
        counts[k] = (counts[k] ?? 0) + 1;
      }
    }
    dynamic spClass;
    final classes = (_dataset as dynamic)?.classes as List? ?? const [];
    final want = classOrSchool.toUpperCase();
    for (final c in classes) {
      final k = ((c as dynamic).getKeyName() as String? ?? '').toUpperCase();
      final n = ((c as dynamic).getDisplayName() as String? ?? '').toUpperCase();
      if (k == want || n == want) {
        spClass = c;
        break;
      }
    }
    int bonus(String cat, String target) => _bonusAcc.totalInt(cat, target);
    // FP-197f: as Java's tallyCasterlevelBonuses (PlayerCharacter
    // 4067-4070), which every class caster level ends in (also with no
    // spell, getTotalCasterLevelWithSpellBonus 3773-3776): at least 1.
    int floor1(int cl) => cl <= 0 ? 1 : cl;
    if (spClass == null) {
      return floor1(bonus('CASTERLEVEL', want) + bonus('PCLEVEL', want));
    }
    final key = (spClass as dynamic).getKeyName() as String? ?? classOrSchool;
    final ownLevel = counts[key] ?? 0;
    var spellType = ((spClass as dynamic).getSpellType() as String? ?? '').trim();
    if (spellType.toUpperCase() == 'NONE') spellType = '';
    var pcBonus = bonus('PCLEVEL', key);
    if (spellType.isNotEmpty) pcBonus += bonus('PCLEVEL', 'TYPE.$spellType');
    final castBonus = bonus('CASTERLEVEL', key);
    final iClass = castBonus == 0 ? ownLevel : 0;
    var spellBonus = castBonus + bonus('CASTERLEVEL', 'CLASS.$key') + bonus('CASTERLEVEL', 'ALLSPELLS');
    if (spellType.isNotEmpty) spellBonus += bonus('CASTERLEVEL', 'TYPE.$spellType');
    // CASTERLEVEL:<class> on a prestige class (the port's token): its levels.
    var granted = 0;
    for (final cls in classes) {
      final lvl = counts[(cls as dynamic).getKeyName() as String? ?? ''] ?? 0;
      if (lvl == 0) continue;
      try {
        final grants = (cls as dynamic)
            .getSafeListFor(ListKey.getConstant<String>('CASTERLEVEL_GRANTS')) as List? ?? const [];
        for (final g in grants) {
          if (g is String && g.toUpperCase() == key.toUpperCase()) granted += lvl;
        }
      } catch (_) {}
    }
    return floor1(iClass + pcBonus + spellBonus + granted);
  }

  /// Bonus ranks to a specific skill from BONUS:SKILLRANK.
  int getSkillRankBonus(String skillName) =>
      _bonusAcc.totalInt('SKILLRANK', skillName) +
      _bonusAcc.totalIntWithAll('SKILLRANK', skillName);

  /// Miscellaneous skill bonus from BONUS:SKILL (circumstance, competence, etc).
  int getSkillMiscBonus(String skillName) =>
      _bonusAcc.totalInt('SKILL', skillName) +
      _bonusAcc.totalIntWithAll('SKILL', skillName);

  /// Movement speed bonus from BONUS:MOVEADD|TYPE.Walk|N.
  Map<String, int> getMovementBonuses() {
    final result = <String, int>{};
    // The BonusAccumulator stores category='MOVEADD', target='TYPE.Walk' etc.
    for (final moveType in ['TYPE.Walk', 'Walk', 'TYPE.Fly', 'Fly',
                             'TYPE.Swim', 'Swim', 'TYPE.Burrow', 'Burrow',
                             'TYPE.Climb', 'Climb']) {
      final bonus = _bonusAcc.totalInt('MOVEADD', moveType);
      if (bonus != 0) {
        final label = moveType.startsWith('TYPE.') ? moveType.substring(5) : moveType;
        result[label] = (result[label] ?? 0) + bonus;
      }
    }
    return result;
  }

  /// Innate spells collected from race and its AUTO_ABILITIES chain.
  List<String> getInnateSpells() {
    final result = <String>[];
    _collectChainInnateSpells(_raceRef.get(), _dataset, result, {});
    return result;
  }

  void _collectChainInnateSpells(
      dynamic obj, dynamic dataset, List<String> out, Set<String> seen) {
    if (obj == null) return;
    try {
      final list = (obj as dynamic)
          .getSafeListFor(ListKey.getConstant<String>('INNATE_SPELLS')) as List?;
      if (list != null) for (final s in list) { if (s is String) out.add(s); }
    } catch (_) {}
    try {
      if (dataset is DataSet) {
        for (final ability in _grantedAbilities(obj, dataset, seen)) {
          _collectChainInnateSpells(ability, dataset, out, seen);
        }
      }
    } catch (_) {}
  }

  // ---- Innate spells, FP-185 (Java's race spell class) --------------------

  List<InnateSpell>? _innateCache;

  /// FP-197a: the equipped items and their EQMODs, as the bonus pass found
  /// them (Java's ActiveEquipmentFacet and ActiveEqModFacet, which feed
  /// EquipmentConsolidationFacet, so CDOMObjectFacet and SpellsFacet).
  List<Object> _activeEquipObjects = const [];

  /// The character's innate spells as Java's ActiveSpellsFacet.process
  /// (112-133): every SPELLS token of every object it has (Java
  /// SpellsFacet over CDOMObjectSourceFacet; here [_saSources] and its
  /// classes' level lines up to their level), each spell whose token's
  /// PRExxx pass (getQualifiedSet), owned by the race at level 0 in the
  /// token's book. TIMES is worked out now (ATWILL is -1, At Will);
  /// TIMEUNIT defaults to "Day" (SpellsFacet 75-79). Sorted as Java's
  /// CharacterSpell.compareTo: by spell, then fixed caster level (none
  /// first). FP-197a: and the equipped items' and their EQMODs' SPELLS
  /// (Java FacetInitialization 173-177).
  List<InnateSpell> innateSpells() {
    final cached = _innateCache;
    if (cached != null) return cached;
    final ds = _dataset;
    if (ds is! DataSet) return const [];
    final out = <InnateSpell>[];
    try {
      final ctx = _grantPrereqCtx(ds);
      final levels = _saClassLevels(ds);
      final sources = <Object>[..._saSources(ds), ..._activeEquipObjects];
      for (final e in levels.entries) {
        for (var l = 1; l <= e.value; l++) {
          try {
            sources.add(e.key.getOriginalClassLevel(l));
          } catch (_) {}
        }
      }
      final seen = Set<Object>.identity();
      for (final src in sources) {
        if (src is! CDOMObject || !seen.add(src)) continue;
        for (final raw in src.getSafeListFor(ListKey.getConstant<String>('INNATE_SPELLS'))) {
          final tok = SpellsToken.parse(raw);
          if (tok == null) continue;
          var ok = true;
          for (final t in tok.prereqs) {
            final pre = ParsedPrereq.parse(t);
            try {
              if (pre != null && !judgePre(pre, ctx, _operand())) ok = false;
            } catch (_) {
              ok = false; // Java PrereqHandler.passes: a PRE that throws fails
            }
          }
          if (!ok) continue;
          final times = _innateFormula(tok.times);
          for (final (:name, :dc) in tok.spells) {
            final spell = _spellNamed(ds, name);
            if (spell == null) continue;
            out.add(InnateSpell(spell, tok.book, times, tok.timeUnit ?? 'Day', tok.casterLevel, dc, src));
          }
        }
      }
    } catch (_) {}
    // Java's sort is stable: equal entries keep the order found.
    final found = Map<InnateSpell, int>.identity();
    for (var i = 0; i < out.length; i++) {
      found[out[i]] = i;
    }
    out.sort((a, b) {
      final c = _compareInnate(a, b);
      return c != 0 ? c : found[a]!.compareTo(found[b]!);
    });
    return _innateCache = out;
  }

  /// FP-197g: Java's CharacterSpell.compareTo (798) for two race-owned
  /// innate spells: the spell, the fixed caster level (none first); the
  /// owner is the race for both; then their one SpellInfo's compareTo: the
  /// book, the level (0 for both), the times, the time unit, the fixed DC
  /// (none first). Before, it stopped at the caster level, so two entries
  /// of a spell at the same level kept the order they were found in.
  static int _compareInnate(InnateSpell a, InnateSpell b) {
    int nullsFirst(String? x, String? y) =>
        x == null ? (y == null ? 0 : -1) : (y == null ? 1 : x.compareTo(y));
    // R1 N2: Java's PObject.compareTo is compareToIgnoreCase on the key.
    var c = a.spell.getKeyName().toLowerCase().compareTo(b.spell.getKeyName().toLowerCase());
    if (c == 0) c = nullsFirst(a.casterLevelFormula, b.casterLevelFormula);
    if (c == 0) c = a.book.compareTo(b.book);
    if (c == 0) c = a.times.compareTo(b.times);
    if (c == 0) c = a.timeUnit.compareTo(b.timeUnit);
    if (c == 0) c = nullsFirst(a.dcFormula, b.dcFormula);
    return c;
  }

  /// The spell keyed (or named) [name], case ignored.
  static Spell? _spellNamed(DataSet ds, String name) {
    final lower = name.trim().toLowerCase();
    for (final sp in ds.spells) {
      if (sp.getKeyName().toLowerCase() == lower) return sp;
    }
    for (final sp in ds.spells) {
      if (sp.getDisplayName().toLowerCase() == lower) return sp;
    }
    return null;
  }

  /// [formula] worked out for the character (Java getVariableValue(f, ""));
  /// the ATWILL constant is -1 (PCCastTimesAtWillTermEvaluator).
  int _innateFormula(String formula) {
    final f = formula.replaceAll(RegExp(r'\bATWILL\b', caseSensitive: false), '(-1)');
    try {
      final v = FormulaEvaluator.evaluate(f, _buildFormulaCtx(statTotals: true));
      return v.isFinite ? v.toInt() : 0;
    } catch (_) {
      return 0;
    }
  }

  /// [s]'s caster level as Java's getCasterLevelForSpell for a race-owned
  /// spell (PCCasterLevelRaceTermEvaluator, getTotalCasterLevelWithSpellBonus
  /// 3732-3950): the token's CASTERLEVEL worked out when given (not below
  /// 0); else, from 0, BONUS:CASTERLEVEL to `RACE.<key>`, ALLSPELLS,
  /// `SPELL.<spell>` and the spell's SCHOOL./SUBSCHOOL./DESCRIPTOR.; as
  /// Java, only ALLSPELLS and SCHOOL. may be below 0. Added up: Java's
  /// bonus types, .RESET and the `DOMAIN.<list>` bonuses are not applied.
  /// At least 1 (tallyCasterlevelBonuses).
  int innateCasterLevel(InnateSpell s) {
    final f = s.casterLevelFormula;
    if (f != null) {
      final v = _innateFormula(f);
      return v < 0 ? 0 : v;
    }
    int b(String target, {bool negative = false}) {
      final v = _bonusAcc.totalInt('CASTERLEVEL', target);
      return v > 0 || (negative && v < 0) ? v : 0;
    }
    // FP-185 R1: PCCasterLevelRaceTermEvaluator passes "RACE." + the key
    // as classOrRace, so the bonus is to RACE.<key>, and getTotal-
    // CasterLevelWithSpellBonus adds no CLASS. form for a "RACE." name.
    final race = _raceRef.get();
    final raceKey = race is CDOMObject ? race.getKeyName() : '';
    var cl = (raceKey.isEmpty ? 0 : b('RACE.$raceKey')) +
        b('ALLSPELLS', negative: true) + b('SPELL.${s.spell.getKeyName()}');
    for (final x in _spellList(s.spell, StringKey.genre)) {
      cl += b('SCHOOL.$x', negative: true);
    }
    for (final x in _spellList(s.spell, StringKey.setting)) {
      cl += b('SUBSCHOOL.$x');
    }
    for (final x in _spellList(s.spell, StringKey.dataFormat)) {
      cl += b('DESCRIPTOR.$x');
    }
    // FP-185 R1: tallyCasterlevelBonuses (PlayerCharacter 4067-4070):
    // "Casterlevel must be at least 1" (35e_Jango's Light and Detect Magic,
    // TEST-67 with no CASTERLEVEL, are 1).
    return cl <= 0 ? 1 : cl;
  }

  /// [s]'s DC as Java's getDC(Spell, CharacterSpell, SpellInfo) 8251 for a
  /// race-owned spell: the token's DC worked out when given; else
  /// SPELLBASEDC at level 0 with no class (BASESPELLSTAT 0) and the DC
  /// bonuses to ALLSPELLS, `SPELL.<spell>`, TYPE. and the spell's schools
  /// and descriptors. Not done: the base DC is 10, not the game mode's
  /// SPELLBASEDC, and the spell's own SPELLSTAT (not loaded) is not added.
  int innateDC(InnateSpell s) {
    final f = s.dcFormula;
    if (f != null) return _innateFormula(f);
    int b(String target) => _bonusAcc.totalInt('DC', target);
    var dc = 10 + b('ALLSPELLS') + b('SPELL.${s.spell.getKeyName()}') + b('TYPE.');
    for (final x in _spellList(s.spell, StringKey.genre)) {
      dc += b('SCHOOL.$x');
    }
    for (final x in _spellList(s.spell, StringKey.setting)) {
      dc += b('SUBSCHOOL.$x');
    }
    for (final x in _spellList(s.spell, StringKey.dataFormat)) {
      dc += b('DESCRIPTOR.$x');
    }
    return dc;
  }

  /// A spell's SCHOOL/SUBSCHOOL/DESCRIPTOR as a list (the loader keeps the
  /// text as written, '|' between entries).
  static List<String> _spellList(Spell spell, StringKey k) =>
      [for (final x in (spell.getString(k) ?? '').split(RegExp(r'[|,]'))) if (x.trim().isNotEmpty) x.trim()];

  /// FP-140: the rule contexts' view of the character (PREWEAPONPROF,
  /// the PREVAR export fallback).
  late final PrereqCharacterHooks prereqHooks = PrereqCharacterHooks(
    weaponProfs: weaponProfsForPrereq,
    weaponProfIsType: weaponProfIsType,
    exportVariable: prereqExportVariable,
    // Java PreTotalABTester: baseAttackBonus() + COMBAT|EPICAB. FP-158:
    // _babTotal() as Java's baseAttackBonus (a companion's COPYMASTER BAB
    // counts), not COMBAT|BASEAB alone.
    baseAttackTotal: () => _babTotal() + _bonusAcc.totalInt('COMBAT', 'EPICAB'),
    deityWeapons: deityWeaponsForPrereq,
    gender: genderForPrereq,
    hands: getHands,
    deityAlignment: deityAlignmentForPrereq,
    spellBookClassCount: spellBookClassCountForPrereq,
  );

  /// FP-168: the gender as Java's Gender name for PREGENDER: the PCG's
  /// "M" and "F" read as Male and Female (PCGVer2Parser.parseGenderLine),
  /// Male when none is set (Gender.getDefaultValue). Template GENDERLOCK is
  /// not applied here (GenderFacet.findTemplateGender; not ported).
  String genderForPrereq() {
    final g = getGender().trim();
    return switch (g) { '' => 'Male', 'M' => 'Male', 'F' => 'Female', _ => g };
  }

  /// FP-168: the character's hands, as Java HandsFacet: the race's HANDS
  /// (IntegerKey.CREATURE_HANDS, 2 when it does not say), a template's
  /// HANDS in its place.
  int getHands() {
    final key = CDOMObjectKey.getConstant<int>('CREATURE_HANDS');
    var hands = 2;
    final race = _raceRef.get();
    if (race != null) {
      final h = (race as dynamic).getSafeObject(key);
      if (h is int) hands = h;
    }
    final ds = _dataset;
    if (ds is DataSet) {
      final byKey = {for (final t in ds.templates) t.getKeyName(): t};
      final templates = _walkedTemplates ??
          [for (final k in getAppliedTemplateKeys()) if (byKey[k] case final PCTemplate t) t];
      for (final t in templates) {
        final h = t.getSafeObject(key);
        if (h is int) hands = h;
      }
    }
    return hands;
  }

  /// FP-168: the deity's alignment for PREDEITYALIGN (its ALIGN, as
  /// [_spellProhibition] reads it); '' with no deity; null when the game
  /// mode has no alignment (Java's ALIGNMENTFEATURE: the PRE passes).
  String? deityAlignmentForPrereq() {
    final ds = _dataset;
    if (ds is! DataSet) return null;
    final gm = SystemCollections.getGameModeNamed(getGameMode());
    if (gm != null && !gm.isAlignmentFeatureEnabled()) return null;
    final key = getDeityKey();
    if (key.isEmpty) return '';
    final d = ds.findDeity(key);
    if (d == null) return '';
    return d.getSafeListFor(ListKey.getConstant<String>('ALIGN_ALLOWED')).firstOrNull ?? '';
  }

  /// FP-168: the character's classes whose SPELLBOOK is [usesBook], for
  /// PRESPELLBOOK (Java's display.getClassSet(), ObjectKey.SPELLBOOK,
  /// false when the class does not say).
  int spellBookClassCountForPrereq(bool usesBook) {
    final ds = _dataset;
    if (ds is! DataSet) return 0;
    var n = 0;
    for (final k in _classLevelCounts().keys) {
      final c = ds.findClass(k);
      if (c == null) continue;
      if ((c.getSafeObject(CDOMObjectKey.getConstant<bool>('SPELLBOOK')) == true) == usesBook) n++;
    }
    return n;
  }

  /// FP-140 review F1: the deity's DEITYWEAP proficiencies (Java
  /// ListKey.DEITYWEAPON), null with no deity.
  List<String>? deityWeaponsForPrereq() {
    final ds = _dataset;
    final key = getDeityKey();
    if (key.isEmpty || ds is! DataSet) return null;
    final d = ds.findDeity(key);
    if (d == null) return null;
    final w = d.getString(StringKey.nameText) ?? '';
    return [for (final s in w.split('|')) if (s.trim().isNotEmpty) s.trim()];
  }

  /// FP-167a: the weapon proficiencies as Java's WEAPONPROFS export
  /// (CharacterDisplay.getSortedWeaponProfs: a TreeSet by WeaponProf.compareTo,
  /// the key with case ignored), as names. Two names with keys equal but for
  /// case are one proficiency, as in the TreeSet.
  List<String> getSortedWeaponProficiencies() => [for (final r in _sortedWeaponProfRows()) r.name];

  /// FP-167b: the keys of [getSortedWeaponProficiencies], in its order, for
  /// the PCG's WEAPONPROF lines (Java appendWeaponProficiencyLines writes
  /// getSortedWeaponProfs' keys); a name with no data line is its own key.
  /// Null without data.
  List<String>? sortedWeaponProfKeys() =>
      _dataset is DataSet ? [for (final r in _sortedWeaponProfRows()) r.key] : null;

  List<({String key, String name})> _sortedWeaponProfRows() {
    final ds = _dataset;
    final keyOf = <String, String>{
      if (ds is DataSet)
        for (final w in ds.weaponProfs) w.getDisplayName().toLowerCase(): w.getKeyName(),
    };
    final byKey = <String, ({String key, String name})>{};
    for (final n in getWeaponProficiencies()) {
      final k = keyOf[n.toLowerCase()] ?? n;
      byKey.putIfAbsent(k.toLowerCase(), () => (key: k, name: n));
    }
    return byKey.values.toList()
      ..sort((a, b) => a.key.toLowerCase().compareTo(b.key.toLowerCase()));
  }

  bool _inPrereqProfs = false;
  List<String> _lastPrereqProfs = const [];

  /// FP-140: the character's weapon proficiencies for PREWEAPONPROF, as
  /// Java's getWeaponProfSet: [getWeaponProficiencies] plus the natural
  /// weapons' (NaturalWeaponProfFacet: NATURALATTACKS makes a proficiency
  /// of TYPE Natural for each). They come from the grants, whose PREs may
  /// ask for them: asked again while they are being worked out, the last
  /// list answers.
  List<String> weaponProfsForPrereq() {
    if (_inPrereqProfs) return _lastPrereqProfs;
    _inPrereqProfs = true;
    try {
      // Java's PreWeaponProfTester looks the PRE's text up as a key; since
      // FP-85 [getWeaponProficiencies] gives names ("Bastard Sword" for KEY
      // "Sword (Bastard)" in Pathfinder), so each is given by its key. One
      // entry per proficiency, so a TYPE count counts each once.
      final ds = _dataset;
      final keyOf = <String, String>{
        if (ds is DataSet)
          for (final w in ds.weaponProfs) w.getDisplayName().toLowerCase(): w.getKeyName(),
      };
      return _lastPrereqProfs = {
        for (final n in getWeaponProficiencies()) keyOf[n.toLowerCase()] ?? n,
        for (final a in getNaturalAttacks()) _naturalAttackName(a),
      }.where((s) => s.isNotEmpty).toList();
    } finally {
      _inPrereqProfs = false;
    }
  }

  /// FP-167b: the natural weapons the character holds as gear but not in
  /// the active equip set (lower case base items). Java adds a race's
  /// natural weapons to the equipment (NaturalEquipmentFacet, active with
  /// the equipped ones: FacetInitialization 123-125), so a natural attack
  /// loses its proficiency only when its item is in the gear and the active
  /// set does not hold it (35e CloudGiantHalfDragon's Thrown Rock). The
  /// port puts no natural weapon into a new character's gear, so one with
  /// no such item keeps it (review F1). Empty without set lines. A base
  /// item is the CUSTOMIZATION BASEITEM, else the name without its
  /// "(Natural/...)" part.
  Set<String> _inactiveNaturalItems() {
    if (EquipSets.entries(_data).isEmpty) return const {};
    String baseOf(Map g, String name) {
      final b = g['baseItem'] as String?;
      return ((b != null && b.isNotEmpty) ? b : name.replaceFirst(RegExp(r'\s*\(Natural/[^)]*\)$', caseSensitive: false), ''))
          .toLowerCase();
    }
    final byName = <String, Map>{};
    final inGear = <String>{};
    for (final g in (_data['gear'] as List? ?? const [])) {
      if (g is! Map) continue;
      for (final k in [g['key'], g['name']]) {
        if (k is String && k.isNotEmpty) byName[k.toLowerCase()] = g;
      }
      final n = (g['name'] ?? g['key'] ?? '') as String;
      if (n.isNotEmpty) inGear.add(baseOf(g, n));
    }
    for (final e in EquipSets.activeLines(_data)) {
      final v = (e['value'] as String? ?? '').trim();
      if (v.isNotEmpty) inGear.remove(baseOf(byName[v.toLowerCase()] ?? const {}, v));
    }
    return inGear;
  }

  /// The weapon's name in a [getNaturalAttacks] entry. The loader keeps
  /// those as `name:count:damage` (NATURALATTACKS `Claw,types,*2,1d4` is
  /// `Claw:2:1d4`), so the name is what is left without the last two parts.
  /// Before, the name was cut at ',', which those entries do not have, so a
  /// claw was the proficiency "Claw:2:1d4" and no PREWEAPONPROF named it.
  static String _naturalAttackName(String def) {
    var s = def;
    for (var k = 0; k < 2; k++) {
      final i = s.lastIndexOf(':');
      if (i < 0) break;
      s = s.substring(0, i);
    }
    return s.trim();
  }

  /// FP-140: Java PreWeaponProfTester's type test: the proficiency's TYPE
  /// (a natural weapon's is Natural), else the item of that name's.
  bool weaponProfIsType(String prof, String type) {
    final ds = _dataset;
    final p = prof.toLowerCase();
    if (ds is DataSet) {
      for (final w in ds.weaponProfs) {
        if (w.getKeyName().toLowerCase() == p || w.getDisplayName().toLowerCase() == p) {
          if (_ofTypes([w], type).isNotEmpty) return true;
          break;
        }
      }
    }
    for (final a in getNaturalAttacks()) {
      if (_naturalAttackName(a).toLowerCase() == p) {
        return type.toUpperCase() == 'NATURAL';
      }
    }
    if (ds is DataSet) {
      for (final e in ds.equipment) {
        if (e.getKeyName().toLowerCase() == p) return e.isType(type);
      }
    }
    return false;
  }

  /// FP-140: Java's export-token fallback for a PREVAR name that is no
  /// variable (VariableProcessor ~553, getExportVariable). The one kind the
  /// data uses is BonusToken (`BONUS.<category>.<name>.<bucket>...`): TOTAL
  /// is the total, a bucket is the bonus of that type, `!` subtracts,
  /// MIN=/MAX= bound the last value, DEC= the decimals; the value is
  /// truncated. Other names: null.
  double? prereqExportVariable(String term) {
    final parts = term.split('.');
    if (parts.length < 3 || parts[0].toUpperCase() != 'BONUS') return null;
    final cat = parts[1], name = parts[2];
    var total = 0.0, last = 0.0;
    var decimals = 0;
    for (var i = 3; i < parts.length; i++) {
      var b = parts[i];
      if (b.startsWith('MIN=')) {
        final x = double.tryParse(b.substring(4)) ?? 0;
        if (last < x) total -= last - x;
        continue;
      }
      if (b.startsWith('MAX=')) {
        final x = min(double.tryParse(b.substring(4)) ?? 0, last);
        total -= last - x;
        last = 0;
        continue;
      }
      var sign = 1;
      if (b.startsWith('!')) {
        sign = -1;
        b = b.substring(1);
      }
      if (b == 'TOTAL') {
        last = _bonusAcc.total(cat, name);
      } else if (b.startsWith('DEC=')) {
        // Java adds the last value again here (no continue).
        decimals = int.tryParse(b.substring(4)) ?? 0;
      } else {
        last = _bonusAcc.totalOfType(cat, name, b);
      }
      total += last * sign;
    }
    final f = pow(10, decimals).toInt();
    return ((total * f).truncate() ~/ f).toDouble();
  }

  /// FP-116: the definition of the natural attack [name] (Java
  /// NaturalattacksLst: "Name,Types,Count,Damage", a '*' before the count
  /// meaning no BAB progression), from the race, the applied templates and
  /// the abilities the character has; null when none has it.
  ///
  /// FP-120: with [secondary] set, only a definition after the first of its
  /// list (Java makes the first one "Natural/Primary", the rest
  /// "Natural/Secondary"), so a secondary Claw is not the primary Claw;
  /// with it false, only a first one. Null [secondary]: any (the first found).
  ({List<String> types, int count, bool fixed, String damage, String size})? naturalAttackDef(String name, {bool? secondary}) {
    final want = name.trim().toLowerCase();
    final ds = _dataset;
    final sources = <Object?>[
      _raceRef.get(),
      if (ds is DataSet) ...[
        for (final t in ds.templates) if (getAppliedTemplateKeys().contains(t.getKeyName())) t,
        ...?_walkedTemplates,
        ...walkGrantedAbilities(ds),
        ..._bonusChosenAbilities,
      ],
    ];
    for (final o in sources) {
      if (o is! CDOMObject) continue;
      final defs = o.getSafeListFor(ListKey.getConstant<String>('NATURAL_ATTACK_DEFS'));
      for (var i = 0; i < defs.length; i++) {
        if (secondary != null && secondary != (i > 0)) continue;
        final p = defs[i].split(',');
        if (p.length < 4 || p[0].trim().toLowerCase() != want) continue;
        final c = p[2].trim();
        return (
          types: [for (final t in p[1].split('.')) if (t.trim().isNotEmpty) t.trim()],
          count: int.tryParse(c.replaceAll('*', '')) ?? 1,
          fixed: c.startsWith('*'),
          damage: p[3].trim(),
          // FP-120: Java NaturalattacksLst.process: the size of the object
          // that has the token (a race's SIZE); one with none is Medium, as
          // Java's sheets show (35e_Fran's tentacles, from an ability: M).
          size: _naturalSourceSize(o),
        );
      }
    }
    return null;
  }

  /// FP-120: the size a natural weapon takes from the object with its
  /// NATURALATTACKS: its SIZE (a size letter or a number in the size order);
  /// without one, the size its PRESIZE prerequisites all name (Java
  /// getRequiredSize: a "Bite ~ Claw (Huge)" template with PRESIZEEQ:H);
  /// else Medium.
  String _naturalSourceSize(CDOMObject o) {
    final raw = (o.getSafeObject(CDOMObjectKey.getConstant<String>('RACE_SIZE')) ?? '').trim();
    if (raw.isEmpty) {
      String? required;
      for (final p in o.getSafeListFor(ListKey.getConstant<ParsedPrereq>('PARSED_PREREQ'))) {
        if (p.negated || !p.type.toUpperCase().startsWith('PRESIZE')) continue;
        final l = p.raw.trim().isEmpty ? '' : p.raw.trim().substring(0, 1).toUpperCase();
        if (!sizeLetters.contains(l)) continue;
        if (required != null && required != l) return 'M';
        required = l;
      }
      return required ?? 'M';
    }
    final n = int.tryParse(raw);
    if (n != null) return n >= 0 && n < sizeLetters.length ? sizeLetters[n] : 'M';
    final l = raw.substring(0, 1).toUpperCase();
    return sizeLetters.contains(l) ? l : 'M';
  }

  CharacterBonusState? _lastBonusState;
  String _lastBonusStacks = '';

  /// FP-120: the game mode's EQSIZEPENALTY to-hit for a natural weapon of
  /// size [eqSize] with the [types] of its row (Java Equipment.bonusTo, as
  /// for any item: a Both natural weapon's thrown copy has no Melee type, so
  /// the "!PRETYPE:2,Melee,Natural" exception does not hold for it).
  int naturalSizePenaltyToHit(String eqSize, List<String> types) {
    final state = _lastBonusState;
    final gm = SystemCollections.getGameModeNamed(getGameMode());
    final texts = gm?.getEqSizePenaltyBonuses() ?? const <String>[];
    if (state == null || texts.isEmpty) return 0;
    if (!checkRule('SYS_35WP')) return 0; // Java Equipment 2537
    String letter(String s) => s.isEmpty ? 'M' : s.substring(0, 1).toUpperCase();
    final eq = sizeLetters.indexOf(letter(eqSize));
    final pc = sizeLetters.indexOf(letter(getRaceSize()));
    if (eq < 0 || pc < 0) return 0;
    final bonuses = [
      for (final t in texts) ?ParsedBonus.parse(t.replaceAll('EQUIP.SIZE.INT', '$eq').replaceAll('PC.SIZE.INT', '$pc')),
    ];
    return CharacterBonusEngine.itemBonus(state, bonuses, 'WEAPON', 'TOHIT',
            objectTypes: types, bonusStacks: _lastBonusStacks)
        .truncate();
  }

  /// FP-120: the character's reach, as Java's ReachFacet: the race's REACH
  /// (5 without one), an applied template's REACH in its place, plus
  /// BONUS:COMBAT|REACH.
  int characterReach() {
    int? read(Object? o) {
      try {
        return (o as dynamic).getSafeObject(CDOMObjectKey.getConstant<int>('REACH')) as int?;
      } catch (_) {
        return null;
      }
    }
    var reach = read(_raceRef.get()) ?? 5;
    final ds = _dataset;
    if (ds is DataSet) {
      final byKey = {for (final t in ds.templates) t.getKeyName(): t};
      for (final k in getAppliedTemplateKeys()) {
        reach = read(byKey[k]) ?? reach;
      }
    }
    return reach + _bonusAcc.totalInt('COMBAT', 'REACH');
  }

  /// FP-186: the game mode's unit set (Java Globals.getGameModeUnitSet): the
  /// one chosen for the mode, else its default; null with no game mode.
  UnitSet? unitSet() {
    try {
      return SystemCollections.getGameModeNamed(getGameMode())?.getUnitSet();
    } catch (_) {
      return null;
    }
  }

  /// FP-186: the character's face (Java FaceToken.getFace: the Face
  /// variable, set by the FACE token of the race, then of each applied
  /// template), in feet; (0, 0) when none sets it.
  (double, double) characterFace() {
    (double, double)? read(Object? o) {
      try {
        final s = (o as dynamic).getSafeObject(CDOMObjectKey.getConstant<String>('FACE')) as String?;
        if (s == null) return null;
        final p = s.split(',');
        return (double.parse(p[0]), double.parse(p[1]));
      } catch (_) {
        return null;
      }
    }
    final ds = _dataset;
    final gm = SystemCollections.getGameModeNamed(getGameMode());
    if (gm != null && gm.hasCodeControl('FACE')) return _controlledFace(gm.getFaceLabel(), ds);
    // FP-198a: Java's race and template FACE token is `MODIFY:Face|SET|x,y`
    // at PRIORITY 10 (plugin/lsttokens/race/FaceToken 52, 98) on the Face
    // variable, which the default global modifiers set to 5,0 at PRIORITY 5
    // (compatibilityGlobalModifier.lst); so a race with no FACE is 5 ft.
    // Before, (0, 0) when the race and templates had none.
    final extra = <String>[];
    void face(Object? o) {
      final f = read(o);
      if (f != null) extra.add('Face|SET|${f.$1},${f.$2}|PRIORITY=10');
    }
    face(_raceRef.get());
    if (ds is DataSet) {
      final byKey = {for (final t in ds.templates) t.getKeyName(): t};
      for (final k in getAppliedTemplateKeys()) {
        face(byKey[k]);
      }
    }
    return _controlledFace('Face', ds, extra: extra); // CControl.FACE's default
  }

  /// FP-186 R1 F1: with the FACE code control (Pathfinder, Starfinder:
  /// codeControl.lst `FACE:Face`), Java's FaceToken.getFace (176-188) reads the
  /// control's variable, which only `MODIFY:<var>|SET|x,y` sets (race
  /// FaceToken is refused then). The SETs the character has: the global
  /// modifiers, the current size line (ce__sizes `M.MOD
  /// MODIFY:Face|SET|5,5|PRIORITY=100`), the race and the applied templates.
  /// Java applies modifiers by priority, lowest first (PRIORITY=n, 0 when
  /// unset: SetModifierFactory 173), so the highest SET wins; at equal
  /// priority the later one here.
  (double, double) _controlledFace(String varName, Object? ds, {List<String> extra = const []}) {
    final sets = <String>[];
    void from(Object? o) {
      try {
        for (final v in (o as dynamic).getSafeListFor(ListKey.getConstant<String>('MODIFY_TOKENS')) as Iterable) {
          sets.add('$v');
        }
      } catch (_) {}
    }
    if (ds is DataSet) {
      sets.addAll(ds.globalModifies);
      final size = getRaceSize().toUpperCase();
      for (final z in ds.sizeAdjustments) {
        if (z.getKeyName().toUpperCase() == size) from(z);
      }
    }
    from(_raceRef.get());
    if (ds is DataSet) {
      final byKey = {for (final t in ds.templates) t.getKeyName(): t};
      for (final k in getAppliedTemplateKeys()) {
        from(byKey[k]);
      }
    }
    sets.addAll(extra); // FP-198a: the FACE tokens, after the MODIFYs
    (double, double) face = (0.0, 0.0);
    var best = -1 << 31;
    for (final m in sets) {
      final p = m.split('|');
      if (p.length < 3 || p[0].toLowerCase() != varName.toLowerCase() || p[1].toUpperCase() != 'SET') continue;
      final xy = p[2].split(',');
      final x = double.tryParse(xy[0].trim()), y = xy.length > 1 ? double.tryParse(xy[1].trim()) : 0.0;
      if (x == null || y == null) continue;
      var prio = 0;
      for (final a in p.skip(3)) {
        if (a.startsWith('PRIORITY=')) prio = int.tryParse(a.substring(9)) ?? 0;
      }
      if (prio >= best) {
        best = prio;
        face = (x, y);
      }
    }
    return face;
  }

  /// FP-120: Java's output sub-index of a natural weapon
  /// (NaturalattacksLst: `setOutputSubindex(count)`): its place in its
  /// NATURALATTACKS list, 1 for the first, which is the primary. [name] is the
  /// item's name, e.g. "Bite (Natural/Secondary)"; anything else is 0.
  int naturalOutputSubindex(String name) {
    final m = RegExp(r'^(.*) \(Natural/(Primary|Secondary)\)$').firstMatch(name.trim());
    if (m == null) return 0;
    if (m.group(2) == 'Primary') return 1;
    final want = m.group(1)!.toLowerCase();
    final ds = _dataset;
    final sources = <Object?>[
      _raceRef.get(),
      if (ds is DataSet) ...[
        for (final t in ds.templates) if (getAppliedTemplateKeys().contains(t.getKeyName())) t,
        ...?_walkedTemplates,
        ...walkGrantedAbilities(ds),
        ..._bonusChosenAbilities,
      ],
    ];
    for (final o in sources) {
      if (o is! CDOMObject) continue;
      final defs = o.getSafeListFor(ListKey.getConstant<String>('NATURAL_ATTACK_DEFS'));
      for (var i = 1; i < defs.length; i++) {
        if (defs[i].split(',').first.trim().toLowerCase() == want) return i + 1;
      }
    }
    return 2;
  }

  List<String> getNaturalAttacks() {
    final attacks = <String>{};
    try {
      final race = _raceRef.get();
      if (race != null) {
        // Direct race NATURAL_ATTACKS
        final direct = (race as dynamic).getSafeListFor(
            ListKey.getConstant<String>('NATURAL_ATTACKS')) as List?;
        if (direct != null) for (final a in direct) { if (a is String) attacks.add(a); }
        // Also walk the ability chain for granted natural attacks
        _collectChainNaturalAttacks(race, _dataset, attacks, {});
      }
    } catch (_) {}
    return attacks.toList();
  }

  void _collectChainNaturalAttacks(
      dynamic obj, dynamic dataset, Set<String> out, Set<String> seen) {
    if (obj == null) return;
    try {
      final list = (obj as dynamic).getSafeListFor(
          ListKey.getConstant<String>('NATURAL_ATTACKS')) as List?;
      if (list != null) for (final a in list) { if (a is String) out.add(a); }
    } catch (_) {}
    try {
      if (dataset is DataSet) {
        for (final ability in _grantedAbilities(obj, dataset, seen)) {
          _collectChainNaturalAttacks(ability, dataset, out, seen);
        }
      }
    } catch (_) {}
  }

  /// Vision types from race (and eventually templates).
  /// The character's senses, as Java's VISION output (FP-64): the VISION of
  /// its race and of every ability it has from race and stats
  /// ([getShownGrantedAbilities]), each range worked out ("Darkvision
  /// (DarkvisionRange)" gives "Darkvision (60')"), the longest range kept per
  /// kind, and a kind with no range by its name alone (Java Vision.toString).
  List<String> getVisionTypes({Iterable<Ability>? granted}) =>
      [for (final v in getVisionList(granted: granted)) _visionText(v)];

  static String _visionText(({String type, int distance}) v) =>
      v.distance > 0 ? "${v.type} (${v.distance}')" : v.type;

  /// The character's senses as Java's VisionFacet.getActiveVision (FP-64):
  /// the VISION of its race, its applied templates and the abilities it has
  /// ([getShownGrantedAbilities]), the longest range per kind, sorted as
  /// Java's `TreeSet<Vision>` (by Vision.toString). BONUS:VISION is not added
  /// yet. The export's VISION token writes these with the game mode's unit.
  List<({String type, int distance})> getVisionList({Iterable<Ability>? granted}) {
    final raw = <String>[];
    List<String> visionOf(Object o) {
      try {
        return (o as dynamic).getSafeListFor(ListKey.getConstant<String>('VISION_TYPES')).cast<String>().toList()
            as List<String>;
      } catch (_) {
        return const [];
      }
    }
    final race = _raceRef.get();
    if (race != null) raw.addAll(visionOf(race));
    final ds = _dataset;
    if (ds is DataSet) {
      String bare(String k) => (k.contains('|') ? k.substring(0, k.indexOf('|')) : k).trim().toLowerCase();
      final applied = {for (final k in getAppliedTemplateKeys()) bare(k)};
      for (final t in ds.templates) {
        if (applied.contains(t.getKeyName().toLowerCase())) raw.addAll(visionOf(t));
      }
    }
    // FP-65 D2 review F1: [granted] in place of the shown list when the PRE
    // context is made inside the walk (the shown list would walk again).
    for (final a in granted ?? getShownGrantedAbilities()) {
      raw.addAll(visionOf(a));
    }
    // FP-68: and the chosen abilities' (Java: every object the character has).
    if (ds is DataSet) {
      final sel = _data['selectedAbilities'] as Map? ?? const {};
      for (final e in sel.entries) {
        for (final k in (e.value as List? ?? const [])) {
          final a = ds.findSelectedAbility(e.key.toString(), k.toString());
          if (a != null) raw.addAll(visionOf(a));
        }
      }
    }
    final best = <String, int>{};
    for (final v in raw) {
      final m = RegExp(r"^(.*?)\s*\((.*)\)\s*$").firstMatch(v.trim());
      final type = (m == null ? v : m.group(1)!).trim();
      if (type.isEmpty) continue;
      final dist = m == null ? 0 : _visionDistance(m.group(2)!);
      best[type] = best.containsKey(type) ? (dist > best[type]! ? dist : best[type]!) : dist;
    }
    final out = [for (final e in best.entries) (type: e.key, distance: e.value)];
    out.sort((a, b) => _visionText(a).compareTo(_visionText(b)));
    return out;
  }

  /// The character's speeds (FP-68, Java MovementResultFacet):
  /// 0. none at all when the race has no MOVE (Java's base movement);
  /// 1. the MOVE of the race, applied templates, classes taken and the
  ///    character's abilities (chosen and granted), the fastest per kind;
  /// 2. MOVECLONE (`Walk,Fly,*2`, `/2`, `+5`, `-10`) from the same objects;
  /// 3. a kind with a BONUS:MOVEADD and no rate starts at 0;
  /// 4. each kind: rate + MOVEADD (its TYPE and TYPE.ALL); times MOVEMULT
  ///    when above 0; POSTMOVEADD added to that, and the larger of the two
  ///    kept; Walk first, then by name.
  /// 5. equipped medium or heavy armour (not a shield) slows each, as Java's
  ///    Load.calcEncumberedMove, unless an UNENCUMBEREDMOVE (MediumArmor,
  ///    HeavyArmor) of the race, a template, class or ability ignores it.
  /// 6. FP-105: so does the load carried (Java movementOfType: the slower
  ///    of the two): medium and heavy as armour, overloaded 0, or the game
  ///    mode's ENCUMBRANCE move formula ($$MOVE$$); unless UNENCUMBEREDMOVE
  ///    (MediumLoad, HeavyLoad, Overload) ignores it. Both only with the
  ///    "Apply Load Penalty to AC and Skills" rule (SYS_LDPACSK), as Java.
  ///    Before, the load never slowed them.
  Map<String, int> getMovementValues() {
    // Java adjustMoveRates: no race, or a race with no MOVE (its base
    // movement), gives no movement at all, whatever else adds to it.
    final race = _raceRef.get();
    if (race == null) return {};
    try {
      if (((race as dynamic).getSafeListFor(ListKey.getConstant<String>('MOVE_SPEEDS')) as List).isEmpty) return {};
    } catch (_) {
      return {};
    }
    final objs = _movementSources();
    final rates = <String, double>{};
    for (final o in objs) {
      try {
        for (final e in (o as dynamic).getSafeListFor(ListKey.getConstant<String>('MOVE_SPEEDS')) as List) {
          final t = e.toString();
          final i = t.lastIndexOf(':');
          if (i <= 0) continue;
          final kind = t.substring(0, i).trim();
          final v = double.tryParse(t.substring(i + 1).trim()) ?? 0;
          if (!rates.containsKey(kind) || v > rates[kind]!) rates[kind] = v;
        }
      } catch (_) {}
    }
    if (rates.isEmpty) {
      final m = _data['raceSpeeds'];
      if (m is Map) {
        for (final e in m.entries) {
          if (e.value is num) rates[e.key.toString()] = (e.value as num).toDouble();
        }
      }
    }
    for (final o in objs) {
      try {
        for (final c in (o as dynamic).getSafeListFor(ListKey.getConstant<String>('MOVE_CLONE')) as List) {
          final p = c.toString().split(',');
          if (p.length != 3) continue;
          final base = rates[p[0].trim()];
          if (base == null) continue;
          final f = p[2].trim();
          double? v;
          if (f.startsWith('/')) {
            final d = int.tryParse(f.substring(1));
            if (d != null && d > 0) v = base / d;
          } else if (f.startsWith('*')) {
            final m = double.tryParse(f.substring(1));
            if (m != null) v = base * m;
          } else {
            final a = int.tryParse(f.startsWith('+') ? f.substring(1) : f);
            if (a != null) v = base + a;
          }
          if (v != null) rates[p[1].trim()] = v;
        }
      } catch (_) {}
    }
    String kindOf(String target) {
      final u = target.toUpperCase();
      return u.startsWith('TYPE.') || u.startsWith('TYPE=') ? u.substring(5) : u;
    }
    for (final t in _bonusAcc.targetsOf('MOVEADD')) {
      final k = kindOf(t);
      if (k == 'ALL' || k.isEmpty) continue;
      if (!rates.keys.any((r) => r.toUpperCase() == k)) {
        rates[k[0] + k.substring(1).toLowerCase()] = 0;
      }
    }
    double bonusTo(String cat, String kind) {
      final u = kind.toUpperCase();
      return _bonusAcc.total(cat, 'TYPE.$u') + _bonusAcc.total(cat, 'TYPE=$u') +
          _bonusAcc.total(cat, u) + _bonusAcc.total(cat, 'TYPE.ALL') + _bonusAcc.total(cat, 'TYPE=ALL');
    }
    // Java movementOfType: armour slows only with SYS_LDPACSK (getLoadType
    // is LIGHT without it).
    final armorLoad = checkRule('SYS_LDPACSK') ? _armorMoveLoad(objs) : 0;
    final load = getLoadType();
    final loadIgnored = _loadIndex(load) <= _unencumberedLoad(objs);
    final out = <String, int>{};
    final kinds = rates.keys.toList()
      ..sort((a, b) => a == 'Walk' ? -1 : b == 'Walk' ? 1 : a.compareTo(b));
    for (final k in kinds) {
      var move = rates[k]! + bonusTo('MOVEADD', k);
      var calc = move;
      final mult = bonusTo('MOVEMULT', k);
      if (mult > 0) calc = (calc * mult).truncateToDouble();
      final post = calc + bonusTo('POSTMOVEADD', k);
      move = calc > post ? calc : post;
      final armorMove = armorLoad > 0 ? _encumberedMove(move) : move;
      final loadMove = loadIgnored ? move : _loadMove(load, move);
      move = armorMove < loadMove ? armorMove : loadMove;
      out[k] = move.toInt();
    }
    return out;
  }

  /// Java Load.MEDIUM/HEAVY calcEncumberedMove: 5 or 10 gives 5, else
  /// floor(move / 15) * 10 + move % 15 (30 gives 20, 20 gives 15).
  static double _encumberedMove(double move) {
    if (move == 5 || move == 10) return 5;
    return (move / 15).floorToDouble() * 10 + (move.toInt() % 15);
  }

  /// Java Load's order: LIGHT 0, MEDIUM 1, HEAVY 2, OVERLOAD 3 (FP-105).
  static int _loadIndex(String load) => const ['LIGHT', 'MEDIUM', 'HEAVY', 'OVERLOAD'].indexOf(load);

  /// The heaviest load an UNENCUMBEREDMOVE of [sources] ignores, as Java's
  /// UnencumberedLoadFacet.getBestLoad (FP-105): LightLoad 0 (none),
  /// MediumLoad 1, HeavyLoad 2, Overload 3.
  int _unencumberedLoad(List<Object> sources) {
    var best = 0;
    for (final o in sources) {
      try {
        for (final v in (o as dynamic).getSafeListFor(ListKey.getConstant<String>('UNENCUMBERED_MOVE')) as List) {
          final i = const ['LIGHTLOAD', 'MEDIUMLOAD', 'HEAVYLOAD', 'OVERLOAD'].indexOf(v.toString().toUpperCase());
          if (i > best) best = i;
        }
      } catch (_) {}
    }
    return best;
  }

  /// A move under [load], as Java's calcEncumberedMove (FP-105): the game
  /// mode's ENCUMBRANCE move formula with $$MOVE$$ if it has one, else
  /// Load.calcEncumberedMove (medium and heavy as armour, overloaded 0).
  double _loadMove(String load, double move) {
    final f = _loadInfo?.getLoadFormula(load) ?? '';
    if (f.isNotEmpty) {
      try {
        return FormulaEvaluator.evaluate(
                f.replaceAll(r'$$MOVE$$', move.floorToDouble().toString()), _buildFormulaCtx())
            .toDouble();
      } catch (_) {
        return move;
      }
    }
    return switch (load) {
      'MEDIUM' || 'HEAVY' => _encumberedMove(move),
      'OVERLOAD' => 0,
      _ => move,
    };
  }

  /// The armour load that slows movement (FP-68, Java movementOfType): 0
  /// none or light, 1 medium, 2 heavy; less what UNENCUMBEREDMOVE ignores.
  int _armorMoveLoad(List<Object> sources) {
    var load = 0;
    try {
      // FP-136: each equipped item with its own EQMODs (a custom item's
      // CUSTOMIZATION ones, else the data item's), its armour type as Java's
      // Equipment.typeList works it out (equippedArmorTypes). Before, the
      // data set's base item: Vulf's mithral chainmail was Medium (Java:
      // Light, the mithral's ARMORTYPE:Medium|Light), so his walk lost
      // 10 ft and Jump 4.
      for (final types in _equippedArmorTypes()) {
        if (types.contains('HEAVY')) {
          load = 2;
        } else if (types.contains('MEDIUM') && load < 1) {
          load = 1;
        }
      }
    } catch (_) {}
    if (load == 0) return 0;
    var ignore = 0;
    for (final o in sources) {
      try {
        for (final v in (o as dynamic).getSafeListFor(ListKey.getConstant<String>('UNENCUMBERED_MOVE')) as List) {
          final u = v.toString().toUpperCase();
          if (u == 'HEAVYARMOR' && ignore < 2) ignore = 2;
          if (u == 'MEDIUMARMOR' && ignore < 1) ignore = 1;
        }
      } catch (_) {}
    }
    return load <= ignore ? 0 : load;
  }

  /// FP-136: the types (upper case) of each equipped armour that is not a
  /// shield, as Java's Equipment.typeList: the item's own types, then for
  /// each of its EQMODs the first of its ARMORTYPE changes that applies
  /// (ChangeArmorType: `<from>` becomes `<to>`).
  List<Set<String>> _equippedArmorTypes() {
    final ds = _dataset;
    if (ds is! DataSet) return const [];
    final itemByKey = <String, dynamic>{}, modByKey = <String, dynamic>{};
    for (final item in ds.equipment) {
      final k = (item as dynamic).getKeyName() as String? ?? '';
      if (k.isEmpty) continue;
      if (item is EqModEquipment) {
        modByKey[k.toUpperCase()] = item;
      } else {
        itemByKey[k] = item;
      }
    }
    final gearByKey = <String, Map>{
      for (final g in _data['gear'] as List? ?? const [])
        if (g is Map && g['key'] is String) g['key'] as String: g,
    };
    final out = <Set<String>>[];
    final seen = <String>{};
    for (final v in [
      ...(_data['equippedSlots'] as Map? ?? const {}).values,
      ...?(_data['equippedOther'] as List?),
    ]) {
      if (v is! String || !seen.add(v)) continue;
      final g = gearByKey[v];
      final d = itemByKey[(g?['dsKey'] as String?) ?? v];
      if (d == null) continue;
      try {
        if (!(d.isArmor() as bool) || (d.isShield() as bool)) continue;
      } catch (_) {
        continue;
      }
      var types = <String>{
        for (final t in (d as dynamic).getSafeListFor(ListKey.getConstant<String>('TYPE')) as List)
          for (final p in t.toString().split('.'))
            if (p.trim().isNotEmpty) p.trim().toUpperCase(),
      };
      final modKeys = g != null && g.containsKey('baseItem')
          ? [for (final m in g['eqmods'] as List? ?? const []) m.toString()]
          : [for (final m in (d as dynamic).getSafeListFor(ListKey.getConstant<String>('EQMOD_KEYS')) as List) m.toString()];
      for (final mk in modKeys) {
        final mod = modByKey[mk.toUpperCase()];
        if (mod == null) continue;
        for (final ch in (mod as dynamic).getSafeListFor(ListKey.getConstant<String>('ARMORTYPE_CHANGES')) as List) {
          final p = ch.toString().split('|');
          final from = p[0].trim().toUpperCase(), to = p.length > 1 ? p[1].trim().toUpperCase() : '';
          if (!types.contains(from)) continue;
          types = {for (final t in types) if (t == from) ...[if (to.isNotEmpty) to] else t};
          break; // Java: an EQMOD's first change that matches
        }
      }
      out.add(types);
    }
    return out;
  }

  /// The objects whose MOVE and MOVECLONE count (FP-68): race, applied
  /// templates, classes taken, the character's chosen and granted abilities.
  List<Object> _movementSources() {
    final out = <Object>[];
    final race = _raceRef.get();
    if (race != null) out.add(race);
    final ds = _dataset;
    if (ds is DataSet) {
      String bare(String k) => (k.contains('|') ? k.substring(0, k.indexOf('|')) : k).trim().toLowerCase();
      final applied = {for (final k in getAppliedTemplateKeys()) bare(k)};
      for (final t in ds.templates) {
        if (applied.contains(t.getKeyName().toLowerCase())) out.add(t);
      }
      final taken = <String>{
        for (final l in (_data['classLevels'] as List? ?? const []))
          if (l is Map) (l['classKey'] as String? ?? '')
      };
      for (final c in ds.classes) {
        if (taken.contains(c.getKeyName())) out.add(c);
      }
      final sel = _data['selectedAbilities'] as Map? ?? const {};
      for (final e in sel.entries) {
        for (final k in (e.value as List? ?? const [])) {
          final a = ds.findSelectedAbility(e.key.toString(), k.toString());
          if (a != null) out.add(a);
        }
      }
    }
    out.addAll(getShownGrantedAbilities());
    return out;
  }

  /// A VISION range: a number ("60'"), a variable or a formula.
  int _visionDistance(String formula) {
    final f = formula.replaceAll("'", '').trim();
    final n = num.tryParse(f);
    if (n != null) return n.toInt();
    if (RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(f)) return getVariable(f).toInt();
    try {
      return FormulaEvaluator.evaluate(f, _buildFormulaCtx()).toInt();
    } catch (_) {
      return 0;
    }
  }

  /// BAB as a plain integer (first attack only).
  int getBABAsInt() => _babTotal();

  /// Stat modifier by abbreviation string (e.g. 'STR', 'DEX').
  int getStatModByAbb(String abb) => _statModByAbb(abb);

  /// The COMBAT|AC bonuses of one [type] (FP-65 D1): "Ability" is the
  /// Dexterity line's DEX, capped by MODEQUIPMAXDEX; "Base" its 10.
  /// Java's getStatBonusTo (FP-65 D1): the stat lines' own bonuses to
  /// [category] / [target], e.g. COMBAT / TOHIT.MELEE for ATTACK.MELEE.STAT.
  int getStatBonusTo(String category, String target) => _statLineAcc.totalInt(category, target);

  int getACOfType(String type) => _bonusAcc.totalIntOfType('COMBAT', 'AC', type.toUpperCase());

  // ---- FP-92: one number for each value, for the export and every tab ----

  /// The total of the check (save) [nameOrKey]: Fortitude, Reflex and Will
  /// are the numbers the export prints (getFortSave / getRefSave /
  /// getWillSave); any other check (a game mode with its own saves) is its
  /// BONUS:SAVE / CHECKS total. The Summary had a rule of its own (FP-92 A1).
  int getCheckTotal(String nameOrKey) {
    final n = nameOrKey.toLowerCase();
    if (n.startsWith('fort')) return getFortSave();
    if (n.startsWith('ref')) return getRefSave();
    if (n.startsWith('will')) return getWillSave();
    return getSaveTotal(nameOrKey);
  }

  /// The attack line of [type] (MELEE, RANGED, GRAPPLE, TOUCH, RANGEDTOUCH)
  /// as the export's ATTACK token: [total] false gives the base attack
  /// bonus's cycle alone ("+10/+5", Java getAttackString(type, 0)), true the
  /// total to hit with the same number of attacks. The number of attacks
  /// comes from the base attack bonus, not the total (FP-92 A3: the Summary
  /// counted them from the total and showed one too many). Null for an
  /// unknown type.
  String? getAttackString(String type, {bool total = false}) {
    final bab = getBABAsInt();
    final int first;
    switch (type.toUpperCase()) {
      // FP-87 W1: Java AttackInfo.getTotalToken ([attackTotalBonus]); the
      // stat is the stat lines' bonus in it (FP-65 D1). Before, melee and
      // ranged took WEAPON|TOHIT too, which Java gives weapon lines only.
      case 'MELEE':
      case 'GRAPPLE':
        first = bab + attackTotalBonus(type.toUpperCase());
        break;
      case 'UNARMED':
        // FP-87 review F1: Java's ATTACK.UNARMED.TOTAL is
        // getAttackString(MELEE, getTotalToken(MELEE)): the melee bonus on
        // the melee cycle. The bare token keeps the UNARMED cycle.
        first = bab + (total ? attackTotalBonus('MELEE') : attackTotalBonus('UNARMED'));
        break;
      case 'RANGED':
      case 'RANGEDTOUCH':
        first = bab + attackTotalBonus('RANGED');
        break;
      case 'TOUCH':
        first = bab + _statModByAbb('DEX');
        break;
      default:
        return null;
    }
    final add = total ? first - bab : 0;
    final t = type.toUpperCase();
    final cycleType = t == 'GRAPPLE' || (t == 'UNARMED' && !total) ? t : (t.startsWith('RANGED') ? 'RANGED' : 'MELEE');
    return attackCycle(type: cycleType)
        .map((v) => v + add).map((v) => v >= 0 ? '+$v' : '$v').join('/');
  }

  /// FP-87 R1: each class's own BONUS:COMBAT|BASEAB (Java
  /// PCClass.baseAttackBonus), by class key, from the last bonus pass.
  final Map<String, int> _classBab = {};

  /// FP-87 R1: a class's ATTACKCYCLE for [type] (MELEE, RANGED, UNARMED,
  /// GRAPPLE), as Java's PCClass.attackCycle: the token is pairs of
  /// BAB/RAB/UAB and a cycle, and a BAB cycle is the grapple's too; without
  /// one, the game mode's [standard].
  static int classAttackCycle(String? token, String type, int standard) {
    if (token == null || token.isEmpty) return standard;
    final want = switch (type.toUpperCase()) {
      'RANGED' => const {'RAB'},
      'UNARMED' => const {'UAB'},
      _ => const {'BAB'}, // MELEE, and GRAPPLE through BAB
    };
    final parts = token.split('|');
    for (var i = 0; i + 1 < parts.length; i += 2) {
      if (want.contains(parts[i].trim().toUpperCase())) {
        final c = int.tryParse(parts[i + 1].trim());
        if (c != null && c > 0) return c;
      }
    }
    return standard;
  }

  /// FP-87: the base attack bonus's attacks for [type] (MELEE, RANGED,
  /// UNARMED, GRAPPLE), as Java's PlayerCharacter.getAttackString(type, 0,
  /// [babBonus]): the first is the BAB (plus [babBonus]), each next one a
  /// cycle lower, while the BAB left is at least the game mode's BABMINVAL,
  /// at most BABMAXATT attacks (at least one). A to-hit bonus is added to
  /// each afterwards and does not change how many there are.
  ///
  /// R1: the cycle is Java's: each class's BAB goes to its ATTACKCYCLE for
  /// [type] (the 3e Monk's UAB|3), and the cycle whose BAB per step is
  /// highest wins, unless the standard one gives more; with a class's
  /// cycle, the BAB of the classes not on a cycle of 3 is taken off, as
  /// Java does (its raceBAB).
  List<int> attackCycle({String type = 'MELEE', int babBonus = 0}) {
    var standard = 5, maxAttacks = 4, minMulti = 1;
    try {
      final gm = SystemCollections.getGameModeNamed(getGameMode());
      if (gm != null) {
        standard = gm.getBabAttCyc();
        maxAttacks = gm.getBabMaxAtt();
        minMulti = gm.getBabMinVal();
      }
    } catch (_) {}
    final bab = getBABAsInt();
    // Java: ab[c] sums the BAB of the classes with cycle c (c < 10).
    final ab = List<int>.filled(10, 0);
    var raceBab = 0;
    final ds = _dataset;
    if (ds is DataSet) {
      for (final e in _classBab.entries) {
        PCClass? cls;
        for (final c in ds.classes) {
          if (c.getKeyName() == e.key) { cls = c; break; }
        }
        final c = classAttackCycle(cls?.getString(StringKey.attackCycle), type, standard);
        if (c < ab.length) ab[c] += e.value;
        if (c != 3) raceBab += e.value;
      }
    }
    var cycle = 1;
    for (var i = 2; i < 10; i++) {
      if (ab[i] ~/ i > ab[cycle] ~/ cycle) cycle = i;
    }
    var attackTotal = ab[cycle];
    if (attackTotal == 0) cycle = standard;
    var working = bab;
    var subTotal = bab;
    if (cycle != standard) {
      if (attackTotal ~/ cycle < subTotal ~/ standard) {
        cycle = standard;
        attackTotal = subTotal;
      } else {
        working -= raceBab;
        subTotal -= raceBab;
      }
    }
    attackTotal += babBonus;
    working += babBonus;
    subTotal += babBonus;
    final out = <int>[];
    do {
      out.add(working);
      working -= cycle;
      attackTotal -= cycle;
      subTotal -= cycle;
      maxAttacks--;
    } while ((attackTotal >= minMulti || subTotal >= minMulti) && maxAttacks > 0);
    return out;
  }

  /// A distance in feet in the game mode's unit set, as Java's
  /// displayDistanceInUnitSet + getDistanceUnit ("60 ft."); feet if the game
  /// mode has none.
  String distanceText(num feet) {
    // FP-186: the unit set's own pattern (Java displayDistanceInUnitSet).
    final us = unitSet();
    if (us != null) return '${us.displayDistanceInUnitSet(feet)}${us.getDistanceUnit()}';
    const factor = 1.0, unit = 'ft.';
    final v = feet * factor;
    final n = v == v.roundToDouble()
        ? v.round().toString()
        : v.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    // Java UnitSet.getDistanceUnit: a space before the unit, unless it
    // starts with '~' (then none) or is 'ftin'.
    final shown = unit == 'ftin' ? unit : unit.startsWith('~') ? unit.substring(1) : ' $unit';
    return '$n$shown';
  }

  /// Every movement the character has, as the export's MOVEMENT token
  /// ("Walk 20 ft., Fly 40 ft."): load and armour included (FP-92 A2: the
  /// Summary showed the race's base speed).
  String getMovementSummary() => getMovementValues().entries
      .map((e) => '${e.key} ${distanceText(e.value)}')
      .join(', ');

  // ---- Bonus engine --------------------------------------------------------

  /// Rebuild the bonus accumulator from all currently active objects.
  /// Call after loading a character, changing race/class/feats/equipment.
  ///
  /// FP-64 (review F2): the granted abilities come from ONE walk,
  /// [walkGrantedAbilities], in two stages. Stage 1 judges no PREVAR (the
  /// variables are not worked out yet) and feeds this pass; stage 2 judges
  /// PREVAR against the variables stage 1 gave. If the two lists differ (a
  /// grant gated by PREVAR, e.g. Pathfinder's `!PREVAR...Replace...`), the
  /// bonuses are worked out again from the stage-2 list, once. So the list
  /// every reader uses (export, VISION, abilities tab, sheet) is the list the
  /// bonuses came from.
  void rebuildBonuses(dynamic dataset) {
    if (dataset == null) return;
    // FP-90: the size (Java SizeFacet) depends on the passes (a template's
    // SIZE formula reads a variable, BONUS:SIZEMOD), and the passes on the
    // size (PRESIZE grants, the AC and attack size bonus). Work the size out
    // after the passes and run them again while it changes (at most 3).
    // FP-65 B: the same for the stat totals the formulas read.
    // FP-63 part B: MASTERVAR reads the open master's variables while this
    // character's bonuses are worked out (Java getMasterPC).
    _withMasterVars(() => _rebuildBonusesSized(dataset));
  }

  /// FP-63 part B: runs [f] with MASTERVAR reading this character's open
  /// master's variables (none without a master).
  T _withMasterVars<T>(T Function() f) {
    final m = masterCharacter;
    if (m == null) return f();
    final before = FormulaEvaluator.masterVar;
    FormulaEvaluator.masterVar = m.getVariable;
    try {
      return f();
    } finally {
      FormulaEvaluator.masterVar = before;
    }
  }

  void _rebuildBonusesSized(dynamic dataset) {
    _sizeNow ??= _raceSizeLetter();
    _sizeBase ??= _raceSizeLetter();
    for (var sizePass = 0; sizePass < 3; sizePass++) {
      _rebuildBonusPasses(dataset);
      if (dataset is! DataSet) return;
      _capReadHitPoints(dataset); // FP-63 G2, once
      final size = workOutSize(dataset);
      final totals = {
        for (final st in dataset.stats) st.getKeyName().toUpperCase(): getEffectiveScore(st),
      };
      final used = _statTotalsUsed;
      final same = size.base == _sizeBase && size.current == _sizeNow &&
          used != null && used.length == totals.length &&
          totals.entries.every((e) => used[e.key] == e.value);
      _sizeBase = size.base;
      _sizeNow = size.current;
      _statTotalsUsed = totals;
      if (same) return;
    }
  }

  bool _hitPointsCapped = false;

  /// FP-63 (G2): Java's load-time hit point check (PCGIOHandler
  /// sanityChecks): a level's HP read from the file above the level's hit
  /// die ([levelHitDie]) is set to the die. Once, after the first pass (the
  /// templates are then known). Before, a familiar with "Half Hitdie" kept
  /// its d8 roll of 8 where Java has 4.
  void _capReadHitPoints(DataSet ds) {
    if (_hitPointsCapped) return;
    _hitPointsCapped = true;
    final levels = _data['classLevels'] as List? ?? const [];
    final counts = <String, int>{};
    for (final l in levels) {
      if (l is! Map) continue;
      final key = l['classKey'] as String? ?? '';
      final n = counts[key] = (counts[key] ?? 0) + 1;
      final hp = (l['hp'] as num?)?.toInt();
      if (hp == null || l['fromFile'] != true) continue;
      PCClass? cls;
      for (final c in ds.classes) {
        if (c.getKeyName().toLowerCase() == key.toLowerCase()) cls = c;
      }
      if (cls == null) continue;
      final die = levelHitDie(ds, cls, n);
      // Review F1: Java's iSides = the level's die + pcClass.getBonusTo(
      // "HD", "MAX", i) (Arcanis BONUS:HD|MAX|2, Eclipse). Before, the
      // bonus was left out and legal HP lost on load.
      final sides = die + classHdMaxBonus(ds, cls, n);
      if (die > 0 && hp > sides) l['hp'] = sides;
    }
  }

  /// FP-63 review F1: Java's PCClass.getBonusTo("HD", "MAX", [level]): the
  /// BONUS:HD|MAX (MAX among the comma names) on the class line and on its
  /// level lines below [level], whose PREs pass, the values worked out as
  /// formulas. 0 for level 0.
  int classHdMaxBonus(DataSet ds, PCClass cls, int level) {
    if (level <= 0) return 0;
    final ctx = _grantPrereqCtx(ds);
    var total = 0.0;
    for (final b in classListUpTo(cls, ListKey.getConstant<ParsedBonus>('PARSED_BONUS'), level - 1)) {
      if (b.category.toUpperCase() != 'HD') continue;
      if (!b.targets.any((t) => t.toUpperCase() == 'MAX')) continue;
      if (!b.prereqs.every((p) => judgePre(p, ctx, _operand()))) continue;
      total += FormulaEvaluator.evaluate(b.formula, _buildFormulaCtx()).toDouble();
    }
    return total.toInt();
  }

  /// FP-63 (G2): the hit die of level [level] of [cls], as Java's
  /// HitPointFacet.getLevelHitDie: the class's HD, then the race's HITDIE,
  /// then each template's (the templates the last walk reached), then the
  /// level line's.
  int levelHitDie(DataSet ds, PCClass cls, int level) {
    var die = int.tryParse(cls.getHD().trim()) ?? 0;
    final types = cls.getSafeListFor(ListKey.getConstant<String>('TYPE')).map((t) => t.toString());
    final gm = SystemCollections.getGameModeNamed(ds.gameModeStr);
    final sizes = gm?.getDieSizes() ?? const [1, 2, 3, 4, 6, 8, 10, 12, 20, 100, 1000];
    int apply(Object? o) {
      String? lock;
      try {
        lock = (o as dynamic)?.getString(StringKey.hdFormula) as String?;
      } catch (_) {}
      return lock == null || lock.isEmpty ? die : applyHitDieLock(lock, die, cls.getKeyName(), types, sizes);
    }

    die = apply(_raceRef.get());
    for (final t in _walkedTemplates ?? const <PCTemplate>[]) {
      die = apply(t);
    }
    // FP-170a: the character's level object ([levelOwner]: a substitution
    // level when swapped); DONOTADD:HITDIE on it is no die (Java
    // HitDie.ZERO).
    final owner = levelOwner(cls, level);
    if (owner.hasOriginalClassLevel(level)) {
      final lvlObj = owner.getOriginalClassLevel(level);
      if (lvlObj.getObject(CDOMObjectKey.getConstant<dynamic>('DONTADD_HITDIE')) != null) return 0;
      die = apply(lvlObj);
    }
    return die;
  }

  /// The stat totals (by key, upper case) the last bonus pass's formulas
  /// read (FP-65 B); null before the first pass, which reads the base scores.
  Map<String, int>? _statTotalsUsed;

  void _rebuildBonusPasses(dynamic dataset) {
    if (dataset is! DataSet) {
      _rebuildBonusesFrom(dataset, const []);
      return;
    }
    // FP-65 D2: Java's calcActiveBonuses: each round the grants are judged
    // again (ConditionallyGrantedAbilityFacet, every PRE kind, against the
    // character as the last round left it), then the bonuses and variables
    // are worked out from them; until the granted list is stable, at most
    // [maxGrantRounds] rounds (Java logs from round 29 and stops after 31).
    // Before (FP-79), at most 4 passes, with grants judged on a list of
    // PRE kinds.
    _passesThisRebuild = 0;
    repeatPasses = 0;
    var granted = walkGrantedAbilities(dataset);
    var round = 1;
    for (;; round++) {
      _rebuildBonusesFrom(dataset, granted);
      final next = walkGrantedAbilities(dataset, granted: granted);
      if (_sameAbilities(next, granted)) break;
      if (round >= maxGrantRounds) {
        // ignore: avoid_print
        print('PCGen: the granted abilities did not settle in $maxGrantRounds rounds');
        break;
      }
      granted = next;
    }
    grantRounds = round;
    _shownGrantedCache = List.unmodifiable(granted);
    // FP-84: again (at most 3 more) while the speeds this pass gave differ
    // from those it used (a MOVEADD; the first pass of a character), with
    // the settled grants. FP-107: and while the skill values a formula used
    // (skillinfo, var("SKILL.x.MISC")) change.
    // FP-115: when the speeds changed, the grants are judged again first
    // (PREMOVE, var("MOVE[Fly]")), as Java's next calcActiveBonuses round.
    // FP-105: and while the load the pass used changes (its LOADSCORE,
    // size and LOADMULT come from the pass before: a first pass reads none).
    for (var i = 0; i < 3; i++) {
      final movesChanged = !mapEquals(getMovementValues(), _movesForPass);
      if (!movesChanged &&
          getLoadType() == _loadForPass &&
          _modEquipMaxDex() == _maxDexForPass && // FP-151 G11
          !_skillTermsChanged() &&
          setEquals(_bonusAcc.targetsOf('SKILLRANK'), _skillRankTargetsUsed)) {
        break;
      }
      repeatPasses++;
      if (movesChanged) {
        // Review R2: cleared in a finally, so a throw in the walk leaves no
        // stale speeds for later walks.
        final List<Ability> next;
        _movesForGrants = getMovementValues();
        try {
          next = walkGrantedAbilities(dataset, granted: granted);
        } finally {
          _movesForGrants = null;
        }
        if (!_sameAbilities(next, granted)) {
          granted = next;
          _shownGrantedCache = List.unmodifiable(granted);
        }
      }
      _rebuildBonusesFrom(dataset, granted);
    }
  }

  /// FP-84: the speeds the bonus pass used.
  Map<String, int> _movesForPass = const {};

  /// FP-105: the load the bonus pass used (MODEQUIPMAXDEX, ENCUMBERANCE).
  String _loadForPass = 'LIGHT';

  /// FP-115: the speeds a pass left, for the grant walk run before the next
  /// pass (null: [_movesForPass]).
  Map<String, int>? _movesForGrants;

  /// FP-84: the skills Java's SkillFacet holds: those usable untrained and
  /// not exclusive, or exclusive and a class skill (UsableSkillsFacet, review
  /// note), and those with ranks (name or key, case ignored).
  List<Skill> _skillsForBonuses(DataSet dataset) {
    // FP-107: ranks by key ([getSkillBaseRank]); before, a skill whose name
    // was a ranked key counted too (the display skills "Craft ~ X").
    // FP-115: and those with ranks from BONUS:SKILLRANK only, as the last
    // pass left them (TotalSkillRankFacet): pf_Cleric's Knowledge (Planes)
    // had its own class-skill bonus left out. The pass runs again while the
    // SKILLRANK targets change.
    _skillRankTargetsUsed = _bonusAcc.targetsOf('SKILLRANK');
    return [
      for (final s in dataset.skills)
        if ((s.isUntrained() && (!s.isExclusive() || isClassSkill(s.getKeyName()))) ||
            getSkillBaseRank(s) > 0 ||
            (_skillRankTargetsUsed.isNotEmpty && getSkillTotalRank(s) > 0))
          s,
    ];
  }

  /// FP-115: the SKILLRANK targets [_skillsForBonuses] last saw.
  Set<String> _skillRankTargetsUsed = const {};

  /// Java's cap on calcActiveBonuses rounds.
  static const maxGrantRounds = 31;

  /// The rounds the last [_rebuildBonusPasses] took (FP-65 D2), for tests.
  int grantRounds = 0;

  /// FP-115 ac-check: the passes the last [_rebuildBonusPasses] ran again
  /// after the grants settled (speeds, load, skill terms), for tests: at
  /// most 3.
  int repeatPasses = 0;

  /// FP-115 ac-check, for tests: when set, a rebuild that runs more bonus
  /// passes than this throws, so a loop that would not end fails a test
  /// instead of hanging the suite.
  @visibleForTesting
  static int? passLimitForTest;

  /// FP-105 ac-check, for tests: the character's bonus total for
  /// [category] and [target], as the last pass left it (bonuses nothing in
  /// the port reads, such as a size line's ITEMWEIGHT, can only be seen so).
  @visibleForTesting
  double bonusTotalForTest(String category, String target) => _bonusAcc.total(category, target);

  int _passesThisRebuild = 0;

  static bool _sameAbilities(List<Ability> a, List<Ability> b) {
    final sa = Set<Ability>.identity()..addAll(a);
    final sb = Set<Ability>.identity()..addAll(b);
    return sa.length == sb.length && sa.containsAll(sb);
  }

  /// The granted abilities the last bonus pass took its bonuses from.
  List<Ability> _bonusGrantedAbilities = const [];
  /// FP-116: the chosen abilities of the last bonus pass (their natural attacks).
  Set<Ability> _bonusChosenAbilities = const {};

  /// For tests (review F2): the granted abilities the bonuses came from.
  @visibleForTesting
  List<Ability> get bonusGrantedAbilitiesForTest => _bonusGrantedAbilities;

  /// One bonus pass with [granted] as the granted abilities, or stage 1 of
  /// [walkGrantedAbilities] when null.
  void _rebuildBonusesFrom(dynamic dataset, List<Ability>? granted) {
    // FP-84: the speeds as the last pass left them, for PREMOVE and
    // var("MOVE[Walk]") in this pass (they depend on the bonuses: MOVEADD).
    _movesForPass = getMovementValues();
    _passGen++;
    final limit = passLimitForTest;
    if (limit != null && ++_passesThisRebuild > limit) {
      throw StateError('more than $limit bonus passes in one rebuild');
    }
    _skillTermsUsed.clear();

    // Build abbreviation→keyName map from dataset stats (e.g. 'STR'→'Strength').
    // This is used by _statModByAbb and the formula context so that formulas
    // referencing 'STR' resolve to the correct score in statScores.
    _abbToStatKey.clear();
    _statByAbb.clear();
    try {
      final stats = (dataset as dynamic).stats as List? ?? [];
      for (final s in stats) {
        final abb    = (s as dynamic).getAbb()      as String? ?? '';
        final keyN   = (s as dynamic).getKeyName()  as String? ?? '';
        if (abb.isNotEmpty && keyN.isNotEmpty) _abbToStatKey[abb.toUpperCase()] = keyN;
        if (abb.isNotEmpty && s is PCStat) _statByAbb[abb.toUpperCase()] = s;
      }
    } catch (_) {}

    final allBonuses = <ParsedBonus>[];
    // FP-65 D1: the stat lines' own bonuses, for Java's getStatBonusTo.
    final statLineBonuses = <ParsedBonus>[];
    final checkLineBonuses = <ParsedBonus>[]; // FP-87: the game mode's checks'
    // FP-75: the bonuses from equipped items and their EQMODs, left out of
    // the NOEQUIP stat columns (Java BonusManager.getPartialStatBonusFor).
    final equipBonuses = Set<ParsedBonus>.identity();
    // FP-75 rework: each equipped item's own BONUS:WEAPON, by gear key.
    final itemWeapon = <String, List<ParsedBonus>>{};
    // FP-121: each of those items' types (and its EQMODs' as EQMODTYPE=),
    // for a bonus's PRETYPE (Java Equipment.bonusTo judges it on the item:
    // Alchemical Silver's WEAPON|DAMAGE|-1|PRETYPE:1,PIERCING,SLASHING).
    final itemWeaponTypes = <String, List<String>>{};
    // FP-121: Java Equipment.bonusTo adds the game mode's EQSIZEPENALTY
    // bonuses to an item while SYS_35WP is on, with EQUIP.SIZE.INT the
    // item's size and PC.SIZE.INT the character's (a Medium flask of oil
    // thrown by a Small rogue: -2).
    final sizePenalty = SystemCollections.getGameModeNamed(getGameMode())?.getEqSizePenaltyBonuses() ?? const <String>[];
    final sizePenaltyOn = checkRule('SYS_35WP'); // Java Equipment 2537
    List<ParsedBonus> sizePenaltyFor(Map? g, dynamic item) {
      if (sizePenalty.isEmpty || !sizePenaltyOn) return const [];
      String letter(Object? s) => s is String && s.isNotEmpty ? s.substring(0, 1).toUpperCase() : 'M';
      final custom = g?['customSize'] as String? ?? '';
      Object? dataSize;
      try {
        dataSize = (item as dynamic).getSafeObject(CDOMObjectKey.getConstant<String>('RACE_SIZE'));
      } catch (_) {}
      final eq = sizeLetters.indexOf(custom.isNotEmpty ? letter(custom) : letter(dataSize));
      final pc = sizeLetters.indexOf(letter(getRaceSize()));
      if (eq < 0 || pc < 0) return const [];
      return [
        for (final t in sizePenalty)
          ?ParsedBonus.parse(t.replaceAll('EQUIP.SIZE.INT', '$eq').replaceAll('PC.SIZE.INT', '$pc')),
      ];
    }
    List<String> weaponTypesOf(dynamic item, List<dynamic> mods) {
      List<String> of(dynamic o) {
        try {
          return [for (final t in (o as dynamic).getSafeListFor(ListKey.getConstant<String>('TYPE')) as List) t.toString()];
        } catch (_) {
          return const [];
        }
      }
      return [...of(item), for (final m in mods) for (final t in of(m)) 'EQMODTYPE=$t'];
    }

    // Helper: collect ParsedBonus from any CDOMObject
    // FP-75: DEFINESTAT of everything collected (Java's NonStatStatFacet,
    // NonStatToStatFacet, StatMinValueFacet, StatMaxValueFacet).
    final nonStat = <String>{}, statAgain = <String>{}, unlocked = <String>{};
    final minF = <String, List<String>>{}, maxF = <String, List<String>>{}, lockF = <String, List<String>>{};
    void defineStats(dynamic obj) {
      try {
        final list = (obj as dynamic)
            .getSafeListFor(ListKey.getConstant<String>('DEFINESTAT_LIST')) as List?;
        for (final d in list ?? const []) {
          final parts = (d as String).split('|');
          if (parts.length < 2) continue;
          final kind = parts[0].trim().toUpperCase();
          final stat = parts[1].trim().toUpperCase();
          if (kind == 'NONSTAT') nonStat.add(stat);
          if (kind == 'STAT') statAgain.add(stat);
          if (kind == 'UNLOCK') unlocked.add(stat);
          if (parts.length < 3) continue;
          // FP-94 D2: the value is kept as a formula (StatCap, familiars'
          // INT); the rest of the line after the stat is the formula.
          final f = parts.sublist(2).join('|').trim();
          if (f.isEmpty) continue;
          final into = kind == 'MINVALUE' ? minF : kind == 'MAXVALUE' ? maxF : kind == 'LOCK' ? lockF : null;
          (into?[stat] ??= <String>[])?.add(f);
        }
      } catch (_) {}
    }

    void collect(dynamic obj) {
      defineStats(obj);
      try {
        final list = (obj as dynamic)
            .getSafeListFor(ListKey.getConstant<ParsedBonus>('PARSED_BONUS')) as List?;
        if (list != null) {
          for (final b in list) {
            if (b is ParsedBonus) allBonuses.add(b);
          }
        }
      } catch (_) {}
    }

    // Race
    final raceObj = _raceRef.get();
    final raceStart = allBonuses.length;
    if (raceObj != null) {
      collect(raceObj);
    }
    // FP-75: the race's own bonuses, for the Summary's Race column (Java
    // PlayerCharacter.getRaceBonusTo).
    final raceBonuses = allBonuses.sublist(raceStart);

    // FP-64 (review F2): every granted ability's bonuses, from the one walk
    // (race, templates, alignment, deity, domains, the game mode's stats and
    // checks, the chosen abilities, and what those grant).
    final grantedList = granted ??
        (dataset is DataSet ? walkGrantedAbilities(dataset) : const <Ability>[]);
    _bonusGrantedAbilities = grantedList;
    final chainAbilities = Set<Ability>.identity()..addAll(grantedList);
    for (final a in grantedList) {
      collect(a);
    }

    // Class objects — evaluated per-class so classlevel() returns the right value.
    // We don't collect class bonuses into allBonuses (which uses a single context);
    // instead we evaluate them immediately with a per-class FormulaContext.
    final classLevels = _data['classLevels'] as List? ?? [];
    final counts = <String, int>{};
    for (final l in classLevels) {
      if (l is Map) {
        final k = l['classKey'] as String? ?? '';
        counts[k] = (counts[k] ?? 0) + 1;
      }
    }
    // FP-68: class levels for PRECLASS, as Java's PreClassTester reads them.
    final clVars = _classLevelVars(dataset, counts);
    if (dataset is DataSet) {
      final plain = Map<String, double>.of(clVars);
      clVars.addAll(_spellcasterVars(dataset, counts,
          (cat, key) => _classCasterBonus(dataset, counts, plain, cat, key)));
    }
    // Collect class-specific bonuses separately — to be applied below with
    // per-class level context.
    // FP-40: the class line's and the levels' up to the character's level.
    final classBonuses = <String, List<ParsedBonus>>{}; // classKey → bonuses
    try {
      final classes = (dataset as dynamic).classes as List? ?? [];
      for (final cls in classes) {
        final key = (cls as dynamic).getKeyName() as String? ?? '';
        final lvl = counts[key] ?? 0;
        if (lvl == 0) continue;
        if (cls is! PCClass) continue;
        final bonuses = classListUpTo(cls, ListKey.getConstant<ParsedBonus>('PARSED_BONUS'), lvl);
        if (bonuses.isNotEmpty) classBonuses[key] = bonuses;
      }
    } catch (_) {}

    // Selected feats / abilities
    final selectedAbilities = _data['selectedAbilities'] as Map? ?? {};
    // FP-112: found by key and choice ("Key" or "Key|a,b", as the ABILITY
    // line's APPLIEDTO), and each bonus applied once per choice, as Java's
    // BonusManager.getStringListFromBonus over getConsolidatedAssociationList
    // (every selection of the ability; none: once). Before, a "Key|Choice"
    // entry found nothing, so no bonus of an ability taken with a choice
    // counted, in any category.
    final chosenAbilities = <Ability>{};
    final choicesOf = Map<Ability, List<String>>.identity();
    // FP-189: a granted ability's choices, from its grants and from its own
    // selections (Java's getConsolidatedAssociationList: one ability, every
    // association). Its plain bonuses are in once (collect, above); each
    // %LIST bonus counts once per choice. Before FP-189, a chosen ability
    // also granted (35e_Bob's Weapon Focus, chosen for the Uber Sword and
    // granted Weapon Focus (Longsword) by a class level) lost its chosen
    // choices' bonuses: the Uber Sword +1 to hit.
    final grantedChoices = Map<Ability, Set<String>>.identity();
    for (final a in chainAbilities) {
      final ch = grantedChoicesOf(a);
      if (ch.isNotEmpty) grantedChoices[a] = {...ch};
    }
    try {
      for (final cat in selectedAbilities.keys) {
        final keys = (selectedAbilities[cat] as List?)?.cast<String>() ?? [];
        for (final key in keys) {
          final ab = dataset is DataSet ? dataset.findSelectedAbility(cat as String, key) : null;
          if (ab == null) continue;
          final sep = key.indexOf('|');
          final choices = (sep < 0 ? '' : key.substring(sep + 1)).split(',');
          // FP-21: one the race's chain already granted is not counted twice.
          if (chainAbilities.contains(ab)) {
            final cs = [for (final c in choices) if (c.trim().isNotEmpty) c.trim()];
            if (cs.isNotEmpty) (grantedChoices[ab] ??= <String>{}).addAll(cs);
            continue;
          }
          (choicesOf[ab] ??= <String>[]).addAll(choices);
        }
      }
    } catch (_) {}
    grantedChoices.forEach((ab, choices) {
      for (final b in ab.getSafeListFor(ListKey.getConstant<ParsedBonus>('PARSED_BONUS'))) {
        for (final c in choices) {
          final r = bonusForChoice(b, c);
          if (!identical(r, b)) allBonuses.add(r);
        }
      }
    });
    choicesOf.forEach((ab, choices) {
      defineStats(ab);
      chosenAbilities.add(ab);
      for (final b in ab.getSafeListFor(ListKey.getConstant<ParsedBonus>('PARSED_BONUS'))) {
        for (final c in choices) {
          allBonuses.add(bonusForChoice(b, c.trim()));
        }
      }
    });
    _bonusChosenAbilities = chosenAbilities;
    // (What a chosen ability grants, e.g. a chosen subrace's traits, is in
    // the granted walk above.)
    // FP-87: the FEAT abilities' SAVE, WEAPON and WEAPONPROF bonuses, for
    // the saves' FEATS part and the weapons' FEATHIT (Java getFeatBonusTo:
    // normal, virtual and automatic feats).
    bool featKind(ParsedBonus b) {
      final c = b.category.toUpperCase();
      return c == 'SAVE' || c == 'WEAPON' || c.startsWith('WEAPONPROF=');
    }
    // Review R1 checked: not per choice. Java's getFeatBonusTo matches the
    // feats' bonus lists as written (getPObjectWithCostBonusTo over
    // getBonusList), so a WEAPONPROF=%LIST bonus (Weapon Focus) never matches
    // WEAPONPROF=<prof>: FEATHIT +0 (csheets/35e_Bob.xml, the Uber Sword).
    final featBonuses = <ParsedBonus>[
      for (final a in {...grantedList, ...chosenAbilities})
        if (a.getCategory().toUpperCase() == 'FEAT')
          for (final b in a.getSafeListFor(ListKey.getConstant<ParsedBonus>('PARSED_BONUS')))
            if (featKind(b)) b,
    ];

    // FP-65 step B: the other objects the character has, as Java's
    // getBonusContainerList (CDOMObjectConsolidationFacet). Before, only the
    // applied templates, and no alignment, deity or domain bonus counted.
    // - Every template the character has, each once: the applied ones and
    //   those granted by TEMPLATE: on the race, an ability, a class level or
    //   another template, and a template's HD:/LEVEL: templates (the grant
    //   walk's list, FP-90 F1; before the first walk, the applied list).
    // - The alignment, the deity and the chosen domains.
    // - The game mode's stats and checks, every bonus (FP-65 step D1): the
    //   Dexterity line's AC 10 and DEX (capped by MODEQUIPMAXDEX), the
    //   Strength line's melee to-hit and damage, Constitution's HP,
    //   Intelligence's MODSKILLPOINTS and LANG, each check's stat. The port's
    //   own versions of those rules are gone in the same step (review N2).
    final appliedTemplateKeys = _data['appliedTemplates'] as List? ?? [];
    final bonusTemplates = Set<PCTemplate>.identity();
    if (dataset is DataSet) {
      bonusTemplates.addAll(_walkedTemplates ?? const <PCTemplate>[]);
      for (final tpl in dataset.templates) {
        if (appliedTemplateKeys.contains(tpl.getKeyName())) bonusTemplates.add(tpl);
      }
      bonusTemplates.forEach(collect);
      followerCompanionMods(dataset).forEach(collect); // FP-63
      masterCompanionMods(dataset).forEach(collect); // FP-63 part B
      collect(_alignmentRef.get());
      collect(_deityRef.get());
      final domains = {for (final k in getSelectedDomainKeys()) k.toLowerCase()};
      for (final d in dataset.domains) {
        if (domains.contains(d.getKeyName().toLowerCase())) collect(d);
      }
      for (final o in <CDOMObject>[...dataset.stats, ...dataset.checks]) {
        // FP-151 G12: Java's StatFacet and CheckFacet feed the character's
        // objects, so a stat line's own DEFINESTAT counts (Killshot's
        // DEFINESTAT:LOCK|BOD|0 on Body). Before, not read there.
        defineStats(o);
        for (final b in o.getSafeListFor(ListKey.getConstant<ParsedBonus>('PARSED_BONUS'))) {
          allBonuses.add(b);
          if (o is PCStat) statLineBonuses.add(b);
          if (o is! PCStat) checkLineBonuses.add(b); // FP-87: the saves' STATMOD
        }
      }
    }

    // FP-84: the skills' own bonuses (synergies, 3.5e Jump's speed terms).
    // Java's PlayerCharacter.getCDOMObjectList takes them from SkillFacet:
    // every skill usable untrained and not exclusive (UsableSkillsFacet,
    // MasterUsableSkillFacet) and every skill with ranks (rankChanged).
    if (dataset is DataSet) {
      for (final s in _skillsForBonuses(dataset)) {
        collect(s);
      }
    }

    // FP-84, FP-105: the current size line's bonuses, as Java, where the
    // size (getSizeAdjustment) is one of the character's objects: AC, attack
    // and grapple (3.5e S.MOD `BONUS:COMBAT|AC|1|TYPE=Size`,
    // `TOHIT.GRAPPLE|-5`), Hide, LOADMULT (PRELEGSGTEQ:4), and the STR, DEX
    // and CON of a size change (PREBASESIZELT). Not ITEMWEIGHT, ITEMCOST and
    // ITEMCAPACITY: those size an item (Java's Equipment), not the
    // character. Before, the SKILL bonuses only, and a 3.5e table
    // (_applySizeModifiers) for AC, attack and grapple in every game mode.
    if (dataset is DataSet) {
      final sizeNow = getRaceSize().toUpperCase();
      for (final z in dataset.sizeAdjustments) {
        if (z.getKeyName().toUpperCase() != sizeNow) continue;
        for (final b in z.getSafeListFor(ListKey.getConstant<ParsedBonus>('PARSED_BONUS'))) {
          if (!b.category.toUpperCase().startsWith('ITEM')) allBonuses.add(b);
        }
      }
    }

    // FP-128: the age set's bonuses (the BIOSET files' AGESET lines: Middle
    // Age STR, CON, DEX -1 and INT, WIS, CHA +1, ...), as Java, where
    // getBonusContainerList adds AgeSetFacet's set to the character's
    // objects. Before, none: the age set index was always 0.
    final ageSet = _ageSet(dataset);
    if (ageSet != null) allBonuses.addAll(ageSet.parsedBonuses);

    // Equipped items + their EQMOD bonuses. FP-75: one pass per equipped
    // item of the character (two of the same base item both count, as in
    // Java). A customised item's own EQMODs, read from the .pcg, replace the
    // base item's (Java PCGVer2Parser clears the base item's EQMOD list, then
    // Equipment.load adds the saved ones), and a %CHOICE bonus is made once
    // per chosen value, "=" read as "|" (Java Equipment.addEqModifiers and
    // EquipmentModifier.getBonusList): "BNS_ENHC_AB|CHA=+2" gives
    // BONUS:STAT|CHA|+2|TYPE=Enhancement.
    final equippedKeys = _equippedDatasetKeys(); // FP-22
    // FP-151 G2: the equipped items' EQMODs, active objects as Java's
    // ActiveEqModFacet: their DEFINEs count (Fantasy Craft's DP modifier
    // DEFINEs ArmorDPValue, which its BONUS:VAR|ArmorDPValue|%CHOICE sets).
    final activeEqMods = <Object>[];
    final activeItems = <Object>[]; // FP-197a
    _activeEquipObjects = const []; // FP-197 R1 N3: none from a pass that threw
    final equipStart = allBonuses.length;
    final itemAcChecks = <({dynamic item, int acCheck, List<ParsedBonus> bonuses, List<String> types, int? maxDex, List<ParsedBonus> maxDexBonuses})>[];
    try {
      final equipment = (dataset as dynamic).equipment as List? ?? [];
      final itemByKey = <String, dynamic>{}, modByKey = <String, dynamic>{};
      for (final item in equipment) {
        final k = (item as dynamic).getKeyName() as String? ?? '';
        if (k.isEmpty) continue;
        if (item is EqModEquipment) {
          modByKey[k] = item;
        } else {
          itemByKey[k] = item;
        }
      }
      final gearByKey = <String, Map>{
        for (final g in _data['gear'] as List? ?? const [])
          if (g is Map && g['key'] is String) g['key'] as String: g,
      };
      final usedMods = <dynamic>[]; // FP-84: this item's EQMODs
      void collectMod(dynamic mod, String args) {
        usedMods.add(mod);
        activeEqMods.add(mod as Object);
        try {
          final list = (mod as dynamic)
              .getSafeListFor(ListKey.getConstant<ParsedBonus>('PARSED_BONUS')) as List?;
          for (final b in list ?? const []) {
            if (b is! ParsedBonus) continue;
            if (b.formula.contains('%CHOICE') ||
                b.targets.any((t) => t.contains('%CHOICE'))) {
              continue;
            }
            allBonuses.add(b);
          }
          final texts = (mod as dynamic)
              .getSafeListFor(ListKey.getConstant<String>('CHOICE_BONUS_TEXT')) as List?;
          if (texts == null || texts.isEmpty || args.isEmpty) return;
          for (final assoc in args.split('|')) {
            if (assoc.trim().isEmpty) continue;
            final choice = assoc.trim().replaceAll('=', '|');
            for (final t in texts) {
              final b = ParsedBonus.parse((t as String).replaceAll('%CHOICE', choice));
              if (b != null) allBonuses.add(b);
            }
          }
        } catch (_) {}
      }

      // An item's EQMODs' bonuses (a customized item's own list, with their
      // choices; else the data item's EQMOD keys).
      void collectItemMods(Map? g, dynamic item) {
        try {
          if (g != null && g.containsKey('baseItem')) {
            final args = g['eqmodArgs'] as Map? ?? const {};
            for (final mk in g['eqmods'] as List? ?? const []) {
              if (mk is! String) continue;
              final mod = modByKey[mk] ?? modByKey[mk.toUpperCase()];
              if (mod != null) collectMod(mod, args[mk.toUpperCase()] as String? ?? '');
            }
          } else {
            // FP-147: each data modifier with its arguments, as Java's
            // EqModRef (EqmodToken): "BNS_ENHC_AB|CHA=+2" applies
            // BNS_ENHC_AB with CHA=+2.
            final eqmods = (item as dynamic)
                .getSafeListFor(ListKey.getConstant<String>('EQMOD_INFO')) as List?;
            for (final info in eqmods ?? const []) {
              if (info is! String) continue;
              final bar = info.indexOf('|');
              final mk = bar < 0 ? info : info.substring(0, bar);
              final mod = modByKey[mk] ?? modByKey[mk.toUpperCase()] ?? itemByKey[mk];
              if (mod != null) collectMod(mod, bar < 0 ? '' : info.substring(bar + 1));
            }
          }
        } catch (_) {}
      }

      final seen = <String>{};
      for (final v in [
        ...(_data['equippedSlots'] as Map? ?? const {}).values,
        ...?(_data['equippedOther'] as List?), // FP-75: location "Equipped"
      ]) {
        if (v is! String || !seen.add(v)) continue;
        final g = gearByKey[v];
        final item = itemByKey[(g?['dsKey'] as String?) ?? v];
        if (item == null) continue;
        final itemStart = allBonuses.length; // FP-75 rework
        activeItems.add(item as Object);
        usedMods.clear();
        collect(item);
        collectItemMods(g, item);
        // FP-84: an equipped armour or shield's own armour check penalty
        // (Java Equipment.preFormulaAcCheck: ACCHECK plus the item's
        // BONUS:EQMARMOR|ACCHECK, judged on the item and its EQMODs' types,
        // at most 0). Worked out once the character's bonuses are known.
        try {
          final isArmor = (item as dynamic).isArmor() as bool? ?? false;
          final isShield = (item as dynamic).isShield() as bool? ?? false;
          if (isArmor || isShield) {
            List<String> typesOf(dynamic o) {
              try {
                return [
                  for (final t in (o as dynamic).getSafeListFor(ListKey.getConstant<String>('TYPE')) as List)
                    t.toString(),
                ];
              } catch (_) {
                return const [];
              }
            }
            itemAcChecks.add((
              item: item,
              acCheck: (item as dynamic).getAcCheck() as int? ?? 0,
              bonuses: [
                for (final b in allBonuses.sublist(itemStart))
                  if (b.category.toUpperCase() == 'EQMARMOR' &&
                      b.targets.any((t) => t.toUpperCase() == 'ACCHECK'))
                    b,
              ],
              // FP-87: and its MAXDEX with BONUS:EQMARMOR|MAXDEX (Mithral +2).
              maxDex: (item as dynamic).getMaxDex() as int?,
              maxDexBonuses: [
                for (final b in allBonuses.sublist(itemStart))
                  if (b.category.toUpperCase() == 'EQMARMOR' &&
                      b.targets.any((t) => t.toUpperCase() == 'MAXDEX'))
                    b,
              ],
              types: [
                ...typesOf(item),
                for (final m in usedMods)
                  for (final t in typesOf(m)) 'EQMODTYPE=$t',
              ],
            ));
          }
        } catch (_) {}
        // PLUS:N enhancement bonus — synthesise BONUS entries for armor/shield
        // AC (weapons get their enhancement from BONUS:WEAPON in EQMOD LSTs).
        try {
          final plus = (item as dynamic).getPlus() as int? ?? 0;
          if (plus > 0) {
            final isArmor  = (item as dynamic).isArmor()  as bool? ?? false;
            final isShield = (item as dynamic).isShield()  as bool? ?? false;
            if (isArmor) {
              final b = ParsedBonus.parse('COMBAT|AC|$plus|TYPE=ARMORENHANCEMENT');
              if (b != null) allBonuses.add(b);
            }
            if (isShield) {
              final b = ParsedBonus.parse('COMBAT|AC|$plus|TYPE=SHIELDENHANCEMENT');
              if (b != null) allBonuses.add(b);
            }
          }
        } catch (_) {}
        // FP-75 rework: an item's own BONUS:WEAPON (its EQMODs' +1 to hit and
        // damage, ...) belongs to that weapon only (Java Equipment.bonusTo
        // "WEAPON"); Java's attack totals (AttackInfo) never read WEAPON. So
        // they leave the character's list and are kept per item.
        final own = <ParsedBonus>[
          if (((item as dynamic).isWeapon() as bool? ?? false)) ...sizePenaltyFor(g, item),
        ];
        for (var i = allBonuses.length - 1; i >= itemStart; i--) {
          final cat = allBonuses[i].category.toUpperCase();
          if (cat == 'WEAPON' || cat == 'EQMWEAPON') { // FP-117: EQMWEAPON too
            own.insert(0, allBonuses.removeAt(i));
          }
        }
        if (own.isNotEmpty) {
          itemWeapon[v] = own;
          itemWeaponTypes[v] = weaponTypesOf(item, usedMods);
        }
      }
      // FP-116 point 2: every other weapon's own BONUS:WEAPON (a carried
      // masterwork weapon's +1 to hit), for its row in the weapon list (Java
      // Equipment.bonusTo works on any item). Its other bonuses do not count.
      for (final e in gearByKey.entries) {
        if (seen.contains(e.key) || itemWeapon.containsKey(e.key)) continue;
        final item = itemByKey[(e.value['dsKey'] as String?) ?? e.key] ??
            itemByKey[e.value['baseItem'] as String? ?? ''];
        if (item == null || !((item as dynamic).isWeapon() as bool? ?? false)) continue;
        final start = allBonuses.length;
        try {
          for (final b in (item as dynamic).getSafeListFor(ListKey.getConstant<ParsedBonus>('PARSED_BONUS')) as List) {
            if (b is ParsedBonus) allBonuses.add(b);
          }
        } catch (_) {}
        usedMods.clear();
        collectItemMods(e.value, item);
        final own = [
          ...sizePenaltyFor(e.value, item),
          for (final b in allBonuses.sublist(start))
            if (b.category.toUpperCase() == 'WEAPON' || b.category.toUpperCase() == 'EQMWEAPON') b,
        ];
        allBonuses.removeRange(start, allBonuses.length);
        if (own.isNotEmpty) {
          itemWeapon[e.key] = own;
          itemWeaponTypes[e.key] = weaponTypesOf(item, usedMods);
        }
      }
    } catch (_) {}
    equipBonuses.addAll(allBonuses.sublist(equipStart));

    // FP-89: the bonuses an ability line saved (SAVE:BONUS|...), as Java's
    // PCGVer2Parser applies them: ADD:SPELLCASTER|Sorcerer's choice is
    // SAVE:BONUS|PCLEVEL|SORCERER|1 (35e_Ivan). Only for abilities the
    // character still has.
    try {
      final saves = _data['abilitySaves'];
      final selected = _data['selectedAbilities'];
      if (saves is Map && selected is Map) {
        for (final e in saves.entries) {
          final key = e.key.toString();
          final bar = key.indexOf('|');
          if (bar <= 0) continue;
          final list = selected[key.substring(0, bar)];
          if (list is! List || !list.contains(key.substring(bar + 1))) continue;
          for (final v in (e.value as List? ?? const [])) {
            final text = v.toString().replaceAll('&pipe;', '|');
            if (!text.toUpperCase().startsWith('BONUS|')) continue;
            final b = ParsedBonus.parse(text.substring(6));
            if (b != null) allBonuses.add(b);
          }
        }
      }
    } catch (_) {}

    // FP-129: the saved ADD:SPELLCASTER choices (race, class levels) and the
    // class levels' saved bonuses, as Java's PCGVer2Parser restores them.
    allBonuses.addAll(_savedSpellcasterGrants(dataset));

    // Active temporary bonuses (manually added or from abilities)
    final tempStart = allBonuses.length; // FP-75
    try {
      final tempBonusList = _data['tempBonuses'] as List? ?? [];
      for (final tb in tempBonusList) {
        if (tb is! Map) continue;
        if (!(tb['active'] as bool? ?? true)) continue;
        final subBonuses = tb['bonuses'];
        if (subBonuses is List) {
          // Grouped structure: one entry, multiple bonus sub-objects
          for (final sub in subBonuses) {
            if (sub is! Map) continue;
            final category  = sub['category']  as String? ?? '';
            final targets   = sub['targets']   as List?;
            final target0   = sub['target']    as String? ?? '';
            final formula   = sub['formula']   as String? ?? sub['value'] as String? ?? '0';
            final bonusType = sub['bonusType'] as String? ?? '';
            final tgts = (targets != null && targets.isNotEmpty)
                ? targets.map((t) => t.toString()).toList()
                : (target0.isNotEmpty ? [target0] : <String>[]);
            for (final tgt in tgts) {
              if (category.isEmpty || tgt.isEmpty) continue;
              final bonusStr = bonusType.isNotEmpty
                  ? '$category|$tgt|$formula|TYPE=$bonusType'
                  : '$category|$tgt|$formula';
              final bonus = ParsedBonus.parse(bonusStr);
              if (bonus != null) allBonuses.add(bonus);
            }
          }
        } else {
          // Legacy flat structure
          final category  = tb['category']  as String? ?? '';
          final target    = tb['target']    as String? ?? '';
          final valueStr  = tb['value']     as String? ?? '0';
          final bonusType = tb['bonusType'] as String? ?? '';
          if (category.isEmpty || target.isEmpty) continue;
          final bonusStr = bonusType.isNotEmpty
              ? '$category|$target|$valueStr|TYPE=$bonusType'
              : '$category|$target|$valueStr';
          final bonus = ParsedBonus.parse(bonusStr);
          if (bonus != null) allBonuses.add(bonus);
        }
      }
    } catch (_) {}
    // FP-75: left out of the NOTEMP stat columns (Java getPartialStatFor).
    final tempBonusSet = Set<ParsedBonus>.identity()..addAll(allBonuses.sublist(tempStart));
    _nonAbilityStats = nonStat.difference(statAgain);
    _unlockedStats = unlocked;
    _statMinF = minF;
    _statMaxF = maxF;
    _statLockF = lockF;

    // ---- Pass 1: the DEFINEs of the objects the character has ----
    // FP-65 step A, as Java's VariableFacet: every DEFINE formula is kept
    // with its source and worked out in each round below; the largest wins
    // (formulas read variables with isMax). Before, only plain numbers were
    // read (a formula gave 0) and the first DEFINE of a name won.
    final charVars = <String, double>{};
    final defines = <String, ({String name, List<({String formula, int classLevel, int nonEpic})> formulas})>{};
    final defineSeen = Set<Object>.identity();
    final nonEpic = nonEpicClassLevels();
    final hd = monsterLevelCount(); // FP-132 R1: Java's HD
    void addDefines(Object? o, [int classLevel = 0]) {
      if (o is! CDOMObject || !defineSeen.add(o)) return;
      for (final d in definesOf(o,
          classLevel: classLevel,
          levelSources: o is PCClass ? levelSourcesOf(o) : null,
          levelCounts: o is PCClass ? (s, n) => s is PCClass && levelEntryCounts(o, s, n) : null)) {
        final e = defines[d.name.toUpperCase()] ??= (name: d.name, formulas: []);
        e.formulas.add((formula: d.formula, classLevel: classLevel,
            nonEpic: o is PCClass ? nonEpic[o.getKeyName()] ?? -1 : -1));
      }
    }

    addDefines(raceObj);
    if (dataset is DataSet) {
      for (final cls in dataset.classes) {
        final lvl = counts[cls.getKeyName()] ?? 0;
        if (lvl > 0) addDefines(cls, lvl);
      }
      for (final e in selectedAbilities.entries) {
        if (e.value is! List) continue;
        for (final key in (e.value as List).cast<String>()) {
          addDefines(dataset.findAbility(e.key as String, key));
        }
      }
    }

    // ---- Pass 2: Evaluate BONUS:VAR to accumulate variable values ----
    // Build statScores keyed by abbreviation ('STR', 'DEX', ...) so that
    // formula expressions like "STR" and "STRSCORE" resolve correctly.
    // _abbToStatKey maps 'STR' → 'Strength' (stat key name in _data['statScores']).
    final statScores = <String, int>{};
    final scoreMap = _data['statScores'] as Map? ?? {};
    scoreMap.forEach((k, v) {
      final keyUpper = k.toString().toUpperCase();
      final score = (v as num?)?.toInt() ?? 10;
      // If we have an abbreviation that maps to this key name, use the abbreviation.
      // Also keep the full-key form so both 'STR' and 'STRENGTH' resolve.
      statScores[keyUpper] = score;
    });
    // Add/overwrite using abbreviation keys so formulas reference the right value.
    for (final entry in _abbToStatKey.entries) {
      final abb  = entry.key;                // e.g. 'STR'
      final keyN = entry.value;              // e.g. 'Strength'
      final score = (scoreMap[keyN] as num?)?.toInt() ?? 10;
      statScores[abb] = score;
    }
    // FP-65 B: a formula's STR, DEX, ... is the stat's total, as Java's
    // (StatCalcFacet: base plus BONUS:STAT), taken from the last pass;
    // rebuildBonuses runs the passes again while the totals change. Before,
    // the base score, so Starfinder's `BONUS:VAR|INITCOMP|DEX` on a Ysoki
    // gave +1 where Java's DEX is +5.
    _statTotalsUsed?.forEach((abb, total) => statScores[abb] = total);
    final statMods = statScores.map((k, v) => MapEntry(k, _modForScore(_statByAbb[k], v))); // FP-151 G12

    // Java PlayerCharacter.getVariable adds the BONUS:VAR total to a
    // variable only when an active object DEFINEs it; a name nothing defines
    // gets no bonus. Before, the port added it to any name, so once FP-74
    // migrated pf_Rogue's "Trait ~ Natural-Born Leader", its
    // `BONUS:VAR|LeadershipScore|1` made a LeadershipScore (and a leadership
    // block) that Java does not have; only the Leadership feat DEFINEs it.
    // The defined names come from every object the character has, as wide as
    // the port knows them (FP-65 builds the variables as Java does).
    // FP-65 step A: these objects' DEFINEs give values too, not only names.
    void addDefined(Object? o) => addDefines(o);
    chainAbilities.forEach(addDefined);
    if (dataset is DataSet) {
      // FP-79: the granted abilities (chainAbilities) now include what the
      // classes grant (3e's Barbarian grants "Rage", which DEFINEs
      // RageTimes), from the one walk; FP-74's separate class chain is gone.
      _saSources(dataset, granted: grantedList).forEach(addDefined);
      for (final e in dataset.equipment) {
        if (equippedKeys.contains(e.getKeyName())) addDefined(e);
      }
      activeEqMods.forEach(addDefined); // FP-151 G2
      _activeEquipObjects = [...activeItems, ...activeEqMods]; // FP-197a
      // Review D1: the skills Java's SkillFacet holds, e.g. Pathfinder's
      // Swim, which DEFINEs RacialBonus_Swim. FP-84: with the skills usable
      // untrained too (UsableSkillsFacet), as the bonuses above.
      _skillsForBonuses(dataset).forEach(addDefined);
      // FP-84: the stats' DEFINEs (3.5e SynergyBonus).
      dataset.stats.forEach(addDefined);
    }
    bool isDefined(String target) => defines.containsKey(target.toUpperCase());

    // The DEFINE values against [vars] (the last round's variables): each
    // formula in its source's context (a class's level for classlevel()),
    // the largest per variable (Java VariableFacet.getVariableValue, isMax).
    Map<String, double> defineValues(Map<String, double> vars) {
      final out = <String, double>{};
      for (final d in defines.values) {
        double? best;
        for (final f in d.formulas) {
          final v = double.tryParse(f.formula) ??
              FormulaEvaluator.evaluate(
                  f.formula,
                  FormulaContext(
                    statMods: statMods, statScores: statScores,
                    totalLevel: classLevels.length, variables: vars,
                    monsterLevels: hd,
                    currentClassLevel: f.classLevel,
                    nonEpicClassLevel: f.nonEpic,
                  ));
          if (best == null || v > best) best = v;
        }
        out[d.name] = best ?? 0.0;
      }
      return out;
    }

    // FP-64: a BONUS:VAR applies only when its PREs pass, as in Java. Before,
    // every one applied, so Pathfinder's `BONUS:VAR|Dwarf_ReplaceVision|1|
    // PREFACT:1,ABILITIES,Dwarf_ReplaceVision=True` set the variable for
    // every Dwarf and the racial traits it gates were dropped. Review F1:
    // only the kinds this context really knows are judged
    // ([judgePre], with the granted abilities as well as the
    // chosen); the others (PRECLASS, PRETEMPLATE, PRESIZE, PREDEITY, PREVAR,
    // ...) pass as before, until FP-65 gives the real state.
    final grantedByCat = <String, Set<String>>{};
    for (final a in grantedList) {
      (grantedByCat[a.getCategory()] ??= <String>{}).add(a.getKeyName());
    }
    // FP-64 rework: PREVAR is judged too, against the variables, worked to a
    // fixed point. Each round starts from the DEFINE values and judges PREVAR
    // against the last round's result (at most 4 rounds). Before, PREVAR
    // passed here, so once the single walk gave the bonus pass Pathfinder's
    // `Base Size ~ Medium`, every `BONUS:VAR|AC_Natural_Armor|n|
    // PREVARGTEQ:SizeIncrease,k` applied (Merisiel AC +14). FP-65 C: an
    // operand that is a formula is worked out as Java's PreVariableTester
    // does (getVariableValue), against the last round; one the formula
    // evaluator does not know still passes ([judgePre]).
    // FP-64 rework, review R1: the class objects' BONUS:VARs and CL.x go in
    // each round, before the round is compared, so a race, template or
    // chosen-ability BONUS:VAR gated by PREVAR on a class-set variable
    // (Pathfinder's Dual Strike, PREVARGTEQ:StalkerLVL,10) sees the class's
    // value. Before, they were added after the loop and such a PREVAR failed.
    // FP-79 (review R1): the class objects' VAR bonuses, each with its
    // class's level (classlevel(), a bare CL). They go into each round's
    // bonuses below, ungated as before.
    final classVarBonuses = <({ParsedBonus bonus, int classLevel})>[];
    final varNonEpic = Map<ParsedBonus, int>.identity(); // FP-132
    try {
      final classes = (dataset as dynamic).classes as List? ?? [];
      for (final cls in classes) {
        final clsKey = (cls as dynamic).getKeyName() as String? ?? '';
        final clsLvl = counts[clsKey] ?? 0;
        if (clsLvl == 0) continue;
        if (cls is! PCClass) continue;
        // FP-40: with the levels' up to the character's level.
        for (final b in classListUpTo(cls, ListKey.getConstant<ParsedBonus>('PARSED_BONUS'), clsLvl)) {
          if (b.category == 'VAR') {
            classVarBonuses.add((bonus: b, classLevel: clsLvl));
            varNonEpic[b] = nonEpic[clsKey] ?? -1;
          }
        }
      }
    } catch (_) {}

    void setClassLevelVars() {
      // Expose class levels as CL.<ClassName> variables for PRECLASS evaluation
      for (final entry in counts.entries) {
        charVars['CL.${entry.key}'] = entry.value.toDouble();
      }
      // FP-68: and CL.SPELLCASTER, CL.SPELLCASTER.<TYPE>, CL.ANY.
      for (final e in clVars.entries) {
        if (e.key.startsWith('CL.SPELLCASTER') || e.key.startsWith('CL.TYPE.') || e.key == 'CL.ANY') {
          charVars[e.key] = e.value;
        }
      }
      // Also expose by display name for convenience
      try {
        final classes = (dataset as dynamic).classes as List? ?? [];
        for (final cls in classes) {
          final key = (cls as dynamic).getKeyName() as String? ?? '';
          final name = (cls as dynamic).getDisplayName() as String? ?? '';
          final lvl = counts[key] ?? 0;
          if (lvl > 0 && name.isNotEmpty && name != key) {
            charVars['CL.$name'] = lvl.toDouble();
          }
        }
      } catch (_) {}
    }

    charVars.addAll(defineValues(const {}));
    // FP-65 D1 review F2: Java's STAT.<n> terms (n the stat's place in the
    // game mode), with .MOD, .NOEQUIP and .NOTEMP, from the last pass's
    // totals, as MODEQUIPMAXDEX (the passes repeat until they settle).
    // Pathfinder's Intelligence line reads
    // var("STAT.3.MOD.NOEQUIP.NOTEMP") for MODSKILLPOINTS; it was 0.
    // Each round adds them (FP-87: the add before the rounds was dead).
    // FP-105: with Java's ENCUMBERANCE term, the load's order (light 0,
    // medium 1, heavy 2, overloaded 3; PCEncumberanceTermEvaluator), in
    // every round: the 3.5e DEX line's BONUS:VAR|MXDXEN|n|
    // PREVAREQ:ENCUMBERANCE,n. Before, always 0.
    _loadForPass = getLoadType();
    final statTerms = <String, double>{
      if (dataset is DataSet) ...statIndexTerms(dataset),
      'ENCUMBERANCE': _loadIndex(_loadForPass).toDouble(),
      // FP-105: Java's LEGS term (PRELEGS: the size lines' quadruped LOADMULT).
      'LEGS': getLegs().toDouble(),
      // FP-151 G11: Java's MODEQUIPMAXDEX term for a BONUS:VAR too (5e:
      // BONUS:VAR|AbilityScoreLimit|min(MODEQUIPMAXDEX,MXDXEN)). Before, it
      // was set only after the VAR rounds, so a VAR formula read 0.
      'MODEQUIPMAXDEX': (_maxDexForPass = _modEquipMaxDex()).toDouble(),
    };
    var lastRound = Map<String, double>.of(charVars);
    // FP-79: count("ABILITIES", ...) over the character's abilities, chosen
    // (NORMAL) and granted (AUTOMATIC), as Java's JepCountType ABILITIES
    // over getCNAbilities. 3.5e's UncannyDodgeTracker counts
    // `TYPE=Uncanny Dodge` abilities; it read 0, so no "Uncanny Dodge" row.
    final countPool = <({Ability ability, String nature})>[
      if (dataset is DataSet)
        for (final e in selectedAbilities.entries)
          if (e.value is List)
            for (final k in (e.value as List).cast<String>())
              if (dataset.findSelectedAbility(e.key as String, k) case final Ability a)
                (ability: a, nature: 'NORMAL'),
      for (final a in grantedList) (ability: a, nature: _virtualGranted.contains(a) ? 'VIRTUAL' : 'AUTOMATIC'),
    ];
    double countWith(List<String> args) =>
        args.first.trim().toUpperCase() == 'ABILITIES'
            ? countAbilities(countPool, args.sublist(1)).toDouble()
            : 0.0;
    // FP-79 (ac-check, the Monk's AC; review R1): each VAR bonus is worked
    // out once per round, after the bonuses that add to the variables its
    // formula names, against the totals so far, as Java's
    // BonusManager.processBonus. A bonus already being worked out (its own
    // target, or a loop of two) is skipped there, as Java's prevProcessed
    // ("Ignoring bonus loop"). So a chain such as the 3.5e Monk's
    // `MonkACLVL = MonkLVL`, `MonkACBonus = MonkStatBonus + MonkACLVL/5`
    // settles, and `DEFINE:X|10` with `BONUS:VAR|X|X` gives 20 once.
    // Before, a round read the DEFINE values (chains ended at 0); then the
    // last round's totals (a self-reference grew every round).
    // The rounds remain for the PREVAR gates, judged against the last round.
    for (var round = 0; round < 10; round++) {
      charVars
        ..clear()
        ..addAll(defineValues(lastRound))
        ..addAll(statTerms);
      setClassLevelVars();
      final varPreCtx = dataset is DataSet
          ? _grantCtxWith(dataset, grantedByCat, full: true, grantedAbilities: grantedList,
              variables: {
                ...clVars,
                for (final e in lastRound.entries) e.key.toUpperCase(): e.value,
              })
          : null;
      final operandCtx = FormulaContext(
        statMods: statMods, statScores: statScores,
        totalLevel: classLevels.length, classLevels: counts, monsterLevels: hd,
        variables: {for (final e in lastRound.entries) e.key.toUpperCase(): e.value},
        countArgs: countWith,
        charbonusto: (category, target) => _bonusAcc.totalWithAll(category, target),
        termFn: dataset is DataSet ? (t) => countEqTypeTerm(t, _gearForTerms(dataset)) : null,
      );
      double? operand(String o) => FormulaEvaluator.tryEvaluate(o, operandCtx);
      final items = <({ParsedBonus bonus, int classLevel})>[
        for (final bonus in allBonuses)
          if (bonus.category == 'VAR' &&
              (varPreCtx == null ||
                  bonus.prereqs.every((p) =>
                      judgePre(p, varPreCtx, operand))))
            (bonus: bonus, classLevel: 0),
        ...classVarBonuses,
      ];
      processVarBonuses(items, charVars, (item) => FormulaContext(
            statMods: statMods, statScores: statScores,
            totalLevel: classLevels.length, variables: charVars,
            monsterLevels: hd,
            currentClassLevel: item.classLevel,
            nonEpicClassLevel: varNonEpic[item.bonus] ?? -1,
            countArgs: countWith,
          ), isDefined,
          bonusStacks: SystemCollections.getGameModeNamed(_str('gameMode'))?.getBonusStacks() ?? '');
      final same = charVars.length == lastRound.length &&
          charVars.entries.every((e) => lastRound[e.key] == e.value);
      lastRound = Map<String, double>.of(charVars);
      if (same) break;
    }
    // Compute CMB / CMD from BAB + stat mods + size
    // Size combat modifier: Fine=-8 Dim=-4 Tiny=-2 Small=-1 Med=0 Large=+1 Huge=+2 Garg=+4 Col=+8
    const _sizeCombatMods = {
      'F': -8, 'D': -4, 'T': -2, 'S': -1, 'M': 0,
      'L': 1, 'H': 2, 'G': 4, 'C': 8,
    };
    final sizeMod = _sizeCombatMods[getRaceSize()] ?? 0;
    final strMod = statMods['STR'] ?? 0;
    final dexMod = statMods['DEX'] ?? 0;
    final babInt = int.tryParse(getBAB().split('/').first.replaceAll('+', '')) ?? 0;
    final cmb = babInt + strMod + sizeMod;
    final cmd = 10 + babInt + strMod + dexMod + sizeMod;
    charVars['CMB']        = cmb.toDouble();
    charVars['CMB_STAT']   = strMod.toDouble(); // for CMB_STAT.INTVAL.SIGN
    charVars['CM_SizeMod'] = sizeMod.toDouble();
    charVars['CMD']        = cmd.toDouble();
    // Combat maneuver sub-types — per-maneuver bonuses are feats/abilities,
    // stub to base CMB/CMD until ability bonuses are read.
    for (final m in ['Bull', 'BullRush', 'DirtyTrick', 'Disarm', 'Drag',
                     'Grapple', 'Overrun', 'Reposition', 'Steal', 'Sunder', 'Trip']) {
      charVars['CMB_$m'] = cmb.toDouble();
      charVars['CMB_${m}_DEF'] = cmd.toDouble();
      charVars['CMD_$m'] = cmd.toDouble();
    }

    // Store resolved variables for getVariable() access
    _data['charVariables'] = Map<String, double>.from(charVars);

    final classLevelCounts = counts.map((k, v) => MapEntry(k, v));

    // Build spell lookup maps for PRESPELL / PRESPELLSCHOOL evaluators.
    final spellSchoolMap    = <String, String>{};
    final spellSubSchoolMap = <String, String>{};
    final spellDescriptorMap= <String, String>{};
    try {
      final spellList = (dataset as dynamic).spells as List? ?? [];
      for (final sp in spellList) {
        final name = ((sp as dynamic).getDisplayName() as String? ?? '').toLowerCase();
        if (name.isEmpty) continue;
        final school   = (sp as dynamic).getString(StringKey.genre)      as String? ?? '';
        final subSchool= (sp as dynamic).getString(StringKey.setting)    as String? ?? '';
        final desc     = (sp as dynamic).getString(StringKey.dataFormat) as String? ?? '';
        if (school.isNotEmpty)    spellSchoolMap[name]     = school;
        if (subSchool.isNotEmpty) spellSubSchoolMap[name]  = subSchool;
        if (desc.isNotEmpty)      spellDescriptorMap[name] = desc;
      }
    } catch (_) {}
    final knownSpellNamesLower = <String>{};
    for (final sp in (_data['knownSpells'] as List? ?? [])) {
      final n = (sp as Map?)?['name'] as String? ?? '';
      if (n.isNotEmpty) knownSpellNamesLower.add(n.toLowerCase());
    }
    // FP-120 (D7): Java PreSpellTester reads aggregateSpellList, which has
    // the spells a class knows by KNOWNSPELLS too (a cleric's whole list), so
    // the Default ability's "Spiritual Weapon|PRESPELL:1,Spiritual Weapon"
    // grant holds for a cleric. From the state the last round left.
    try {
      for (final sp in autoKnownSpells()) {
        for (final n in [sp['name'] as String? ?? '', sp['key'] as String? ?? '']) {
          if (n.isNotEmpty) knownSpellNamesLower.add(n.toLowerCase());
        }
      }
    } catch (_) {}
    _knownSpellNamesLower = knownSpellNamesLower;

    // Collect class skill names for PrereqContext (PRECSKILL evaluation)
    final classSkillSet = <String>{};
    try {
      final classes = (dataset as dynamic).classes as List? ?? [];
      for (final cls in classes) {
        final key = (cls as dynamic).getKeyName() as String? ?? '';
        if ((counts[key] ?? 0) == 0) continue;
        // From CSKILL token → CLASS_SKILLS list; FP-40: with the levels'
        // up to the character's level (before, a level line's was dropped).
        final skillList = cls is PCClass
            ? classListUpTo(cls, ListKey.getConstant<String>('CLASS_SKILLS'), counts[key] ?? 0)
            : (cls as dynamic).getSafeListFor(ListKey.getConstant<String>('CLASS_SKILLS')) as List?;
        if (skillList != null) {
          for (final s in skillList) { if (s is String) classSkillSet.add(s.toLowerCase()); }
        }
      }
    } catch (_) {}
    // FP-107: a skill's own CLASSES (Java skill ClassesToken): ALL, or the
    // classes named, less those after '!'. A class skill when one of the
    // character's classes is among them (the display skills "Craft ~ X"
    // are CLASSES:ALL).
    if (dataset is DataSet) {
      final mine = {for (final e in counts.entries) if (e.value > 0) e.key.toLowerCase()};
      for (final sk in dataset.skills) {
        final cl = sk.getSafeListFor(ListKey.getConstant<String>('SKILL_CLASSES'));
        if (cl.isEmpty) continue;
        final named = <String>{}, not = <String>{};
        var all = false;
        for (final c in cl) {
          final v = c.toString().toLowerCase();
          if (v == 'all') {
            all = true;
          } else if (v.startsWith('!')) {
            not.add(v.substring(1));
          } else {
            named.add(v);
          }
        }
        if (mine.any((c) => (all || named.contains(c)) && !not.contains(c))) {
          classSkillSet.add(sk.getKeyName().toLowerCase());
        }
      }
    }
    // Also add ADD:CLASSSKILLS from selected abilities
    try {
      final selectedAbilityObjects = <Ability>{};
      for (final e in selectedAbilities.entries) {
        if (e.value is! List || dataset is! DataSet) continue;
        for (final k in e.value as List) {
          final ab = dataset.findSelectedAbility(e.key as String, k.toString());
          if (ab != null) selectedAbilityObjects.add(ab);
        }
      }
      for (final ab in selectedAbilityObjects) {
        final addSkills = (ab as dynamic)
            .getSafeListFor(ListKey.getConstant<String>('ADD_CLASS_SKILLS')) as List?;
        if (addSkills != null) {
          for (final s in addSkills) { if (s is String) classSkillSet.add(s.toLowerCase()); }
        }
      }
    } catch (_) {}

    // FP-112: CSKILL and CCSKILL of every other object the character has,
    // as Java's GlobalSkillCostFacet over CDOMObjectConsolidationFacet: the
    // race, every template, the alignment, the deity, the chosen domains,
    // the abilities granted and chosen; CSKILL:LIST / CCSKILL:LIST are an
    // ability's choices (CskillLst/CcskillLst.applyChoice). Before, only the
    // classes' CSKILL counted, so e.g. Pathfinder's class skills (granted
    // by "Class Skills ~ Cleric", CATEGORY:Internal) were none. The
    // classes' CCSKILL (Java LocalSkillCostFacet) counts too.
    final crossClassSet = <String>{};
    if (dataset is DataSet) {
      final domainKeys = {for (final k in getSelectedDomainKeys()) k.toLowerCase()};
      final sources = <(CDOMObject, List<String>)>[
        if (_raceRef.get() case final CDOMObject r) (r, const <String>[]),
        for (final t in bonusTemplates) (t, const <String>[]),
        if (_alignmentRef.get() case final CDOMObject a) (a, const <String>[]),
        if (_deityRef.get() case final CDOMObject d) (d, const <String>[]),
        for (final d in dataset.domains)
          if (domainKeys.contains(d.getKeyName().toLowerCase())) (d, const <String>[]),
        for (final a in grantedList) (a, const <String>[]),
        for (final e in choicesOf.entries) (e.key, e.value),
      ];
      void addFrom(CDOMObject o, List<String> choices) {
        for (final (key, into) in [('CLASS_SKILLS', classSkillSet), ('CROSS_CLASS_SKILLS', crossClassSet)]) {
          for (final v in o.getSafeListFor(ListKey.getConstant<String>(key))) {
            if (v.toUpperCase() == 'LIST' || v.toUpperCase() == '%LIST') {
              for (final c in choices) {
                if (c.trim().isNotEmpty) into.add(c.trim().toLowerCase());
              }
            } else {
              into.add(v.toLowerCase());
            }
          }
        }
      }
      for (final (o, choices) in sources) {
        addFrom(o, choices);
      }
      for (final cls in dataset.classes) {
        if ((counts[cls.getKeyName()] ?? 0) == 0) continue;
        // FP-40: the class line's and its levels' up to the character's.
        for (final v in classListUpTo(cls, ListKey.getConstant<String>('CROSS_CLASS_SKILLS'), counts[cls.getKeyName()] ?? 0)) {
          crossClassSet.add(v.toLowerCase());
        }
      }
    }

    // FP-112: CSKILL / CCSKILL name skills as Java's
    // TokenUtilities.getTypeOrPrimitive and CskillLst.getSkillReference do:
    // ALL is every skill, TYPE=a.b (or TYPE.a.b) every skill of all those
    // types, "Name%" every skill whose key starts with Name. Before, these
    // were kept as written ("type=craft"), so no skill matched them, even
    // from a class (CSKILL:TYPE=Craft is on 1,814 Dragon's Delve lines).
    if (dataset is DataSet) {
      void expandIn(Set<String> set) {
        final out = <String>{};
        for (final v in set) {
          if (v == 'all') {
            for (final sk in dataset.skills) {
              out.add(sk.getKeyName().toLowerCase());
            }
          } else if (v.startsWith('type=') || v.startsWith('type.')) {
            for (final sk in dataset.skills) {
              if (sk.isType(v.substring(5))) out.add(sk.getKeyName().toLowerCase());
            }
          } else if (v.endsWith('%')) {
            final pre = v.substring(0, v.length - 1);
            for (final sk in dataset.skills) {
              if (sk.getKeyName().toLowerCase().startsWith(pre)) out.add(sk.getKeyName().toLowerCase());
            }
          } else {
            out.add(v);
          }
        }
        set
          ..clear()
          ..addAll(out);
      }
      expandIn(classSkillSet);
      expandIn(crossClassSet);
    }

    // Store for isClassSkill() lookups
    classSkillNames = classSkillSet.toList();
    crossClassSkillNames = crossClassSet.difference(classSkillSet).toList();

    // FP-65 D1: Java terms the stat lines' formulas read. The DEX line's
    // `BONUS:COMBAT|AC|min(DEX,min(MXDXEN,MODEQUIPMAXDEX))|TYPE=Ability`.
    charVars['MODEQUIPMAXDEX'] = _modEquipMaxDex().toDouble();
    final weaponsAt = _weaponLocations(); // FP-87
    final state = CharacterBonusState(
      ruleCheck: checkRule, // FP-151 G3
      statMods: statMods,
      statScores: statScores,
      totalLevel: classLevels.length,
      monsterLevels: hd,
      classLevelCounts: classLevelCounts,
      definedVars: charVars,
      alignmentKey: _str('alignmentKey'),
      raceKey: _str('raceKey'),
      objectTypes: const [],
      classSkillNames: classSkillSet.toList(),
      selectedAbilityKeys: {
        for (final e in selectedAbilities.entries)
          e.key.toString(): (e.value as List?)?.cast<String>() ?? []
      },
      skillRanks: {
        for (final e in ((_data['skillRanks'] as Map?) ?? {}).entries)
          e.key.toString().toLowerCase(): (e.value as num?)?.toDouble() ?? 0.0
      },
      totalRank: _prereqTotalRank, // FP-115
      moves: _movesForPass, // FP-84
      sizeKey: getRaceSize(), // FP-105
      baseSizeKey: _raceBaseSize(),
      ageSetIndex: _ageSetIndex(dataset), // FP-128
      ageSetNamed: (n) => _bioSetOf(dataset)?.getAgeSetNamed(n) ?? -1,
      skillTerm: _skillTerm, // FP-107
      skillInfo: _skillInfoForPass,
      weaponsAt: weaponsAt, // FP-87
      hooks: prereqHooks, // FP-140
      saveChecks: [if (dataset is DataSet) for (final c in dataset.checks) c.getKeyName()], // FP-87 R2
    );

    final gameModeForStacks = SystemCollections.getGameModeNamed(_str('gameMode'));
    final bonusStacks = gameModeForStacks?.getBonusStacks() ?? '';
    if (gameModeForStacks == null && !_noGameModeReported) {
      // FP-20: without the game mode, BONUSSTACKS (Dodge, Circumstance ...)
      // is unknown and those types would not stack; say so.
      _noGameModeReported = true;
      // ignore: avoid_print
      print('PCGen STUB: game mode "${_str('gameMode')}" not loaded; '
          'BONUSSTACKS unknown, so no typed bonus stacks by type');
    }
    _bonusAcc = CharacterBonusEngine.compute(state, allBonuses, bonusStacks: bonusStacks);
    _lastBonusState = state;
    _lastBonusStacks = bonusStacks;
    // FP-84: each equipped armour and shield's penalty (see above).
    _itemAcCheckItems = [for (final i in itemAcChecks) i.item];
    _armorProfCache = null;
    _itemAcChecks = [
      for (final i in itemAcChecks)
        min(0, i.acCheck + CharacterBonusEngine.itemBonus(state, i.bonuses, 'EQMARMOR', 'ACCHECK',
            objectTypes: i.types, bonusStacks: bonusStacks).truncate()),
    ];
    // FP-87: each equipped armour and shield's MAXDEX, as Java's
    // EqToken.getMaxDexTokenInt: MAXDEX (none: 100) plus the item's own
    // BONUS:EQMARMOR|MAXDEX (its EQMODs': Mithral +2), 0 to 100. Before, the
    // bonus was left out: Elven Chain (MAXDEX 2, Mithral) capped DEX at +2.
    _itemMaxDexes = [
      for (final i in itemAcChecks)
        ((i.maxDex ?? 100) + CharacterBonusEngine.itemBonus(state, i.maxDexBonuses, 'EQMARMOR', 'MAXDEX',
                objectTypes: i.types, bonusStacks: bonusStacks).truncate())
            .clamp(0, 100),
    ];
    // FP-65 D1: Java's getStatBonusTo (StatBonusFacet): the stat lines' bonuses.
    _statLineAcc = CharacterBonusEngine.compute(state, statLineBonuses, bonusStacks: bonusStacks);
    // FP-87: the saves' parts by source, as Java's calculateSaveBonus.
    List<ParsedBonus> saves(Iterable<ParsedBonus> l) => [for (final b in l) if (b.category.toUpperCase() == 'SAVE') b];
    _saveEquipAcc = CharacterBonusEngine.compute(state, saves(equipBonuses), bonusStacks: bonusStacks);
    _saveCheckAcc = CharacterBonusEngine.compute(state, saves(checkLineBonuses), bonusStacks: bonusStacks);
    _featAcc = CharacterBonusEngine.compute(state, featBonuses, bonusStacks: bonusStacks);
    // FP-87 W3: the templates' WEAPON and WEAPONPROF (Java getTemplateBonusTo).
    _templateAcc = CharacterBonusEngine.compute(state, [
      for (final t in bonusTemplates)
        for (final b in t.getSafeListFor(ListKey.getConstant<ParsedBonus>('PARSED_BONUS')))
          if (b.category.toUpperCase() == 'WEAPON' || b.category.toUpperCase().startsWith('WEAPONPROF=')) b,
    ], bonusStacks: bonusStacks);
    _saveRaceAcc = CharacterBonusEngine.compute(state, saves(raceBonuses), bonusStacks: bonusStacks);
    _itemWeaponAcc = {
      for (final e in itemWeapon.entries)
        e.key: CharacterBonusEngine.compute(state, e.value,
            bonusStacks: bonusStacks, objectTypes: itemWeaponTypes[e.key]),
    };
    // FP-75: the race's own stat bonuses (Java getRaceBonusTo).
    final raceAcc = CharacterBonusEngine.compute(state, [
      for (final b in raceBonuses)
        if (b.category == 'STAT') b,
    ], bonusStacks: bonusStacks);
    // FP-75: the stat bonuses without the temporary ones (NOTEMP) and
    // without the equipment's as well (NOTEMP.NOEQUIP).
    final noTempAcc = tempBonusSet.isEmpty
        ? null
        : CharacterBonusEngine.compute(state, [
            for (final b in allBonuses)
              if (b.category == 'STAT' && !tempBonusSet.contains(b)) b,
          ], bonusStacks: bonusStacks);
    final noEquipAcc = equipBonuses.isEmpty
        ? null
        : CharacterBonusEngine.compute(state, [
            for (final b in allBonuses)
              if (b.category == 'STAT' && !equipBonuses.contains(b) && !tempBonusSet.contains(b)) b,
          ], bonusStacks: bonusStacks);

    // Evaluate class-specific bonuses with per-class level context.
    // This ensures classlevel("APPLIEDAS=NONEPIC") returns the correct
    // per-class level (e.g. Fighter 3 contributes BAB 3, not total level).
    _classBab.clear(); // FP-87 R1: each class's own BASEAB, for [attackCycle]
    for (final entry in classBonuses.entries) {
      final clsKey = entry.key;
      final clsLvl = counts[clsKey] ?? 0;
      if (clsLvl == 0) continue;

      final clsFormulaCtx = FormulaContext(
        statMods:           statMods,
        statScores:         statScores,
        totalLevel:         classLevels.length,
        classLevels:        classLevelCounts,
        variables:          charVars,
        currentClassLevel:  clsLvl,
        // FP-132: classlevel("APPLIEDAS=NONEPIC") in every class bonus
        // (BAB and the saves; the 35e check lines add the epic saves).
        nonEpicClassLevel:  nonEpic[clsKey] ?? -1,
        monsterLevels:      hd,
      );

      final prereqCtx = _SimplePrereqCtxFacade(
        rules: checkRule, // FP-151 G3
        hd: monsterLevelCount(), // FP-151 review N1
        variables: clVars,
        alignmentKey: _str('alignmentKey'),
        raceKey: _str('raceKey'),
        totalLevel: classLevels.length,
        statMods: statMods,
        statScores: statScores,
        selectedAbilities: {
          for (final e in selectedAbilities.entries)
            e.key.toString(): (e.value as List?)?.cast<String>() ?? []
        },
        skillRanks: {
          for (final e in ((_data['skillRanks'] as Map?) ?? {}).entries)
            e.key.toString().toLowerCase(): (e.value as num?)?.toDouble() ?? 0.0
        },
        totalRank: _prereqTotalRank, // FP-115
        moves: _movesForPass, // FP-115
        knownSpellNamesLower: knownSpellNamesLower,
        spellSchools:    spellSchoolMap,
        spellSubSchools: spellSubSchoolMap,
        spellDescriptors:spellDescriptorMap,
        baseSizeKey: _raceBaseSize(),
        sizeKey: getRaceSize(),
        ageSetIndex: _ageSetIndex(dataset), // FP-128
        ageSetNamedOf: (n) => _bioSetOf(dataset)?.getAgeSetNamed(n) ?? -1,
        raceTypes: dataset is DataSet ? _raceTypes(dataset) : const [],
        weaponsAt: weaponsAt, // FP-87
        hooks: prereqHooks, // FP-140
      );

      // FP-40: each bonus by Java's stacking rule (BonusAccumulator.add); the
      // FP-20 interim max for level-line .REPLACE bonuses is gone, as each
      // level line now counts only from its level.
      for (final bonus in entry.value) {
        if (!bonus.checkPrereqs(prereqCtx)) continue;
        final v = bonus.evaluate(clsFormulaCtx);
        _bonusAcc.add(bonus, v);
        if (bonus.category == 'COMBAT' && bonus.targets.any((t) => t.toUpperCase() == 'BASEAB')) {
          _classBab[clsKey] = (_classBab[clsKey] ?? 0) + v.truncate();
        }
        if (bonus.category == 'STAT') {
          noEquipAcc?.add(bonus, v);
          noTempAcc?.add(bonus, v);
        }
      }
    }

    // FP-64: each stat's bonus before the temporary ones, for Java's
    // STAT.x.NOTEMP (the sheet's ABILITY SCORE column carries the racial
    // change; only TEMP SCORE adds the temporary bonuses).
    _statBonusNoTemp.clear();
    _statBonusNoTempNoEquip.clear();
    try {
      for (final s in (dataset as dynamic).stats as List? ?? const []) {
        final k = ((s as dynamic).getKeyName() as String).toUpperCase();
        _statBonusNoTemp[k] = (noTempAcc ?? _bonusAcc).totalIntWithAll('STAT', k);
        _statBonusNoTempNoEquip[k] =
            noEquipAcc?.totalIntWithAll('STAT', k) ?? _statBonusNoTemp[k]!;
        _statRaceBonus[k] = raceAcc.totalIntWithAll('STAT', k);
      }
    } catch (_) {}

    // FP-75: the active temporary bonuses are already in allBonuses (the
    // pass above); adding them here again counted each twice (an untyped
    // STR -7 of ability damage gave -14). Java counts each once.

    // ---- ADD:SPELLCASTER advancement (prestige classes) ----------------------
    // For each class with ADD:SPELLCASTER level entries, accumulate the count
    // of advancements per type up to the character's level in that class, then
    // find the best matching spellcasting class and add CASTERLEVEL bonuses.
    _applySpellcasterAdvancements(dataset, counts);

    // FP-68 review F2: CL.SPELLCASTER* again from the whole pass's
    // CASTERLEVEL and PCLEVEL totals, for every PRE judged after it.
    final vars = _data['charVariables'];
    if (vars is Map) {
      // FP-105: the load's terms, for getVariable and the sheet.
      for (final k in const ['ENCUMBERANCE', 'MODEQUIPMAXDEX']) {
        if (charVars[k] != null) vars[k] = charVars[k];
      }
      vars.removeWhere((k, _) => k.toString().toUpperCase().startsWith('CL.SPELLCASTER'));
      vars.addAll(_spellcasterVars(dataset, counts,
          (cat, key) => _bonusAcc.total(cat, key.toUpperCase())));
    }

    _bonusDirty = false;
    _shownGrantedCache = null;
    _autoKnownCache = null;
    _innateCache = null;
    _objectSpellCache.clear();
  }

  void _applySpellcasterAdvancements(dynamic dataset, Map<String, int> counts) {
    try {
      final classes = (dataset as dynamic).classes as List? ?? [];
      // Build lookup: classKey → PCClass object
      final classByKey = <String, dynamic>{};
      for (final cls in classes) {
        final key = (cls as dynamic).getKeyName() as String? ?? '';
        if (key.isNotEmpty) classByKey[key] = cls;
      }

      // Determine each class's spellcasting type (Arcane / Divine / None)
      String _classSpellType(dynamic cls) {
        try {
          final st = (cls as dynamic).getSpellType() as String? ?? '';
          if (st.isEmpty || st.toUpperCase() == 'NONE') return '';
          final types = (cls as dynamic)
              .getSafeListFor(ListKey.getConstant<String>('TYPE')) as List?;
          if (types != null) {
            final tUpper = types.map((t) => t.toString().toUpperCase()).toSet();
            if (tUpper.contains('ARCANE')) return 'Arcane';
            if (tUpper.contains('DIVINE')) return 'Divine';
          }
          // Fall back to SPELLTYPE value
          final upper = st.toUpperCase();
          if (upper.contains('ARCANE')) return 'Arcane';
          if (upper.contains('DIVINE')) return 'Divine';
          return st;
        } catch (_) { return ''; }
      }

      for (final entry in classByKey.entries) {
        final clsKey = entry.key;
        final cls    = entry.value;
        final charLvl = counts[clsKey] ?? 0;
        if (charLvl == 0) continue;
        if (cls is! PCClass) continue;
        final sources = levelSourcesOf(cls);
        if (!sources.any((s) => s.hasSpellcasterAdvancements)) continue;

        // Tally advancements for levels 1..charLvl. FP-129: not a level whose
        // choice the file saved (ADD:[SPELLCASTER:..|CHOICE:..] or SAVES):
        // that choice counts instead (_savedSpellcasterGrants), as Java.
        // FP-170a: each level's from its level object's class ([levelOwner]).
        final totals = <String, int>{};
        for (var lv = 1; lv <= charLvl; lv++) {
          if (_savedSpellcasterLevels.contains('$clsKey|$lv')) continue;
          for (final t in levelOwner(cls, lv).spellcasterAdvancementsAt(lv)) {
            totals[t] = (totals[t] ?? 0) + 1;
          }
        }
        if (totals.isEmpty) continue;

        for (final advEntry in totals.entries) {
          final advType = advEntry.key.toUpperCase(); // ANY, ARCANE, DIVINE, BARD, WIZARD…
          final advCount = advEntry.value;
          if (advCount == 0) continue;

          // Find the best matching spellcasting class (most levels, of the right type)
          String? bestKey;
          int bestLvl = 0;
          for (final kv in classByKey.entries) {
            final k = kv.key;
            if (k == clsKey) continue; // don't advance yourself
            final lvl = counts[k] ?? 0;
            if (lvl == 0) continue;
            final c = kv.value;
            final hasSpells = (c as dynamic).hasSpells as bool? ?? false;
            if (!hasSpells) continue;
            // Check type match
            final spellType = _classSpellType(c);
            final matchesType = advType == 'ANY' ||
                spellType.toUpperCase() == advType ||
                (c as dynamic).getDisplayName().toString().toUpperCase() == advType ||
                (c as dynamic).getKeyName().toString().toUpperCase() == advType;
            if (!matchesType) continue;
            if (lvl > bestLvl) { bestLvl = lvl; bestKey = k; }
          }

          if (bestKey == null) continue;
          // FP-86: as Java's SpellCasterToken.applyChoice, each advancement
          // is BONUS:PCLEVEL|<class>|1 (was CASTERLEVEL). PCLEVEL raises the
          // caster level the same (getCasterLevel adds it) and also the
          // spells-per-day and known tables (spellTableLevel), which the
          // CASTERLEVEL bonus never reached: a Mystic Theurge's Cleric cast
          // from its own level 3 table.
          final b = ParsedBonus.parse('PCLEVEL|$bestKey|$advCount');
          if (b != null) {
            final charVars = _data['charVariables'] as Map? ?? {};
            final ctx = FormulaContext(
              statMods: const {}, statScores: const {},
              totalLevel: counts.values.fold(0, (s, v) => s + v),
              monsterLevels: monsterLevelCount(),
              variables: Map<String, double>.from(charVars),
            );
            _bonusAcc.add(b, b.evaluate(ctx));
          }
        }
      }
    } catch (e) {
      // ignore: avoid_print
      print('PCGen STUB: _applySpellcasterAdvancements error: $e');
    }
  }

  /// The size line's COMBAT|TOHIT.GRAPPLE (FP-65 D1 review N1; FP-105):
  /// the grapple bonuses of type Size. 3e's and 3.5e's size lines have
  /// them, Modern's and Spycraft's their own, Pathfinder's (CMB in place
  /// of grapple) none. Before, a 3.5e table for "35e" and "3e" only.
  int getSizeGrappleModifier() => _bonusAcc.totalIntOfType('COMBAT', 'TOHIT.GRAPPLE', 'SIZE');

  double _evalTempFormula(String formula) {
    final clean = formula.trim().replaceAll('+', '');
    // Direct numeric parse.
    final direct = double.tryParse(clean);
    if (direct != null) return direct;
    // Pattern: -N*(M) — e.g. "-1*(2)" used by Energy Drain stacking.
    final stackMatch = RegExp(r'^(-?\d+\.?\d*)\*\((-?\d+\.?\d*)\)$').firstMatch(clean);
    if (stackMatch != null) {
      return double.parse(stackMatch.group(1)!) * double.parse(stackMatch.group(2)!);
    }
    // Substitute TL (total level) and try again.
    final withTl = clean.replaceAll(RegExp(r'\bTL\b', caseSensitive: false),
        getTotalLevels().toString());
    final afterTl = double.tryParse(withTl);
    if (afterTl != null) return afterTl;
    // Fall back to formula evaluator.
    try {
      return FormulaEvaluator.evaluate(withTl, _buildFormulaCtx()).toDouble();
    } catch (_) {
      debugPrint('[TempBonus] could not evaluate formula: "$formula"');
      return 0;
    }
  }

  /// The abilities this character's race grants it, the whole chain, each
  /// grant checked as for its bonuses (FP-21): e.g. a Dwarf's "Dwarf ~ Hill",
  /// and not "Elf ~ High" for a Wood Elf. For racial trait lists.
  List<Ability> getRaceGrantedAbilities() => getGrantedAbilitiesFrom(_raceRef.get());

  // ---- Ability aspects, FP-74 point 5 (Java Aspect, AbilityToken) ---------

  /// Java MapKey.ASPECT: [a]'s ASPECT: definitions by aspect name, in data
  /// order. Java's AspectName map is case-insensitive and keeps the first
  /// spelling, so names are grouped the same way.
  static Map<String, List<String>> abilityAspects(CDOMObject? a) {
    final out = <String, List<String>>{};
    if (a == null) return out;
    final first = <String, String>{};
    for (final raw in a.getSafeListFor(ListKey.getConstant<String>('ASPECT_LIST'))) {
      final p = raw.indexOf('|');
      if (p <= 0 || p == raw.length - 1) continue;
      final name = first.putIfAbsent(raw.substring(0, p).toUpperCase(), () => raw.substring(0, p));
      out.putIfAbsent(name, () => []).add(raw.substring(p + 1));
    }
    return out;
  }

  /// Java Aspect.lastPassingAspect, then getAspectText: the last of [a]'s
  /// aspects named [name] whose PREs pass, its text with `%n` filled from
  /// its variables (%NAME: [outputName]; %LIST: [assocs] sorted, " and "
  /// for two, else ", "; "quoted": the text; else the variable's value).
  /// Null when none passes. An aspect behind a PRE kind the port does not
  /// judge yet is left out, as SABs are (FP-65).
  String? abilityAspectText(CDOMObject a, String name, {required String outputName, List<String> assocs = const []}) {
    String? defsKey;
    final all = abilityAspects(a);
    for (final k in all.keys) {
      if (k.toUpperCase() == name.toUpperCase()) defsKey = k;
    }
    if (defsKey == null) return null;
    final ds = _dataset;
    final ctx = ds is DataSet ? _grantPrereqCtx(ds) : null;
    String? text;
    for (final def in all[defsKey]!) {
      final toks = def.split('|').where((t) => t.isNotEmpty).toList();
      if (toks.isEmpty) continue;
      final vars = <String>[];
      var passes = true;
      for (final t in toks.skip(1)) {
        if (t.startsWith('PRE') || t.startsWith('!PRE')) {
          final pre = ParsedPrereq.parse(t);
          if (pre == null) continue;
          if (ctx == null || !judgePre(pre, ctx, _operand())) passes = false; // FP-65 D2: every kind
        } else {
          vars.add(t);
        }
      }
      if (passes) text = _aspectFill(EntityEncoder.decode(toks.first), vars, outputName, assocs);
    }
    return text;
  }

  /// Java Aspect.parseAspectString + getAspectText. FP-180: the `%n` fill
  /// is Description.fill's (one copy), with %CHOICE read as a variable, as
  /// Java's Aspect has no %CHOICE.
  String _aspectFill(String s, List<String> vars, String outputName, List<String> assocs) {
    final d = Description(s);
    for (final v in vars) {
      d.addVariable(v);
    }
    return d.fill(_FacadeDescCtx(this, null, outputName, assocs), choiceVar: false);
  }

  /// FP-180: Java PlayerCharacter.getDescription(List) (8081) for [obj]:
  /// each of its DESC entries (Description.of) whose PREs pass, filled
  /// (Description.getDescription, 165), the non-empty ones joined by one
  /// space. [outputName] is %NAME (default: the output name); [assocs] are
  /// the choices for %CHOICE and %LIST. Java first looks for an INFO named
  /// DESC (8090); no data has one, so the port does not. An object with no
  /// DESC entry gives '', as Java. FP-180 fold: the one per-character path
  /// (FP-143 had a second copy, on its own PRE list).
  String descriptionOf(CDOMObject obj, {String? outputName, List<String> assocs = const []}) {
    // FP-180 R1 (review N2): no entry gives '', as Java (no fall back to
    // the plain string). N1: %NAME is the output name (Java Description
    // 204, getOutputName), unless the caller gives it.
    final descs = Description.of(obj);
    if (descs.isEmpty) return '';
    final ds = _dataset;
    final ctx = _FacadeDescCtx(this, ds is DataSet ? _grantPrereqCtx(ds) : null,
        outputName ?? OutputNameFormatting.getOutputName(obj), assocs);
    return [
      for (final d in descs) d.getDescription(ctx),
    ].where((t) => t.isNotEmpty).join(' ');
  }

  // ---- Special abilities (SAB), FP-74 ---------------------------------------


  /// The objects whose SABs count (Java: CDOMObjectConsolidationFacet, every
  /// object the character has): race, applied templates, alignment, deity,
  /// domains, the game mode's stats and checks, the classes taken, the
  /// abilities chosen and those the race grants, each once. A class's level
  /// lines are added by [_sabsOf].
  List<Object> _saSources(DataSet ds, {List<Ability>? granted}) {
    final out = <Object>[];
    final seen = Set<Object>.identity();
    void add(Object? o) {
      if (o != null && seen.add(o)) out.add(o);
    }
    add(_raceRef.get());
    String bare(String k) => (k.contains('|') ? k.substring(0, k.indexOf('|')) : k).trim().toLowerCase();
    final applied = {for (final k in getAppliedTemplateKeys()) bare(k)};
    for (final t in ds.templates) {
      if (applied.contains(t.getKeyName().toLowerCase())) add(t);
    }
    add(_alignmentRef.get());
    add(_deityRef.get());
    final domains = {for (final k in getSelectedDomainKeys()) k.toLowerCase()};
    for (final d in ds.domains) {
      if (domains.contains(d.getKeyName().toLowerCase())) add(d);
    }
    ds.stats.forEach(add);
    ds.checks.forEach(add);
    _saClassLevels(ds).keys.forEach(add);
    final selected = _data['selectedAbilities'] as Map? ?? const {};
    for (final e in selected.entries) {
      for (final s in (e.value as List?)?.cast<String>() ?? const <String>[]) {
        add(ds.findSelectedAbility(e.key.toString(), s));
      }
    }
    // FP-79: every granted ability (the shown list, or [granted] from the
    // bonus pass), not only the race's chain.
    (granted ?? getShownGrantedAbilities()).forEach(add);
    // FP-74 point 6: the templates those grant (TEMPLATE:), and theirs.
    // Review F1: and each template's HD:, LEVEL: and REPEATLEVEL: templates
    // at the character's level (Java ConditionalTemplateFacet, which feeds
    // TemplateFacet), so their SABs count.
    for (var i = 0; i < out.length; i++) {
      final o = out[i];
      if (o is! CDOMObject) continue;
      if (o is PCTemplate) _templateConditionals(o).forEach(add);
      final keys = [
        ...o.getSafeListFor(ListKey.getConstant<String>('AUTO_TEMPLATES')),
        if (o is PCClass) ..._levelTemplateKeys(o, _saClassLevels(ds)[o] ?? 0),
      ];
      for (final k in keys) {
        for (final t in ds.templates) {
          if (t.getKeyName().toLowerCase() == k.trim().toLowerCase()) add(t);
        }
      }
    }
    return out;
  }

  /// FP-74 point 6: the templates the character has without having chosen
  /// them (Java TemplateFacet, fed by every object's TEMPLATE:): those its
  /// race, classes (level lines up to its level), abilities and other
  /// templates grant. The PCG keeps only the applied ones.
  List<PCTemplate> getGrantedTemplates() {
    final ds = _dataset;
    if (ds is! DataSet) return const [];
    String bare(String k) => (k.contains('|') ? k.substring(0, k.indexOf('|')) : k).trim().toLowerCase();
    final applied = {for (final k in getAppliedTemplateKeys()) bare(k)};
    final sources = _saSources(ds);
    // The HD:/LEVEL: templates are listed with the template they come from
    // (TEMPLATE.n.SA, CR and SR read them), not as templates of their own.
    final conditional = Set<PCTemplate>.identity()
      ..addAll([for (final o in sources) if (o is PCTemplate) ..._templateConditionals(o)]);
    return [
      for (final o in sources)
        if (o is PCTemplate && !conditional.contains(o) && !applied.contains(o.getKeyName().toLowerCase())) o,
    ];
  }

  /// Each class the character has levels in, with its level, in the order
  /// first taken.
  Map<PCClass, int> _saClassLevels(DataSet ds) {
    final counts = <String, int>{};
    for (final l in (_data['classLevels'] as List?) ?? const []) {
      if (l is Map) {
        final k = (l['classKey'] as String? ?? '').toLowerCase();
        counts[k] = (counts[k] ?? 0) + 1;
      }
    }
    final out = <PCClass, int>{};
    for (final k in counts.keys) {
      for (final c in ds.classes) {
        if (c.getKeyName().toLowerCase() == k) {
          out[c] = counts[k]!;
          break;
        }
      }
    }
    return out;
  }

  // ---- FP-170a: substitution class levels (Java SubstitutionLevelSupport) ----

  /// The level objects swapped in, cached by [_substitutionSig].
  Map<String, Map<int, SubstitutionClass>>? _substitutions;
  String? _substitutionSig;
  bool _inSubstitutions = false;

  /// FP-170a: each class's levels that are its substitution classes'
  /// (class key in lower case → level → the SubstitutionClass). Java
  /// PCGVer2Parser reads `CLASSABILITIESLEVEL:C=n|SUBSTITUTIONLEVEL:<key>`
  /// and calls SubstitutionLevelSupport.applyLevelArrayModsToLevel: when a
  /// SUBSTITUTIONLEVEL line of level n qualifies (levelArrayQualifies: its
  /// PREs), PlayerCharacter.setSubstitutionLevel puts a clone of the
  /// substitution class's level n in place of the class's
  /// (classFacet.setClassLevel). Java judges this once, at the load; so the
  /// port judges it once for each set of levels. A key the class does not
  /// have, or a level that does not qualify, keeps the class's own level.
  Map<String, Map<int, SubstitutionClass>> _substitutedLevels() {
    final ds = _dataset;
    final levels = (_data['classLevels'] as List?) ?? const [];
    final sig = StringBuffer('${identityHashCode(ds)}');
    var any = false;
    for (final l in levels) {
      if (l is! Map) continue;
      final sub = l['subLevel'];
      if (sub != null) any = true;
      sig.write('|${l['classKey']}=${sub ?? ''}');
    }
    if (!any || ds is! DataSet) return const {};
    if (_substitutionSig == sig.toString() && _substitutions != null) return _substitutions!;
    // A PRE judged below may ask for the class levels again: those see the
    // class's own levels.
    if (_inSubstitutions) return const {};
    _inSubstitutions = true;
    final out = <String, Map<int, SubstitutionClass>>{};
    try {
      final counts = <String, int>{};
      for (final l in levels) {
        if (l is! Map) continue;
        final k = (l['classKey'] as String? ?? '').toLowerCase();
        final n = counts[k] = (counts[k] ?? 0) + 1;
        final sub = l['subLevel'] as String?;
        if (sub == null) continue;
        final scKey = EntityEncoder.decode(sub.substring(sub.indexOf(':') + 1).trim());
        final cls = ds.classes.where((c) => c.getKeyName().toLowerCase() == k).firstOrNull;
        final sc = cls?.getSubstitutionClassKeyed(scKey);
        if (sc == null || !sc.hasOriginalClassLevel(n)) continue;
        // Java judges each SUBSTITUTIONLEVEL line of level n on its own and
        // swaps when any one qualifies; the port's loader merges those lines
        // into one level object, so here all their PREs must pass. No data
        // line has a PRE (review N2), so the two agree today.
        if (!_objectQualifies(sc.getOriginalClassLevel(n))) continue;
        (out[k] ??= {})[n] = sc;
      }
    } finally {
      _inSubstitutions = false;
    }
    _substitutionSig = sig.toString();
    return _substitutions = out;
  }

  /// FP-170a: the class whose level object is the character's level [n] of
  /// [cls]: its substitution class when that level was swapped, else [cls].
  /// The one place that decides it; every level reader goes through it.
  PCClass levelOwner(PCClass cls, int n) => _substitutedLevels()[cls.getKeyName().toLowerCase()]?[n] ?? cls;

  /// FP-170a: the level objects a character with [lvl] levels in [cls] has
  /// (Java: the PlayerCharacter's active PCClassLevels 1..lvl), each from
  /// [levelOwner]. Creates none.
  Iterable<PCClassLevel> classLevelsUpTo(PCClass cls, int lvl) {
    final subs = _substitutedLevels()[cls.getKeyName().toLowerCase()];
    if (subs == null) return cls.levelsUpTo(lvl);
    final ns = {for (final l in cls.levelsUpTo(lvl)) l.getSafeInt(IntegerKey.level), ...subs.keys.where((n) => n <= lvl)}.toList()
      ..sort();
    return [
      for (final n in ns)
        if (levelOwner(cls, n).hasOriginalClassLevel(n)) levelOwner(cls, n).getOriginalClassLevel(n),
    ];
  }

  /// FP-170a: [key]'s list on the class line, then on each of
  /// [classLevelsUpTo] (as [PCClass.listUpTo], with the swapped levels).
  List<T> classListUpTo<T>(PCClass cls, ListKey<T> key, int lvl) => [
        ...cls.getSafeListFor(key),
        for (final l in classLevelsUpTo(cls, lvl)) ...l.getSafeListFor(key),
      ];

  /// FP-170a: the classes whose level-tagged entries (kept beside the level
  /// objects: LEVEL_SAB, LEVEL_ABILITY_TOKEN_ENTRIES, LEVEL_VAR_DEFINES,
  /// LEVEL_TEMPLATES, ADD:SPELLCASTER) [cls]'s levels read: [cls] and the
  /// substitution classes in use. An entry of level n from one of them
  /// counts only when [levelOwner] of n is that class.
  List<PCClass> levelSourcesOf(PCClass cls) => [
        cls,
        ...{...?_substitutedLevels()[cls.getKeyName().toLowerCase()]?.values},
      ];

  /// FP-170a: whether [source]'s entry of level [n] is [cls]'s (see
  /// [levelSourcesOf]).
  bool levelEntryCounts(PCClass cls, PCClass source, int n) => identical(levelOwner(cls, n), source);

  /// The subclass the character took in [cls] (PCG `SUBCLASS:`), or null
  /// for none (absent, '' or "None", as Java's ClassToken).
  SubClass? getSubClassOf(PCClass cls) {
    final subs = _data['classSubClass'];
    if (subs is! Map) return null;
    String? key;
    for (final e in subs.entries) {
      if (e.key.toString().toLowerCase() == cls.getKeyName().toLowerCase()) key = e.value?.toString();
    }
    if (key == null || key.isEmpty || key == 'None') return null;
    return cls.getSubClassKeyed(key);
  }

  /// [obj]'s SABs; for a class, its level lines' too up to [level], and its
  /// subclass's (Java: the subclass's levels are the class's levels plus
  /// its SUBCLASSLEVEL lines).
  List<SpecialAbility> _sabsOf(Object obj, [int level = 0]) {
    final out = <SpecialAbility>[];
    if (obj is! CDOMObject) return out;
    out.addAll(obj.getSafeListFor(ListKey.getConstant<SpecialAbility>('SAB')));
    if (obj is PCClass) {
      final sub = getSubClassOf(obj);
      // FP-170a: a level's SABs are its level object's: a swapped level's
      // come from its substitution class ([levelEntryCounts]).
      for (final c in [...levelSourcesOf(obj), ?sub]) {
        for (final sa in c.getSafeListFor(ListKey.getConstant<SpecialAbility>('LEVEL_SAB'))) {
          final n = sa.classLevel ?? 0;
          if (n > level) continue;
          if (identical(c, sub) || levelEntryCounts(obj, c, n)) out.add(sa);
        }
      }
    }
    return out;
  }

  /// Whether [sa]'s PREs pass (Java PrerequisiteFacet.qualifies), every
  /// kind (FP-65 D2; before, one of a kind not judged left the SAB out).
  bool _saQualifies(SpecialAbility sa, PrereqContext ctx) {
    for (final pre in sa.getSafeListFor(ListKey.getConstant<ParsedPrereq>('PARSED_PREREQ'))) {
      if (!judgePre(pre, ctx, _operand())) return false;
    }
    return true;
  }

  /// A SAB variable's value (Java getVariableValue(...).intValue()).
  int _saVariable(String token) {
    final n = num.tryParse(token);
    if (n != null) return n.toInt();
    final vars = _data['charVariables'];
    if (vars is Map) {
      for (final e in vars.entries) {
        if (e.key.toString().toUpperCase() == token.toUpperCase() && e.value is num) {
          return (e.value as num).toInt();
        }
      }
    }
    try {
      return FormulaEvaluator.evaluate(token, _buildFormulaCtx()).toInt();
    } catch (_) {
      return 0;
    }
  }

  /// Java SAProcessor: `%CHOICE` becomes the source's choices. The port
  /// does not keep choices on races, templates and classes, so it becomes
  /// '' (Java's text when the object has none).
  static String _saResolvedName(SpecialAbility sa) {
    final key = sa.getKeyName();
    final idx = key.indexOf('%CHOICE');
    return idx < 0 ? key : key.substring(0, idx) + key.substring(idx + 7);
  }

  /// Java TextProperty.getParsedText: `text|var1|var2`, each `%` in the
  /// text taken by the next variable's value; '' when every value is 0.
  String _saParsedText(String fullDesc) {
    if (fullDesc.isEmpty) return '';
    final toks = fullDesc.split('|').where((t) => t.isNotEmpty).toList();
    if (toks.isEmpty) return '';
    final description = toks.first;
    if (toks.length == 1) return description;
    final values = [for (final t in toks.skip(1)) _saVariable(t)];
    if (values.every((v) => v == 0)) return '';
    return _saFill(description, values);
  }

  static String _saFill(String text, List<int> values) {
    final sb = StringBuffer();
    var n = 0;
    for (final ch in text.split('')) {
      if (ch == '%') {
        sb.write(n < values.length ? values[n++] : '%');
      } else {
        sb.write(ch);
      }
    }
    return sb.toString();
  }

  /// Java PlayerCharacter.getSpecialAbilityTimesList (COUNT[SA],
  /// SPECIALABILITY.n, SPECIALLIST): the text of every qualifying SAB of
  /// every object the character has ([_saSources]), sorted, a repeated text
  /// once with " (n)". Java's count array is indexed oddly (by the place in
  /// the full list for the first copy, the place in the short list for
  /// the others); kept, so the counts are Java's. Before FP-74 these tokens
  /// listed the "Special Ability" abilities.
  /// Java PlayerCharacter.hasSpecialAbility (FP-212 part 3): an SA the
  /// character has (the same SAs as [getSpecialAbilityTimesList]) whose key
  /// is [key], case ignored.
  bool hasSpecialAbilityKeyed(String key) {
    final ds = _dataset;
    if (ds is! DataSet) return false;
    final ctx = _grantPrereqCtx(ds);
    final levels = _saClassLevels(ds);
    for (final src in _saSources(ds)) {
      for (final sa in _sabsOf(src, levels[src] ?? 0)) {
        if (sa.getKeyName().toLowerCase() == key.toLowerCase() && _saQualifies(sa, ctx)) return true;
      }
    }
    return false;
  }

  List<String> getSpecialAbilityTimesList() {
    final ds = _dataset;
    if (ds is! DataSet) return const [];
    final ctx = _grantPrereqCtx(ds);
    final levels = _saClassLevels(ds);
    final list = <String>[];
    for (final src in _saSources(ds)) {
      for (final sa in _sabsOf(src, levels[src] ?? 0)) {
        if (_saQualifies(sa, ctx)) list.add(_saParsedText(sa.getKeyName()));
      }
    }
    list.sort();
    final sortList = <String>[];
    final numTimes = List<int>.filled(list.length, 0);
    for (var i = 0; i < list.length; i++) {
      final ability = list[i];
      if (sortList.contains(ability)) {
        for (var j = 0; j < sortList.length; j++) {
          if (sortList[j] == ability) numTimes[j]++;
        }
      } else {
        sortList.add(ability);
        numTimes[i] = 1;
      }
    }
    return [
      for (var i = 0; i < sortList.length; i++) numTimes[i] > 1 ? '${sortList[i]} (${numTimes[i]})' : sortList[i],
    ];
  }

  // ---- Template export fields, FP-74 point 3 (Java TemplateToken) ----------

  /// FP-65 step A: [o]'s DEFINEs as (name, formula), as Java DefineLst
  /// stores them: one formula per name per object (a later DEFINE of the
  /// name replaces it). A class's level-line DEFINEs count up to
  /// [classLevel] (each level is its own object in Java, so each counts).
  /// FP-170a: with [levelSources], the level DEFINEs of each of those whose
  /// level [levelCounts] accepts (a swapped level's are its substitution
  /// class's).
  static List<({String name, String formula})> definesOf(CDOMObject o,
      {int classLevel = 0, List<CDOMObject>? levelSources, bool Function(CDOMObject source, int level)? levelCounts}) {
    ({String name, String formula})? split(String d) {
      final pipe = d.indexOf('|');
      if (pipe <= 0) return null;
      return (name: d.substring(0, pipe).trim(), formula: d.substring(pipe + 1).trim());
    }
    final own = <String, ({String name, String formula})>{};
    for (final d in o.getSafeListFor(ListKey.getConstant<String>('VAR_DEFINES'))) {
      final x = split(d);
      if (x != null) own[x.name.toUpperCase()] = x;
    }
    final out = [...own.values];
    for (final src in levelSources ?? [o]) {
      for (final d in src.getSafeListFor(ListKey.getConstant<String>('LEVEL_VAR_DEFINES'))) {
        final pipe = d.indexOf('|');
        final n = pipe <= 0 ? 99 : int.tryParse(d.substring(0, pipe)) ?? 99;
        if (n > classLevel || (levelCounts != null && !levelCounts(src, n))) continue;
        final x = split(d.substring(pipe + 1));
        if (x != null) out.add(x);
      }
    }
    return out;
  }

  /// The template's conditional templates at the character's level (Java
  /// passes the total hit dice too; the port has no total of hit dice, so
  /// the level stands in, which only matters for HD-range templates).
  List<PCTemplate> _templateConditionals(PCTemplate t) {
    final lvl = getTotalLevels();
    return t.getConditionalTemplates(lvl, lvl);
  }

  /// Java TemplateToken getModToken / BonusCalc.getStatMod: the template's
  /// own BONUS:STAT to [statKey] (e.g. STR), summed; a bonus whose PREs fail
  /// as grants are judged does not count.
  int templateStatMod(PCTemplate t, String statKey) {
    final ds = _dataset;
    final ctx = ds is DataSet ? _grantPrereqCtx(ds) : null;
    var total = 0.0;
    for (final b in t.getSafeListFor(ListKey.getConstant<ParsedBonus>('PARSED_BONUS'))) {
      if (b.category.toUpperCase() != 'STAT') continue;
      if (!b.targets.any((x) => x.toUpperCase() == statKey.toUpperCase())) continue;
      if (ctx != null && !b.prereqs.every((p) => judgePre(p, ctx, _operand()))) continue;
      try {
        total += b.evaluate(_buildFormulaCtx());
      } catch (_) {}
    }
    return total.toInt();
  }

  /// Java PCTemplate.getCR (CR modifiers of the template and its
  /// conditional templates).
  int templateCR(PCTemplate t) {
    final lvl = getTotalLevels();
    return t.getCR(lvl, lvl);
  }

  /// Java CharacterDisplay.getTemplateSR: the highest SR of the template and
  /// its conditional templates.
  int templateSR(PCTemplate t) {
    var sr = 0;
    for (final x in [t, ..._templateConditionals(t)]) {
      final f = x.getObject(CDOMObjectKey.getConstant<String>('SR_FORMULA'));
      if (f is String && f.isNotEmpty) {
        final v = _evalTempFormula(f).toInt();
        if (v > sr) sr = v;
      }
    }
    return sr;
  }

  /// Java TemplateToken getSAToken: the qualifying SABs of the template and
  /// its conditional templates, their texts with the variables filled, the
  /// empty ones left out, joined with ", ".
  String templateSA(PCTemplate t) {
    final ds = _dataset;
    if (ds is! DataSet) return '';
    final ctx = _grantPrereqCtx(ds);
    final texts = <String>[];
    for (final x in [t, ..._templateConditionals(t)]) {
      for (final sa in _sabsOf(x)) {
        if (!_saQualifies(sa, ctx)) continue;
        final text = _saParsedText(sa.getKeyName());
        if (text.isNotEmpty) texts.add(text);
      }
    }
    return texts.join(', ');
  }

  /// Java RACE.ABILITYLIST: the race's qualifying SABs, their names as
  /// written (variables included), joined with ", ".
  String getRaceSAList() {
    final ds = _dataset;
    final race = _raceRef.get();
    if (ds is! DataSet || race == null) return '';
    final ctx = _grantPrereqCtx(ds);
    return [for (final sa in _sabsOf(race)) if (_saQualifies(sa, ctx)) _saResolvedName(sa)].join(', ');
  }

  /// Java CLASS.n.SALIST (ClassToken.getClassSpecialAbilityList): the
  /// class's qualifying SABs and its level lines' up to its level, sorted by
  /// name (case ignored), each `%` filled with the next variable; one whose
  /// every filled value is 0 is left out. [classKey] as in classLevels.
  List<String> getClassSAList(String classKey) {
    final ds = _dataset;
    if (ds is! DataSet) return const [];
    final ctx = _grantPrereqCtx(ds);
    final entry = _saClassLevels(ds).entries
        .where((e) => e.key.getKeyName().toLowerCase() == classKey.toLowerCase())
        .firstOrNull;
    if (entry == null) return const [];
    final names = [
      for (final sa in _sabsOf(entry.key, entry.value)) if (_saQualifies(sa, ctx)) _saResolvedName(sa)
    ];
    final idx = List.generate(names.length, (i) => i)
      ..sort((a, b) {
        final c = names[a].toLowerCase().compareTo(names[b].toLowerCase());
        return c != 0 ? c : a - b;
      });
    final out = <String>[];
    for (final i in idx) {
      final str = names[i];
      if (str.isEmpty) continue;
      final toks = str.split('|').where((t) => t.isNotEmpty).toList();
      if (toks.isEmpty) continue;
      final values = [for (final t in toks.skip(1)) _saVariable(t)];
      final text = toks.first;
      // Java: hidden only when the text has a '%' and every one filled is 0.
      var isZero = false, n = 0, first = true;
      for (final ch in text.split('')) {
        if (ch != '%') continue;
        if (first) {
          isZero = true;
          first = false;
        }
        if (n < values.length) isZero &= values[n++] == 0;
      }
      if (!isZero) out.add(_saFill(text, values));
    }
    return out;
  }

  /// The abilities [root] grants this character, the whole chain, each grant
  /// checked as for the race (e.g. from the game mode's `Default` ability
  /// that a stats file grants).
  List<Ability> getGrantedAbilitiesFrom(dynamic root) {
    final race = root;
    final ds = _dataset;
    if (race == null || ds is! DataSet) return const [];
    final out = <Ability>[];
    final seen = <String>{};
    void walk(dynamic obj) {
      for (final a in _grantedAbilities(obj, ds, seen)) {
        out.add(a);
        walk(a);
      }
    }
    walk(race);
    return out;
  }

  /// The abilities [obj] grants to this character (FP-21): each grant only
  /// when the PRE tokens on its ABILITY: line pass, and the ability's own
  /// prerequisites, as Java applies a grant. [seen] stops loops.
  List<Ability> _grantedAbilities(dynamic obj, dynamic dataset, Set<String> seen) {
    if (dataset is! DataSet) return const [];
    final ctx = _grantPrereqCtx(dataset);
    return dataset.autoGrantedAbilities(
        obj, seen, (grantPres, ability) => _grantQualifies(grantPres, ability, ctx));
  }

  /// FP-65 D2: one PRE judged as Java judges it, every kind, against [ctx]
  /// (a grant's, a bonus's, an SAB's, an aspect's, a skill's). A PREMULT
  /// counts its parts judged the same way. A PREVAR whose operands are
  /// formulas (`var("COUNT[EQTYPE...]")`, `count(...)`, `X+1`) has them
  /// worked out by [operand], as Java's PreVariableTester reads each side
  /// with getVariableValue; one the evaluator does not know still passes and
  /// is kept in [varGateUnjudged]. Replaces FP-21's grantJudgedPreTypes,
  /// FP-64's shownJudgedPreTypes and the VAR gate's list: a kind left off
  /// those passed.
  static bool judgePre(ParsedPrereq pre, PrereqContext ctx,
      [double? Function(String operand)? operand]) {
    if (pre.type == 'PREMULT') {
      final (needed, parts) = ParsedPrereq.multParts(pre.raw);
      if (parts.isEmpty) return true;
      var passed = 0;
      for (final t in parts) {
        final sub = ParsedPrereq.parse(t);
        if (sub == null || judgePre(sub, ctx, operand)) passed++;
      }
      final ok = passed >= needed;
      return pre.negated ? !ok : ok;
    }
    if (pre.type.startsWith('PREVAR') && !_prevarJudgeable(pre)) {
      final parts = ParsedPrereq.splitTopLevel(pre.raw);
      if (operand == null || parts.length < 2 || parts.length.isOdd) return true;
      final plain = RegExp(r'^\s*(-?\d+(\.\d+)?|[A-Za-z_][A-Za-z0-9_]*)\s*$');
      final out = <String>[];
      for (final p in parts) {
        if (plain.hasMatch(p)) {
          out.add(p);
          continue;
        }
        // FP-140: a dotted name the formula reads as 0 (or not at all) is
        // Java's export token of that name (VariableProcessor ~553), as in
        // ParsedPrereq's own PREVAR test.
        final f = operand(p);
        final ev = (f == null || f == 0) && p.contains('.') ? ctx.exportVariable(p.trim()) : null;
        final v = ev ?? f;
        if (v == null) {
          varGateUnjudged.add(p);
          return true;
        }
        out.add('$v');
      }
      final sub = ParsedPrereq.parse('${pre.negated ? '!' : ''}${pre.type}:${out.join(',')}');
      return sub == null || sub.evaluate(ctx);
    }
    return pre.evaluate(ctx);
  }

  /// The variable names [formula] reads, upper case (FP-79 review R1): its
  /// names outside quotes, and the name in `var("X")`. For the order of the
  /// VAR bonuses, as Java's BonusObj.getDependsOn.
  static Set<String> formulaVariableNames(String formula) {
    final out = <String>{};
    for (final m in RegExp(r'''var\(\s*["']([^"']+)["']''', caseSensitive: false).allMatches(formula)) {
      out.add(m.group(1)!.trim().toUpperCase());
    }
    final unquoted = formula.replaceAll(RegExp("\"[^\"]*\"|'[^']*'"), ' ');
    for (final m in RegExp(r'[A-Za-z_][A-Za-z0-9_.]*').allMatches(unquoted)) {
      out.add(m.group(0)!.toUpperCase());
    }
    return out;
  }

  /// Works out each VAR bonus in [items] once into [vars] (FP-79 review R1),
  /// as Java's BonusManager.processBonus: the plain numbers first (Java's
  /// static pass); for each other, first the unprocessed bonuses
  /// that add to a variable its formula names, then itself, against the
  /// totals so far. A bonus already on the stack (its own target, or a
  /// loop) is skipped there, as Java's prevProcessed. A target counts only
  /// when [isDefined] (Java getVariable, FP-74).
  /// FP-65 C: a variable is its value in [vars] (the DEFINE) plus its
  /// bonuses stacked as Java's BonusManager.setActiveBonusStack: untyped,
  /// [bonusStacks] types, .STACK, .REPLACE and negative bonuses add up; for
  /// any other type only the highest counts; each value is truncated to a
  /// whole number. Before, every bonus was added as it was (pf_goldielocks:
  /// DarkvisionRange 120 + 60, both TYPE=Base, where Java keeps 120).
  @visibleForTesting
  static void processVarBonuses<T extends ({ParsedBonus bonus, int classLevel})>(
      List<T> items, Map<String, double> vars, FormulaContext Function(T item) ctxFor,
      bool Function(String target) isDefined, {String bonusStacks = ''}) {
    final base = Map<String, double>.of(vars);
    final acc = BonusAccumulator()..setStackingTypes(bonusStacks);
    final byTarget = <String, List<int>>{};
    for (var i = 0; i < items.length; i++) {
      for (final t in items[i].bonus.targets) {
        (byTarget[t.toUpperCase()] ??= <int>[]).add(i);
      }
    }
    final processed = <int>{};
    final stack = <int>{};
    void process(int i) {
      if (stack.contains(i)) return; // Java: "Ignoring bonus loop"
      stack.add(i);
      for (final name in formulaVariableNames(items[i].bonus.formula)) {
        for (final j in byTarget[name] ?? const <int>[]) {
          if (!processed.contains(j)) process(j);
        }
      }
      if (processed.add(i)) {
        final b = items[i].bonus;
        acc.add(b, b.evaluate(ctxFor(items[i])));
        for (final t in b.targets) {
          if (!isDefined(t)) continue;
          vars[t] = (base[t] ?? 0.0) + acc.total('VAR', t);
        }
      }
      stack.remove(i);
    }
    // Java's first pass: the bonuses whose value is a plain number.
    for (var i = 0; i < items.length; i++) {
      if (double.tryParse(items[i].bonus.formula.trim()) != null) process(i);
    }
    for (var i = 0; i < items.length; i++) {
      process(i);
    }
  }

  /// count("ABILITIES", filters...) over [pool], as Java's JepCountType
  /// ABILITIES (FP-79): each filter must pass (an argument's `[or]` parts,
  /// any one); CATEGORY/CAT, KEY, NAME/NAM, NATURE/NAT (ANY passes), TYPE/TYP
  /// (every dotted type), EXCLUDETYPE. VISIBILITY and ASPECT are not judged
  /// yet (they pass). An ability counts once, chosen or granted: Java saves
  /// a 3.5e class feature (`ABILITY:Barbarian Class Feature|AUTOMATIC|...`
  /// on the class level line) as a `TYPE:NORMAL` line, and on such a file
  /// Java's UncannyDodgeTracker is 1 at Barbarian 2 (Uncanny Dodge, no
  /// Improved Uncanny Dodge; FP-78's Java sheets), so it does not count the
  /// line and the class grant twice.
  @visibleForTesting
  static int countAbilities(List<({Ability ability, String nature})> pool, List<String> filters) {
    bool hasType(Ability a, String t) {
      final types = {for (final x in a.getTypes()) x.toUpperCase()};
      return t.split('.').where((p) => p.isNotEmpty).every((p) => types.contains(p.toUpperCase()));
    }
    bool one(({Ability ability, String nature}) e, String f) {
      final i = f.indexOf('=');
      if (i <= 0) return true;
      final k = f.substring(0, i).trim().toUpperCase(), v = f.substring(i + 1).trim();
      final a = e.ability;
      switch (k) {
        case 'CATEGORY' || 'CAT':
          return a.getCategory().toUpperCase() == v.toUpperCase();
        case 'KEY':
          return a.getKeyName().toUpperCase() == v.toUpperCase();
        case 'NAME' || 'NAM':
          return a.getDisplayName().toUpperCase() == v.toUpperCase();
        case 'NATURE' || 'NAT':
          return v.toUpperCase() == 'ANY' || e.nature == v.toUpperCase();
        case 'TYPE' || 'TYP':
          return hasType(a, v);
        case 'EXCLUDETYPE':
          return !hasType(a, v);
        default:
          return true;
      }
    }
    final seen = Set<Ability>.identity();
    var n = 0;
    for (final e in pool) {
      if (!filters.every((f) => f.split('[or]').any((p) => one(e, p)))) continue;
      if (seen.add(e.ability)) n++;
    }
    return n;
  }

  /// One grant of [ability] counts when the PREs on its ABILITY: token pass,
  /// each judged as [judgePre] (every kind, FP-65 D2).
  ///
  /// FP-94: only the grant's PREs, as Java. AbilityLst puts the token's
  /// PREs on the grant (edge.addPrerequisite) and ConditionalAbilityFacet
  /// judges those alone; the granted ability's own PREs are for choosing it,
  /// not for an AUTOMATIC grant. FP-21 judged them too, so with the 3.5 PHB
  /// loaded a Gnome's "Gnome ~ Rock" (own PREABILITY RaceRestriction_
  /// PlayersHandbook, which the RSRD Gnome race does not give) was dropped
  /// with its racial STR -2 / CON +2, which Java applies. Pathfinder's
  /// alternate traits are unaffected: their grants carry the PREVAREQ that
  /// switches them off (e.g. Elf ~ Elven Magic|PREVAREQ:Elf_ReplaceElvenMagic,0).
  static bool _grantQualifies(List<String> grantPres, Ability ability, PrereqContext ctx,
      [bool Function(ParsedPrereq, PrereqContext) judge = judgePre]) {
    for (final t in grantPres) {
      final pre = ParsedPrereq.parse(t);
      if (pre != null && !judge(pre, ctx)) return false;
    }
    return true;
  }

  /// The PREVAR operands the VAR gate could not work out, so passed (FP-65
  /// C); for the report and tests.
  @visibleForTesting
  static final Set<String> varGateUnjudged = {};

  /// Java's `STAT.<n>[.MOD][.NOEQUIP][.NOTEMP]` terms (FP-65 D1 review F2),
  /// upper case, n the stat's place in the game mode's stat list: the score
  /// (Java getPartialStatFor without equipment or temporary bonuses when
  /// asked) and, with .MOD, its modifier.
  Map<String, double> statIndexTerms(DataSet ds) {
    final out = <String, double>{};
    for (var i = 0; i < ds.stats.length; i++) {
      final st = ds.stats[i];
      for (final equip in [true, false]) {
        for (final temp in [true, false]) {
          final score = getPartialScore(st, useTemp: temp, useEquip: equip);
          final tail = '${equip ? '' : '.NOEQUIP'}${temp ? '' : '.NOTEMP'}';
          out['STAT.$i$tail'] = score.toDouble();
          out['STAT.$i.MOD$tail'] = _modForScore(st, score).toDouble(); // FP-151 review F1
        }
      }
    }
    return out;
  }

  /// The character's gear for COUNT[EQTYPE...] (FP-65 C): each entry's
  /// data set item (null when the entry has none) and whether it is
  /// equipped.
  List<({Equipment? item, bool equipped})> _gearForTerms(DataSet ds) {
    final byKey = {for (final e in ds.equipment) e.getKeyName(): e};
    // FP-65 D1 (review N1): equipped is a slot or the equipped-elsewhere
    // list, as [_equippedDatasetKeys]; the slots alone left a ring or a
    // cloak (equippedOther) not equipped.
    final slots = {
      for (final v in [..._equippedMap().values, ...?(_data['equippedOther'] as List?)])
        if (v is String) v,
    };
    return [
      for (final g in (_data['gear'] as List?) ?? const [])
        if (g is Map)
          (
            item: byKey[g['dsKey'] as String? ?? g['key'] as String? ?? ''],
            equipped: slots.contains(g['key']) || slots.contains(g['dsKey']),
          ),
    ];
  }

  /// Java's `COUNT[EQTYPE.<types>]` term (PCCountEqTypeTermEvaluator,
  /// pcgen-java 798dca368e), [term] bare or from `var("...")`: the items of
  /// the first type (WEAPON, CONTAINER; any other is a TYPE), then in order
  /// `NOT.x` drops the items of type x, `ADD.x` adds them, `IS.x` keeps only
  /// them, `EQUIPPED` / `NOTEQUIPPED` keep the equipped or the others. A
  /// leading MERGENONE / MERGELOC is skipped (the port does not merge).
  /// Null for any other term, for ACITEM, or when an item of the gear has no
  /// data set item (its types are not known).
  @visibleForTesting
  static double? countEqTypeTerm(String term, List<({Equipment? item, bool equipped})> gear) {
    final m = RegExp(r'^COUNT\[EQTYPE\.?(.*)\]$', caseSensitive: false).firstMatch(term.trim());
    if (m == null) return null;
    if (gear.any((g) => g.item == null)) return null;
    var types = m.group(1)!.split('.');
    if (types.first.toUpperCase() == 'MERGENONE' || types.first.toUpperCase() == 'MERGELOC') {
      types = types.sublist(1);
    }
    if (types.isEmpty) types = [''];
    bool isT(Equipment e, String t) => e.isType(t);
    var cur = 0;
    final first = types[cur].toUpperCase();
    List<({Equipment? item, bool equipped})> list;
    if (first == 'ACITEM') return null;
    if (first == 'WEAPON') {
      cur++;
      list = gear.where((g) => g.item!.isWeapon()).toList();
    } else if (first == 'CONTAINER') {
      cur++;
      list = gear.where((g) => g.item!.isContainer()).toList();
    } else if (first.isEmpty) {
      cur++;
      list = [...gear];
    } else {
      list = gear.where((g) => isT(g.item!, types[0])).toList();
      cur++;
    }
    while (cur < types.length) {
      final tok = types[cur++].toUpperCase();
      if ((tok == 'NOT' || tok == 'ADD' || tok == 'IS') && cur < types.length) {
        final t = types[cur++];
        if (tok == 'NOT') list = list.where((g) => !isT(g.item!, t)).toList();
        if (tok == 'IS') list = list.where((g) => isT(g.item!, t)).toList();
        if (tok == 'ADD') {
          list = [...list, ...gear.where((g) => isT(g.item!, t) && !list.contains(g))];
        }
      } else if (tok == 'EQUIPPED' || tok == 'NOTEQUIPPED') {
        final want = tok == 'EQUIPPED';
        list = list.where((g) => g.equipped == want).toList();
      }
    }
    return list.length.toDouble();
  }

  /// A PREVAR the variable context can judge: every operand a variable name
  /// or a number (not a formula such as `count(...)` or `X+1`).
  static bool _prevarJudgeable(ParsedPrereq pre) {
    final parts = ParsedPrereq.splitTopLevel(pre.raw);
    if (parts.length < 2 || parts.length.isOdd) return false;
    final plain = RegExp(r'^\s*(-?\d+(\.\d+)?|[A-Za-z_][A-Za-z0-9_]*)\s*$');
    return parts.every(plain.hasMatch);
  }

  /// The class levels PRECLASS reads (FP-68, Java PreClassTester), upper
  /// case: `CL.<key>` and `CL.<name>` of each class taken; `CL.ANY`, the
  /// highest level of any class; `CL.TYPE.<type>`, of any class of that TYPE; `CL.SPELLCASTER`, the highest of a class
  /// with spells (SPELLTYPE), and `CL.SPELLCASTER.<TYPE>` per spell type
  /// (its SPELLTYPE, and Arcane/Divine/Psionic when its TYPE says so).
  static Map<String, double> _classLevelVars(dynamic dataset, Map<String, int> counts) {
    final out = <String, double>{};
    void best(String k, int lvl) {
      if ((out[k] ?? 0) < lvl) out[k] = lvl.toDouble();
    }
    try {
      for (final cls in (dataset as dynamic).classes as List? ?? const []) {
        final key = (cls as dynamic).getKeyName() as String? ?? '';
        final lvl = counts[key] ?? 0;
        if (lvl <= 0) continue;
        best('CL.${key.toUpperCase()}', lvl);
        final name = (cls as dynamic).getDisplayName() as String? ?? '';
        if (name.isNotEmpty) best('CL.${name.toUpperCase()}', lvl);
        best('CL.ANY', lvl);
        // PRECLASS:1,TYPE.PC=1 (Pathfinder's Default grants Weapon Prof ~
        // Auto so): the highest level of a class of that TYPE.
        try {
          for (final t in ((cls as dynamic).getSafeListFor(ListKey.getConstant<String>('TYPE')) as List?) ?? const []) {
            best('CL.TYPE.${t.toString().toUpperCase()}', lvl);
          }
        } catch (_) {}
      }
    } catch (_) {}
    return out;
  }

  /// FP-68 review F2: `CL.SPELLCASTER` and `CL.SPELLCASTER.<spell type>`
  /// for PRECLASS, as Java's PlayerCharacter.isSpellCaster: per class taken
  /// (of that spell type, FACT:SpellType), its CASTERLEVEL bonus to the
  /// class; only when that is 0 and the character casts that spell type at
  /// spell level 0 or 1 (canCastSpellTypeLevel), the class level; plus its
  /// PCLEVEL bonus. The highest per name, as PRECLASS asks whether one class
  /// reaches the level. A 3.5e Paladin 4 (`CASTERLEVEL|Paladin|CL/2`) is 2;
  /// a Paladin 1-3 casts nothing, so 0. [bonus] gives a bonus total to a
  /// class key: the class objects' own bonuses during the bonus pass, the
  /// whole pass after it.
  static Map<String, double> _spellcasterVars(dynamic dataset, Map<String, int> counts,
      double Function(String category, String classKey) bonus) {
    final out = <String, double>{};
    final taken = <dynamic>[];
    try {
      for (final cls in (dataset as dynamic).classes as List? ?? const []) {
        if ((counts[(cls as dynamic).getKeyName() as String? ?? ''] ?? 0) > 0) taken.add(cls);
      }
    } catch (_) {}
    String spellType(dynamic c) {
      try {
        final t = ((c as dynamic).getSpellType() as String? ?? '').trim();
        return t.toUpperCase() == 'NONE' ? '' : t;
      } catch (_) {
        return '';
      }
    }
    List<int> row(dynamic c, int lvl, bool known) {
      for (var k = lvl; k >= 1; k--) {
        final r = (known ? (c as dynamic).getKnownSlotsAt(k) : (c as dynamic).getCastSlotsAt(k)) as List<int>;
        if (r.isNotEmpty) return r;
      }
      return const [];
    }
    bool canCast(String type) {
      if (type.isEmpty) return false;
      for (final c in taken) {
        if (spellType(c).toUpperCase() != type.toUpperCase()) continue;
        final lvl = counts[(c as dynamic).getKeyName() as String] ?? 0;
        for (final r in [row(c, lvl, false), row(c, lvl, true)]) {
          for (var i = 0; i < r.length && i < 2; i++) {
            if (r[i] >= 1) return true;
          }
        }
      }
      return false;
    }
    void best(String k, int v) {
      if ((out[k] ?? 0) < v) out[k] = v.toDouble();
    }
    for (final c in taken) {
      final key = (c as dynamic).getKeyName() as String;
      final st = spellType(c);
      var cl = bonus('CASTERLEVEL', key).truncate();
      if (cl == 0 && canCast(st)) cl = counts[key] ?? 0;
      cl += bonus('PCLEVEL', key).truncate();
      best('CL.SPELLCASTER', cl);
      if (st.isNotEmpty) best('CL.SPELLCASTER.${st.toUpperCase()}', cl);
    }
    return out;
  }

  /// The CASTERLEVEL and PCLEVEL bonuses the taken classes' own objects give
  /// [classKey], each in its class's level context and judged against the
  /// class levels [clVars] (the Paladin's `PRECLASS:1,Paladin=4`): what
  /// [_spellcasterVars] reads during the bonus pass, before the totals exist.
  double _classCasterBonus(DataSet ds, Map<String, int> counts, Map<String, double> clVars,
      String category, String classKey) {
    var total = 0.0;
    final ctx = _grantCtxWith(ds, const {}, variables: clVars);
    for (final cls in ds.classes) {
      final lvl = counts[cls.getKeyName()] ?? 0;
      if (lvl <= 0) continue;
      final fctx = FormulaContext(
        statMods: const {}, statScores: const {},
        totalLevel: counts.values.fold(0, (a, b) => a + b),
        monsterLevels: monsterLevelCount(),
        currentClassLevel: lvl,
        nonEpicClassLevel: nonEpicClassLevels()[cls.getKeyName()] ?? -1,
      );
      // FP-40: with the levels' up to the character's level.
      for (final b in classListUpTo(cls, ListKey.getConstant<ParsedBonus>('PARSED_BONUS'), lvl)) {
        if (b.category.toUpperCase() != category) continue;
        if (!b.targets.any((t) => t.toUpperCase() == classKey.toUpperCase())) continue;
        if (!b.checkPrereqs(ctx)) continue;
        total += b.evaluate(fctx);
      }
    }
    return total;
  }

  /// The character's variables, upper-case names (from the bonus pass).
  Map<String, double> _variablesUpper() {
    final vars = _data['charVariables'];
    if (vars is! Map) return const {};
    return {
      for (final e in vars.entries)
        if (e.value is num) e.key.toString().toUpperCase(): (e.value as num).toDouble()
    };
  }

  /// The abilities the character has from its race and its stats (FP-64;
  /// the RSRD's stats grant the Internal `Default`, which grants senses such
  /// as Darkvision), each grant judged with [judgePre], in walk
  /// order, each ability once. For the abilities tab, the sheet's special
  /// abilities and VISION. Chosen abilities are not in it.
  List<Ability> getShownGrantedAbilities() {
    final cached = _shownGrantedCache;
    if (cached != null) return cached;
    final ds = _dataset;
    return _shownGrantedCache =
        ds is DataSet ? List.unmodifiable(walkGrantedAbilities(ds)) : const [];
  }

  /// FP-130: the abilities of the last walk granted by a VIRTUAL token.
  Set<Ability> _virtualGranted = Set<Ability>.identity();

  /// FP-130: whether [a] is granted by a VIRTUAL token (Java's
  /// Nature.VIRTUAL), not an AUTOMATIC one.
  bool isVirtualGranted(Ability a) {
    getShownGrantedAbilities();
    return _virtualGranted.contains(a);
  }

  /// [getShownGrantedAbilities], kept until the next bonus rebuild (the walk
  /// takes about half a second over Pathfinder's data).
  List<Ability>? _shownGrantedCache;

  /// The spells the character knows, lower case, from the last bonus rebuild.
  Set<String> _knownSpellNamesLower = const {};

  /// [getShownGrantedAbilities] by category, for a list a person reads: the
  /// abilities tab ([forOutput] false: Java's DISPLAY and DEFAULT ones) or an
  /// output sheet ([forOutput] true: EXPORT and DEFAULT). Hidden (`NO`) and
  /// `Internal` ones are left out, as Java leaves them out.
  Map<String, List<Ability>> getShownGrantedByCategory({required bool forOutput}) {
    final out = <String, List<Ability>>{};
    for (final a in getShownGrantedAbilities()) {
      final cat = a.getCategory();
      if (cat.toLowerCase() == 'internal') continue;
      final vis = (a.getSafeObject(CDOMObjectKey.getConstant<String>('VISIBLE')) ?? '').toString().toUpperCase();
      if (vis == 'NO') continue;
      if (forOutput ? vis == 'DISPLAY' : vis == 'EXPORT') continue;
      (out[cat] ??= <Ability>[]).add(a);
    }
    return out;
  }

  /// THE granted-abilities walk (FP-64, review F2): the abilities the
  /// character has because something it has grants them (Java's AUTOMATIC
  /// abilities, GrantedAbilityFacet). It walks [_grantRoots] in order and
  /// what each granted ability grants in turn, each ability once.
  ///
  /// FP-65 D2: each grant's PREs are judged in full ([judgePre]) against
  /// the character as the last round left it, with [granted] as the granted
  /// abilities; [_rebuildBonusPasses] repeats walk and pass to a fixed point,
  /// as Java's calcActiveBonuses. Before, stage 1 judged a list of kinds
  /// (FP-21) and stage 2 a longer one.
  ///
  /// [rebuildBonuses] takes its bonuses from this list and the readers read
  /// it through [getShownGrantedAbilities]. FP-74 adds the class grants here,
  /// in [_grantRoots] and this walk, not in another list.
  List<Ability> walkGrantedAbilities(DataSet ds, {List<Ability>? granted}) {
    // FP-65 D2: every PRE kind judged, against the full context with
    // [granted] (the last round's list) as the granted abilities.
    final ctx = _fullCtxWith(ds, granted ?? _shownGrantedCache ?? _bonusGrantedAbilities);
    final fctx = _buildFormulaCtx();
    bool judge(ParsedPrereq p, PrereqContext c) =>
        judgePre(p, c, (o) => FormulaEvaluator.tryEvaluate(o, fctx));
    final out = <Ability>[];
    final seen = <String>{};
    final seenTemplates = Set<PCTemplate>.identity();
    final classLevels = _saClassLevels(ds);
    bool q(List<String> g, Ability ab) => _grantQualifies(g, ab, ctx, judge);
    final virtual = Set<Ability>.identity();
    // FP-189: each granted ability once in [out], with the choices of all
    // its grants (Java: one CNAbilitySelection per choice, shown as one row).
    final inOut = Set<Ability>.identity();
    final choicesOf = Map<Ability, List<String>>.identity();
    late void Function(Object, [List<String>]) walk;
    void grant(Ability a, List<String> choices, bool isVirtual) {
      if (inOut.add(a)) out.add(a);
      if (choices.isNotEmpty) (choicesOf[a] ??= []).addAll(choices);
      if (isVirtual) virtual.add(a);
      walk(a, choices);
    }

    // FP-189: "Key(%LIST)" (one choice, %LIST) is Java's
    // AbilityTargetSelector (AbilityLst 237-243): the ability with each of
    // the granting object's own choices; none when it has none (a domain's
    // CHOOSE, which the port does not make yet: as before, nothing).
    List<String>? own(List<String> g, List<String> parent) =>
        g.length == 1 && g.single.toUpperCase() == '%LIST' ? (parent.isEmpty ? null : parent) : g;

    walk = (Object obj, [List<String> choices = const []]) {
      // FP-79: a template is walked once, from wherever it is granted.
      if (obj is PCTemplate && !seenTemplates.add(obj)) return;
      for (final g in ds.autoGrants(obj, seen, q)) {
        final ch = own(g.choices, choices);
        if (ch != null) grant(g.ability, ch, false);
      }
      // FP-130: VIRTUAL grants apply as AUTOMATIC ones (Java: the
      // abilities of every nature give their bonuses and grants), e.g. the
      // 3.5e familiar's "Master Granted / Companion ~ Cat" grants its master
      // VIRTUAL Alertness. Kept apart for the nature ([virtualGranted]).
      for (final g in ds.autoGrants(obj, seen, q, true)) {
        final ch = own(g.choices, choices);
        if (ch != null) grant(g.ability, ch, true);
      }
      // FP-189: `ABILITY:<category>|AUTOMATIC|%LIST` (or VIRTUAL) on an
      // ability with CHOOSE:ABILITYSELECTION grants each of its choices
      // (Java AbilityLst 215-219, AbilitySelector; the choice decoded as
      // AbilitySelection.decodeFeatSelectionChoice: "Key" or "Key(sel)").
      if (obj is Ability && choices.isNotEmpty && _choosesAbilitySelection(obj)) {
        for (final e in obj.getSafeListFor(ListKey.getConstant<String>('ABILITY_TOKEN_ENTRIES'))) {
          final p = e.split('|');
          if (p.length < 3 || p[2] != '%LIST') continue;
          final nature = p[1].toUpperCase();
          if (nature != 'AUTOMATIC' && nature != 'VIRTUAL') continue;
          for (final c in choices) {
            final ref = '${p[0]}|$c';
            if (seen.contains(ref)) continue;
            final found = ds.findDecoratedAbility(p[0], c);
            if (found == null) continue;
            seen.add(ref);
            grant(found.$1, found.$2, nature == 'VIRTUAL');
          }
        }
      }
      // FP-79: a class's level-line grants up to its level
      // (`<level>|<category>|AUTOMATIC|<key>|PRE...`).
      if (obj is PCClass) {
        final lvl = classLevels[obj] ?? 0;
        // FP-170a: a swapped level's grants are its substitution class's
        // ([levelEntryCounts]).
        for (final (src, entry) in [
          for (final s in levelSourcesOf(obj))
            for (final e in s.getSafeListFor(ListKey.getConstant<String>('LEVEL_ABILITY_TOKEN_ENTRIES'))) (s, e),
        ]) {
          final p = entry.split('|');
          if (p.length < 4 || (int.tryParse(p[0]) ?? 99) > lvl) continue;
          if (!levelEntryCounts(obj, src, int.parse(p[0]))) continue;
          final nature = p[2].toUpperCase();
          if (nature != 'AUTOMATIC' && nature != 'VIRTUAL') continue; // FP-130
          final ref = '${p[1]}|${p[3]}';
          if (seen.contains(ref)) continue;
          // FP-189: "Key(choice)" as Java ([DataSet.findDecoratedAbility]).
          final found = ds.findDecoratedAbility(p[1], p[3]);
          if (found == null || !q(p.sublist(4), found.$1)) continue;
          final ch = own(found.$2, const []); // a class level has no choices
          if (ch == null) continue;
          seen.add(ref);
          grant(found.$1, ch, nature == 'VIRTUAL');
        }
      }
      // FP-79: the templates [obj] grants (TEMPLATE:, a class's level lines
      // up to its level) and a template's HD:/LEVEL: templates, so what they
      // grant counts (e.g. the 3.5e "Creature Type" ability's Base Race
      // Type template).
      for (final t in _templatesGrantedBy(ds, obj, classLevels)) {
        walk(t);
      }
    };
    // FP-189: a chosen ability's choices (its PCG lines' APPLIEDTO), for its
    // %LIST grants ("Choose Feat Selection").
    final rootChoices = Map<Object, List<String>>.identity();
    final selected = _data['selectedAbilities'] as Map? ?? const {};
    for (final e in selected.entries) {
      for (final s in (e.value as List?)?.cast<String>() ?? const <String>[]) {
        final i = s.indexOf('|');
        if (i < 0) continue;
        final a = ds.findSelectedAbility(e.key.toString(), s);
        if (a != null) (rootChoices[a] ??= []).addAll(s.substring(i + 1).split(','));
      }
    }
    for (final r in _grantRoots(ds)) {
      walk(r, rootChoices[r] ?? const []);
    }
    _grantedChoices = choicesOf;
    // FP-90 review F1: every template the character has, in the order the
    // walk reached it (Java TemplateFacet), for the size.
    _walkedTemplates = List.unmodifiable(seenTemplates);
    _virtualGranted = virtual;
    _grantedPoolRefs = {for (final r in seen) r.toLowerCase()};
    return out;
  }

  /// FP-189: the choices the last walk's grants gave each granted ability
  /// ("GivingThingy(NoChooseFeat)" gives GivingThingy "NoChooseFeat"), in
  /// grant order.
  Map<Ability, List<String>> _grantedChoices = Map.identity();

  /// FP-189: [_grantedChoices] of [a]; empty when it has none.
  List<String> grantedChoicesOf(Ability a) => _grantedChoices[a] ?? const [];

  /// FP-189: whether [a] has CHOOSE:ABILITYSELECTION (Java's
  /// AbilitySelectionToken), whose choices name abilities.
  static bool _choosesAbilitySelection(Ability a) {
    final c = a.getObject(CDOMObjectKey.getConstant<ParsedChoose>('PARSED_CHOOSE'));
    return c != null && c.type == ChooseType.unknown && c.raw.toUpperCase().startsWith('ABILITYSELECTION');
  }

  /// FP-158: the last walk's grants as `<pool category>|<key>`, lower case
  /// (the category the ABILITY token names, Java's CNAbility pool).
  Set<String> _grantedPoolRefs = const {};

  /// The templates the last grant walk reached (FP-90 review F1): the
  /// applied ones and those granted by TEMPLATE: on the race, an ability,
  /// a class level or another template, and a template's HD:/LEVEL:
  /// templates, each once. Null before the first walk.
  List<PCTemplate>? _walkedTemplates;

  /// FP-79 (Java TemplateFacet, ConditionalTemplateFacet): the templates
  /// [obj] grants: its TEMPLATE: entries, a class's level-line ones up to
  /// its level, and a template's conditional templates at the character's
  /// level.
  /// The template keys [cls]'s level lines grant up to [lvl]
  /// (`<level>:<key>`); FP-170a: a swapped level's are its substitution
  /// class's ([levelEntryCounts]).
  List<String> _levelTemplateKeys(PCClass cls, int lvl) => [
        for (final s in levelSourcesOf(cls))
          for (final e in s.getSafeListFor(ListKey.getConstant<String>('LEVEL_TEMPLATES')))
            if ((int.tryParse(e.split(':').first) ?? 99) case final n when n <= lvl && levelEntryCounts(cls, s, n))
              e.substring(e.indexOf(':') + 1),
      ];

  List<PCTemplate> _templatesGrantedBy(DataSet ds, Object obj, Map<PCClass, int> classLevels) {
    if (obj is! CDOMObject) return const [];
    final keys = [
      ...obj.getSafeListFor(ListKey.getConstant<String>('AUTO_TEMPLATES')),
      if (obj is PCClass) ..._levelTemplateKeys(obj, classLevels[obj] ?? 0),
    ];
    return [
      for (final k in keys)
        for (final t in ds.templates)
          if (t.getKeyName().toLowerCase() == k.trim().toLowerCase()) t,
      if (obj is PCTemplate) ..._templateConditionals(obj),
    ];
  }


  /// The objects whose ABILITY grants count, in walk order (Java: the
  /// character's CDOM objects): race, applied templates, alignment, deity,
  /// domains, the game mode's stats and checks, and the chosen abilities.
  /// From per-worker2's FP-74 branch (4d8b4946), less the classes, which
  /// FP-74 adds here.
  Iterable<Object> _grantRoots(DataSet ds) sync* {
    final race = _raceRef.get();
    if (race != null) yield race;
    String bare(String k) => (k.contains('|') ? k.substring(0, k.indexOf('|')) : k).trim().toLowerCase();
    // FP-90 review F1: in the applied list's order (Java adds them to
    // TemplateFacet in TEMPLATESAPPLIED order; the last SIZE wins).
    final byKey = <String, PCTemplate>{};
    for (final t in ds.templates) {
      byKey.putIfAbsent(t.getKeyName().toLowerCase(), () => t);
    }
    for (final k in getAppliedTemplateKeys()) {
      final t = byKey[bare(k)];
      if (t != null) yield t;
    }
    final align = _alignmentRef.get();
    if (align != null) yield align;
    final deity = _deityRef.get();
    if (deity != null) yield deity;
    final domains = {for (final k in getSelectedDomainKeys()) k.toLowerCase()};
    for (final d in ds.domains) {
      if (domains.contains(d.getKeyName().toLowerCase())) yield d;
    }
    yield* ds.stats;
    yield* ds.checks;
    // FP-79: the classes taken (their main-line ABILITY: grants; the walk
    // adds their level lines up to the level).
    yield* _saClassLevels(ds).keys;
    final selected = _data['selectedAbilities'] as Map? ?? const {};
    for (final e in selected.entries) {
      for (final s in (e.value as List?)?.cast<String>() ?? const <String>[]) {
        final a = ds.findSelectedAbility(e.key.toString(), s);
        if (a != null) yield a;
      }
    }
    // FP-63: the companion mods the followers give their master.
    yield* followerCompanionMods(ds);
    // FP-63 part B: the mods its open master gives this companion.
    yield* masterCompanionMods(ds);
  }

  /// FP-134: Java CompanionSupportFacadeImpl.initCompData's
  /// maxCompanionsMap: each companion list (the lists of the data's
  /// companion mods in data order, then those of the character's FOLLOWERS
  /// tokens) with [getMaxFollowers]; a list whose
  /// limit is 0 is left out. -1 is no limit.
  Map<String, int> getMaxCompanionsMap() {
    final ds = _dataset;
    if (ds is! DataSet) return const {};
    final out = <String, int>{};
    void list(String n) {
      if (n.isEmpty || out.keys.any((k) => k.toLowerCase() == n.toLowerCase())) return;
      out[n] = getMaxFollowers(n);
    }

    for (final mod in ds.companionMods) {
      list(mod.getCompanionList() ?? '');
    }
    // Lists named only by a FOLLOWERS token (Java constructs them from the
    // reference); those on other objects have no limit here (0, left out).
    final key = ListKey.getConstant<FollowerLimit>('FOLLOWERS');
    for (final o in _followerLimitSources(ds)) {
      if (o is! CDOMObject) continue;
      for (final fl in o.getSafeListFor(key)) {
        list(fl.getCompanionList().get().getKeyName());
      }
    }
    out.removeWhere((_, v) => v == 0);
    return out;
  }

  /// FP-134 (app check F1): the companion lists of [getMaxCompanionsMap] in
  /// the order of Java's Companions tab (CompanionInfoTab RootNode:
  /// Comparators.toStringIgnoreCaseCollator), case ignored.
  List<String> getCompanionTypes() {
    final types = getMaxCompanionsMap().keys.toList();
    types.sort((a, b) {
      final c = a.toLowerCase().compareTo(b.toLowerCase());
      return c != 0 ? c : a.compareTo(b);
    });
    return types;
  }

  /// FP-134: the character's followers of companion list [type] (its
  /// FOLLOWER lines and the companions added), case ignored.
  int companionCount(String type) => (_data['companions'] as List? ?? const [])
      .where((c) => c is Map && (c['type'] as String? ?? '').toLowerCase() == type.toLowerCase())
      .length;

  int? _maxCompanions(String type) {
    for (final e in getMaxCompanionsMap().entries) {
      if (e.key.toLowerCase() == type.toLowerCase()) return e.value;
    }
    return null;
  }

  /// FP-134: Java CompanionInfoTab's CompanionTypeNode: a companion of
  /// [type] can be added while the count is below the limit, or always with
  /// no limit (-1); not for a list the character has no limit for.
  bool canAddCompanion(String type) {
    final max = _maxCompanions(type);
    if (max == null) return false;
    return max < 0 || companionCount(type) < max;
  }

  /// FP-134: Java's "Type (count/max)", max "*" when there is no limit.
  String companionTypeLabel(String type) {
    final max = _maxCompanions(type) ?? 0;
    return '$type (${companionCount(type)}/${max == -1 ? '*' : max})';
  }

  /// FP-63 N5: Java's FollowerLimitFacet.getMaxFollowers: the highest
  /// FOLLOWERS formula for the companion list [listName] on the objects the
  /// character has (race, templates, classes and their levels, abilities),
  /// plus `BONUS:FOLLOWERS|<list>`. 0 when nothing gives one.
  /// The objects whose FOLLOWERS count (Java FollowerLimitFacet's sources).
  Set<Object> _followerLimitSources(DataSet ds) {
    final objects = <Object>{..._grantRoots(ds), ...getShownGrantedAbilities()};
    for (final e in _saClassLevels(ds).entries) {
      objects.addAll(classLevelsUpTo(e.key, e.value));
    }
    return objects;
  }

  int getMaxFollowers(String listName) {
    final ds = _dataset;
    if (ds is! DataSet) return 0;
    final key = ListKey.getConstant<FollowerLimit>('FOLLOWERS');
    final objects = _followerLimitSources(ds);
    var max = -1; // Java FollowerLimitFacet: -1 when no limit applies
    for (final o in objects) {
      if (o is! CDOMObject) continue;
      for (final fl in o.getSafeListFor(key)) {
        if (fl.getCompanionList().get().getKeyName().toLowerCase() != listName.toLowerCase()) continue;
        final v = FormulaEvaluator.evaluate(fl.getValue().toString(), _buildFormulaCtx()).toInt();
        if (v > max) max = v;
      }
    }
    // FP-63 N2: Java PlayerCharacter.getMaxFollowers: no FOLLOWERS limit
    // (-1) falls back to getOldFollowerLimit.
    if (max == -1) return _oldFollowerLimit(ds, listName);
    return max + _bonusAcc.totalInt('FOLLOWERS', listName);
  }

  /// FP-63 N2: Java's getOldFollowerLimit. For each companion mod of the
  /// list, in data order: a FOLLOWER variable above 0 on this character
  /// gives -1 (no limit); else a FOLLOWER class this character has gives
  /// that mod's level (as Java returns it). None: 0.
  int _oldFollowerLimit(DataSet ds, String listName) {
    final classKeys = {for (final c in _saClassLevels(ds).keys) c.getKeyName().toLowerCase()};
    for (final mod in ds.companionMods) {
      if ((mod.getCompanionList() ?? '').toLowerCase() != listName.toLowerCase()) continue;
      for (final v in mod.getMapFor(CompanionMod.appliedVariableKey).keys) {
        if (getVariable(v).toInt() > 0) return -1;
      }
      for (final e in mod.getMapFor(CompanionMod.appliedClassKey).entries) {
        if (classKeys.contains(e.key.toLowerCase())) return e.value;
      }
    }
    return 0;
  }

  /// FP-63: the companion mods this character gets as a master, as Java's
  /// PlayerCharacter.setCalcFollowerBonus: for each follower (FOLLOWER
  /// line), every mod of the follower's type (the mod's TYPE: names the
  /// companion list, case ignored) whose MASTERBONUSRACE names the
  /// follower's race. Their bonuses and grants count for the master (e.g.
  /// the 3.5e cat familiar's "Master Granted / Companion ~ Cat": Move
  /// Silently). Only a follower Java adds: one whose FILE was found when the
  /// character was read (PCGCharacterIO.followerFileFound); the follower's
  /// file itself is not read.
  /// FP-63 part B: the open master (Java getMasterPC), set when the
  /// character is read with the open characters; not saved.
  CharacterFacadeImpl? masterCharacter;

  List<CompanionMod>? _masterMods;
  bool _masterModsBusy = false;

  /// FP-63 part B: the companion mods this character gets from its open
  /// master, as Java's setMaster: the mods of the MASTER TYPE's list that
  /// pass their PREs (on this character) and whose FOLLOWER class level is
  /// at most the master's level in that class plus the ADJUSTMENT (or at
  /// most Java's total, which adds this character's own levels in the
  /// classes the list names), or whose FOLLOWER variable is at most the
  /// master's value plus the ADJUSTMENT. Worked out once (Java: on load).
  /// FP-63 B6: Java setMaster's added hit dice. The HD of the companion
  /// mods from the open master, less the MASTER line's HITDICE (the HD added
  /// before), are levels of the race's MONSTERCLASS: added, or taken off
  /// when below. The MASTER line's HITDICE becomes the new total, so a save
  /// and reload add nothing more. The levels get no hit points, as Java's
  /// addLevel without the GUI (the exports); Java's GUI rolls them.
  /// Returns the levels added (negative: taken off).
  int applyMasterHitDice(DataSet ds) {
    final info = _data['master'];
    if (masterCharacter == null || info is! Map) return 0;
    var addHd = 0;
    for (final mod in masterCompanionMods(ds)) {
      addHd += mod.getInt(IntegerKey.hitDie) ?? 0;
    }
    final used = (info['hitDice'] as num?)?.toInt() ?? 0;
    final add = addHd - used;
    final race = _raceRef.get();
    final mc = race is CDOMObject ? race.getString(StringKey.monsterClass) ?? '' : '';
    if (add == 0 || mc.isEmpty) return 0;
    final key = mc.split(':').first.trim().toLowerCase();
    PCClass? cls;
    for (final c in ds.classes) {
      if (c.getKeyName().toLowerCase() == key) cls = c;
    }
    if (cls == null) return 0;
    final levels = (_data['classLevels'] ??= <dynamic>[]) as List;
    if (add > 0) {
      for (var i = 0; i < add; i++) {
        levels.add({'className': cls.getDisplayName(), 'classKey': cls.getKeyName(), 'hp': 0});
      }
    } else {
      for (var i = 0; i < -add; i++) {
        final at = levels.lastIndexWhere((l) => l is Map && l['classKey'] == cls!.getKeyName());
        if (at < 0) break;
        levels.removeAt(at);
      }
    }
    info['hitDice'] = addHd; // Java aM.setUsedHD(addHD + usedHD)
    final raw = (_data['pcgRaw'] as Map?)?['MASTER'];
    if (raw is List && raw.isNotEmpty) {
      raw[0] = (raw[0] as String)
          .replaceFirstMapped(RegExp(r'(\|HITDICE:)-?\d+', caseSensitive: false), (m) => '${m[1]}$addHd');
    }
    _masterMods = null;
    _rebuild();
    return add;
  }

  List<CompanionMod> masterCompanionMods(DataSet ds) {
    final cached = _masterMods;
    if (cached != null) return cached;
    final m = masterCharacter;
    final info = _data['master'];
    if (m == null || info is! Map || _masterModsBusy) return const [];
    _masterModsBusy = true;
    try {
      final type = (info['type'] as String? ?? '').toLowerCase();
      final adj = (info['adjustment'] as num?)?.toInt() ?? 0;
      final mods = [
        for (final c in ds.companionMods)
          if ((c.getCompanionList() ?? '').toLowerCase() == type) c,
      ];
      final mLevels = m._saClassLevels(m._dataset is DataSet ? m._dataset as DataSet : ds);
      final own = {for (final e in _saClassLevels(ds).entries) e.key.getKeyName().toLowerCase(): e.value};
      var mTotal = 0;
      for (final e in mLevels.entries) {
        // Java: mTotalLevel += getLevel(mClass), this character's level.
        if (mods.any((c) => c.getLevelApplied(e.key) > 0)) mTotal += own[e.key.getKeyName().toLowerCase()] ?? 0;
      }
      final ctx = _grantPrereqCtx(ds);
      bool qualifies(CompanionMod c) => c
          .getSafeListFor(ListKey.getConstant<ParsedPrereq>('PARSED_PREREQ'))
          .every((p) => judgePre(p, ctx, _operand()));
      final out = <CompanionMod>[];
      for (final c in mods) {
        var applies = false;
        for (final e in mLevels.entries) {
          final compLev = c.getLevelApplied(e.key);
          if (compLev < 0) continue;
          if (compLev <= e.value + adj || compLev <= mTotal) applies = true;
        }
        for (final v in c.getMapFor(CompanionMod.appliedVariableKey).entries) {
          if (m.getVariable(v.key).toInt() + adj >= v.value) applies = true;
        }
        if (applies && qualifies(c) && !out.contains(c)) out.add(c);
      }
      return _masterMods = out;
    } finally {
      _masterModsBusy = false;
    }
  }

  List<CompanionMod> followerCompanionMods(DataSet ds) {
    final out = <CompanionMod>[];
    for (final c in _data['companions'] as List? ?? const []) {
      if (c is! Map || c['found'] != true) continue;
      final type = (c['type'] as String? ?? '').toLowerCase();
      final race = (c['race'] as String? ?? '').toLowerCase();
      if (race.isEmpty) continue;
      for (final m in ds.companionMods) {
        if ((m.getCompanionList() ?? '').toLowerCase() != type) continue;
        if (!m.getSafeListFor<dynamic>(CompanionMod.appliedRaceKey)
            .any((r) => r.toString().toLowerCase() == race)) {
          continue;
        }
        if (!out.contains(m)) out.add(m);
      }
    }
    return out;
  }

  /// FP-56: whether [skill]'s own PREs pass for this character (Java
  /// Skill.qualifies, used by the export's skill list), judged as a grant's
  /// are: every kind ([judgePre], FP-65 D2). FP-107: a PREVAR's formula
  /// sides are worked out as Java's getVariableValue, with var("SKILL.x.MISC")
  /// and skillinfo("TOTALRANK", x) (the display skills "Craft ~ X":
  /// PREMULT:1,[PREVARNEQ:...MISC...],[PREVARGTEQ:skillinfo(...),1]).
  bool skillQualifies(Object skill) {
    final ds = _dataset;
    if (ds is! DataSet) return true;
    final ctx = _grantPrereqCtx(ds);
    try {
      final own = (skill as dynamic).getSafeListFor(
          ListKey.getConstant<ParsedPrereq>('PARSED_PREREQ')) as List;
      for (final pre in own) {
        if (pre is ParsedPrereq && !judgePre(pre, ctx, _operand())) return false;
      }
    } catch (_) {}
    return true;
  }

  /// FP-138: the PREs of [ability] this character fails, as `TYPE:value`
  /// (empty: it qualifies). Judged as [skillQualifies] judges a skill's: the
  /// full prerequisite context (race, alignment, levels, stats, variables,
  /// size, age set, deity, domains, templates, proficiencies, abilities
  /// chosen and granted), every kind ([judgePre]). An ability another one
  /// QUALIFYs for passes (the Abilities tab's rule, moved here). The
  /// Abilities tab asks this; it built a context of its own before.
  List<String> abilityPrereqFailures(Ability ability) {
    final pres = ability.getSafeListFor(ListKey.getConstant<ParsedPrereq>('PARSED_PREREQ'));
    if (pres.isEmpty) return const [];
    final ds = _dataset;
    if (ds is! DataSet) return const [];
    if (_qualifiedByAnother(ds, ability)) return const [];
    final ctx = _grantPrereqCtx(ds);
    final operand = _operand();
    return [
      for (final p in pres)
        if (!judgePre(p, ctx, operand)) '${p.type}:${p.raw}',
    ];
  }

  /// FP-138: whether a chosen ability's QUALIFY names [ability]
  /// (`QUALIFY:FEAT|Name`, `QUALIFY:ABILITY|Cat|Name`: the last part, name
  /// or key, any case), as the Abilities tab judged it.
  bool _qualifiedByAnother(DataSet ds, Ability ability) {
    final name = ability.getDisplayName().toLowerCase();
    final key = ability.getKeyName().toLowerCase();
    final selected = _data['selectedAbilities'];
    if (selected is! Map) return false;
    for (final e in selected.entries) {
      final list = e.value;
      if (list is! List) continue;
      for (final stored in list) {
        final ab = ds.findSelectedAbility(e.key.toString(), stored.toString());
        if (ab == null) continue;
        for (final q in ab.getSafeListFor(ListKey.getConstant<String>('QUALIFY_LIST'))) {
          final last = q.split('|').last.toLowerCase();
          if (last == name || last == key) return true;
        }
      }
    }
    return false;
  }

  String? _grantCtxSig;
  PrereqContext? _grantCtx;

  /// What a granted ability's PREs are checked against: the character's
  /// race, alignment, level, skill ranks, and abilities of every source as
  /// Java counts them for PREABILITY and PREFACT: the chosen ones and those
  /// the race's chain grants (review F1). The granted set depends on the
  /// context, so it is worked out to a fixed point (at most 4 rounds) and
  /// kept until the character's race, alignment, level, abilities, skill
  /// ranks or data set change.
  PrereqContext _grantPrereqCtx(DataSet dataset) {
    // FP-65 D2: the character as the last bonus pass left it (its variables,
    // class levels, stat totals, size, templates, deity, domains, abilities
    // chosen and granted), kept until the next pass. Before, a context of its
    // own with no variables, stats, class levels, templates or deity, worked
    // out to a fixed point of 4 rounds over the race's grants alone.
    final sig = '${identityHashCode(dataset)}|$_passGen';
    final cached = _grantCtx;
    if (cached != null && sig == _grantCtxSig) return cached;
    final ctx = _fullCtxWith(dataset, _shownGrantedCache ?? _bonusGrantedAbilities);
    _grantCtxSig = sig;
    _grantCtx = ctx;
    return ctx;
  }

  /// FP-65 D2 review N1: the formula PREVAR operands of SABs, skills,
  /// aspects and template stat bonuses are worked out, as the grant walk's.
  double? Function(String) _operand() {
    final fctx = _buildFormulaCtx();
    return (o) => FormulaEvaluator.tryEvaluate(o, fctx);
  }

  /// Bumped by each bonus pass, so [_grantPrereqCtx] is made again.
  int _passGen = 0;

  /// FP-65 D2: the full PRE context with [granted] as the granted abilities.
  PrereqContext _fullCtxWith(DataSet ds, List<Ability> granted) {
    final byCat = <String, Set<String>>{};
    for (final a in granted) {
      (byCat[a.getCategory()] ??= <String>{}).add(a.getKeyName());
    }
    return _grantCtxWith(ds, byCat,
        variables: _variablesUpper(), knownSpellNamesLower: _knownSpellNamesLower, full: true,
        grantedAbilities: granted);
  }

  PrereqContext _grantCtxWith(DataSet dataset, Map<String, Set<String>> granted,
      {Map<String, double> variables = const {}, Set<String>? knownSpellNamesLower,
      Map<String, int> statScores = const {}, bool full = false,
      Iterable<Ability>? grantedAbilities}) {
    // FP-65 D2: [full] gives the stat totals, deity, domains, templates and
    // languages as well, for every PRE kind; review F1: and the vision (from
    // [grantedAbilities], else the last pass's list), the class skills and
    // the race's and templates' types (PRETYPE, PRERACETYPE).
    if (full && statScores.isEmpty) {
      statScores = {for (final st in dataset.stats) st.getAbb().toUpperCase(): getEffectiveScore(st)};
    }
    String bareKey(Object k) {
      final t = k.toString();
      return (t.contains('|') ? t.substring(0, t.indexOf('|')) : t).trim();
    }
    final selected = _data['selectedAbilities'] as Map? ?? {};
    final abilities = <String, List<String>>{
      for (final e in selected.entries)
        e.key.toString(): [...((e.value as List?)?.cast<String>() ?? const <String>[])]
    };
    for (final e in granted.entries) {
      final list = abilities[e.key] ??= <String>[];
      for (final k in e.value) {
        if (!list.any((s) => s == k || s.startsWith('$k|'))) list.add(k);
      }
    }
    List<EquippedWeapon> Function(String location)? equipped;
    return _SimplePrereqCtxFacade(
      profs: _profGrantsForPre, // FP-158
      equipmentByKey: _equipmentForPre, // FP-158 review N1
      rules: checkRule, // FP-151 G3
      // FP-151 G11: the equipped items, for PREEQUIP and its kinds (built at
      // the first PRE that asks). Before, none: they all passed here.
      weaponsAt: (location) => (equipped ??= _weaponLocations())(location),
      hd: monsterLevelCount(), // FP-151 review N1
      alignmentKey: _str('alignmentKey'),
      raceKey: _str('raceKey'),
      totalLevel: (_data['classLevels'] as List?)?.length ?? 0,
      statMods: const {},
      statScores: statScores,
      selectedAbilities: abilities,
      skillRanks: {
        for (final e in ((_data['skillRanks'] as Map?) ?? {}).entries)
          e.key.toString().toLowerCase(): (e.value as num?)?.toDouble() ?? 0.0
      },
      totalRank: _prereqTotalRank, // FP-115
      // FP-115: the speeds the pass used, or after a pass that changed them
      // the new ones ([_movesForGrants]); none known before the first pass
      // (PREMOVE passes, as before). Not getMovementValues() here: it walks
      // the grants itself. Before, never known: PREMOVE passed in the grant
      // walk, so every Pathfinder character took Core Essentials' "Flight
      // Maneuverability" (PREMULT:1,[PREMOVE:1,Fly=1],...), Clumsy: Fly -8.
      moves: _movesForGrants ?? (_passGen == 0 ? null : _movesForPass),
      hooks: prereqHooks, // FP-140
      dataset: dataset,
      variables: variables,
      knownSpellNamesLower: knownSpellNamesLower,
      baseSizeKey: _raceBaseSize(),
      sizeKey: getRaceSize(),
      ageSetIndex: _ageSetIndex(dataset), // FP-128
      ageSetNamedOf: (n) => _bioSetOf(dataset)?.getAgeSetNamed(n) ?? -1,
      raceTypes: _raceTypes(dataset),
      deityKey: full ? getDeityKey() : '',
      domainKeys: full ? [for (final d in (_data['selectedDomains'] as List?) ?? const []) bareKey(d)] : const [],
      templateKeys: full
          ? {
              for (final k in getAppliedTemplateKeys()) bareKey(k),
              for (final t in _walkedTemplates ?? const <PCTemplate>[]) t.getKeyName(),
            }.toList()
          : const [],
      languageNames: full ? [for (final l in (_data['languageKeys'] as List?) ?? const []) bareKey(l)] : const [],
      visionTypes: full
          ? getVisionTypes(granted: grantedAbilities ?? _shownGrantedCache ?? _bonusGrantedAbilities)
          : const [],
      classSkillNames: full ? classSkillNames : const [],
      objectTypes: full ? _characterTypes(dataset) : const [],
    );
  }

  /// FP-65 D2 review F1: the types a character PRE reads. PRETYPE (Java
  /// PreTypeTester.getTypes): the race's TYPE string (its types joined by
  /// '.', "Humanoid" with no race) and each template's; PRERACETYPE: the
  /// race's `RACETYPE:x` entries.
  List<String> _characterTypes(DataSet ds) {
    String joined(Object o) {
      try {
        return [
          for (final t in (o as dynamic).getSafeListFor(ListKey.getConstant<String>('TYPE')) as List)
            if (!t.toString().toUpperCase().startsWith('RACETYPE:') &&
                !t.toString().toUpperCase().startsWith('RACESUBTYPE:'))
              t.toString(),
        ].join('.');
      } catch (_) {
        return '';
      }
    }
    final race = _raceRef.get();
    String bare(String k) => (k.contains('|') ? k.substring(0, k.indexOf('|')) : k).trim();
    final applied = {for (final k in getAppliedTemplateKeys()) bare(k).toLowerCase()};
    return [
      race == null ? 'Humanoid' : joined(race),
      for (final t in _walkedTemplates ?? [for (final t in ds.templates) if (applied.contains(t.getKeyName().toLowerCase())) t])
        joined(t),
      for (final t in _raceTypes(ds))
        if (t.toUpperCase().startsWith('RACETYPE:')) t,
    ];
  }

  /// The race's TYPE list (FP-64, for PRERACE), with each applied template's
  /// RACETYPE replacing the race's and its RACESUBTYPEs added, as Java's
  /// RaceTypeFacet and RacialSubTypesFacet.
  List<String> _raceTypes(DataSet ds) {
    final out = <String>[];
    List<String> typesOf(Object o) {
      try {
        return (o as dynamic).getSafeListFor(ListKey.getConstant<String>('TYPE')).cast<String>().toList()
            as List<String>;
      } catch (_) {
        return const [];
      }
    }
    final race = _raceRef.get();
    if (race != null) out.addAll(typesOf(race));
    String bare(String k) => (k.contains('|') ? k.substring(0, k.indexOf('|')) : k).trim().toLowerCase();
    final applied = {for (final k in getAppliedTemplateKeys()) bare(k)};
    for (final t in ds.templates) {
      if (!applied.contains(t.getKeyName().toLowerCase())) continue;
      for (final ty in typesOf(t)) {
        final up = ty.toUpperCase();
        if (up.startsWith('RACETYPE:')) {
          out.removeWhere((x) => x.toUpperCase().startsWith('RACETYPE:'));
          out.add(ty);
        } else if (up.startsWith('RACESUBTYPE:')) {
          out.add(ty);
        }
      }
    }
    return out;
  }

  /// The base size letter (FP-64; FP-90: with the templates' SIZE, as
  /// Java's racialSizeInt), 'M' if none.
  String _raceBaseSize() => _sizeBase ?? _raceSizeLetter();

  void _collectChainLanguages(
    dynamic obj, dynamic dataset,
    Set<String> autoOut, Set<String> bonusOut, Set<String> seen,
  ) {
    if (obj == null) return;
    try {
      final auto = (obj as dynamic).getSafeListFor(ListKey.getConstant<String>('AUTO_LANG')) as List?;
      if (auto != null) for (final l in auto) { if (l is String && l.isNotEmpty && !l.startsWith('%')) autoOut.add(l); }
      final bonus = (obj as dynamic).getSafeListFor(ListKey.getConstant<String>('LANG_BONUS')) as List?;
      if (bonus != null) for (final l in bonus) { if (l is String && l.isNotEmpty) bonusOut.add(l); }
    } catch (_) {}
    try {
      if (dataset is DataSet) {
        for (final ability in _grantedAbilities(obj, dataset, seen)) {
          _collectChainLanguages(ability, dataset, autoOut, bonusOut, seen);
        }
      }
    } catch (_) {}
  }

  static CharacterFacadeImpl fromJson(Map<String, dynamic> json) =>
      CharacterFacadeImpl(json);

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

// ---------------------------------------------------------------------------
// Minimal PrereqContext used inside rebuildBonuses for class bonus evaluation
// ---------------------------------------------------------------------------

class _SimplePrereqCtxFacade implements PrereqContext, ProfGrantsContext {
  /// FP-158: the character's armour or shield proficiency grants (null:
  /// not known here, PREPROFWITHARMOR passes, as before).
  final Set<String>? Function(bool shield)? profs;

  @override
  Set<String>? profGrants({required bool shield}) => profs?.call(shield);

  final ({String prof, Set<String> types})? Function(String key, bool shield)? equipmentByKey;

  @override
  ({String prof, Set<String> types})? equipmentForPre(String key, {required bool shield}) =>
      equipmentByKey?.call(key, shield);

  /// FP-115: the character's speeds, for PREMOVE (null: not known here,
  /// and PREMOVE passes, as before).
  final Map<String, int>? moves;

  @override
  int? moveOf(String kind) {
    final m = moves;
    if (m == null) return null;
    final k = kind.toUpperCase();
    for (final e in m.entries) {
      if (e.key.toUpperCase() == k) return e.value;
    }
    return 0;
  }

  /// FP-87: the equipped weapons by location; null where not known.
  final List<EquippedWeapon> Function(String location)? _weaponsAt;
  @override
  List<EquippedWeapon>? weaponsAt(String location) => _weaponsAt?.call(location);

  @override final String alignmentKey;
  @override final String raceKey;
  @override final int totalLevel;
  // FP-65 D2 review F1: given by the full context (PRETYPE, PRERACETYPE,
  // PRECSKILL); empty before, so those kinds always failed once judged.
  @override final List<String> objectTypes;
  @override final List<String> classSkillNames;
  final Map<String, int> _statMods;
  final Map<String, int> _statScores;
  final Map<String, List<String>> _selectedAbilities;
  final Map<String, double> _skillRanks;
  @override final Set<String> knownSpellNamesLower;
  final Map<String, String> _spellSchools;      // lower name → school
  final Map<String, String> _spellSubSchools;   // lower name → subschool
  final Map<String, String> _spellDescriptors;  // lower name → descriptor
  /// For PREABILITY's TYPE.x (FP-21); null where no data set is at hand.
  final DataSet? dataset;

  @override
  List<String> abilityTypes(String key, [String? category]) =>
      dataset?.abilityTypes(key, category) ?? const [];

  Ability? _abilityFor(String key, String? category) {
    final ds = dataset;
    if (ds == null) return null;
    if (category != null) return ds.findAbility(category, key);
    final lower = key.toLowerCase();
    return ds.getAllAbilities().where((x) => x.getKeyName().toLowerCase() == lower).firstOrNull;
  }

  /// FP-184: MULT, SELECT and the CHOOSE kind from the data set.
  @override
  ({bool mult, int select, ChooseType? choose})? abilityChoiceInfo(String key, [String? category]) {
    final a = _abilityFor(key, category);
    if (a == null) return null;
    final mult = a.getSafeObject(CDOMObjectKey.getConstant<bool>('MULT_OK')) ?? false;
    final sel = a.getFormula(FormulaKey.select)?.toString().trim();
    final choose = a.getSafeObject(CDOMObjectKey.getConstant<ParsedChoose>('PARSED_CHOOSE'));
    return (mult: mult, select: int.tryParse(sel ?? '') ?? 1, choose: choose?.type);
  }

  /// FP-184: SERVESAS:ABILITY=cat|key|... of every ability held, any
  /// category (Java buildAbilityList 450-457).
  @override
  List<String> servesAsAbilityKeys() {
    final out = <String>[];
    for (final e in _selectedAbilities.entries) {
      for (final stored in e.value) {
        final key = stored.contains('|') ? stored.substring(0, stored.indexOf('|')) : stored;
        final a = _abilityFor(key, e.key);
        if (a == null) continue;
        for (final v in a.getSafeListFor<String>(ListKey.getConstant<String>('SERVES_AS'))) {
          final parts = v.split('|');
          if (parts.isEmpty || !parts.first.toUpperCase().startsWith('ABILITY=')) continue;
          for (final k in parts.skip(1)) {
            if (k.isNotEmpty && !k.toUpperCase().startsWith('TYPE')) out.add(k);
          }
        }
      }
    }
    return out;
  }

  /// FP-184: Java subKeySkill (a skill's TYPE) and subKeyWeaponProf (the
  /// proficiency's TYPE, else the item of that key); other kinds 0.
  @override
  bool? choiceIsType(ChooseType? kind, String choice, String type) {
    final ds = dataset;
    if (ds == null) return null;
    switch (kind) {
      case ChooseType.skill:
        final sk = ds.findSkill(choice);
        return sk != null && sk.isType(type);
      case ChooseType.weaponProficiency:
        return weaponProfIsType(choice, type);
      default:
        return false;
    }
  }

  @override
  int countAbilitiesWithFact(String field, String value) {
    final ds = dataset;
    if (ds == null) return 0;
    // FP-64: counted once per context (a walk asks for every racial trait).
    final counts = _factCounts ??= () {
      final m = <String, int>{};
      for (final e in _selectedAbilities.entries) {
        for (final stored in e.value) {
          final key = stored.contains('|') ? stored.substring(0, stored.indexOf('|')) : stored;
          final a = ds.findAbility(e.key, key);
          if (a == null) continue;
          final facts = a.getSafeListFor<String>(ListKey.getConstant<String>('FACT_PAIRS'));
          for (final f in {for (final f in facts) f.toLowerCase()}) {
            m[f] = (m[f] ?? 0) + 1;
          }
        }
      }
      return m;
    }();
    return counts['${field.toUpperCase()}|${value.toLowerCase()}'.toLowerCase()] ?? 0;
  }

  Map<String, int>? _factCounts;

  /// FP-151 G3: the game mode's rule check for PRERULE.
  final bool Function(String key)? rules;

  @override
  bool ruleCheck(String key) => rules?.call(key) ?? Globals.checkRule(key);

  /// FP-151 review N1: the monster class levels, for PREPCLEVEL.
  final int hd;

  @override
  int get monsterLevels => hd;

  _SimplePrereqCtxFacade({
    this.rules,
    this.hd = 0,
    required this.alignmentKey,
    required this.raceKey,
    required this.totalLevel,
    required Map<String, int> statMods,
    required Map<String, int> statScores,
    required Map<String, List<String>> selectedAbilities,
    required Map<String, double> skillRanks,
    this.totalRank,
    this.moves,
    this.hooks,
    Set<String>? knownSpellNamesLower,
    Map<String, String>? spellSchools,
    Map<String, String>? spellSubSchools,
    Map<String, String>? spellDescriptors,
    this.dataset,
    this.variables = const {},
    this.baseSizeKey = 'M',
    this.ageSetIndex = 0,
    this.ageSetNamedOf,
    this.sizeKey = 'M',
    this.raceTypes = const [],
    this.deityKey = '',
    this.domainKeys = const [],
    this.templateKeys = const [],
    this.languageNames = const [],
    this.visionTypes = const [],
    this.classSkillNames = const [],
    this.objectTypes = const [],
    List<EquippedWeapon> Function(String location)? weaponsAt,
    this.profs,
    this.equipmentByKey,
  })  : _weaponsAt = weaponsAt, // ignore: prefer_initializing_formals
        _statMods = statMods,
        _statScores = statScores,
        _selectedAbilities = selectedAbilities,
        _skillRanks = skillRanks,
        knownSpellNamesLower = knownSpellNamesLower ?? const {},
        _spellSchools    = spellSchools    ?? const {},
        _spellSubSchools = spellSubSchools ?? const {},
        _spellDescriptors= spellDescriptors?? const {};

  @override
  List<String> selectedAbilityKeys([String? category]) {
    if (category == null) return _selectedAbilities.values.expand((l) => l).toList();
    return _selectedAbilities[category] ?? [];
  }

  /// The character's variables (upper-case names), for the PREVAR kinds a
  /// shown-abilities walk judges (FP-64). Empty for the grant walk.
  final Map<String, double> variables;

  @override
  double getVariable(String name) {
    final upper = name.toUpperCase();
    final v = variables[upper];
    if (v != null) return v;
    if (_statMods.containsKey(upper)) return _statMods[upper]!.toDouble();
    if (upper.endsWith('SCORE')) {
      final abb = upper.substring(0, upper.length - 5);
      if (_statScores.containsKey(abb)) return _statScores[abb]!.toDouble();
    }
    if (upper == 'TL' || upper == 'CL') return totalLevel.toDouble();
    return 0.0;
  }

  /// FP-115: the total rank, when the facade gives it.
  final double Function(String skill)? totalRank;

  @override
  double getSkillRanks(String skillName) =>
      totalRank?.call(skillName) ?? _skillRanks[skillName.toLowerCase()] ?? 0.0;

  @override
  int getStatScore(String statAbb) =>
      _statScores[statAbb.toUpperCase()] ?? 10;

  // FP-65 D2: the deity, domains, templates and languages, for PREDEITY,
  // PREDOMAIN, PRETEMPLATE and PRELANG on grants (empty before: those
  // kinds were not judged). Vision and weapon proficiencies are worked out
  // from the grants themselves, so they stay empty here.
  @override final String deityKey;
  @override final List<String> domainKeys;
  @override final List<String> languageNames;
  @override final List<String> visionTypes;
  @override final List<String> templateKeys;
  /// FP-140: weapon proficiencies (with their types) and the PREVAR
  /// export-token fallback, from the facade.
  final PrereqCharacterHooks? hooks;
  @override List<String> get weaponProficiencies => hooks?.weaponProfs() ?? const [];
  @override bool weaponProfIsType(String prof, String type) =>
      hooks?.weaponProfIsType(prof, type) ?? false;
  @override double? exportVariable(String term) => hooks?.exportVariable(term);
  @override int? baseAttackTotal() => hooks?.baseAttackTotal?.call();
  @override List<String>? deityWeapons() => hooks?.deityWeapons?.call();
  // FP-168: PREGENDER, PREHANDS, PREDEITYALIGN, PRESPELLBOOK.
  @override String? get gender => hooks?.gender?.call();
  @override int? get hands => hooks?.hands?.call();
  @override String? get deityAlignment => hooks?.deityAlignment?.call();
  @override int? spellBookClassCount(bool usesBook) => hooks?.spellBookClassCount?.call(usesBook);
  /// The current size (FP-90, as Java's SizeFacet; FP-79 took the base
  /// size, before that always 'M'), for PRESIZE.
  @override final String sizeKey;
  /// The base size: the race's (FP-64) with the templates' SIZE (FP-90),
  /// as Java's racialSizeInt, for the Size Tracker's PREBASESIZEEQ grants.
  @override final String baseSizeKey;
  @override final List<String> raceTypes;
  /// FP-128: the character's age set index (Java AgeSetFacet), and the
  /// index of an age set name (BioSet.getAgeSetNamed; -1 for none).
  @override final int ageSetIndex;
  final int Function(String name)? ageSetNamedOf;
  @override int ageSetNamed(String name) => ageSetNamedOf?.call(name) ?? -1;

  @override String spellSchoolFor(String spellName) =>
      _spellSchools[spellName.toLowerCase()] ?? '';
  @override String spellSubSchoolFor(String spellName) =>
      _spellSubSchools[spellName.toLowerCase()] ?? '';
  @override String spellDescriptorFor(String spellName) =>
      _spellDescriptors[spellName.toLowerCase()] ?? '';
  @override String get characterType => 'PC';
  @override String? getFact(String objectType, String fieldName) => null;
}

/// FP-151 review N3: the stat modifier a widget shows, from the facade (the
/// stat's STATMOD, Java StatCalcFacet); the d20 one when there is no facade.
int statModFor(Object? character, String abb, int score) =>
    character is CharacterFacadeImpl ? character.modForAbbScore(abb, score) : ((score - 10) / 2).floor();

/// FP-180: what Description needs from the facade: the PRE judge (the
/// grant context, every kind, as abilityAspectText), %NAME, the choices and
/// variable values (_saVariable, as the SAB and aspect text).
class _FacadeDescCtx implements DescriptionContext {
  _FacadeDescCtx(this._f, this._pre, this.outputName, this.choices);
  final CharacterFacadeImpl _f;
  final PrereqContext? _pre;
  @override
  final String outputName;
  @override
  final List<String> choices;

  @override
  bool passesPre(String preText) {
    // FP-180 R1 (review N3): DescLst refuses a DESC whose PRE does not
    // parse, so none reaches here; one that still fails to parse fails.
    final pre = ParsedPrereq.parse(preText);
    if (pre == null) return false;
    final ctx = _pre;
    if (ctx == null) return false;
    try {
      return CharacterFacadeImpl.judgePre(pre, ctx, _f._operand());
    } catch (_) {
      return false; // FP-143: Java PrereqHandler.passes
    }
  }

  @override
  int variableValue(String formula) => _f._saVariable(formula);
}
