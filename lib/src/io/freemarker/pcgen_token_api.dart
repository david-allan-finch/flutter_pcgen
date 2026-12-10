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

// PCGen export token resolver for the FTL template engine.
// Maps PCGen export token strings to CharacterFacadeImpl accessors.
//
// Token format examples:
//   NAME                → character name
//   STAT.0.SCORE        → first stat score (STR)
//   CLASS.0.LEVEL       → first class level count
//   COUNT[CLASSES]      → number of classes
//   WEAPON.0.TOHIT      → first weapon attack bonus string
//   SKILL.0.TOTAL       → first skill total
//   ABILITY.FEAT.0.NAME → first feat name

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_pcgen/src/app_identity.dart';
import 'package:flutter_pcgen/src/version.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/core/analysis/output_name_formatting.dart';
import 'package:flutter_pcgen/src/core/analysis/spell_like_ability.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/source_format.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/eq_mod_equipment.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/spell_prohibitor.dart';
import 'package:flutter_pcgen/src/core/pcobject.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/io/equip_sets.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/pc_template.dart';
import 'package:flutter_pcgen/src/core/skill.dart';
import 'package:flutter_pcgen/src/core/spell/spell.dart';
import 'package:flutter_pcgen/src/core/spell/prepared_spells.dart' show defaultPreparedBook;
import 'package:flutter_pcgen/src/io/entity_encoder.dart';
import 'package:flutter_pcgen/src/rules/parsed_choose.dart';
import 'package:flutter_pcgen/src/io/migration/ability_migration.dart';
import 'package:flutter_pcgen/src/io/migration/migration_utils.dart';
import 'package:flutter_pcgen/src/io/filters/export_pattern_filter.dart';
import 'package:flutter_pcgen/src/io/freemarker/ftl_context.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/rules/formula_evaluator.dart';

/// FP-163: the clock EXPORT.DATE and EXPORT.TIME read (Java's ExportToken
/// reads Clock.systemUTC()). A test, or a check that exports a character
/// twice and compares, sets it to a fixed time; nothing else reads it.
DateTime Function() exportClock = DateTime.now;

/// Java's LocalDate.toString of [t]: yyyy-MM-dd ('+' before a year above
/// 9999).
String javaLocalDateText(DateTime t) {
  final y = t.year;
  final year = y > 9999 ? '+$y' : (y < 0 ? '-${(-y).toString().padLeft(4, '0')}' : y.toString().padLeft(4, '0'));
  return '$year-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';
}

/// Java's LocalTime.toString of [t]: HH:mm, then :ss when the seconds or
/// the fraction are not 0, then the fraction in 3, 6 or 9 digits, the
/// fewest that hold it (Dart keeps microseconds, so 3 or 6).
String javaLocalTimeText(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  final sb = StringBuffer('${two(t.hour)}:${two(t.minute)}');
  final micros = t.millisecond * 1000 + t.microsecond;
  if (t.second > 0 || micros > 0) {
    sb.write(':${two(t.second)}');
    if (micros > 0) {
      sb.write(micros % 1000 == 0 ? '.${(micros ~/ 1000).toString().padLeft(3, '0')}' : '.${micros.toString().padLeft(6, '0')}');
    }
  }
  return sb.toString();
}

/// FP-212: the token-sheet engine's loop state, which Java's list tokens
/// read and set through their ExportHandler (getExistsOnly, setNoMoreItems,
/// getCheckBefore, setCanWrite). The .ftl path has none.
class TokenLoopState {
  bool existsOnly = false, noMoreItems = false, checkBefore = false;

  /// Set by a token to stop the writing (WeaponToken with checkBefore).
  bool stopWriting = false;

  /// The Java bugs the measure asks the tokens to copy (the engine's
  /// TokenSheetExport.javaBugs; FP-212).
  Set<String> javaBugs = const {};
}

class PcgenTokenContext extends FtlContext {
  final CharacterFacadeImpl _pc;

  /// The token-sheet engine's loop state (FP-212); null on the .ftl path.
  TokenLoopState? loop;

  /// Java SkillToken / WeaponToken / AbilityToken: at the list's last item,
  /// or past it, a FOR that stops at the first missing item is told there are
  /// no more ([idx] >= [length] - 1, when the loop asks for it).
  void _lastOrPast(int idx, int length) {
    final l = loop;
    if (l != null && l.existsOnly && (idx < 0 || idx >= length - 1)) l.noMoreItems = true;
  }
  final dynamic _dataset; // loaded DataSet

  // Stat key order used by the stat export tokens
  static const _statOrder = ['STR', 'DEX', 'CON', 'INT', 'WIS', 'CHA'];

  // Save names indexed
  static const _saveNames = ['Fortitude', 'Reflex', 'Will'];

  PcgenTokenContext(this._pc, this._dataset) {
    // Java's data model has gamemodename = GameMode.getName(), which the
    // GAMEMODEKEY token sets (e.g. "Pathfinder_RPG"; FreeMarkerExportHandler
    // :86). Templates test it (Standard.htm.ftl:452). Set here so every
    // export path has it (FP-9 A2).
    vars['gamemodename'] = gameModeName(_pc.getGameMode(), _dataset);
  }

  /// The loaded dataset's game mode key (DataSet.pcgGameMode: key, else
  /// name); without a dataset, the character's stored GAMEMODE, which a PCG
  /// file holds as the key already.
  static String gameModeName(String stored, dynamic dataset) {
    if (dataset is DataSet && dataset.pcgGameMode.isNotEmpty) {
      return dataset.pcgGameMode;
    }
    return stored;
  }

  /// Java EquipSetLoopDirective: the body runs once per top-level equipment
  /// set, with that set active, and the first active set is active again
  /// afterwards (FP-45).
  @override
  bool forEachEquipSet(void Function() body) {
    _pc.forEachEquipmentSet(body);
    return true;
  }

  final Set<String> _stubbed = {};

  /// A "PCGen STUB:" line, once per token context (FP-9 review P1).
  void _stubOnce(String message) {
    // ignore: avoid_print
    if (_stubbed.add(message)) print('PCGen STUB: $message');
  }

  /// The export's output filter (Java FileAccess.encodeWrite); set by
  /// CharacterExportAction from the template's name. FP-70.
  ExportPatternFilter outputFilter = ExportPatternFilter.none;

  /// Whether Java writes [token]'s value through the output filter
  /// (ExportHandler.replaceToken): not in math mode (+ - * / .INTVAL .SIGN
  /// .NOZERO .TRUNC before any ',' or '~'), and not the unencoded TEXT and
  /// PORTRAIT tokens. EqToken filters its own value, the same in effect.
  static bool isEncoded(String token) {
    var test = token;
    final comma = test.indexOf(',');
    if (comma >= 0) test = test.substring(0, comma);
    final tilde = test.indexOf('~');
    if (tilde >= 0) test = test.substring(0, tilde);
    if (RegExp(r'[-+*/]').hasMatch(test) ||
        ['.INTVAL', '.SIGN', '.NOZERO', '.TRUNC'].any(test.contains)) {
      return false;
    }
    final first = token.split('.').first.toUpperCase();
    return first != 'TEXT' && first != 'PORTRAIT';
  }

  @override
  String pcstring(String token) {
    try {
      final t = token.trim();
      final value = _resolve(t);
      return isEncoded(t) ? outputFilter.filterString(value) : value;
    } catch (e) {
      _stubOnce('pcstring($token) failed: $e');
      return '';
    }
  }

  @override
  double pcvar(String token) {
    try {
      final v = _resolve(token.trim());
      return double.tryParse(v) ?? 0.0;
    } catch (e) {
      _stubOnce('pcvar($token) failed: $e');
      return 0.0;
    }
  }

  /// Java PCBooleanFunction: "1.0", "1" and "Y" are true; a value equal to
  /// the tag is an invalid tag (an error in Java, a STUB here); anything else
  /// is Boolean.valueOf, true only for "true" in any case (FP-9 review P2).
  @override
  bool pcboolean(String token) {
    final value = pcstring(token);
    return javaPcBoolean(token, value, _stubOnce);
  }

  // ─── FP-212 part 3: what ExportHandler.evaluateExpression asks ─────────

  /// Java PlayerCharacter.hasVariable.
  bool hasVariable(String name) => _pc.hasVariable(name);

  /// A defined variable's value (Java PlayerCharacter.getVariable).
  double variable(String name) => _pc.getVariable(name);

  /// Java hasAbilityKeyed(AbilityCategory.FEAT, key): a feat of any nature
  /// with the key (CDOM keys ignore case).
  bool hasFeatKeyed(String key) {
    final k = key.toLowerCase();
    for (final r in _abRowsFor('FEAT', const {'NORMAL', 'AUTOMATIC', 'VIRTUAL'})) {
      if ((r.ability?.getKeyName() ?? r.key).toLowerCase() == k) return true;
    }
    return false;
  }

  /// Java PlayerCharacter.hasSpecialAbility: an SA of the character whose
  /// key is [key], case ignored.
  bool hasSpecialAbility(String key) => _pc.hasSpecialAbilityKeyed(key);

  /// The USE_UNTRAINED flag of the skill SKILL.[n] names, or null past the
  /// last skill (ExportHandler.evaluateExpression 496-521). Java takes the
  /// skill from SkillDisplay.getSkillListInOutputOrder, with no export
  /// filter; the port takes it from the list the row's other SKILL.%skill
  /// tokens read (the token's filtered list), so the flag is the row's own
  /// skill's. Unlike the SKILL token, it leaves the loop's "no more items"
  /// alone, as Java's evaluateExpression does.
  bool? skillUseUntrained(int n) {
    final skills = _allSkills();
    if (n < 0 || n >= skills.length) return null;
    final s = skills[n]['skill'];
    return s is Skill ? s.isUntrained() : true; // ObjectKey.USE_UNTRAINED: true by default
  }

  /// Java getEquipmentNamed(name) != null: an item of that name, case ignored.
  bool hasEquipmentNamed(String name) {
    final n = name.toLowerCase();
    return (_data('gear') as List? ?? const []).whereType<Map>().any((g) => (g['name'] as String? ?? '').toLowerCase() == n);
  }

  /// The rule of [pcboolean], for a resolved [value] of [tag].
  static bool javaPcBoolean(String tag, String value, void Function(String) stub) {
    if (value == '1.0' || value == '1' || value == 'Y') return true;
    if (tag == value) {
      stub("pcboolean: invalid export tag '$tag'");
      return false;
    }
    return value.toLowerCase() == 'true';
  }

  // ─── Main token dispatcher ─────────────────────────────────────────────────

  String _resolve(String token) {
    if (token.isEmpty) return '';

    // ((expr)+0) — PCGen numeric-coercion wrapper: evaluate inner token, add 0.
    if (token.startsWith('((') && token.endsWith('+0)')) {
      final inner = token.substring(2, token.length - 3).trim();
      final val = _resolve(inner);
      return (num.tryParse(val) ?? 0).toString();
    }
    if (token.startsWith('(') && token.endsWith(')')) {
      return _resolve(token.substring(1, token.length - 1).trim());
    }

    // FP-86: COUNT[...] terms in arithmetic, e.g. base.xml.ftl's spell loop
    // to COUNT[SPELLRACE]+COUNT[CLASSES]-1: each term is replaced by its
    // count and the rest worked out, as Java's pcvar (JEP, the terms as
    // variables). Before, only one "+n" or "-n" after the first term was
    // read, so that bound was COUNT[SPELLRACE] (0) and only the first class
    // got a spell block.
    if (token.startsWith('COUNT[')) {
      final arith = countArithmetic(token, _count);
      if (arith != null) return arith;
    }

    // COUNT[...] tokens (with optional arithmetic suffix: COUNT[STATS]-1)
    if (token.startsWith('COUNT[')) {
      final closeIdx = token.indexOf(']');
      if (closeIdx > 0) {
        final inner  = token.substring(6, closeIdx);
        final suffix = token.substring(closeIdx + 1).trim();
        int base = _count(inner);
        if (suffix.startsWith('-')) {
          base -= int.tryParse(suffix.substring(1).trim()) ?? 0;
        } else if (suffix.startsWith('+')) {
          base += int.tryParse(suffix.substring(1).trim()) ?? 0;
        }
        return base.toString();
      }
    }

    // count(...) / countdistinct(...) function-call tokens used in pcvar()
    if (token.startsWith('count(') || token.startsWith('countdistinct(')) {
      final tl = token.toLowerCase();
      // Find the closing ')' of the outermost call to extract any arithmetic suffix
      // e.g. countdistinct("ABILITIES","CATEGORY=FEAT",...)-1 → subtract 1 from result.
      int _applyCountSuffix(int base) {
        final closeIdx = token.lastIndexOf(')');
        if (closeIdx > 0 && closeIdx < token.length - 1) {
          final suffix = token.substring(closeIdx + 1).trim();
          if (suffix.startsWith('-')) base -= int.tryParse(suffix.substring(1).trim()) ?? 0;
          else if (suffix.startsWith('+')) base += int.tryParse(suffix.substring(1).trim()) ?? 0;
        }
        return base;
      }
      if (tl.contains('"skillsit"') || tl.contains("'skillsit'")) {
        // FP-107: the skills and their situations, as Java JepCountSkillSit.
        return _applyCountSuffix(_skillSitEntries().length).toString();
      }
      // Legacy shorthand: "FEATS" or "SKILLS"
      if (tl.contains('"feats"')) {
        return _applyCountSuffix(_abilitiesForCat('FEAT').length).toString();
      }
      // FP-70: Java's count of the character's abilities, by category,
      // nature, visibility, type, key, name and aspect.
      if (tl.contains('"abilities"') && _dataset is DataSet) {
        return _applyCountSuffix(_countAbilities(token)).toString();
      }
      // General abilities counting: count("ABILITIES","CATEGORY=X","TYPE=Y","ASPECT=Z",...)
      if (tl.contains('"abilities"') || tl.contains("'abilities'") ||
          tl.contains('category=')) {
        // Extract CATEGORY= filter
        final catMatch = RegExp(r'category=([^,"]+)').firstMatch(tl);
        List<({String category, String key})> abilities;
        if (catMatch != null) {
          abilities = _abilityRefsForCat(catMatch.group(1)!.trim());
        } else {
          // No category — count all
          abilities = _abilityRefsForCat(null);
        }
        // Optional TYPE= filter
        if (tl.contains('type=')) {
          final typeMatch = RegExp(r'type=([^,"]+)').firstMatch(tl);
          if (typeMatch != null) {
            final typeFilter = typeMatch.group(1)!.trim();
            abilities = abilities.where((ab) {
              final obj = _findAbilityInDataset(ab);
              if (obj == null) return false;
              try {
                final types = (obj as dynamic).getTypes() as List? ?? [];
                return types.any((t) =>
                    (t as String).toLowerCase() == typeFilter.toLowerCase());
              } catch (_) { return false; }
            }).toList();
          }
        }
        // Optional ASPECT= filter
        if (tl.contains('aspect=')) {
          final match = RegExp(r'aspect=([^,"]+)').firstMatch(tl);
          if (match != null) {
            final aspectName = match.group(1)!.trim();
            var count = 0;
            for (final ab in abilities) {
              final obj = _findAbilityInDataset(ab);
              if (obj != null && _getAspectValue(obj, aspectName).isNotEmpty) count++;
            }
            return _applyCountSuffix(count).toString();
          }
        }
        return _applyCountSuffix(abilities.length).toString();
      }
      return '0';
    }

    // VAR.name tokens — VAR.Name / VAR.Name.INTVAL / VAR.Name.INTVAL.SIGN / .NOZERO
    // Also handles VAR.HASFEAT:FeatName — feat presence check.
    if (token.startsWith('VAR.')) {
      final parts = token.split('.');
      // VAR.HASFEAT:FeatName — check if feat is selected
      if (parts[1].startsWith('HASFEAT:')) {
        final featName = parts[1].substring(8);
        final feats = _abilitiesForCat('FEAT');
        final has = feats.any((f) => _displayName(f).toLowerCase() == featName.toLowerCase());
        return has ? '1' : '0';
      }
      // VAR.charbonusto("CAT","TARGET") — bonus total from accumulator
      if (parts[1].startsWith('charbonusto(')) {
        try {
          final inner = token.substring(token.indexOf('(') + 1, token.lastIndexOf(')'));
          final args = inner.split(',').map((s) => s.trim().replaceAll('"', '')).toList();
          if (args.length >= 2) {
            final val = _pc.getBonusTo(args[0], args[1]);
            return _applyVarSuffixes(parts, 2, val.toDouble());
          }
        } catch (_) {}
        return '0';
      }
      final varName = parts[1];
      final val = _pc.getVariable(varName);
      return _applyVarSuffixes(parts, 2, val);
    }

    // HASVAR.name — true if the named variable is defined, whatever its
    // value (Java PCHasVarFunction: pc.hasVariable).
    if (token.startsWith('HASVAR.')) {
      final varName = token.substring(7);
      return _pc.hasVariable(varName) ? '1' : '0';
    }

    final parts = token.split('.');
    if (parts.isEmpty) return '';

    switch (parts[0]) {
      case 'NAME':        return _pc.getName();
      case 'PLAYERNAME':  return _pc.getPlayersName();
      // Java RaceToken: RACE, RACE.ABILITYLIST (FP-74: the race's SABs;
      // before, every RACE.x gave the race's name); other sub-tokens ''.
      case 'RACE':        return parts.length == 1 ? _raceName() : parts[1] == 'ABILITYLIST' && parts.length == 2 ? _pc.getRaceSAList() : '';
      case 'SUBRACE':     return _data('subRace') ?? '';
      case 'ALIGNMENT':   return _pc.getAlignmentKey();
      case 'DEITY':       return _pc.getDeityKey();
      case 'GENDER':      return _pc.getGender();
      case 'AGE':         return _pc.getAge().toString();
      case 'HEIGHT':      return _heightToken(token);
      case 'WEIGHT':      return _weightToken(parts);
      case 'EYES':
      case 'EYE':         return _pc.getEyeColor();
      case 'HAIR':        return _pc.getHairColor();
      case 'SKIN':        return _pc.getSkinColor();
      case 'BIO':
      case 'BIOGRAPHY':   return _pc.getBiography();
      case 'APPEARANCE':  return _pc.getAppearance();
      case 'NOTES':       return _pc.getNotes();
      case 'HP':          return _pc.getMaxHP().toString();
      case 'MAXHP':       return _pc.getMaxHP().toString();
      case 'ALTHP':       return _pc.getMaxHP().toString();
      // FP-92 (A9): the switch is on the token's first part, so EXP.NEXT
      // reached EXP and printed the current XP. As Java's ExpToken:
      // EXP.CURRENT, EXP.NEXT; EXP alone is empty.
      case 'EXP':
        if (parts.length > 1 && parts[1] == 'CURRENT') return _pc.getXP().toString();
        if (parts.length > 1 && parts[1] == 'NEXT') return _pc.getXPForNextLevel().toString();
        return '';
      case 'XP':          return _pc.getXP().toString();
      case 'XPNEXT':      return _pc.getXPForNextLevel().toString();
      case 'TOTALLEVELS': return _pc.getTotalCharacterLevel().toString();
      case 'CR':          return _pc.getTotalCharacterLevel().toString();
      case 'SIZE':        return _pc.getRaceSize();
      case 'SIZELONG':    return _sizeToLong(_pc.getRaceSize());
      case 'GAMEMODE':    return _pc.getGameMode();
      case 'FOLLOWEROF':  return '';
      case 'PORTRAIT.THUMB': return '';
      case 'FACE':        return _faceToken(token);
      case 'REACH':       return _reachToken(token);
      // FP-64: the character's senses, as Java's VISION (nothing stored a
      // 'vision' entry, so the sheet always said "Normal").
      case 'VISION':      return _vision(parts);
      case 'COLOR':       return _color(parts);
      case 'LENGTH':      return _length(parts);
      case 'MOVE':        return _move(parts);
      case 'POOL':        return _pool(parts);
      case 'MOVEMENT':    return _movementSummary();
      case 'HANDED':      return _data('handed') as String? ?? 'Right';
      case 'FAVOREDLIST':
      case 'FAVOREDCLASS': return _favoredClassList();

      case 'STAT':        return _stat(parts);
      case 'BASESAVE':
      case 'SAVE':        return _save(parts);
      case 'CHECK':
      case 'CHECKS':      return _save(parts);
      case 'ATTACK':      return _attack(parts);
      case 'SKILLSIT':    return _skillSit(parts);

      case 'AC':          return _ac(parts);
      // Java EqSetToken: the active set's name (FP-45).
      case 'EQSET' when parts.length == 2 && parts[1] == 'NAME':
        return _pc.getEquippedItems().toString();
      case 'INITIATIVEMOD':
      case 'INITIATIVE':  return _signed(_pc.getInitiative());
      // FP-65 B: as Java's InitiativeBonusToken and InitiativeMiscToken (no
      // INITIATIVEBONUS code control): the initiative less INITCOMP. Before,
      // less the DEX modifier, and INITIATIVEMISC was not known.
      case 'INITIATIVEBONUS':
      case 'INITIATIVEMISC':
        return _signed(_pc.getInitiative() - _pc.getVariable('INITCOMP').toInt());
      case 'BAB':         return _pc.getBAB();

      case 'CLASS':       return _cls(parts);
      case 'CLASSLIST':   return _pc.getClassLevelSummary();

      case 'SKILL':       return _skill(parts);

      case 'LANGUAGES':   return _languages();
      case 'WEAPONPROFS':
      case 'WEAPONPROF':  return _weaponProfs(parts);

      case 'WEAPON':      return _weapon(parts);

      case 'ABILITY':
      case 'ABILITYALL':
      case 'ABILITYAUTO':
      case 'VABILITY':
      case 'FEAT':
      case 'FEATALL':
      case 'FEATAUTO':
      case 'VFEAT':       return _dataset is DataSet ? _abilityTok(parts)
                              : parts[0].startsWith('ABILITY') ? _ability(parts)
                              : parts[0] == 'FEAT' ? _feat(parts) : '';

      case 'DOMAIN':      return _domain(parts);
      case 'TEMPLATE':    return _template(parts);
      case 'TEMPLATELIST':return _dataset is DataSet
                              ? [for (final t in _templateRows()) _templateOutputName(t)].join(', ')
                              : _pc.getAppliedTemplateKeys().join(', ');

      case 'SPELLLISTCLASS':    return _spellClass(parts);
      case 'SPELLLISTCLASSTYPE':return _spellClassType(parts);
      case 'SPELLLISTKNOWN':    return _spellListKnown(parts);
      case 'SPELLLISTCAST':     return _spellListCast(parts);
      case 'SPELLLISTMEMORIZE': return _spellListMemorize(parts);
      case 'SPELLLISTTYPE':     return _spellClassType(parts);
      // FP-84: the game mode's CSKILLMAX / CCSKILLMAX, as Java: an int, and
      // the cross-class one as a decimal ("8.5", "4.0").
      case 'MAXSKILLLEVEL':     return _pc.getMaxClassSkillRank().toInt().toString();
      case 'SKILLPOINTS':       return _skillPoints(parts);
      case 'MAXCCSKILLLEVEL':   return _pc.getMaxCrossClassSkillRank().toDouble().toString();
      case 'MAXSPELLLEVEL':     return _maxSpellLevel(parts);
      case 'SPELLMEM':          return _spell(parts);
      case 'SPELL':             return _spell(parts);
      case 'SPELLBOOKNAME':     return _spellBookName(parts);
      case 'SPELLLISTDC':
        if (parts.length >= 2) {
          final idx = int.tryParse(parts[1]) ?? 0;
          final sc = _spellClsByIdx(idx);
          final baseLevel = parts.length >= 3 ? (int.tryParse(parts[2]) ?? 0) : 0;
          return sc != null ? _pc.getSpellSaveDC(baseLevel, sc.key).toString() : '10';
        }
        return '10';

      case 'WEAPONH':     return _weaponH(parts);

      case 'EQ':
      case 'EQUIP':       return _equipItem(parts);
      case 'ARMOR':       return _armorEquipped(parts);

      case 'FUNDS':       return _pc.getFunds().toStringAsFixed(2);
      case 'GOLD':        return parts.length == 1 ? _pc.getFunds().toStringAsFixed(2) : _goldToken(parts);
      case 'TOTALVALUE':  return _pc.getFunds().toStringAsFixed(2);
      case 'TOTAL': {
        // TOTAL.WEIGHT — sum of gear weight × qty
        // TOTAL.VALUE  — sum of gear cost × qty
        final sub = parts.length > 1 ? parts[1].toUpperCase() : '';
        final gear = (_data('gear') as List? ?? []).whereType<Map>();
        if (sub == 'WEIGHT') {
          // The active equipment set's weight (FP-45 review W1), as Java's
          // TotalToken.getWeightToken: "98 lbs." (FP-105; before "98.0").
          return _pc.weightText(_pc.getCarriedWeight(), unit: true);
        }
        // FP-105, as Java's TotalToken: the max load, and the load carried.
        if (sub == 'CAPACITY') return _pc.weightText(_pc.getMaxLoad());
        if (sub == 'LOAD') {
          final l = _pc.getLoadType();
          return l[0] + l.substring(1).toLowerCase();
        }
        if (sub == 'VALUE') {
          double total = 0;
          for (final g in gear) {
            final c = (g['cost'] as num?)?.toDouble() ?? 0;
            final q = (g['qty'] as num?)?.toDouble() ?? 1;
            total += c * q;
          }
          return total.toStringAsFixed(2);
        }
        return '';
      }

      case 'SR':           return _pc.getSR().toString();
      case 'DR':           return _data('dr') ?? '';
      case 'SPELLFAILURE': return _pc.getSpellFailureTotal().toString();
      case 'MAXDEX':
        // FP-87: Java's MaxDexToken, processOldMaxDex: the equipment's lowest
        // MAXDEX with its EQMARMOR bonuses and MISC|MAXDEX; none (100) is ''.
        final cap = _pc.equipmentMaxDex();
        return cap >= 100 ? '' : _signed(cap);
      case 'ACCHECK':      return _pc.processOldAcCheck().toString(); // FP-105
      case 'ARMORCHECK':   return _pc.getArmorCheckPenalty().toString();

      case 'TEXT':
        // TEXT.LENGTH.token — returns the character length of pcstring(token).
        // Used in spell template to check if a SOURCELINK is present.
        if (parts.length >= 3 && parts[1].toUpperCase() == 'LENGTH') {
          final inner = parts.sublist(2).join('.');
          return _resolve(inner).length.toString();
        }
        return '';

      case 'EXPORT':      return _export(parts);
      case 'PAPERINFO':   return _paperinfo(parts);
      case 'UNITSET':     return _unitset(parts);
      case 'INVALIDTEXT': return '';
      case 'DIR':         return '';

      // ── Biographical fields ──────────────────────────────────────────────
      case 'DESC':            return _pc.getBiography();
      case 'PORTRAIT':        return '';
      case 'REGION':          return _data('region') as String? ?? '';
      case 'LOCATION':        return _data('location') as String? ?? '';
      case 'RESIDENCE':       return _data('residence') as String? ?? '';
      case 'INTERESTS':       return _data('interests') as String? ?? '';
      case 'PHOBIAS':         return _data('phobias') as String? ?? '';
      case 'CATCHPHRASE':     return _data('catchPhrase') as String? ?? '';
      case 'SPEECHTENDENCY':  return _data('speechTendency') as String? ?? '';
      case 'PERSONALITY1':    return _pc.getPersonalityTrait(1);
      case 'PERSONALITY2':    return _pc.getPersonalityTrait(2);


      // ── Notes ────────────────────────────────────────────────────────────
      case 'NOTE':      return _note(parts);

      // ── Temp bonuses ─────────────────────────────────────────────────────
      case 'TEMPBONUS': return _tempBonus(parts);

      // ── Special abilities ────────────────────────────────────────────────
      case 'SPECIALABILITY': return _specialAbility(parts);
      case 'SPECIALLIST':    return _specialList(token);
      case final p when p == 'PROHIBITEDLIST' || p.startsWith('PROHIBITEDLIST,'):
        return _prohibitedList(token);

      // ── Ability lists (comma-separated) ──────────────────────────────────
      case 'ABILITYLIST': return _abilityList(parts);

      // ── Followers / companions ───────────────────────────────────────────
      case 'FOLLOWERTYPE': return _followerType(parts);

      // ── Equipment by type ────────────────────────────────────────────────
      case 'EQTYPE': return _eqType(parts);

      // ── Miscellaneous wealth sections ────────────────────────────────────
      case 'MISC': {
        // MISC.FUNDS — display funds as a formatted string
        // MISC.MAGIC / MISC.COMPANIONS — magic item value / companion value
        final sub = parts.length > 1 ? parts[1].toUpperCase() : '';
        if (sub == 'FUNDS' || sub == 'MAGIC' || sub == 'COMPANIONS' || sub == 'TOTAL') {
          return _pc.getFunds().toStringAsFixed(2);
        }
        // Other MISC subtokens (CASH, GEAR value etc.) — stub with context
        return _stub('MISC subtoken: $token');
      }

      default: {
        // Try as a bare game/character variable (e.g. UseAlternateDamage,
        // UseCombatManueverBonus) before logging as a true stub.
        final cVars = _data('charVariables') as Map? ?? {};
        final varKey = parts[0]; // single-word token matches variable name
        if (cVars.containsKey(varKey)) {
          return (cVars[varKey] as double? ?? 0.0).toInt().toString();
        }
        // Game-mode boolean flags defined in miscinfo.lst — silently return '0'
        // (false) if not defined. These control which optional rules are active.
        if (varKey.startsWith('Use') || varKey.startsWith('use')) return '0';
        return _stub('top-level: $token');
      }
    }
  }

  // ─── Stat tokens: STAT.N.SCORE / .MOD / .NAME / .BASEMOD / .MISC ──────────

  String _stat(List<String> parts) {
    // STAT.N with no subtoken → return the score (same as STAT.N.SCORE)
    if (parts.length == 2) return _stat([parts[0], parts[1], 'SCORE']);
    if (parts.length < 3) return '';
    final idx = int.tryParse(parts[1]);
    // FP-151 review F1: STAT.n is the game mode's n-th stat (Java StatToken
    // indexes the character's stat list), not a fixed d20 order; without a
    // data set, the d20 order as before.
    final stats = _dataset?.stats as List?;
    if (idx == null || idx < 0 || idx >= (stats?.length ?? _statOrder.length)) return '';
    final abb = stats != null ? (stats[idx] as dynamic).getKeyName() as String : _statOrder[idx];
    final dataset = _dataset;
    // FP-75: a non-ability stat (DEFINESTAT:NONSTAT) prints "*" as its
    // score and base and "+0" as its modifiers (Java StatToken).
    if (dataset != null) {
      try {
        final stat = (dataset.stats as List).firstWhere((s) => s.getKeyName() == abb);
        final non = _pc.isNonAbilityStat(stat);
        final sub = parts[2].toUpperCase();
        if (sub == 'ISNONABILITY') return non ? 'Y' : 'N';
        if (non) {
          if (sub == 'MOD' || sub == 'BASEMOD' || sub.startsWith('MOD.')) return '+0';
          if (const {'SCORE', 'TOTAL', 'NOTEMP', 'NOEQUIP', 'NOTEMP.NOEQUIP', 'BASE'}.contains(sub)) return '*';
        }
      } catch (_) {}
    }
    switch (parts[2]) {
      case 'NAME':    return abb;
      case 'ABB':     return abb;
      // Base score — no temporary or equipment bonuses.
      // When parts[3]+ exist they are NOTEMP/NOEQUIP qualifiers on the MOD
      // sub-token (handled below); here parts[2] IS NOTEMP/NOEQUIP itself.
      case 'NOTEMP':
      case 'NOEQUIP':
        // FP-64: as Java, the racial change is in it. FP-75: Java's
        // getPartialStatFor: NOTEMP leaves out the temporary bonuses,
        // NOEQUIP the equipment's; STAT.x.NOTEMP.NOEQUIP both.
        if (dataset != null) {
          try {
            final stat = (dataset.stats as List).firstWhere((s) => s.getKeyName() == abb);
            final q = parts.sublist(2).map((e) => e.toUpperCase()).toSet();
            return _pc
                .getPartialScore(stat, useTemp: !q.contains('NOTEMP'), useEquip: !q.contains('NOEQUIP'))
                .toString();
          } catch (_) {}
        }
        return (_data('statScores')?[abb] as num?)?.toString() ?? '10';
      // Effective (total) score — includes racial / item / spell bonuses.
      case 'NOTEMP.NOEQUIP': // only matches when token is NOT split by '.'
      case 'SCORE':
      case 'TOTAL':
        if (dataset != null) {
          try {
            final stat = (dataset.stats as List).firstWhere((s) => s.getKeyName() == abb);
            return _pc.getEffectiveScore(stat).toString();
          } catch (_) {}
        }
        return (_data('statScores')?[abb] as num?)?.toString() ?? '10';
      case 'BASEMOD':
        // FP-75: Java StatToken.getBaseModToken: the modifier of the stored
        // base score (it was the total's modifier).
        if (dataset != null) {
          try {
            final stat = (dataset.stats as List).firstWhere((s) => s.getKeyName() == abb);
            return _signed(_pc.modForScore(stat, _pc.getBaseStatFor(stat))); // FP-151 review F1
          } catch (_) {}
        }
        return '+0';
      case 'MOD': {
        // STAT.N.MOD.NOTEMP or STAT.N.MOD.NOTEMP.NOEQUIP → base modifier only.
        final isBaseOnly = parts.length > 3 &&
            (parts[3].toUpperCase() == 'NOTEMP' || parts[3].toUpperCase() == 'NOEQUIP');
        if (dataset != null) {
          try {
            final stat = (dataset.stats as List).firstWhere((s) => s.getKeyName() == abb);
            if (isBaseOnly) {
              // FP-75: as the score columns (Java getPartialStatFor).
              final q = parts.sublist(3).map((e) => e.toUpperCase()).toSet();
              final partial = _pc.getPartialScore(stat,
                  useTemp: !q.contains('NOTEMP'), useEquip: !q.contains('NOEQUIP'));
              return _signed(_pc.modForScore(stat, partial)); // FP-151 review F1
            }
            return _signed(_pc.getModTotal(stat));
          } catch (_) {}
        }
        final score = (_data('statScores')?[abb] as num?)?.toInt() ?? 10;
        return _signed(_pc.modForAbbScore(abb, score)); // FP-151 review F1
      }
      case 'BASE':
        if (dataset != null) {
          try {
            final stat = (dataset.stats as List).firstWhere((s) => s.getKeyName() == abb);
            return _pc.getBaseStatFor(stat).toString();
          } catch (_) {}
        }
        return '10';
      case 'RACIALMOD':
        if (dataset != null) {
          try {
            final stat = (dataset.stats as List).firstWhere((s) => s.getKeyName() == abb);
            return _pc.getRacialBonus(stat).toString();
          } catch (_) {}
        }
        return '0';
      case 'LEVELBUMP':
        if (dataset != null) {
          try {
            final stat = (dataset.stats as List).firstWhere((s) => s.getKeyName() == abb);
            return _pc.getLevelStatGains(stat).toString();
          } catch (_) {}
        }
        return '0';
      case 'MISC':
        return _pc.getStatMiscBonus(abb).toString();
      case 'LONGNAME':
        // Full stat name e.g. "Strength"
        const longNames = {
          'STR': 'Strength', 'DEX': 'Dexterity', 'CON': 'Constitution',
          'INT': 'Intelligence', 'WIS': 'Wisdom', 'CHA': 'Charisma',
        };
        return longNames[abb] ?? abb;
      case 'MOD.NOTEMP.NOEQUIP':
      case 'MOD.NOTEMP':
        // the mod without temporary bonuses (FP-64: racial change included)
        if (dataset != null) {
          try {
            final stat = (dataset.stats as List).firstWhere((s) => s.getKeyName() == abb);
            final noTemp = _pc.getScoreNoTemp(stat);
            return _signed(_pc.modForScore(stat, noTemp)); // FP-151 review F1
          } catch (_) {}
        }
        return '+0';
      case 'BASE': {
        // STAT.N.BASE — base score without item/temp bonuses
        if (dataset != null) {
          try {
            final stat = (dataset.stats as List).firstWhere((s) => s.getKeyName() == abb);
            return _pc.getBaseStatFor(stat).toString();
          } catch (_) {}
        }
        // Approximate base = total score minus item/temp bonuses
        final scores = _data('statScores') as Map? ?? {};
        return ((scores[abb] as num?)?.toInt() ?? 10).toString();
      }
      case 'PENALTY': return '0'; // stat damage penalty not tracked
    }
    // Multi-part: STAT.N.MOD.NOTEMP etc — try first sub-token
    if (parts.length > 3) return _stat(parts.sublist(0, 3));
    return _stub('STAT field: ${parts.join(".")}');
  }

  // ─── Save tokens: SAVE.N.TOTAL / .BASE / .STAT ────────────────────────────

  String _save(List<String> parts) {
    if (parts.length < 3) return '';
    final idx = int.tryParse(parts[1]);
    if (idx == null || idx >= _saveNames.length) return '';
    final saveName  = _saveNames[idx]; // Fortitude / Reflex / Will
    final total     = idx == 0 ? _pc.getFortSave()
                    : idx == 1 ? _pc.getRefSave()
                    :            _pc.getWillSave();
    // FP-87: Java's CheckToken: the parts after the index are
    // calculateSaveBonus's, added (TOTAL, BASE, MISC, MAGIC, STATMOD, FEATS,
    // RACE, EPIC) or taken off (NOMAGIC, NOSTAT, NORACE, NOFEATS, NOEPIC),
    // signed unless .NOSIGN. Before, BASE was the total less the stat (no
    // sign), MISC the rest less a Resistance-typed "magic" (so the negative
    // of it), FEATS and RACE empty and EPIC "0".
    final mods = parts.sublist(2).where((p) => p.toUpperCase() != 'NOSIGN').toList();
    final noSign = parts.length != mods.length + 2;
    if (mods.length == 1 && mods.first.toUpperCase() == 'NAME') return saveName;
    var v = 0;
    for (final m in mods.isEmpty ? const ['TOTAL'] : mods) {
      final u = m.toUpperCase();
      if (u == 'TOTAL') {
        v += total;
      } else if (u.startsWith('NO')) {
        v -= _pc.savePart(saveName, u == 'NOSTATMOD' ? 'STATMOD' : u.substring(2)) ?? 0;
      } else {
        v += _pc.savePart(saveName, u) ?? 0;
      }
    }
    return noSign ? v.toString() : _signed(v);
  }

  // ─── AC tokens: AC.TOTAL / .FLAT / .TOUCH / .ARMOR / .SHIELD / .DEX ──────

  String _ac(List<String> parts) {
    if (parts.length == 1) return _pc.getAC().toString();
    // FP-87: as Java's ACToken, AC.<name> is the game mode's ACTYPE line of
    // that name (calcACOfType); the port's own sums only without one.
    final byLine = _pc.acOfTypeNamed(parts[1]);
    if (byLine != null) return byLine.toString();
    switch (parts[1].toUpperCase()) {
      case 'TOTAL':        return _pc.getAC().toString();
      case 'FLATFOOTED':   return _pc.getFlatFootedAC().toString();
      case 'TOUCH':        return _pc.getTouchAC().toString();
      case 'BASE':         return '10';
      case 'ARMOR':        return _pc.getArmorBonus().toString();
      case 'ARMORENHANCEMENT':
      case 'ENHANCEMENT':  return _pc.getArmorEnhancementBonus().toString();
      case 'SHIELD':       return _pc.getShieldBonus().toString();
      case 'SHIELDENHANCEMENT': return _pc.getShieldEnhancementBonus().toString();
      case 'ABILITY':
      case 'DEX':          return _signed(_pc.getACOfType('Ability')); // FP-65 D1: capped, as Java
      case 'DEFLECTION':   return _pc.getDeflectionBonus().toString();
      case 'DODGE':        return _pc.getDodgeBonus().toString();
      case 'NATURALARMOR':
      case 'NATURAL':      return _pc.getNaturalArmorBonus().toString();
      case 'SIZE':         return _pc.getSizeACModifier().toString();
      case 'MISC':
        // MISC = total AC − sum of all known components
        // FP-65 D1: 10 and DEX are the Base and Ability AC bonuses.
        final computed = _pc.getACOfType('Base') + _pc.getACOfType('Ability') +
            _pc.getArmorBonus() + _pc.getShieldBonus() +
            _pc.getNaturalArmorBonus() + _pc.getDeflectionBonus() +
            _pc.getDodgeBonus() + _pc.getSizeACModifier();
        return (_pc.getAC() - computed).toString();
    }
    return _pc.getAC().toString();
  }

  // ─── Class tokens: CLASS.N.NAME / .LEVEL / .ABB ───────────────────────────

  String _cls(List<String> parts) {
    final classLevels = _data('classLevels') as List? ?? [];
    if (parts.length < 2) return '';
    final idx = int.tryParse(parts[1]);
    if (idx == null) return '';

    // Build class summary: unique classes in order
    final seen = <String>[];
    final counts = <String, int>{};
    for (final l in classLevels) {
      if (l is Map) {
        final k = l['classKey'] as String? ?? '';
        if (!seen.contains(k)) seen.add(k);
        counts[k] = (counts[k] ?? 0) + 1;
      }
    }
    if (idx >= seen.length) return '';
    final key = seen[idx];

    final clsObj = _classObj(key);
    final clsLvl = counts[key] ?? 0;

    // Java ClassToken.getClassToken (CLASS.n, and any sub-token it does not
    // know): the subclass's name when one is taken, else the class's output
    // name. FP-74: CLASS.n was '' and CLASS.n.NAME the key.
    String className() {
      if (clsObj is! PCClass) return key;
      final sub = _pc.getSubClassOf(clsObj);
      return sub != null ? sub.getDisplayName() : _templateOutputName(clsObj);
    }
    if (parts.length == 2) return className();

    switch (parts[2]) {
      case 'NAME':      return className();
      case 'ABB':       return key.length > 3 ? key.substring(0, 3) : key;
      case 'LEVEL':     return clsLvl.toString();
      case 'TYPE':      return _classType(key);
      // Java ClassToken SALIST (FP-74).
      case 'SALIST':    return _pc.getClassSAList(key).join(', ');
      case 'BAB':       return _pc.getBABAsInt().toString();
      case 'SPELLSTAT': {
        try { return (clsObj as dynamic).getSpellStat() as String? ?? ''; } catch (_) {}
        return '';
      }
      case 'SPELLTYPE': {
        try { return (clsObj as dynamic).getSpellType() as String? ?? ''; } catch (_) {}
        return '';
      }
      case 'MEMORIZE': {
        try {
          final mem = (clsObj as dynamic).getSafeObject('MEMORIZE') as bool? ?? false;
          return mem ? 'Y' : 'N';
        } catch (_) {}
        return 'N';
      }
      case 'CAST': {
        // CLASS.N.CAST.M — spells per day at spell level M for this class
        if (parts.length > 3 && clsObj != null) {
          final slotIdx = int.tryParse(parts[3]) ?? 0;
          try {
            final slots = (clsObj as dynamic).getCastSlotsAt(clsLvl) as List?;
            if (slots != null && slotIdx < slots.length) return slots[slotIdx].toString();
          } catch (_) {}
        }
        return '0';
      }
      case 'KNOWN': {
        // CLASS.N.KNOWN.M — spells known at spell level M for this class
        if (parts.length > 3 && clsObj != null) {
          final slotIdx = int.tryParse(parts[3]) ?? 0;
          try {
            final known = (clsObj as dynamic).getKnownSlotsAt(clsLvl) as List?;
            if (known != null && slotIdx < known.length) return known[slotIdx].toString();
          } catch (_) {}
        }
        return '0';
      }
    }
    return _stub('CLASS field: ${parts.join(".")}');
  }

  dynamic _classObj(String key) {
    try {
      final dataset = _dataset;
      if (dataset == null) return null;
      return (dataset.classes as List).firstWhere((c) => (c.getKeyName() as String).toLowerCase() == key.toLowerCase());
    } catch (_) { return null; }
  }

  String _classType(String key) {
    try {
      final dataset = _dataset;
      if (dataset == null) return '';
      final cls = (dataset.classes as List).firstWhere((c) => (c.getKeyName() as String).toLowerCase() == key.toLowerCase());
      return cls.get(null)?.toString() ?? '';
    } catch (_) { return ''; }
  }

  // ─── Skill tokens: SKILL.N.TOTAL / .RANK / .NAME / .MOD ──────────────────

  String _skill(List<String> parts) {
    if (parts.length < 2) return '';
    final idx = int.tryParse(parts[1]);
    if (idx == null) return '';
    final skills = _allSkills();
    _lastOrPast(idx, skills.length); // SkillToken.java:138
    if (idx >= skills.length) return '';
    final sk = skills[idx];
    final skName = sk['name'] as String? ?? '';
    final skKey  = sk['key'] as String? ?? skName;
    // Java SkillToken: no property is property 0, NAME (FP-56; base-xml.ftl
    // writes <name> with SKILL.n alone). NAME is the skill's output name
    // (QualifiedName.qualifiedName); before, SKILL.n alone gave ''.
    final property = parts.length > 2 ? parts[2] : 'NAME';
    switch (property) {
      case 'NAME':
        // Java QualifiedName.qualifiedName: "Name(a, b)" with the skill's
        // choices sorted, when it has any.
        return _qualifiedSkillName(sk);
      // FP-84: as Java SkillToken (the same parts as SKILLSIT): TOTAL is
      // ranks plus SkillModifier.modifier; before, it was the bonus alone.
      // FP-107: the total rank (SKILLRANK bonuses, capped), RANK as a float.
      case 'TOTAL':
        final s = sk['skill'];
        final r = s is Skill ? _pc.getSkillTotalRank(s).toInt() : _pc.getSkillRanks(sk);
        return (r + _skillModifier(sk, skName, skKey)).toString();
      case 'RANK':
        final s = sk['skill'];
        return s is Skill ? _pc.getSkillTotalRank(s).toString() : _pc.getSkillRanks(sk).toString();
      case 'MOD':        return _skillModifier(sk, skName, skKey).toString();
      case 'MISC':       return (_skillModifier(sk, skName, skKey) -
                             _pc.getStatModByAbb(_skillAbility(sk))).toString();
      // SkillToken 393: the skill's USE_UNTRAINED as "Y" or "NO" (FP-212
      // part 3 R1 F2; before, "1" for every skill).
      case 'UNTRAINED':
        final s = sk['skill'];
        return s is Skill && !s.isUntrained() ? 'NO' : 'Y';
      case 'EXCLUSIVE':  return '0'; // exclusive skills not tracked
      case 'CLASSSK':    return _pc.isClassSkill(skName) ? '1' : '0';
      case 'ABILITY':    return _skillAbility(sk);
      case 'ABMOD':      return _pc.getStatModByAbb(_skillAbility(sk)).toString(); // FP-84
      case 'ACHECK': {
        return _pc.getSkillArmorCheck(sk['skill']).toString(); // FP-84
      }
    }
    return _stub('SKILL field: ${parts.join(".")}');
  }

  List<Map<String, dynamic>>? _skillCache;

  // ─── The character's skills for output (FP-56) ──────────────────────────
  // As Java (pcgen-java 798dca368e). The skill set is
  // CharacterDisplay.getPartialSkillList(VISIBLE_EXPORT) over SkillFacet:
  // the skills with ranks, and, once the character has a class, the
  // USEUNTRAINED ones (MasterUsableSkillFacet: not EXCLUSIVE; an exclusive
  // one only as a class skill, UsableSkillsFacet), visible on export. Each
  // is then kept when PlayerCharacter.includeSkill passes for the
  // character's SKILLFILTER and the skill qualifies. COUNT[SKILLS]
  // (PCCountSkillsTermEvaluator) counts that list; SKILL.n (SkillToken)
  // lists it in output order (the SKILL lines' OUTPUTORDER, unset or 0
  // last, then by name ignoring case) without the skills set to -1. Before
  // FP-56 COUNT[SKILLS] counted every skill in the data set, so the sheet
  // wrote empty skill rows.

  double _skillRankOf(Skill s, Map ranks) =>
      (ranks[s.getKeyName()] as num?)?.toDouble() ?? 0;

  static bool _visibleOnExport(Skill s) {
    String vis = 'YES';
    try {
      vis = s.getSafeObject(CDOMObjectKey.getConstant<String>('VISIBLE')) ?? 'YES';
    } catch (_) {}
    return vis != 'DISPLAY' && vis != 'NO';
  }

  /// Java SkillFacet, visible on export, in data set order.
  List<Skill> _pcSkillSet() {
    final dataset = _dataset;
    if (dataset == null) return const [];
    final ranks = _data('skillRanks') as Map? ?? const {};
    final hasClass = (_data('classLevels') as List? ?? const []).isNotEmpty;
    final out = <Skill>[];
    for (final s in (dataset.skills as List).whereType<Skill>()) {
      final usable = hasClass && s.isUntrained() && (!s.isExclusive() || _pc.isClassSkill(s.getKeyName()));
      // FP-91: a skill with ranks from BONUS:SKILLRANK only is in Java's set
      // too (TotalSkillRankFacet; 35e_Jango Test96f).
      final ranked = _skillRankOf(s, ranks) > 0 || _pc.getSkillTotalRank(s) > 0;
      if ((ranked || usable) && _visibleOnExport(s)) out.add(s);
    }
    return out;
  }

  /// The character's SKILLFILTER (Java SkillFilter value; 2, Usable, when
  /// unset, as Java's default; SkillsTab and Selected mean Usable).
  int _skillFilter() {
    final v = int.tryParse(((_data('pcgSettings') as Map?)?['SKILLFILTER'])?.toString() ?? '') ?? 2;
    return (v == 4 || v == 5) ? 2 : v;
  }

  /// Java PlayerCharacter.includeSkill(skill, filter) && skill.qualifies.
  bool _includeSkill(Skill s, int filter, Map ranks) {
    // Java includeSkill: an exclusive skill only as a class or cross-class
    // skill (FP-112: CCSKILL counted).
    if (s.isExclusive() && !_pc.isClassSkill(s.getKeyName()) && !_pc.isCrossClassSkill(s.getKeyName())) return false;
    final qualifies = _pc.skillQualifies(s);
    if (!qualifies) return false;
    // FP-91: Java's filter reads the total rank (SkillRankControl.getTotalRank).
    final base = _skillRankOf(s, ranks), total = _pc.getSkillTotalRank(s);
    final rank = total > base ? total : base;
    switch (filter) {
      case 0: return rank > 0; // Ranks
      case 1: return rank > 0 || _pc.getSkillMiscBonus(s.getKeyName()) != 0; // NonDefault
      case 3: return true; // All
      default: return rank > 0 || s.isUntrained(); // Usable
    }
  }

  int _countSkills() {
    final ranks = _data('skillRanks') as Map? ?? const {};
    final filter = _skillFilter();
    return _pcSkillSet().where((s) => _includeSkill(s, filter, ranks)).length;
  }

  List<Map<String, dynamic>> _allSkills() {
    if (_skillCache != null) return _skillCache!;
    final ranks = _data('skillRanks') as Map? ?? const {};
    final order = _data('skillOutputOrder') as Map? ?? const {};
    final filter = _skillFilter();
    int indexOf(Skill s) {
      final i = order[s.getKeyName()] as int?;
      return (i == null || i == 0) ? 999 : i; // Java ARBITRARY_END_SKILL_INDEX
    }
    final skills = _pcSkillSet()
        .where((s) => indexOf(s) != -1 && _includeSkill(s, filter, ranks))
        .toList()
      ..sort((a, b) {
        final c = indexOf(a).compareTo(indexOf(b));
        return c != 0 ? c : a.getDisplayName().toLowerCase().compareTo(b.getDisplayName().toLowerCase());
      });
    return _skillCache = [
      for (final s in skills)
        {'name': s.getKeyName(), 'key': s.getKeyName(), 'stat': s.getKeyStatAbb(), 'skill': s},
    ];
  }

  // ─── Weapon tokens: WEAPON.N.TOHIT / .DAMAGE / .NAME / .CRIT / .RANGE ────

  String _weapon(List<String> parts) {
    if (parts.length < 3) return '';
    final idx = int.tryParse(parts[1]);
    if (idx == null) return '';
    final weapons = _equippedWeapons();
    _lastOrPast(idx, weapons.length); // WeaponToken.java:180, 186
    if (idx >= weapons.length) {
      final l = loop;
      if (l != null && l.existsOnly && l.checkBefore) l.stopWriting = true; // :189
      return '';
    }
    final w = weapons[idx];
    // Java WeaponToken (FP-74 point 6): NAME and OUTPUTNAME the output name,
    // LONGNAME the name with its modified name ("Claw (Natural/Primary)"),
    // each after a '*' when the item is equipped (NAME.NOSTAR: none). The
    // port lists the equipped weapons only, so each gets the '*'.
    final fullName = w['name'] as String? ?? '';
    // FP-116: the list has carried weapons too; only an equipped one has '*'.
    final star = (w['equipped'] as bool? ?? true) ? '*' : '';
    switch (parts[2]) {
      case 'NAME':    return '${parts.length > 3 && parts[3] == 'NOSTAR' ? '' : star}${_naturalBaseName(fullName)}';
      case 'OUTPUTNAME': return '$star${_naturalBaseName(fullName)}';
      case 'TOHIT':   return w['tohit'] as String? ?? '+0';
      // FP-121: Java's damage tokens (getDamageToken and the hand modes).
      case 'DAMAGE':  return _damageIn(w, 'AUTO');
      case 'BASEDAMAGE': return _damageIn(w, 'AUTO', base: true);
      case 'DAMAGEBONUS':
      case 'BONUSDAMAGE': return _damageIn(w, 'AUTO', bonusOnly: true);
      case 'BASEDAMAGEBONUS': return _damageIn(w, 'AUTO', bonusOnly: true, base: true);
      case 'THDAMAGEBONUS': return _damageIn(w, 'TWOHANDS', bonusOnly: true);
      case 'OHDAMAGEBONUS': return _damageIn(w, 'OFFHAND', bonusOnly: true);
      // FP-121: Java getAttacksToken (the item's WEAPON|ATTACKS), getHeft,
      // getSizeModToken, getMiscToken, getMagicDamageToken, getIsLightToken.
      case 'ATTACKS': return '${_pc.getItemWeaponBonus(w['ownKey'] as String? ?? '', 'ATTACKS')}';
      case 'HEFT': {
        const letters = CharacterFacadeImpl.sizeLetters;
        final pc = letters.indexOf(w['pcSize'] as String? ?? 'M'), it = letters.indexOf(w['size'] as String? ?? 'M');
        return pc > it ? 'LIGHT' : pc == it ? 'MEDIUM' : 'HEAVY';
      }
      case 'SIZEMOD': return _signed(_pc.getSizeAdjustmentBonusTo('TOHIT', 'TOHIT'));
      case 'MISC': return _signed(_profBonus(w, 'TOHIT') - _pc.getStatBonusTo('TOHIT', 'TYPE.MELEE') -
          _pc.getSizeAdjustmentBonusTo('TOHIT', 'TOHIT'));
      case 'MAGICDAMAGE': return _signed(_pc.getItemWeaponBonus(w['ownKey'] as String? ?? '', 'DAMAGE'));
      case 'ISLIGHT': return w['light'] == true ? 'TRUE' : 'FALSE';
      // FP-116: Java's CRIT is the range only ("19-20"), MULT the number.
      case 'CRIT':    return _weaponCrit(w);
      case 'CRITRANGE': return w['critRange'] as String? ?? '20';
      case 'CRITMULT':  return w['critMult'] as String? ?? '×2';
      // FP-117: Java's RANGE (EqToken.getRange, with units; NOUNITS without).
      case 'RANGE':   return parts.length > 3 && parts[3] == 'NOUNITS'
          ? '${_weaponRange(w)}'
          : _pc.distanceText(_weaponRange(w));
      case 'TYPE':    return _weaponDamageTypes(w);
      case 'HAND':    return _weaponHand(w);
      case 'MAGICHIT': return _signed(_pc.getItemWeaponBonus(w['ownKey'] as String? ?? '', 'TOHIT'));
      case 'NUMATTACKS': return '${_weaponNumAttacks(w)}';
      case 'WT':      return _trimZeros((((w['weight'] as num?)?.toDouble() ?? 0) * 100).round() / 100);
      case 'SIZE':    return w['size'] as String? ?? 'M';
      case 'ISRANGED': return (w['isRanged'] as bool? ?? false) ? '1' : '0';
      case 'WEIGHT':  return '0';
      case 'FEATHIT':        return _featTemplateWeapon(w, feat: true, target: 'TOHIT');
      case 'FEATDAMAGE':     return _featTemplateWeapon(w, feat: true, target: 'DAMAGE');
      case 'TEMPLATEHIT':    return _featTemplateWeapon(w, feat: false, target: 'TOHIT');
      case 'TEMPLATEDAMAGE': return _featTemplateWeapon(w, feat: false, target: 'DAMAGE');
      case 'HIT': // FP-116: Java's HIT is TOTALHIT
      case 'TOTALHIT':    return w['tohit'] as String? ?? '+0';
      // FP-116: Java getToHit with the hit mode the token names.
      case 'BASEHIT':
      case 'OHHIT':
      case 'THHIT':
      case 'TWPHITH':
      case 'TWPHITL':
      case 'TWOHIT':      return _hitInMode(w, parts[2]);
      case 'BASICDAMAGE': return _damageIn(w, 'BASIC');
      case 'OHDAMAGE':    return _damageIn(w, 'OFFHAND');
      case 'THDAMAGE':    return _damageIn(w, 'TWOHANDS');
      case 'SPROP':       return w['sprop'] as String? ?? '';
      case 'CATEGORY':    return _weaponCategory(w);
      case 'LONGNAME':    return '$star${w['longName'] as String? ?? fullName}';
      case 'PROFICIENCY': return w['name'] as String? ?? '';
      case 'REACHUNIT':   return _units.getDistanceUnit(); // FP-186, Java WeaponToken
      case 'MULT':    return _weaponMult(w);
      case 'ISTYPE': {
        // WEAPON.N.ISTYPE.TypeName
        if (parts.length < 4) return '0';
        final typeQuery = parts[3].toLowerCase();
        final typeList = (w['typeList'] as List?)?.cast<String>() ?? [];
        return typeList.any((t) => t.toLowerCase() == typeQuery) ? '1' : '0';
      }
      case 'REACH': return _weaponReach(w);
      case 'RANGELIST': {
        // FP-117: Java's RANGELIST.<i> (the distance), .TOTALHIT and .DAMAGE.
        final list = _weaponRangeList(w);
        final i = parts.length > 3 ? int.tryParse(parts[3]) ?? 0 : 0;
        final sub = parts.length > 4 ? parts[4].toUpperCase() : '';
        if (sub.isEmpty) return i < list.length ? _pc.distanceText(list[i]) : '';
        if (sub == 'TOTALHIT') return _rangeHit(w, i < list.length ? list[i] : null);
        if (sub == 'DAMAGE') return _rangeDamage(w, i < list.length ? list[i] : null);
        return _stub('WEAPON.RANGELIST: ${parts.join(".")}');
      }
      case 'CONTENTS': {
        // WEAPON.N.CONTENTS — count of ammo types (0 = no ammo)
        // WEAPON.N.CONTENTS.M — name of ammo at index M
        // WEAPON.N.CONTENTS.M.SPROP — special property of ammo
        if (parts.length == 3) return '0'; // no ammo count
        if (parts.length >= 4) return '';  // no ammo name/sprop
        return '0';
      }
      case 'CONTENTS-1': return '0'; // loop bound for ammo
    }
    return _stub('WEAPON field: ${parts.join(".")}');
  }

  List<Map<String, dynamic>>? _weaponCache;
  Set<String>? _profKeys; // FP-116: the weapon proficiencies, lower case

  /// FP-116: Java's weapon list, PlayerCharacter.getExpandedWeapons(MERGE_ALL):
  /// the weapons of the equipment list ([_eqRows], every line of the active
  /// equip set, carried, in containers and not carried too, sorted and
  /// merged by name), each as its row; a melee and ranged weapon (a dagger)
  /// is two rows, the melee one (types less Ranged and Thrown, plus Both)
  /// and then "`<name>` (Thrown)" (less Melee, plus Ranged, Thrown and Both).
  /// Before, the weapons in the hand slots only. Without set lines, those.
  /// (A double weapon's Head 1 / Head 2 rows are not made.)
  List<Map<String, dynamic>> _equippedWeapons() {
    if (_weaponCache != null) return _weaponCache!;
    final rows = _eqRows('MERGEALL');
    if (rows == null) return _weaponCache = _slotWeapons();
    final result = <Map<String, dynamic>>[];
    for (final r in rows) {
      final g = r['gear'] as Map;
      final e = _eqByKey(g['baseItem'] as String? ?? '') ?? _eqByKey(g['key'] as String? ?? '');
      // A natural weapon (Java makes it from the race's NATURALATTACKS) has
      // no data item: it is one by its Natural slot or "(Natural/" name.
      final natural = e == null &&
          ((r['slot'] as String? ?? '').startsWith('Natural') || (r['name'] as String? ?? '').contains('(Natural/'));
      if (!natural && (e == null || !e.isType('Weapon'))) continue;
      final rowName = r['name'] as String? ?? '';
      // FP-120: a "(Natural/Secondary)" item is a non-first definition.
      final nat = natural
          ? (_pc.naturalAttackDef(_naturalBaseName(rowName),
                  secondary: rowName.endsWith('(Natural/Secondary)') ? true : rowName.endsWith('(Natural/Primary)') ? false : null) ??
              _pc.naturalAttackDef(_naturalBaseName(rowName)))
          : null;
      final secondary = (r['slot'] as String? ?? '') == 'Natural-Secondary';
      final extra = {
        'equipped': r['equipped'] == true,
        'slot': r['slot'] as String? ?? '',
        'qty': r['qty'],
        'temporary': r['temporary'] == true,
        'place': (r['handPlace'] ?? r['place']) as String? ?? '',
        'handSlot': (r['handSlot'] ?? r['slot']) as String? ?? '',
        'dataItem': e, // FP-120: for REACH
        // Java WT: a temporary copy weighs nothing.
        'weight': r['temporary'] == true ? 0.0 : _eqUnitWeight(g),
      };
      // NAME is the output name, LONGNAME the name (Java getName).
      final out = r['out'] as String? ?? '';
      final long = r['name'] as String? ?? out;
      final types = {for (final t in nat?.types ?? const <String>[]) t.toLowerCase()};
      final both = e != null ? e.isMelee() && e.isRanged() : types.contains('melee') && types.contains('ranged');
      if (both) {
        result.add({
          ..._weaponStats(g, '', mode: 'melee', natural: nat, secondary: secondary),
          ...extra,
          'name': out,
          'longName': long,
        });
        result.add({
          ..._weaponStats(g, '', mode: 'thrown', natural: nat, secondary: secondary),
          ...extra,
          'name': out.contains('Thrown') ? out : _appendToName(out, 'Thrown'),
          'longName': _appendToName(long, 'Thrown'),
          'thrownCopy': true, // FP-117: see _rangeHit
        });
      } else {
        result.add({
          ..._weaponStats(g, '', natural: nat, secondary: secondary),
          ...extra,
          'name': out,
          'longName': long,
        });
      }
    }
    _applyHitModes(result);
    return _weaponCache = result;
  }

  /// FP-116: Java WeaponToken.getTotalHitToken's hit mode. The primary
  /// weapons are those in the Primary Hand (or a Double Weapon, or the first
  /// in Both Hands), the secondary ones those in the Secondary Hand (Java
  /// determinePrimaryOffWeapon). With both: a primary one at -6 (and
  /// OFFHANDLIGHTBONUS when the first secondary is light) plus
  /// COMBAT|TOHIT-PRIMARY; a light secondary at -10 plus OFFHANDLIGHTBONUS
  /// and COMBAT|TOHIT-SECONDARY, a heavy one at -10. A secondary alone: -4
  /// plus TOHIT-SECONDARY less TOHIT-PRIMARY. Any other weapon, a natural
  /// or an unarmed one: no change. Before, every weapon as if alone.
  void _applyHitModes(List<Map<String, dynamic>> rows) {
    final armed = [
      for (final w in rows)
        if (w['equipped'] == true && w['natural'] != true && w['temporary'] != true) w,
    ];
    final primary = Set<Map<String, dynamic>>.identity(), secondary = Set<Map<String, dynamic>>.identity();
    for (final w in armed) {
      final slot = w['slot'] as String? ?? '';
      if (slot == 'Primary Hand' || slot == 'Double Weapon' || (slot == 'Both Hands' && primary.isEmpty)) {
        primary.add(w);
      } else if (slot == 'Both Hands' || slot.startsWith('Secondary')) {
        secondary.add(w);
      }
    }
    // The Both rows of one item (its melee and thrown rows) go together.
    for (final w in armed) {
      final same = armed.where((o) => !identical(o, w) && o['longName'] != null &&
          (o['longName'] as String).startsWith((w['longName'] as String? ?? '').replaceAll(RegExp(r'\)$'), '')));
      if (primary.contains(w)) primary.addAll(same.where((o) => !secondary.contains(o)));
      if (secondary.contains(w)) secondary.addAll(same.where((o) => !primary.contains(o)));
    }
    final offLight = _pc.getVariable('OFFHANDLIGHTBONUS').toInt();
    final tohitPrimary = _pc.getBonusTo('COMBAT', 'TOHIT-PRIMARY');
    final tohitSecondary = _pc.getBonusTo('COMBAT', 'TOHIT-SECONDARY');
    // Java getToHit: a secondary weapon has 1 + ATTACKS-SECONDARY (and
    // SECONDARYATTACKS) attacks.
    final secondaries = 1 + _pc.getBonusTo('COMBAT', 'ATTACKS-SECONDARY') + _pc.getBonusTo('COMBAT', 'SECONDARYATTACKS');
    for (final w in rows) {
      // The values before any hit mode, for BASEHIT, OHHIT ... (_hitInMode).
      w['baseValues'] = w['attackValues'];
      w['secondaryWeapon'] = secondary.contains(w);
      w['primaryWeapon'] = primary.contains(w); // FP-121: Java isPrimaryWeapon
    }
    for (final w in rows) {
      if (w['natural'] == true || w['unarmed'] == true) continue;
      int mod;
      if (primary.contains(w) && secondary.isNotEmpty) {
        mod = -6 + tohitPrimary + ((secondary.first['light'] as bool? ?? false) ? offLight : 0);
      } else if (secondary.contains(w) && primary.isNotEmpty) {
        mod = (w['light'] as bool? ?? false) ? -10 + offLight + tohitSecondary : -10;
      } else if (secondary.contains(w)) {
        mod = -4 + tohitSecondary - tohitPrimary;
      } else {
        continue;
      }
      var values = [for (final v in (w['attackValues'] as List).cast<int>()) v + mod];
      // Review N4: with no primary weapon Java does not cut TOTALHIT.
      if (secondary.contains(w) && primary.isNotEmpty && values.length > secondaries) {
        values = values.sublist(0, secondaries);
      }
      if (mod == 0 && values.length == (w['attackValues'] as List).length) continue;
      w['attackValues'] = values;
      w['tohit'] = values.map(_signed).join('/');
    }
  }

  /// FP-116: Java WeaponToken.getToHit for the hit mode [mode]: from the
  /// weapon's values before any mode, BASEHIT and THHIT +0, TWPHITH -6 and
  /// TWPHITL -6 plus OFFHANDLIGHTBONUS (each plus COMBAT|TOHIT-PRIMARY),
  /// OHHIT -4 plus TOHIT-SECONDARY less TOHIT-PRIMARY, TWOHIT -10 (plus
  /// OFFHANDLIGHTBONUS for a light weapon) plus TOHIT-SECONDARY; TWOHIT and
  /// a secondary weapon stop after 1 + ATTACKS-SECONDARY attacks (a natural
  /// one too). A natural weapon is otherwise the same in every mode; a melee
  /// weapon two-handed for the character (its effective wield category) is
  /// "N/A" but in THHIT, one too large always.
  String _hitInMode(Map<String, dynamic> w, String mode) {
    final base = ((w['baseValues'] ?? w['attackValues']) as List?)?.cast<int>() ?? const <int>[];
    if (base.isEmpty) return w['tohit'] as String? ?? '+0';
    List<int> cut(List<int> v) {
      if (mode != 'TWOHIT' && w['secondaryWeapon'] != true) return v;
      final n = 1 + _pc.getBonusTo('COMBAT', 'ATTACKS-SECONDARY') + _pc.getBonusTo('COMBAT', 'SECONDARYATTACKS');
      return v.length > n ? v.sublist(0, n) : v;
    }
    if (w['natural'] == true) return cut(base).map(_signed).join('/');
    final types = {for (final t in (w['typeList'] as List?)?.cast<String>() ?? const <String>[]) t.toLowerCase()};
    final eff = w['effWield'] as int?;
    if (types.contains('melee') && (eff == 3 || (eff == 2 && mode != 'THHIT'))) return 'N/A';
    final tohitPrimary = _pc.getBonusTo('COMBAT', 'TOHIT-PRIMARY');
    final tohitSecondary = _pc.getBonusTo('COMBAT', 'TOHIT-SECONDARY');
    final offLight = _pc.getVariable('OFFHANDLIGHTBONUS').toInt();
    final mod = switch (mode) {
      'TWPHITH' => -6 + tohitPrimary,
      'TWPHITL' => -6 + offLight + tohitPrimary,
      'OHHIT' => -4 + tohitSecondary - tohitPrimary,
      'TWOHIT' => -10 + ((w['light'] as bool? ?? false) ? offLight : 0) + tohitSecondary,
      _ => 0,
    };
    return cut([for (final v in base) v + mod]).map(_signed).join('/');
  }

  GameMode? get _gameMode => SystemCollections.getGameModeNamed(_pc.getGameMode());

  /// FP-117: Java EqToken.getRange: the item's RANGE plus its EQMWEAPON
  /// RANGEADD, times its RANGEMULT (n: n times); a thrown weapon adds the
  /// character's RANGEADD|THROWN, RANGEMULT|THROWN (percent) and then
  /// POSTRANGEADD|THROWN, a projectile one the same with PROJECTILE.
  int _weaponRange(Map<String, dynamic> w) {
    final key = w['ownKey'] as String? ?? '';
    final types = {for (final t in (w['typeList'] as List?)?.cast<String>() ?? const <String>[]) t.toLowerCase()};
    var r = (w['baseRange'] as int? ?? 0) + _pc.getItemEqmWeaponBonus(key, 'RANGEADD');
    final i = _pc.getItemEqmWeaponBonus(key, 'RANGEMULT');
    var mult = 1.0 + (i > 0 ? i - 1 : 0);
    var postAdd = 0;
    final kind = types.contains('thrown') ? 'THROWN' : types.contains('projectile') ? 'PROJECTILE' : null;
    if (kind != null) {
      r += _pc.getBonusTo('RANGEADD', kind);
      postAdd = _pc.getBonusTo('POSTRANGEADD', kind);
      mult += _pc.getBonusTo('RANGEMULT', kind) / 100.0;
    }
    return (r * mult).truncate() + postAdd;
  }

  /// FP-117: Java WeaponToken.getRangeList(eq, true): for a ranged weapon,
  /// 5 increments (thrown) or 10, each the range more; the game mode's
  /// short range (SHORTRANGE) first when the range is longer than it.
  List<int> _weaponRangeList(Map<String, dynamic> w) {
    final types = {for (final t in (w['typeList'] as List?)?.cast<String>() ?? const <String>[]) t.toLowerCase()};
    if (!types.contains('ranged')) return const [];
    final base = _weaponRange(w);
    final short = _gameMode?.getShortRangeDistance() ?? 30;
    final out = <int>[];
    var addShort = true;
    var r = base;
    for (var n = 0; n < (types.contains('thrown') ? 5 : 10); n++) {
      if (r == short) addShort = false;
      if (r > short && addShort) {
        out.add(short);
        addShort = false;
      }
      out.add(r);
      r += base;
    }
    return out;
  }

  /// FP-117: Java getToHit at a range: the row's attacks, plus the
  /// short-range to-hit bonuses within SHORTRANGE (COMBAT|TOHIT-SHORTRANGE,
  /// TOHIT|SHORTRANGE, `WEAPONPROF=<prof>|TOHIT-SHORTRANGE`, the item's
  /// WEAPON|TOHIT-SHORTRANGE), plus the range penalty (RANGEPENALTY and
  /// COMBAT|RANGEPENALTY) for each increment past the first. Empty past
  /// the list.
  String _rangeHit(Map<String, dynamic> w, int? at) {
    if (at == null) return '';
    // A Both weapon's thrown copy is shot without the two-weapon mode: on
    // Java's sheets its range rows start from the plain values (pf_Rogue's
    // off-hand dagger: +17 at 10 ft., its melee TOTALHIT +15).
    final values = ((w[w['thrownCopy'] == true ? 'baseValues' : 'attackValues'] ?? w['attackValues']) as List?)
            ?.cast<int>() ??
        const <int>[];
    var mod = 0;
    if (at <= (_gameMode?.getShortRangeDistance() ?? 30)) {
      mod += _pc.getBonusTo('COMBAT', 'TOHIT-SHORTRANGE') + _pc.getBonusTo('TOHIT', 'SHORTRANGE') +
          _profBonus(w, 'TOHIT-SHORTRANGE') + // review N1: and WEAPONPROF=TYPE.<type>
          _pc.getItemWeaponBonus(w['ownKey'] as String? ?? '', 'TOHIT-SHORTRANGE');
    }
    final range = _weaponRange(w);
    if (range > 0) {
      final penalty = (_gameMode?.getRangePenalty() ?? 0) + _pc.getBonusTo('COMBAT', 'RANGEPENALTY');
      final steps = (at / range).ceil() - 1;
      mod += penalty * (steps > 0 ? steps : 0);
    }
    return [for (final v in values) _signed(v + mod)].join('/');
  }

  /// FP-117: Java getGeneralBonus at a range: `COMBAT|DAMAGE.<type>` and
  /// `DAMAGE|TYPE.<type>` for each of the item's types but Melee (a thrown
  /// dagger's STR is DAMAGE.Thrown).
  int _rangeTypeDamage(Map<String, dynamic> w) {
    var v = 0;
    for (final t in (w['typeList'] as List?)?.cast<String>() ?? const <String>[]) {
      if (t.toUpperCase() == 'MELEE') continue;
      v += _pc.getBonusTo('COMBAT', 'DAMAGE.${t.toUpperCase()}') + _pc.getBonusTo('DAMAGE', 'TYPE.${t.toUpperCase()}');
    }
    return v;
  }

  /// FP-117: the row's damage at a range: the type part as Java's
  /// ([_rangeTypeDamage]); within SHORTRANGE plus the item's
  /// WEAPON|DAMAGE-SHORTRANGE, DAMAGE|SHORTRANGE, COMBAT|DAMAGE-SHORTRANGE
  /// and `WEAPONPROF=<prof>|DAMAGE-SHORTRANGE`. Empty past the list.
  String _rangeDamage(Map<String, dynamic> w, int? at) {
    if (at == null) return '';
    final short = at <= (_gameMode?.getShortRangeDistance() ?? 30);
    final extra = _rangeTypeDamage(w) - (w['dmgTypePart'] as int? ?? 0) + (!short ? 0 : _pc.getItemWeaponBonus(w['ownKey'] as String? ?? '', 'DAMAGE-SHORTRANGE') +
        _pc.getBonusTo('DAMAGE', 'SHORTRANGE') + _pc.getBonusTo('COMBAT', 'DAMAGE-SHORTRANGE') +
        _profBonus(w, 'DAMAGE-SHORTRANGE')); // review N1: and WEAPONPROF=TYPE.<type>
    if (extra == 0) return w['damage'] as String? ?? '';
    final dice = w['dmgDice'] as String? ?? '';
    final mod = (w['dmgMod'] as int? ?? 0) + extra;
    if (dice.isEmpty) return _signed(mod);
    return mod > 0 ? '$dice+$mod' : mod < 0 ? '$dice$mod' : dice;
  }

  /// Review F1: the character's `WEAPONPROF=<prof>|[target]` and, for each of
  /// the proficiency's types, `WEAPONPROF=TYPE.<type>|[target]` (Java's
  /// getTotalBonusTo plus getWeaponProfTypeBonuses, WPTYPEBONUS_PC).
  /// FP-120: Java WeaponToken.getReachToken: the game mode's WEAPONREACH
  /// formula, e.g. (RACEREACH+(max(0,REACH-5)))*REACHMULT, with the
  /// character's reach, the item's REACH (5 if none) and REACHMULT (1), plus
  /// the `WEAPONPROF=<prof>|REACH` bonuses; the number alone. Before, 5 for
  /// all (10 for a Reach weapon): a Huge cloud giant's claws are 15.
  String _weaponReach(Map<String, dynamic> w) {
    final item = w['dataItem'];
    int itemReach = 5;
    double mult = 1;
    if (item != null) {
      try {
        itemReach = (item as dynamic).getSafeObject(CDOMObjectKey.getConstant<int>('REACH')) as int? ?? 5;
      } catch (_) {}
      try {
        mult = (item as dynamic).getSafeObject(CDOMObjectKey.getConstant<double>('REACH_MULT')) as double? ?? 1;
      } catch (_) {}
    }
    var formula = SystemCollections.getGameModeNamed(_pc.getGameMode())?.getWeaponReachFormula() ?? '';
    if (formula.isEmpty) formula = '(RACEREACH+(max(0,REACH-5)))*REACHMULT';
    final dist = FormulaEvaluator.evaluate(formula, FormulaContext(variables: {
      'RACEREACH': _pc.characterReach().toDouble(),
      'REACH': itemReach.toDouble(),
      'REACHMULT': mult,
    })).truncate();
    // FP-186: Java displayDistanceInUnitSet(sum), no unit.
    return _units.displayDistanceInUnitSet(dist + _profBonus(w, 'REACH'));
  }

  /// FP-186: the game mode's unit set (Java Globals.getGameModeUnitSet).
  UnitSet get _units => _pc.unitSet() ?? GameMode.standardUnitSet;

  /// Java HeightToken: HEIGHT as feet and inches (5' 5") when the height unit
  /// is ftin, else in the unit set ("165  cm"); HEIGHT.FOOTPART and
  /// HEIGHT.INCHPART in feet and inches. Before FP-186 all three were the
  /// inches.
  String _heightToken(String token) {
    final h = _pc.getHeight();
    switch (token) {
      case 'HEIGHT':
        final us = _units;
        if (us.heightUnit == 'ftin') return "${h ~/ 12}' ${h % 12}\"";
        return '${us.displayHeightInUnitSet(h)} ${us.getHeightUnit()}';
      case 'HEIGHT.FOOTPART': return '${h ~/ 12}';
      case 'HEIGHT.INCHPART': return '${h % 12}';
    }
    return '';
  }

  /// Java FaceToken (FACE, FACE.SHORT, FACE.SQUARES, FACE.1, FACE.2) from the
  /// character's face; before FP-186 fixed texts ("5 ft. × 5 ft.").
  String _faceToken(String token) {
    final (x, y) = _pc.characterFace();
    final us = _units, u = us.getDistanceUnit();
    String d(double v) => '${us.displayDistanceInUnitSet(v)}$u';
    String sq(double v) => UnitSet.formatPattern(v / _squareSize(), '#.#');
    final yZero = y.abs() < 1e-9;
    switch (token) {
      case 'FACE': return yZero ? d(x) : '${d(x)} by ${d(y)}';
      // Java FaceToken.getShortToken (113-127): one value when y is 0, or
      // when the mode has the FACE control and x equals y.
      case 'FACE.SHORT':
        return yZero || (_faceControl() && x == y) ? d(x) : '${d(x)} x ${d(y)}';
      case 'FACE.SQUARES': return yZero ? sq(x) : '${sq(x)} x ${sq(y)}';
      case 'FACE.1': return us.displayDistanceInUnitSet(x);
      case 'FACE.2': return us.displayDistanceInUnitSet(y);
    }
    return '';
  }

  bool _faceControl() {
    try {
      return SystemCollections.getGameModeNamed(_pc.getGameMode())?.hasCodeControl('FACE') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Java ReachToken: REACH in the unit set with its unit, REACH.VAL the
  /// number of feet, REACH.SQUARES in squares; before FP-186 "5 ft." always.
  String _reachToken(String token) {
    final r = _pc.characterReach();
    switch (token) {
      case 'REACH': return '${_units.displayDistanceInUnitSet(r)}${_units.getDistanceUnit()}';
      case 'REACH.VAL': return '$r';
      case 'REACH.SQUARES': return UnitSet.formatPattern(r / _squareSize(), '#.#');
    }
    return '';
  }

  /// The game mode's SQUARESIZE (5 if none).
  int _squareSize() {
    final s = SystemCollections.getGameModeNamed(_pc.getGameMode())?.getSquareSize() ?? 5;
    return s == 0 ? 5 : s;
  }

  int _profBonus(Map<String, dynamic> w, String target) {
    final prof = w['profKey'] as String? ?? '';
    if (prof.isEmpty) return 0;
    var v = _pc.getBonusTo('WEAPONPROF=${prof.toUpperCase()}', target);
    for (final t in (w['profTypes'] as List?)?.cast<String>() ?? const <String>[]) {
      v += _pc.getBonusTo('WEAPONPROF=TYPE.${t.toUpperCase()}', target);
    }
    return v;
  }

  /// Review F1: Java WeaponToken.getCritToken: the raw threat range times
  /// (CRITRANGEDOUBLE + the item's EQMWEAPON|CRITRANGEDOUBLE + 1), plus
  /// CRITRANGEADD and the item's EQMWEAPON|CRITRANGEADD; shown as 21 less
  /// that, "-20" after it when below 20; "none" for a raw range of 0
  /// (Improved Critical and Keen: a longsword 17-20).
  String _weaponCrit(Map<String, dynamic> w) {
    final raw = w['critRaw'] as int?;
    if (raw == null) return w['javaCrit'] as String? ?? '20';
    if (raw == 0) return 'none';
    final key = w['ownKey'] as String? ?? '';
    final dbl = _profBonus(w, 'CRITRANGEDOUBLE') + _pc.getItemEqmWeaponBonus(key, 'CRITRANGEDOUBLE');
    final add = _profBonus(w, 'CRITRANGEADD') + _pc.getItemEqmWeaponBonus(key, 'CRITRANGEADD');
    final c = 21 - (raw * (dbl + 1) + add);
    return c < 20 ? '$c-20' : '$c';
  }

  /// Review F1: Java WeaponToken.getMultToken: the item's multiplier plus
  /// CRITMULTADD (just the bonus for an item with none).
  String _weaponMult(Map<String, dynamic> w) {
    final raw = w['multRaw'] as int?;
    if (raw == null) return '${w['javaMult'] ?? 2}';
    final add = _profBonus(w, 'CRITMULTADD');
    return '${raw <= 0 ? add : raw + add}';
  }

  /// FP-121: Java WeaponToken.getDamage in [mode]: BASIC (one hand), OFFHAND,
  /// TWOHANDS, or AUTO, Java's getDamageToken by where the weapon is (a
  /// secondary or natural secondary one OFFHAND; a primary one in both
  /// hands, or a two-handed one not held, TWOHANDS; else BASIC).
  /// - N/A: a melee weapon two-handed for the character outside TWOHANDS, or
  ///   one too large for the character.
  /// - The hands (0, 1, 2; a light weapon's two hands count as one) choose
  ///   `COMBAT|DAMAGEMULT:<hands>` (the Strength line: 0.5, 1, 1.5) plus
  ///   `WEAPONPROF=<prof>|` and the item's `WEAPON|DAMAGEMULT:<hands>`; a
  ///   melee weapon's positive Strength damage is taken that many times.
  /// - [bonusOnly]: the bonus alone ("+3", "+0"); [base]: the die without
  ///   any bonus.
  String _damageIn(Map<String, dynamic> w, String mode, {bool bonusOnly = false, bool base = false}) {
    if (mode == 'AUTO') {
      // Java EQUIPPED_BOTH: the Both Hands slot (as the primary set's).
      final bothHands = (w['slot'] as String? ?? '') == 'Both Hands';
      mode = w['naturalSecondary'] == true
          ? 'OFFHAND'
          : w['unarmed'] == true
              ? 'BASIC'
              : w['secondaryWeapon'] == true
                  ? 'OFFHAND'
                  : w['primaryWeapon'] == true
                      ? (bothHands ? 'TWOHANDS' : 'BASIC')
                      : (w['twoHanded'] == true ? 'TWOHANDS' : 'BASIC');
    }
    final melee = w['isMelee'] == true;
    if (melee && w['twoHanded'] == true && mode != 'TWOHANDS') return 'N/A';
    if (melee && w['outsized'] == true && w['natural'] != true) return 'N/A';
    var hands = mode == 'OFFHAND' ? 0 : mode == 'TWOHANDS' ? 2 : 1;
    if (w['light'] == true && hands == 2) hands = 1;
    final dice = w['dmgDice'] as String? ?? '';
    var mod = 0;
    if (!base) {
      mod = w['dmgMod'] as int? ?? 0;
      final stat = w['statMelee'] as int? ?? 0;
      if (melee && stat > 0) {
        final prof = (w['profKey'] as String? ?? '').toUpperCase();
        final mult = _pc.getBonusToDouble('COMBAT', 'DAMAGEMULT:$hands') +
            (prof.isEmpty ? 0 : _pc.getBonusToDouble('WEAPONPROF=$prof', 'DAMAGEMULT:$hands')) +
            _pc.getItemWeaponBonusDouble(w['ownKey'] as String? ?? '', 'DAMAGEMULT:$hands');
        // Java truncates the general part alone, before the item's and the
        // proficiency's bonuses (Strength +1 off-hand: 0.5, so 0; with
        // Alchemical Silver's -1, -1).
        final general = w['dmgGeneral'] as int? ?? mod;
        mod = mod - general + (general - stat + mult * stat).truncate();
      }
    }
    if (dice.isEmpty) return bonusOnly || mod != 0 ? _signed(mod) : (w['damage'] as String? ?? '');
    if (bonusOnly) return _signed(mod);
    return mod > 0 ? '$dice+$mod' : mod < 0 ? '$dice$mod' : dice;
  }

  /// FP-121: the data item's own size (Java's size before resizeItem).
  String _eqBaseSize(Map g) {
    final e = _eqByKey(g['baseItem'] as String? ?? '') ?? _eqByKey(g['key'] as String? ?? '');
    final s = e?.getSafeObject(CDOMObjectKey.getConstant<String>('RACE_SIZE'));
    return s is String && s.isNotEmpty ? s.substring(0, 1).toUpperCase() : 'M';
  }

  /// FP-116: Java WeaponToken.getHandToken: the item's location name inside
  /// its brackets (EquipSet.equipItem): Primary (also Natural-Primary),
  /// Off-hand (Secondary, Natural-Secondary), Both, Two-Weapons (Double
  /// Weapon, Two Weapons), Equipped (any other equipped place, and what is
  /// in a container under Equipped), Carried (in a container elsewhere
  /// too), Not Carried.
  String _weaponHand(Map<String, dynamic> w) {
    switch (w['place'] as String? ?? '') {
      case 'carried':
      case 'contained':
        return 'Carried';
      case 'notCarried':
        return 'Not Carried';
      case 'carriedEquippedRoot':
        return 'Equipped';
    }
    final slot = w['handSlot'] as String? ?? w['slot'] as String? ?? '';
    if (slot == 'Primary Hand' || slot == 'Natural-Primary') return 'Primary';
    if (slot.startsWith('Secondary') || slot == 'Natural-Secondary') return 'Off-hand';
    if (slot == 'Both Hands') return 'Both';
    if (slot == 'Double Weapon' || slot == 'Two Weapons') return 'Two-Weapons';
    if (slot == 'Off Hand') {
      final types = (w['typeList'] as List?)?.cast<String>() ?? const <String>[];
      return types.any((t) => t.toLowerCase() == 'shield') ? 'Equipped' : 'Off-hand';
    }
    return w['equipped'] == true ? 'Equipped' : 'Carried';
  }

  /// FP-116: Java WeaponToken.getNumAttacksToken: the attacks of the BAB's
  /// melee (ranged) cycle, a Monk weapon the unarmed one when longer; one
  /// for a natural attack without progression ('*'); plus the item's
  /// WEAPON|ATTACKS, which for a natural attack is its count less one.
  int _weaponNumAttacks(Map<String, dynamic> w) {
    final types = {for (final t in (w['typeList'] as List?)?.cast<String>() ?? const <String>[]) t.toLowerCase()};
    var n = _pc.attackCycle(type: (w['isRanged'] as bool? ?? false) ? 'RANGED' : 'MELEE').length;
    if (types.contains('monk')) {
      final u = _pc.attackCycle(type: 'UNARMED').length;
      if (u > n) n = u;
    }
    final natural = w['natural'] == true;
    if (natural && w['natFixed'] == true) n = 1;
    return n + (natural ? (w['natCount'] as int? ?? 1) - 1 : 0) +
        _pc.getItemWeaponBonus(w['ownKey'] as String? ?? '', 'ATTACKS');
  }

  /// FP-116: Java WeaponToken.weaponTypes: the abbreviations of the game
  /// mode's WEAPONTYPE names (Bludgeoning B, Piercing P ...) the weapon has,
  /// sorted and joined ("BPS").
  String _weaponDamageTypes(Map<String, dynamic> w) {
    final types = {for (final t in (w['typeList'] as List?)?.cast<String>() ?? const <String>[]) t.toUpperCase()};
    final names = SystemCollections.getGameModeNamed(_pc.getGameMode())?.getWeaponTypeNames() ?? const {};
    final set = <String>{
      for (final e in names.entries)
        if (types.contains(e.key.toUpperCase())) e.value,
    }.toList()..sort();
    return set.join();
  }

  /// Java EquipmentUtilities.appendToName: "Dagger" and "Thrown" give
  /// "Dagger (Thrown)", "Dagger (Small)" gives "Dagger (Small/Thrown)".
  static String _appendToName(String name, String what) =>
      name.endsWith(')') ? '${name.substring(0, name.length - 1)}/$what)' : '$name ($what)';

  /// FP-116: Java WeaponToken's CATEGORY: the game mode's weapon categories
  /// the weapon is (Simple, Martial ...; none: Non-Standard), '-', Natural,
  /// and Both (Melee), Both (Ranged), Melee or Ranged.
  String _weaponCategory(Map<String, dynamic> w) {
    final types = {for (final t in (w['typeList'] as List?)?.cast<String>() ?? const <String>[]) t.toUpperCase()};
    final cats = [for (final c in _pc.weaponCategoryNames()) if (types.contains(c.toUpperCase())) c];
    final sb = StringBuffer(cats.isEmpty ? 'Non-Standard' : cats.join('/'))..write('-');
    final natural = types.contains('NATURAL'), both = types.contains('BOTH');
    final melee = types.contains('MELEE'), ranged = types.contains('RANGED');
    if (natural) sb.write('Natural');
    if (natural && (both || melee || ranged)) sb.write(',');
    if (both) {
      if (melee) {
        sb.write('Both (Melee)');
      } else if (ranged) {
        sb.write('Both (Ranged)');
      }
    } else if (melee) {
      sb.write('Melee');
    } else if (ranged) {
      sb.write('Ranged');
    }
    if (!(natural || both || melee || ranged)) sb.write('Non-Standard');
    return sb.toString();
  }

  /// The weapons in the hand slots (the list before FP-116), for a
  /// character without equip set lines.
  List<Map<String, dynamic>> _slotWeapons() {
    final gear          = _data('gear')          as List? ?? [];
    final equippedSlots = _data('equippedSlots') as Map?  ?? {};
    final result = <Map<String, dynamic>>[];
    for (final slotKey in equippedSlots.keys) {
      final slotLower = slotKey.toString().toLowerCase();
      final isWeaponSlot = slotLower.contains('primary') ||
          slotLower.contains('secondary') ||
          slotLower.contains('off hand') ||
          slotLower.startsWith('both') ||
          slotLower.startsWith('natural') ||
          slotLower == 'unarmed';
      if (!isWeaponSlot) continue;
      final gearKey = equippedSlots[slotKey];
      if (gearKey == null) continue;
      final item = gear.where((g) => g is Map && (g['key'] == gearKey || g['name'] == gearKey)).firstOrNull;
      if (item == null) continue;
      result.add(_weaponStats(item as Map, slotKey.toString()));
    }
    return result;
  }

  /// FP-87: the character's to-hit bonuses for a weapon of [types], as
  /// Java's WeaponToken.getToHit: COMBAT|TOHIT (and TOHIT|TOHIT), then for
  /// each of the weapon's types `COMBAT|TOHIT.<type>` and `TOHIT|TYPE.<type>`
  /// (a melee line leaves out Thrown and Ranged, a ranged one Melee;
  /// Finesseable is not a type here), and COMBAT|TOHIT.Finesseable for a
  /// melee weapon that is finesseable (TYPE Finesseable, or wielded Light:
  /// Weapon Finesse). Before, only TOHIT.Melee or TOHIT.Ranged counted.
  /// No character-wide WEAPON|TOHIT (review R5, W3): Java's total takes the
  /// item's own WEAPON bonus only; a feat's or template's shows in FEATHIT
  /// and TEMPLATEHIT ([_featTemplateWeapon]), not in the total.
  int _weaponTypeTohit(List<String> types, {required bool ranged, required bool finesse}) {
    var b = _pc.getBonusTo('COMBAT', 'TOHIT') + _pc.getBonusTo('TOHIT', 'TOHIT');
    for (final t in {for (final t in types) t.toUpperCase()}) {
      if (t == 'FINESSEABLE') continue;
      if (ranged && t == 'MELEE') continue;
      if (!ranged && (t == 'THROWN' || t == 'RANGED')) continue;
      b += _pc.getBonusTo('COMBAT', 'TOHIT.$t') + _pc.getBonusTo('TOHIT', 'TYPE.$t');
    }
    if (!ranged && finesse) b += _pc.getBonusTo('COMBAT', 'TOHIT.FINESSEABLE');
    return b;
  }

  /// FP-87 W3: Java's WeaponToken FEATHIT / FEATDAMAGE / TEMPLATEHIT /
  /// TEMPLATEDAMAGE: the FEAT abilities' (or the templates') `WEAPON|<target>`,
  /// `WEAPONPROF=<prof>|<target>` and `WEAPONPROF=TYPE.<type>|<target>` for each
  /// of the proficiency's types (a ranged and melee weapon leaves out the
  /// Ranged type); FEATDAMAGE takes off WEAPON|DAMAGE-SHORTRANGE. Signed.
  /// Before, empty.
  String _featTemplateWeapon(Map<String, dynamic> w, {required bool feat, required String target}) {
    int f(String cat, String t) => feat ? _pc.featBonusTo(cat, t) : _pc.templateBonusTo(cat, t);
    final prof = (w['profKey'] as String? ?? '').toUpperCase();
    var v = f('WEAPON', target);
    if (feat && target == 'DAMAGE') v -= f('WEAPON', 'DAMAGE-SHORTRANGE');
    if (prof.isNotEmpty) v += f('WEAPONPROF=$prof', target);
    final hasBoth = w['hasBoth'] as bool? ?? false;
    for (final t in (w['profTypes'] as List?)?.cast<String>() ?? const <String>[]) {
      if (hasBoth && t.toUpperCase() == 'RANGED') continue;
      v += f('WEAPONPROF=TYPE.${t.toUpperCase()}', target);
    }
    return _signed(v);
  }

  /// FP-87: Java's WEAPONH, the unarmed strike WeaponhToken makes (types
  /// Weapon, Melee, Simple, Unarmed, Subdual, Standard, Monk, Bludgeoning;
  /// Light, so finesseable; proficiency Unarmed Strike; crit 20/x2): its
  /// attacks are the BAB cycle plus [_weaponTypeTohit] and the Unarmed
  /// Strike proficiency's bonuses. The port showed the first weapon's.
  /// Its damage is [CharacterFacadeImpl.weaponHDamageDice] (UDAM).
  String _unarmedHit() {
    const types = ['Weapon', 'Melee', 'Simple', 'Unarmed', 'Subdual', 'Standard', 'Monk', 'Bludgeoning'];
    // FP-116: without the Unarmed Strike proficiency, the game mode's
    // non-proficiency penalty, as any weapon (Java getToHit).
    final prof = (_profKeys ??= _pc.weaponProficiencyKeysLower())
        .contains('unarmed strike');
    final bonus = _weaponTypeTohit(types, ranged: false, finesse: true) +
        _pc.getWeaponTypeTohitBonus('Unarmed Strike') +
        (prof ? 0 : _pc.nonProficiencyPenalty()) +
        _pc.armorNonProficiencyToHit(); // FP-121: Java modFromArmorOnWeaponRolls
    // R1: Java's getAttackString(UNARMED): a class's UAB cycle (the 3e Monk).
    return [for (final a in _pc.attackCycle(type: 'UNARMED')) _signed(a + bonus)].join('/');
  }

  Map<String, dynamic> _weaponStats(Map item, String slot,
      {String? mode, ({List<String> types, int count, bool fixed, String damage, String size})? natural, bool secondary = false}) {
    final name = item['name'] as String? ?? '';

    // Determine melee vs ranged — check stored flag first, then dataset TYPE list.
    bool isRanged = item['isRanged'] as bool? ?? false;

    // Look up the dataset item for damage string and type list.
    String dmg = '';
    String critStr = '20/×2';
    // FP-116: Java's CRIT (the range, "19-20") and MULT (the number).
    var javaCrit = '20';
    var javaMult = 2;
    int? critRaw, multRaw;
    List<String> typeList = [];
    // FP-87: the weapon's proficiency (PROFICIENCY:WEAPON|x), for Java's
    // WEAPONPROF=<prof> TOHIT and DAMAGE bonuses (Weapon Focus and
    // Specialization); the item's key when it names none.
    var profKey = '';
    var hasProfRef = false;
    var wield = '';
    var itemRange = 0;
    try {
      final dataset = _dataset;
      if (dataset != null) {
        final dsKey = item['dsKey'] as String? ?? item['key'] as String? ?? name;
        for (final eq in (dataset as dynamic).equipment as List) {
          if ((eq as dynamic).getKeyName() == dsKey) {
            dmg = (eq as dynamic).getDamageString() as String? ?? '';
            // Crit range + multiplier
            try {
              final critR = (eq as dynamic).getCritRange() as int? ?? 1;
              final critM = (eq as dynamic).getCritMult()  as String? ?? '';
              final thrRange = critR <= 1 ? '20' : '${21 - critR}–20';
              critStr = critM.isNotEmpty ? '$thrRange/$critM' : thrRange;
              javaCrit = critR <= 1 ? '20' : '${21 - critR}-20';
              javaMult = int.tryParse(critM.replaceAll(RegExp(r'[^0-9]'), '')) ?? 2;
              // Review F1: the raw values, for Java's getCritToken/getMultToken.
              critRaw = (eq as dynamic).getSafeObject(CDOMObjectKey.getConstant<int>('CRITRANGE')) as int? ?? 0;
              multRaw = int.tryParse(critM.replaceAll(RegExp(r'[^0-9-]'), '')) ?? 0;
            } catch (_) {}
            typeList = ((eq as dynamic).getSafeListFor(
                ListKey.getConstant<String>('TYPE')) as List?)
                ?.cast<String>() ?? [];
            if (typeList.any((t) => t.toUpperCase() == 'RANGED')) isRanged = true;
            profKey = ((eq as dynamic).getString(StringKey.targetArea) as String?) ?? '';
            wield = ((eq as dynamic).getString(StringKey.nameText) as String?) ?? ''; // WIELD:
            itemRange = ((eq as dynamic).getRange() as int?) ?? 0; // FP-117
            hasProfRef = profKey.isNotEmpty; // FP-121: Java's ObjectKey.WEAPON_PROF
            if (profKey.isEmpty) profKey = dsKey;
            break;
          }
        }
      }
    } catch (_) {}
    // FP-116: a natural weapon is its NATURALATTACKS definition (no data item).
    if (natural != null) {
      typeList = [...natural.types];
      dmg = natural.damage;
      isRanged = typeList.any((t) => t.toLowerCase() == 'ranged') && !typeList.any((t) => t.toLowerCase() == 'melee');
      if (profKey.isEmpty || profKey == (item['dsKey'] ?? item['key'] ?? name)) profKey = _naturalBaseName(name);
    }
    // FP-116: Java getExpandedWeapons' two rows of a melee and ranged weapon.
    final hasBoth = typeList.any((t) => t.toLowerCase() == 'melee') && typeList.any((t) => t.toLowerCase() == 'ranged');
    if (mode == 'melee') {
      typeList = [
        for (final t in typeList) if (t.toLowerCase() != 'ranged' && t.toLowerCase() != 'thrown') t,
        if (!typeList.any((t) => t.toLowerCase() == 'both')) 'Both',
      ];
      isRanged = false;
    } else if (mode == 'thrown') {
      typeList = [
        for (final t in typeList) if (t.toLowerCase() != 'melee') t,
        for (final t in const ['Ranged', 'Thrown', 'Both'])
          if (!typeList.any((x) => x.toLowerCase() == t.toLowerCase())) t,
      ];
      isRanged = true;
    }

    // Attack = BAB + the TOHIT bonuses (FP-65 D1: STR / DEX are the stat
    // lines' own TOHIT bonuses in them).
    final bab     = _pc.getBABAsInt();
    // FP-75 rework: plus this weapon's own BONUS:WEAPON (Java
    // Equipment.bonusTo), which no other line gets. The facade keeps it by the
    // gear key the slot holds.
    final ownKey = ((_data('equippedSlots') as Map?)?[slot] ?? item['key'] ?? '').toString();
    final tohitBonus = _weaponTypeTohit(typeList.isEmpty ? [isRanged ? 'Ranged' : 'Melee'] : typeList,
            ranged: isRanged, finesse: typeList.any((t) => t.toLowerCase() == 'finesseable') || wield.toLowerCase() == 'light') +
        _pc.getItemWeaponBonus(ownKey, 'TOHIT') +
        (profKey.isEmpty ? 0 : _pc.getWeaponTypeTohitBonus(profKey)); // FP-87: Java WEAPONPROF=<prof>|TOHIT
    // FP-116: Java WeaponToken: a weapon that is not natural and whose
    // proficiency the character lacks takes the game mode's penalty (-4).
    final isNatural = typeList.any((t) => t.toLowerCase() == 'natural');
    // FP-121 (from FP-85): Java getToHit, `ref == null || !hasWeaponProf`:
    // an item with no PROFICIENCY (a flask of oil) takes it too.
    final nonProf = !isNatural && (!hasProfRef ||
            !(_profKeys ??= _pc.weaponProficiencyKeysLower())
                .contains(profKey.toLowerCase()))
        ? _pc.nonProficiencyPenalty()
        : 0;
    // FP-121: Java getToHit's modFromArmorOnWeaponRolls: armour and shields
    // worn without proficiency put their armour check penalty on the attack.
    // FP-120: a natural weapon's EQSIZEPENALTY, by its size and this row's
    // types (an item's comes with its own bonuses, see the facade).
    final natSizePenalty = natural != null ? _pc.naturalSizePenaltyToHit(natural.size, typeList) : 0;
    final tohit = bab + tohitBonus + nonProf + _pc.armorNonProficiencyToHit() + natSizePenalty; // FP-65 D1: STR / DEX are the stat lines' TOHIT bonuses

    // FP-87: as Java's WeaponToken.getToHit, the attacks are the base attack
    // bonus's cycle (getAttackString(MELEE, 0, WEAPONBAB)), each plus the
    // to-hit bonuses; the port counted them down from the total while above
    // 0, so a high total gave too many (Vulf: seven) and a low one too few.
    // R2: Java's BABBonus, the weapon's WEAPONBAB: its own BONUS:WEAPON
    // (Pathfinder's Flurry of Blows) and its proficiency's.
    final babBonus = _pc.getItemWeaponBonus(ownKey, 'WEAPONBAB') +
        (profKey.isEmpty ? 0 : _pc.weaponProfBonus(profKey, 'WEAPONBAB'));
    // R1: a ranged weapon has the RANGED cycle; a Monk weapon the unarmed
    // one when that has more attacks, or as many but other values (Java
    // compares the melee line with itself there, so any difference).
    var cycle = _pc.attackCycle(type: isRanged ? 'RANGED' : 'MELEE', babBonus: babBonus);
    if (!isRanged && typeList.any((t) => t.toLowerCase() == 'monk')) {
      final unarmed = _pc.attackCycle(type: 'UNARMED', babBonus: babBonus);
      final ms = cycle.map(_signed).join('/'), us = unarmed.map(_signed).join('/');
      if (us.length > ms.length || (us.length == ms.length && us != ms)) cycle = unarmed;
    }
    var attackValues = [for (final a in cycle) a + tohit - bab];
    if (natural != null && attackValues.isNotEmpty) {
      // FP-116: Java WeaponToken for a natural weapon: a secondary one at
      // -5 plus COMBAT|TOHIT-SECONDARY; its count's extra attacks at the
      // first value, then the BAB's line, or the first once more when the
      // count is fixed ('*').
      if (secondary) {
        final mod = -5 + _pc.getBonusTo('COMBAT', 'TOHIT-SECONDARY');
        attackValues = [for (final v in attackValues) v + mod];
      }
      final first = attackValues.first;
      attackValues = [
        for (var i = 1; i < natural.count; i++) first,
        ...(natural.fixed ? [first] : attackValues),
      ];
    }
    final attacks = [for (final v in attackValues) _signed(v)];

    // FP-116: Java Equipment.getEffectiveWieldCategory (WieldCategory
    // adjustForSize): the WIELD category moved one step (Light, OneHanded,
    // TwoHanded, TooLarge) for each size the item is above the character
    // (below: lighter, Light at least). A natural weapon is the
    // character's size. FP-120: one from NATURALATTACKS has its source's
    // size (Java NaturalattacksLst.process).
    final pcSize = _pc.getRaceSize().toUpperCase();
    final itemSize = natural != null ? natural.size : isNatural ? pcSize : _eqSize(item);
    const wieldSteps = {'light': 0, 'onehanded': 1, 'twohanded': 2};
    final baseWield = wieldSteps[wield.toLowerCase()];
    int? effWield;
    if (baseWield != null) {
      const letters = CharacterFacadeImpl.sizeLetters;
      final known = letters.contains(itemSize) && letters.contains(pcSize);
      effWield = (baseWield + (known ? letters.indexOf(itemSize) - letters.indexOf(pcSize) : 0)).clamp(0, 3);
    }

    // FP-121: Java Equipment.resizeItem and getEqDamage: a resized item's
    // die moves one BASEDICE step per size from the data item's, and by
    // WEAPONPROF=<prof>|DAMAGESIZE and COMBAT|DAMAGESIZE (a Small dagger 1d3).
    if (natural == null && !isNatural && dmg.isNotEmpty) {
      const letters = CharacterFacadeImpl.sizeLetters;
      final dataSize = _eqBaseSize(item);
      final diff = (letters.contains(itemSize) && letters.contains(dataSize)
              ? letters.indexOf(itemSize) - letters.indexOf(dataSize)
              : 0) +
          (profKey.isEmpty ? 0 : _pc.getBonusTo('WEAPONPROF=${profKey.toUpperCase()}', 'DAMAGESIZE')) +
          _pc.getBonusTo('COMBAT', 'DAMAGESIZE');
      dmg = _pc.adjustDamage(dmg, diff);
    }

    // Damage = base dice + the stat lines' DAMAGE (melee) + enhancement +
    // feat damage bonuses. A composite bow's STR is its BOWSTR EQMOD's
    // BONUS:WEAPON|DAMAGE|min(%CHOICE,STR), in getItemWeaponBonus below
    // (FP-65 D1 review F1: the port added STR here as well, so twice).
    int dmgMod;
    if (isRanged) {
      dmgMod = _pc.getDamageBonusRanged();
    } else {
      dmgMod = _pc.getDamageBonusMelee(); // FP-65 D1: STR is the Strength line's DAMAGE.Melee
    }
    final dmgGeneral = dmgMod; // FP-121: Java's getGeneralBonus part
    dmgMod += _pc.getItemWeaponBonus(ownKey, 'DAMAGE'); // FP-75 rework
    if (profKey.isNotEmpty) dmgMod += _pc.getWeaponTypeDamageBonus(profKey); // FP-87: WEAPONPROF=<prof>|DAMAGE
    // FP-117: the item's RANGE (a Both weapon's melee row has none).
    final baseRange = mode == 'melee' ? 0 : itemRange;
    final dmgStr = dmg.isNotEmpty
        ? (dmgMod > 0 ? '$dmg+$dmgMod' : dmgMod < 0 ? '$dmg$dmgMod' : dmg)
        : (dmgMod != 0 ? _signed(dmgMod) : '—');

    return {
      'name':     name,
      'tohit':    attacks.join('/'),
      'damage':   dmgStr,
      'dmgDice':  dmg,
      'dmgMod':   dmgMod,
      'dmgGeneral': dmgGeneral,
      'baseRange': baseRange,
      // FP-117: the type part of the row's damage, swapped for Java's at a range.
      'dmgTypePart': _pc.getBonusTo('COMBAT', isRanged ? 'DAMAGE.RANGED' : 'DAMAGE.MELEE'),
      'crit':     critStr,
      'isRanged': isRanged,
      'attackValues': attackValues, // FP-116: for the hit mode
      'light': effWield == 0 || typeList.any((t) => t.toLowerCase() == 'light'),
      // FP-121: for Java's getDamage in each hand mode (_damageIn).
      'isMelee': typeList.any((t) => t.toLowerCase() == 'melee'),
      'twoHanded': effWield != null && effWield >= 2,
      'outsized': effWield == 3,
      'statMelee': _pc.getStatBonusTo('COMBAT', 'DAMAGE.MELEE'),
      'naturalSecondary': natural != null && secondary,
      'pcSize': pcSize,
      'effWield': effWield,
      'size': itemSize,
      'natural': natural != null || isNatural,
      'unarmed': typeList.any((t) => t.toLowerCase() == 'unarmed'),
      'type':     typeList.join('.'),
      'typeList': typeList,
      // FP-87 W3: for FEATHIT / TEMPLATEHIT.
      'profKey':  profKey,
      'profTypes': _weaponProfTypes(profKey),
      'hasBoth':  hasBoth,
      'javaCrit': javaCrit,
      'wield':    wield,
      'javaMult': javaMult,
      'critRaw':  critRaw,
      'multRaw':  multRaw,
      'ownKey':   ownKey,
      'natCount': natural?.count ?? 1,
      'natFixed': natural?.fixed ?? false,
    };
  }

  /// FP-87 W3: the TYPE list of the weapon proficiency [profKey].
  List<String> _weaponProfTypes(String profKey) {
    if (profKey.isEmpty) return const [];
    try {
      for (final p in (_dataset as dynamic).weaponProfs as List) {
        if ((p as dynamic).getKeyName().toString().toLowerCase() == profKey.toLowerCase()) {
          return [for (final t in (p as dynamic).getSafeListFor(ListKey.getConstant<String>('TYPE')) as List) t.toString()];
        }
      }
    } catch (_) {}
    return const [];
  }

  // ─── SKILLSIT tokens: SKILLSIT.N / .NAME / .TOTAL / .RANK / .ABILITY etc. ──

  /// FP-84: Java SkillModifier.modifier: the key stat's modifier, the
  /// skill's bonuses and its armour check penalty.
  int _skillModifier(Map<String, dynamic> sk, String skName, String skKey) {
    final s = sk['skill'];
    // FP-84 (review N2): the facade's, the one the Skills tab shows.
    if (s is Skill) return _pc.getSkillModifier(s);
    return _pc.getStatModByAbb(_skillAbility(sk)) +
        _pc.getSkillBonus(skName, skKey) +
        _pc.getSkillArmorCheck(s);
  }

  List<({Map<String, dynamic> sk, Skill? skill, String? sit, double bonus})>? _skillSitCache;

  /// FP-107: Java SkillSitToken's list (and count("SKILLSIT")): each skill
  /// of [_allSkills], then each of its situations (sorted) whose
  /// BONUS:SITUATION total is not 0 ("Survival (Find or follow tracks)").
  /// Before, the skills alone.
  List<({Map<String, dynamic> sk, Skill? skill, String? sit, double bonus})> _skillSitEntries() {
    if (_skillSitCache != null) return _skillSitCache!;
    final out = <({Map<String, dynamic> sk, Skill? skill, String? sit, double bonus})>[];
    for (final sk in _allSkills()) {
      final s = sk['skill'];
      final skill = s is Skill ? s : null;
      out.add((sk: sk, skill: skill, sit: null, bonus: 0));
      if (skill == null) continue;
      for (final sit in _pc.getSkillSituations(skill)) {
        final b = _pc.getSituationBonus(skill, sit);
        if (b > 0.01 || b < -0.01) out.add((sk: sk, skill: skill, sit: sit, bonus: b));
      }
    }
    return _skillSitCache = out;
  }

  /// FP-107: Java QualifiedName.qualifiedName: the skill's output name, with
  /// its choices sorted in brackets when it has any ("Speak Language(Common)").
  String _qualifiedSkillName(Map<String, dynamic> sk) {
    final s = sk['skill'];
    final skKey = sk['key'] as String? ?? '';
    final out = s is Skill ? s.getDisplayName() : (sk['name'] as String? ?? '');
    final assoc = ((_data('skillAssociations') as Map?)?[skKey] as List?)?.cast<String>().toList();
    if (assoc == null || assoc.isEmpty) return out;
    assoc.sort();
    return '$out(${assoc.join(', ')})';
  }

  /// FP-91: SKILLPOINTS[.TOTAL|.USED|.UNUSED[.classNum]], as Java's
  /// SkillpointsToken: UNUSED is the sum of the classes' pools above 0,
  /// USED what the ranks cost, TOTAL both. With a class number, that class
  /// only (the classes in the order taken). The sheet's block was empty.
  String _skillPoints(List<String> parts) {
    final what = parts.length > 1 ? parts[1].toUpperCase() : 'TOTAL';
    final classNum = parts.length > 2 ? int.tryParse(parts[2]) : null;
    final pools = _pc.skillPoolsNow();
    final classes = pools.keys.toList();
    if (classNum != null && (classNum < 0 || classNum >= classes.length)) return '0';
    int unused() => classNum != null
        ? (pools[classes[classNum]]! > 0 ? pools[classes[classNum]]! : 0)
        : pools.values.fold<int>(0, (a, p) => a + (p > 0 ? p : 0));
    int used() => classNum != null ? _pc.getSkillPointsSpentFor(classes[classNum]) : _pc.getSkillPointsSpent();
    return switch (what) {
      'USED' => '${used()}',
      'UNUSED' => '${unused()}',
      _ => '${used() + unused()}',
    };
  }

  String _skillSit(List<String> parts) {
    if (parts.length < 2) return '';
    final idx = int.tryParse(parts[1]);
    if (idx == null) return '';
    final entries = _skillSitEntries();
    // The last of the entries (skills and their situations). Java
    // (SkillSitToken.java:111) compares the index, which walks the entries,
    // with the number of skills, so a loop that stops at the last item drops
    // the trailing entries (JB-34; copied only for the measure's count).
    final jb34 = loop?.javaBugs.contains('JB-34') ?? false;
    _lastOrPast(idx, jb34 ? _allSkills().length : entries.length);
    if (idx < 0 || idx >= entries.length) return '';
    final e = entries[idx];
    final sk = e.sk;
    final skName = sk['name'] as String? ?? '';
    final skill = e.skill;
    // FP-107: as Java SkillSitToken: NAME the qualified output name (before,
    // the key: "Craft ~ Alchemy"), with " (situation)" for a situation; RANK
    // the total rank (SKILLRANK bonuses, capped), as a float ("4.0"); TOTAL
    // its whole part + MOD; MOD SkillModifier.modifier (FP-84), MISC that
    // less the stat, each + the situation's bonus. SKILLSIT.n alone: NAME.
    final name = _qualifiedSkillName(sk) + (e.sit != null ? ' (${e.sit})' : '');
    if (parts.length == 2) return name;
    final totalRank = skill != null ? _pc.getSkillTotalRank(skill) : _pc.getSkillRanks(sk).toDouble();
    final statMod = skill != null
        ? (skill.getKeyStatAbb().isEmpty ? 0 : _pc.getStatModByAbb(skill.getKeyStatAbb()))
        : _pc.getStatModByAbb(_skillAbility(sk));
    final sitBonus = e.bonus;
    final mod = (skill != null
            ? _pc.getSkillModifier(skill)
            : _skillModifier(sk, skName, sk['key'] as String? ?? skName)) +
        sitBonus;
    switch (parts[2]) {
      case 'NAME':      return name;
      case 'TOTAL':     return (totalRank.toInt() + mod).toInt().toString();
      case 'RANK':      return totalRank.toString();
      case 'ABMOD':     return statMod.toString();
      case 'MOD':       return mod.toInt().toString();
      case 'MISC':      return (mod - statMod).toInt().toString();
      case 'ABILITY':   return _skillAbility(sk);
      case 'UNTRAINED': // SkillSitToken 301: "Y" or "NO" (part 3 R1 F2; before, 1/0)
        return (skill != null && !skill.isUntrained()) ? 'NO' : 'Y';
      case 'EXCLUSIVE': return '0'; // intentional: exclusive skills not tracked
      case 'CLASSSK':   return _pc.isClassSkill(sk['key'] as String? ?? skName) ? '1' : '0';
      case 'ACPv':
        return _pc.getSkillArmorCheck(skill).toString(); // FP-84
    }
    return _stub('SKILLSIT field: ${parts.join(".")}');
  }

  String _skillAbility(Map<String, dynamic> sk) {
    try {
      final s = sk['skill'];
      if (s is Skill) {
        final abb = s.getKeyStatAbb();
        if (abb.isNotEmpty) return abb.toUpperCase();
      }
      // fallback: stat stored during _allSkills build
      final stat = sk['stat'] as String? ?? '';
      if (stat.isNotEmpty) return stat.toUpperCase();
    } catch (_) {}
    return 'DEX';
  }

  // ─── ATTACK tokens: ATTACK.MELEE / .RANGED / .GRAPPLE ─────────────────────

  String _attack(List<String> parts) {
    if (parts.length < 2) return '';
    final type = parts[1].toUpperCase();
    final sub  = parts.length > 2 ? parts[2].toUpperCase() : '';

    // FP-65 D1: as Java's AttackInfo. The total bonus is COMBAT|TOHIT and
    // COMBAT|TOHIT.<type> (the stat is the stat lines' own bonus in it);
    // STAT is the stat lines' share (getStatBonusTo), MISC the rest less the
    // size. The port added the STR or DEX modifier itself and took MISC as
    // the total less that and the BAB, so a size bonus showed twice.
    final bab = _pc.getBABAsInt();
    int totalBonus;
    int statMod;
    switch (type) {
      // FP-87 W1: Java AttackInfo.getTotalToken: TOHIT|TOHIT, TOHIT|TYPE.<type>,
      // COMBAT|TOHIT and COMBAT|TOHIT.<type>; no WEAPON|TOHIT, which only
      // weapon lines take. STAT is the stat lines' share of both.
      case 'MELEE':
      case 'RANGED':
      case 'GRAPPLE':
      case 'UNARMED':
        totalBonus = _pc.attackTotalBonus(type);
        statMod = _pc.getStatBonusTo('COMBAT', 'TOHIT.$type') + _pc.getStatBonusTo('TOHIT', 'TYPE.$type');
        break;
      case 'TOUCH':
        // Touch attacks use BAB + DEX mod, ignoring armor
        statMod  = _pc.getStatModByAbb('DEX');
        totalBonus = statMod;
        break;
      case 'RANGEDTOUCH':
        statMod  = _pc.getStatBonusTo('COMBAT', 'TOHIT.RANGED');
        totalBonus = _pc.getTohitBonusRanged();
        break;
      default:
        return _stub('ATTACK type: ${parts.join(".")}');
    }

    // FP-94 (FP-75 ac-check remark 2, 35e_Dave): Java AttackInfo.getSubToken
    // gives the bare token getAttackString(type, 0), the attack cycle of the
    // base attack bonus alone, with no stat or other to-hit bonus
    // ("+7/+2"); BASE is baseAttackBonus(), one number ("+7"). The port had
    // the total for the bare token and the cycle for BASE.
    // Java AttackInfo.getSizeToken: the size's COMBAT|TOHIT and
    // COMBAT|TOHIT.<type> (review N1: a grapple's TOHIT.GRAPPLE, Small -5).
    final sizeMod = _pc.getSizeACModifier() + (type == 'GRAPPLE' ? _pc.getSizeGrappleModifier() : 0);
    switch (sub) {
      // FP-92: the attack lines are the facade's, as every tab shows them.
      case '':         return _pc.getAttackString(type)!;
      case 'TOTAL':    return _pc.getAttackString(type, total: true)!;
      case 'BASE':     return _signed(bab);
      case 'STAT':     return _signed(statMod);
      case 'SIZE':     return _signed(sizeMod);
      case 'EPIC':     return '+0';
      // MISC attack bonus: feats like Weapon Focus. Route through accumulator.
      case 'MISC':     return _signed(totalBonus - statMod - sizeMod);
      case 'NOMAGIC.NOSTAT': return _signed(bab);
    }
    return _stub('ATTACK field: ${parts.join(".")}');
  }

  String _weaponProfs(List<String> parts) {
    // FP-167a: Java's order, by key with case ignored (WeaponProf.compareTo).
    final profs = _pc.getSortedWeaponProficiencies();
    if (parts.length < 2) return profs.join(', ');
    final idx = int.tryParse(parts[1]);
    if (idx == null || idx >= profs.length) return '';
    if (parts.length >= 3 && parts[2] == 'NAME') return profs[idx];
    return profs[idx];
  }

  // ─── Ability / feat tokens ─────────────────────────────────────────────────

  String _ability(List<String> parts) {
    // Formats:
    //   ABILITYALL.Feat.VISIBLE.0         → feat name
    //   ABILITYALL.Feat.VISIBLE.0.DESC    → description
    //   ABILITYALL.ANY.0.ASPECT=x.ASPECT.x
    if (parts.length < 3) return '';
    final cat = parts[1]; // FEAT, Feat, Special Ability, ANY, etc.

    // parts[2] may be 'VISIBLE' filter keyword or an index
    int sub = 2;
    if (parts[sub].toUpperCase() == 'VISIBLE') sub++;
    if (sub >= parts.length) return '';

    final idx = int.tryParse(parts[sub]);
    if (idx == null) return '';
    sub++;

    final catKey = (cat == 'ANY') ? null : cat;
    final refs = _abilityRefsForCat(catKey);
    if (idx >= refs.length) return '';
    final ref = refs[idx];
    final ab = ref.key;

    if (sub >= parts.length) return _displayName(ab);
    final field = parts[sub];
    sub++;

    if (field.startsWith('ASPECT=')) {
      final aspectKey = field.substring(7);
      if (sub < parts.length && parts[sub].toUpperCase() == 'ASPECT') {
        // ASPECT=X.ASPECT.Y — return aspect Y's value from this ability object
        final returnAspect = sub + 1 < parts.length ? parts[sub + 1] : aspectKey;
        final obj = _findAbilityInDataset(ref);
        if (obj != null) return _getAspectValue(obj, returnAspect);
        return '';
      }
      // ASPECT=X as filter — return the aspect X value
      final obj = _findAbilityInDataset(ref);
      if (obj != null) return _getAspectValue(obj, aspectKey);
      return _displayName(ab);
    }

    if (field.startsWith('TYPE=')) {
      if (sub < parts.length && parts[sub].toUpperCase() == 'HASASPECT') {
        // TYPE=X.HASASPECT.Y — return 'Y' if ability has aspect Y
        final aspectName = sub + 1 < parts.length ? parts[sub + 1] : '';
        final obj = _findAbilityInDataset(ref);
        if (obj != null && _getAspectValue(obj, aspectName).isNotEmpty) return 'Y';
        return '';
      }
      return _displayName(ab);
    }

    switch (field) {
      case 'NAME':    return _displayName(ab);
      case 'SOURCE':  return '';
      case 'TYPE':    return cat;
      case 'DESC': {
        final obj = _findAbilityInDataset(ref);
        if (obj != null) {
          // FP-180: the DESC entries whose PREs pass, filled (Java
          // PlayerCharacter.getDescription).
          final d = _pc.descriptionOf(obj, outputName: _templateOutputName(obj), assocs: _assocsOf(ref));
          if (d.isNotEmpty) return d;
        }
        // Fall back to DESC stored directly in the PCG ABILITY: line.
        return (_data('abilityDescs') as Map?)?[_displayName(ab)] as String? ?? '';
      }
      case 'BENEFIT': {
        final obj = _findAbilityInDataset(ref);
        if (obj != null) {
          try {
            final b = (obj as dynamic).getString(StringKey.benefit) as String?;
            if (b != null && b.isNotEmpty) return b;
          } catch (_) {}
        }
        return '';
      }
      default: return _displayName(ab);
    }
  }

  String _languages() {
    final langs = _data('languageKeys');
    if (langs is List) return langs.cast<String>().join(', ');
    return '';
  }

  List<String> _abilitiesForCat(String? cat) =>
      [for (final r in _abilityRefsForCat(cat)) r.key];

  /// The selected abilities of [cat] (all of them for null), each with the
  /// category it is held in, so it can be looked up there (FP-46).
  List<({String category, String key})> _abilityRefsForCat(String? cat) {
    final selected = _data('selectedAbilities') as Map? ?? {};
    final out = <({String category, String key})>[];
    // Case-insensitive key search — PCG files may use 'Feat', 'FEAT', etc.
    final catUpper = cat?.toUpperCase();
    for (final e in selected.entries) {
      final key = e.key as String;
      if (catUpper != null && key.toUpperCase() != catUpper) continue;
      for (final k in (e.value as List?)?.cast<String>() ?? const <String>[]) {
        out.add((category: key, key: k));
      }
      if (catUpper != null) break;
    }
    // FP-64: the abilities the character has from its race and stats, as
    // Java's ABILITYALL lists them (output visibility), after the chosen
    // ones and each once.
    final held = {for (final r in out) '${r.category.toUpperCase()}|${_displayName(r.key)}'};
    for (final e in _pc.getShownGrantedByCategory(forOutput: true).entries) {
      if (catUpper != null && e.key.toUpperCase() != catUpper) continue;
      for (final a in e.value) {
        if (held.add('${e.key.toUpperCase()}|${a.getKeyName()}')) {
          out.add((category: e.key, key: a.getKeyName()));
        }
      }
    }
    return out;
  }

  // ─── FP-70: Java's ability lists (AbilityToken and its kin) ────────────────

  /// The character's abilities as Java's AbilityToken.getAbilityList: those
  /// of [category] (its pools, e.g. "Rogue Talent" under "Special Ability";
  /// every category for null), of the given [natures], one row per ability
  /// (Java's `MapToList<Ability, CNAbility>`), its PCG lines together. An
  /// ability the data set lacks is left out, as Java's PCG reader drops it.
  /// The PCG has NORMAL and VIRTUAL lines. AUTOMATIC ones (FP-64) are those
  /// the character has from its race, its chosen abilities and the game
  /// mode's stats (CharacterFacadeImpl.getShownGrantedAbilities); those a
  /// class grants are not worked out yet.
  List<_AbRow> _abRowsFor(String? category, Set<String> natures) {
    final selected = _data('selectedAbilities') as Map? ?? const {};
    final natureOf = _data('abilityNatures') as Map? ?? const {};
    final ds = _dataset;
    final rows = <String, _AbRow>{};
    final catUp = category?.toUpperCase();
    for (final e in selected.entries) {
      final cat = e.key as String;
      if (catUp != null && cat.toUpperCase() != catUp) continue;
      for (final store in (e.value as List?)?.cast<String>() ?? const <String>[]) {
        final nature = natureOf['$cat|$store'] as String? ?? 'NORMAL';
        if (!natures.contains(nature)) continue;
        final sep = store.indexOf('|');
        final key = sep >= 0 ? store.substring(0, sep) : store;
        final ab = _findAbilityInDataset((category: cat, key: store));
        if (ab == null && ds is DataSet) continue;
        final id = '${cat.toUpperCase()}|${(ab?.getKeyName() ?? key).toLowerCase()}';
        (rows[id] ??= _AbRow(cat, key, ab))
          ..stores.add(store)
          ..storeNatures.add(nature)
          ..natures.add(nature);
      }
    }
    if (natures.contains('AUTOMATIC') || natures.contains('VIRTUAL')) {
      for (final a in _pc.getShownGrantedAbilities()) {
        // FP-130: a VIRTUAL grant's nature (Java's VFEAT lists).
        final nature = _pc.isVirtualGranted(a) ? 'VIRTUAL' : 'AUTOMATIC';
        if (!natures.contains(nature)) continue;
        final cat = a.getCategory();
        // Review N2 checked against Java: AbilityToken.getAbilityList takes
        // every category for ANY, Internal too, and only each ability's own
        // VISIBLE filters (Java's pf_goldielocks.xml lists Default, Size
        // Tracker, Base Size ~ Colossal... as Visible Automatic Internal).
        // So Internal ones stay here; the view filters them.
        if (catUp != null && cat.toUpperCase() != catUp) continue;
        final id = '${cat.toUpperCase()}|${a.getKeyName().toLowerCase()}';
        // An ability both chosen and granted is one row in both lists, as
        // Java's MapToList<Ability, CNAbility> (per-worker2, 4d8b4946).
        // FP-189: with the choices its grants gave it. A CHOOSE:NOCHOICE
        // ability's selection is "" (Java NoChoiceManager), one association:
        // ASSOCIATEDCOUNT 1, as Java's 35e_Dave (before, 0).
        final ch = _pc.grantedChoicesOf(a);
        final noChoice = a.getObject(CDOMObjectKey.getConstant<ParsedChoose>('PARSED_CHOOSE'))?.type == ChooseType.noChoice;
        (rows[id] ??= _AbRow(cat, a.getKeyName(), a))
          ..stores.add(ch.isNotEmpty ? '${a.getKeyName()}|${ch.join(',')}' : noChoice ? '${a.getKeyName()}|' : a.getKeyName())
          ..storeNatures.add(nature)
          ..natures.add(nature);
      }
    }
    // Globals.sortPObjectListByName: SORTKEY, else the name, by Collator
    // (stable here; Java's order of equal names is its hash map's).
    final list = rows.values.toList();
    final idx = [for (var i = 0; i < list.length; i++) i]
      ..sort((x, y) {
        final c = _collate(list[x].sortName, list[y].sortName);
        return c != 0 ? c : x - y;
      });
    return [for (final i in idx) list[i]];
  }

  /// Java's Collator (tertiary) for these names, near enough: case ignored
  /// first, then lower case before upper.
  static int _collate(String a, String b) {
    final c = a.toLowerCase().compareTo(b.toLowerCase());
    if (c != 0) return c;
    return b.compareTo(a);
  }

  /// Java Visibility of an ability (VISIBLE: YES, NO, DISPLAY, EXPORT).
  static String _abVisibility(Ability? a) {
    if (a == null) return 'DEFAULT';
    final v = a.getObject(CDOMObjectKey.getConstant<String>('VISIBLE'));
    switch (v) {
      case 'NO':      return 'HIDDEN';
      case 'DISPLAY': return 'DISPLAY_ONLY';
      case 'EXPORT':  return 'OUTPUT_ONLY';
      default:        return 'DEFAULT';
    }
  }

  /// Visibility.isVisibleTo for the export views VISIBLE, HIDDEN and ALL.
  static bool _abVisibleTo(String visibility, String view) => switch (view) {
        'HIDDEN' => visibility == 'HIDDEN' || visibility == 'DISPLAY_ONLY',
        'VISIBLE' => visibility == 'DEFAULT' || visibility == 'OUTPUT_ONLY',
        _ => true,
      };

  static bool _abIsType(Ability? a, String type) =>
      a != null && a.getTypes().any((t) => t.toLowerCase() == type.toLowerCase());

  /// ABILITY / ABILITYALL / ABILITYAUTO / VABILITY . category, and FEAT /
  /// FEATALL / FEATAUTO / VFEAT (category FEAT): [VISIBLE|HIDDEN|ALL]
  /// [type] index [TYPE=x] [EXCLUDETYPE=x] [KEY=x] [ASPECT=x] [.field], as
  /// Java's AbilityToken.getTokenForCategory and getRetString.
  String _abilityTok(List<String> parts) {
    final tok = parts[0];
    final isFeat = tok.startsWith('FEAT') || tok == 'VFEAT';
    final natures = switch (tok) {
      'ABILITYAUTO' || 'FEATAUTO' => const {'AUTOMATIC'},
      'VABILITY' || 'VFEAT' => const {'VIRTUAL'},
      'ABILITYALL' || 'FEATALL' => const {'NORMAL', 'AUTOMATIC', 'VIRTUAL'},
      _ => const {'NORMAL'},
    };
    var i = 1;
    String? category = 'FEAT';
    if (!isFeat) {
      if (parts.length < 2) return '';
      category = parts[1].toUpperCase() == 'ANY' ? null : parts[1];
      i = 2;
    }
    var view = (tok == 'ABILITYALL' || tok == 'FEATALL' || tok == 'VFEAT') ? 'ALL' : 'VISIBLE';
    String? abilityType;
    int? index;
    for (; i < parts.length; i++) {
      final n = int.tryParse(parts[i]);
      if (n != null) {
        index = n;
        i++;
        break;
      }
      switch (parts[i]) {
        case 'VISIBLE' || 'HIDDEN' || 'ALL': view = parts[i];
        default: abilityType = parts[i];
      }
    }
    if (index == null) return '';
    final types = <String>[], negate = <String>[];
    String? key, aspect;
    for (; i < parts.length; i++) {
      final p = parts[i];
      final ti = p.indexOf('TYPE='), xi = p.indexOf('EXCLUDETYPE=');
      if (ti >= 0 && xi < 0 && p.length > 5) {
        (p.startsWith('!') ? negate : types).addAll(p.substring(ti + 5).split(';').where((s) => s.isNotEmpty));
      } else if (xi >= 0 && p.length > 12) {
        negate.addAll(p.substring(xi + 12).split(';').where((s) => s.isNotEmpty));
      } else if (p.startsWith('KEY=')) {
        key = p.substring(4);
      } else if (p.startsWith('ASPECT=')) {
        aspect = p.substring(7);
      } else {
        break;
      }
    }
    final field = parts.sublist(i).join('.');
    final rows = _abRowsFor(category, natures).where((r) {
      if (!_abVisibleTo(_abVisibility(r.ability), view)) return false;
      if (key != null) return r.ability?.getKeyName() == key || r.key == key;
      if (abilityType != null && !_abIsType(r.ability, abilityType)) return false;
      if (types.isNotEmpty && !types.any((t) => _abIsType(r.ability, t))) return false;
      if (negate.any((t) => _abIsType(r.ability, t))) return false;
      // Java abilityMatchesAspect: has an aspect of that name (PREs not judged).
      if (aspect != null &&
          !CharacterFacadeImpl.abilityAspects(r.ability).keys.any((k) => k.toUpperCase() == aspect!.toUpperCase())) {
        return false;
      }
      return true;
    }).toList();
    _lastOrPast(index, rows.length); // AbilityToken.java:501, 593
    if (index < 0 || index >= rows.length) return '';
    return _abField(rows[index], field);
  }

  String _abField(_AbRow r, String field) {
    final a = r.ability;
    final ref = (category: r.category, key: r.stores.first);
    // Java AbilityToken.getRetString, in its order: HASINFO, INFO, then the
    // rest; aspects as Aspect.printAspect (FP-74 point 5).
    if (field.startsWith('HASINFO.')) return a != null && _abInfo(a, field.substring(8)) != null ? 'Y' : 'N';
    if (field.startsWith('INFO.')) return a == null ? '' : _abInfo(a, field.substring(5)) ?? '';
    String? aspectText(String name) =>
        a == null ? null : _pc.abilityAspectText(a, name, outputName: _templateOutputName(a), assocs: r.associations);
    final aspectNames = (CharacterFacadeImpl.abilityAspects(a).keys.toList())..sort();
    String printAspect(String name) {
      final t = aspectText(name);
      return t == null ? '' : '$name: $t';
    }
    if (field == 'ASPECT') {
      final b = StringBuffer();
      for (final n in aspectNames) {
        if (b.isNotEmpty) b.write(', ');
        b.write(printAspect(n));
      }
      return b.toString();
    }
    if (field.startsWith('ASPECT.')) {
      final key = field.substring(7);
      final n = int.tryParse(key);
      if (n != null) return n >= 0 && n < aspectNames.length ? printAspect(aspectNames[n]) : '';
      return aspectText(key) ?? '';
    }
    if (field.startsWith('HASASPECT.')) return aspectText(field.substring(10)) != null ? 'Y' : 'N';
    switch (field) {
      case '': return _abQualifiedName(r);
      case 'NAME': return a?.getDisplayName() ?? r.key;
      case 'KEY': return a?.getKeyName() ?? r.key;
      case 'TYPE': return (a?.getTypes() ?? const <String>[]).join('.').toUpperCase();
      case 'ASSOCIATED': return (_shownAssocs(r)..sort()).join(',');
      case 'ASSOCIATEDCOUNT': return r.associations.length.toString();
      case 'ASPECTCOUNT': return aspectNames.length.toString();
      // Java: SourceFormat.getFormattedString(ability, LONG (the default
      // source display), true) and SourceFormat.formatShort(ability, 8).
      case 'SOURCE': return a == null ? '' : SourceFormat.getFormattedString(a, SourceFormat.long_, true);
      case 'SOURCESHORT': return a == null ? '' : SourceFormat.formatShort(a, 8);
      case 'DESC': {
        if (a != null) {
          // FP-180: as Java PlayerCharacter.getDescription.
          final d = _pc.descriptionOf(a, outputName: _templateOutputName(a), assocs: r.associations);
          if (d.isNotEmpty) return d;
        }
        return (_data('abilityDescs') as Map?)?[r.key] as String? ?? '';
      }
      case 'BENEFIT': {
        final b = _findAbilityInDataset(ref)?.getString(StringKey.benefit);
        return b ?? '';
      }
    }
    return _abQualifiedName(r);
  }

  /// Java PlayerCharacter.getInfoToken: the INFO: pattern named [name]
  /// (case ignored), or null when the ability has none.
  static String? _abInfo(Ability a, String name) {
    String? out;
    for (final raw in a.getSafeListFor(ListKey.getConstant<String>('INFO_LIST'))) {
      final p = raw.indexOf('|');
      if (p > 0 && raw.substring(0, p).toUpperCase() == name.toUpperCase()) out = raw.substring(p + 1);
    }
    return out;
  }

  /// Java QualifiedName.qualifiedName: the output name (OUTPUTNAME, [NAME],
  /// [BASE]), then " (choices)" as the CHOOSE composes them: sorted, ", ";
  /// NOCHOICE gives "Nx" for more than one.
  String _abQualifiedName(_AbRow r) {
    final a = r.ability;
    if (a == null) return r.key;
    final display = a.getDisplayName();
    var out = a.getString(StringKey.outputName);
    if (out == null) {
      out = display;
    } else {
      if (out.toUpperCase() == '[BASE]') {
        if (!display.contains('(')) return display;
        out = display.substring(0, display.indexOf('(')).trim();
      }
      if (out.contains('[NAME]')) out = out.replaceAll('[NAME]', _preFormattedOutputName(display));
    }
    final choose = a.getObject(CDOMObjectKey.getConstant<ParsedChoose>('PARSED_CHOOSE'));
    if (choose == null) return out;
    final assoc = _shownAssocs(r);
    final String choice;
    if (choose.type == ChooseType.noChoice) {
      choice = assoc.length > 1 ? '${assoc.length}x' : '';
    } else {
      choice = (assoc.toList()..sort()).join(', ');
    }
    return choice.isEmpty ? out : '$out ($choice)';
  }

  /// FP-189: [r]'s choices as Java shows them. A CHOOSE:ABILITYSELECTION
  /// choice is an AbilitySelection, whose toString (AbilitySelection
  /// 191-203) is "Key (selection)": "NoStackChoiceFeat(Ride)" shows as
  /// "NoStackChoiceFeat (Ride)"; a key that is itself an ability
  /// ("Naturally Something (comment)") as it is.
  List<String> _shownAssocs(_AbRow r) {
    final assoc = r.associations.toList();
    final a = r.ability, ds = _dataset;
    final c = a?.getObject(CDOMObjectKey.getConstant<ParsedChoose>('PARSED_CHOOSE'));
    if (ds is! DataSet || c == null || c.type != ChooseType.unknown || !c.raw.toUpperCase().startsWith('ABILITYSELECTION')) {
      return assoc;
    }
    String shown(String s) {
      final f = ds.findDecoratedAbility('FEAT', s);
      if (f == null || f.$2.isEmpty) return s;
      return '${DataSet.undecoratedName(s, [])} (${f.$2.join(',')})';
    }
    return [for (final s in assoc) shown(s)];
  }

  /// Java's COUNT[FEATS|FEATSAUTO|VFEATS|FEATSALL(.VISIBLE|.HIDDEN|.ALL)]
  /// (BasePCCountAbilitiesTermEvaluator, onceOnly): 1 per CNAbility, that is
  /// per ability and nature (getPoolAbilities is a HashSet of CNAbility,
  /// equal by category, ability and nature), so a feat taken twice counts
  /// once (FP-74 point 5; before, each PCG line). Hidden means VISIBLE NO or
  /// DISPLAY, the rest count as visible.
  int? _countFeatsNature(String what) {
    final m = RegExp(r'^(FEATS|FEATSAUTO|VFEATS|FEATSALL)(?:\.(ALL|HIDDEN|VISIBLE))?$').firstMatch(what);
    if (m == null) return null;
    final natures = switch (m[1]) {
      'FEATSAUTO' => const {'AUTOMATIC'},
      'VFEATS' => const {'VIRTUAL'},
      'FEATSALL' => const {'NORMAL', 'AUTOMATIC', 'VIRTUAL'},
      _ => const {'NORMAL'},
    };
    final visible = m[2] != 'HIDDEN', hidden = m[2] == 'HIDDEN' || m[2] == 'ALL';
    final natureOf = _data('abilityNatures') as Map? ?? const {};
    var n = 0;
    for (final r in _abRowsFor('FEAT', natures)) {
      final h = _abVisibleTo(_abVisibility(r.ability), 'HIDDEN');
      if (h ? hidden : visible) {
        n += {for (final s in r.stores) natureOf['${r.category}|$s'] as String? ?? 'NORMAL'}.length;
      }
    }
    return n;
  }

  /// Java's count / countdistinct("ABILITIES", "KEY=v[or]KEY=v", ...): each
  /// argument a test (any of its [or] parts), all must pass; CATEGORY,
  /// NATURE, VISIBILITY, TYPE, KEY, NAME, ASPECT. countdistinct counts each
  /// ability once, count each PCG line.
  int _countAbilities(String token) {
    final distinct = token.toLowerCase().startsWith('countdistinct(');
    final args = [for (final m in RegExp(r'"([^"]*)"').allMatches(token)) m[1]!].skip(1);
    final tests = <List<(String, String)>>[];
    String? category;
    for (final arg in args) {
      final alts = <(String, String)>[];
      for (final p in arg.split('[or]')) {
        final eq = p.indexOf('=');
        if (eq < 0) continue;
        final k = p.substring(0, eq).trim().toUpperCase(), v = p.substring(eq + 1).trim();
        if (k == 'CATEGORY' && arg.split('[or]').length == 1) {
          category = v;
          continue;
        }
        alts.add((k, v));
      }
      if (alts.isNotEmpty) tests.add(alts);
    }
    var n = 0;
    final rows = _abRowsFor(category, const {'NORMAL', 'AUTOMATIC', 'VIRTUAL'});
    for (final r in rows) {
      final vis = _abVisibility(r.ability);
      bool pass((String, String) t) {
        final (k, v) = t;
        return switch (k) {
          'NATURE' => r.natures.contains(v.toUpperCase()),
          'VISIBILITY' => vis == v.toUpperCase(),
          'TYPE' => _abIsType(r.ability, v),
          'KEY' => (r.ability?.getKeyName() ?? r.key) == v,
          'NAME' => (r.ability?.getDisplayName() ?? r.key) == v,
          'ASPECT' => r.ability != null && _getAspectValue(r.ability, v).isNotEmpty,
          'CATEGORY' => r.category.toUpperCase() == v.toUpperCase(),
          _ => true,
        };
      }
      if (!tests.every((alts) => alts.any(pass))) continue;
      if (distinct) {
        n += 1;
        continue;
      }
      // FP-68: count counts the lines (Java's CNAbilities) whose own nature
      // passes the NATURE tests: an ability both chosen and granted is one
      // NORMAL line and one AUTOMATIC line, not two of each.
      for (var i = 0; i < r.stores.length; i++) {
        final nat = i < r.storeNatures.length ? r.storeNatures[i] : 'NORMAL';
        if (tests.every((alts) => !alts.any((t) => t.$1 == 'NATURE') ||
            alts.any((t) => t.$1 == 'NATURE' ? t.$2.toUpperCase() == nat : pass(t)))) {
          n++;
        }
      }
    }
    return n;
  }

  /// The ability a selected entry names: in its own category, by key
  /// (FP-46; Java keeps abilities per category, so "Eschew Materials" the
  /// feat and the sorcerer's special ability of that key are two
  /// abilities). Without a loaded DataSet there is nothing to find. Before
  /// FP-50 a dataset that was not a DataSet fell back to a search by key or
  /// display name across every category; no caller passes one.
  ///
  /// FP-70: a key the data set lacks goes through the game mode's ability
  /// migration rules for the file's VERSION, as Java's PCG reader does
  /// (AbilityMigration.getNewAbilityKey).
  /// FP-180: the choices stored on [ref]'s line ("Key|a,b"), as _AbRow's
  /// associations.
  static List<String> _assocsOf(({String category, String key}) ref) {
    final i = ref.key.indexOf('|');
    return i < 0 ? const [] : ref.key.substring(i + 1).split(',');
  }

  Ability? _findAbilityInDataset(({String category, String key}) ref) {
    final dataset = _dataset;
    if (dataset is! DataSet) return null;
    final found = dataset.findSelectedAbility(ref.category, ref.key);
    if (found != null) return found;
    final sep = ref.key.indexOf('|');
    final key = sep >= 0 ? ref.key.substring(0, sep) : ref.key;
    final version = MigrationUtils.convertVersionToNumber(
        (_data('pcgSettings') as Map?)?['VERSION'] as String?);
    final now = AbilityMigration.getNewAbilityKey(
        ref.category, key, version, _data('gameMode') as String? ?? '');
    if (now.key == key && now.category == ref.category) return null;
    return dataset.findAbility(now.category, now.key);
  }

  /// Return the value of the named ASPECT stored on [obj] ('ASPECT:Key|Value').
  String _getAspectValue(dynamic obj, String aspectName) {
    try {
      final aspects = (obj as dynamic)
          .getSafeListFor(ListKey.getConstant<String>('ASPECT_LIST')) as List?;
      if (aspects == null) return '';
      final upper = aspectName.toUpperCase();
      for (final a in aspects) {
        if (a is String) {
          final idx = a.indexOf('|');
          if (idx > 0 && a.substring(0, idx).toUpperCase() == upper) {
            return a.substring(idx + 1);
          }
        }
      }
    } catch (_) {}
    return '';
  }

  String _feat(List<String> parts) {
    if (parts.length < 3) return '';
    final idx = int.tryParse(parts[1]);
    if (idx == null) return '';
    final featRefs = _abilityRefsForCat('FEAT');
    if (idx >= featRefs.length) return '';
    final ref = featRefs[idx];
    final ab = ref.key;
    switch (parts[2]) {
      case 'NAME': return _displayName(ab);
      case 'DESC': {
        final obj = _findAbilityInDataset(ref);
        if (obj != null) {
          // FP-180: the DESC entries whose PREs pass, filled (Java
          // PlayerCharacter.getDescription).
          final d = _pc.descriptionOf(obj, outputName: _templateOutputName(obj), assocs: _assocsOf(ref));
          if (d.isNotEmpty) return d;
        }
        return (_data('abilityDescs') as Map?)?[_displayName(ab)] as String? ?? '';
      }
      case 'BENEFIT': {
        final obj = _findAbilityInDataset(ref);
        if (obj != null) {
          try {
            final b = (obj as dynamic).getString(StringKey.benefit) as String?;
            if (b != null && b.isNotEmpty) return b;
          } catch (_) {}
        }
        return '';
      }
    }
    return _displayName(ab);
  }

  // ─── Domain / template tokens ──────────────────────────────────────────────

  String _domain(List<String> parts) {
    final domains = _pc.getSelectedDomainKeys();
    if (parts.length < 3) return domains.join(', ');
    final idx = int.tryParse(parts[1]);
    if (idx == null || idx >= domains.length) return '';
    return domains[idx];
  }

  /// FP-70: Java's CharacterDisplay.getOutputVisibleTemplateList: the
  /// character's templates (TEMPLATESAPPLIED, by key; a chosen template's
  /// "|CHOSENTEMPLATE:..." is not part of its key) that the data set has,
  /// visible on export (VISIBLE YES or EXPORT), once each, sorted by key
  /// (String.compareTo, case first). COUNT[TEMPLATES] counts them too.
  List<PCTemplate> _templateRows() {
    final ds = _dataset;
    if (ds is! DataSet) return const [];
    final byKey = <String, PCTemplate>{};
    for (final raw in _pc.getAppliedTemplateKeys()) {
      final sep = raw.indexOf('|');
      final key = (sep >= 0 ? raw.substring(0, sep) : raw).trim().toLowerCase();
      final t = ds.templates.where((t) => t.getKeyName().toLowerCase() == key).firstOrNull;
      if (t == null) continue;
      final v = t.getObject(CDOMObjectKey.getConstant<String>('VISIBLE'));
      if (v == 'NO' || v == 'DISPLAY') continue;
      byKey[t.getKeyName()] = t;
    }
    // FP-74 point 6: and the templates granted by what the character has
    // (Java's template list holds both).
    for (final t in _pc.getGrantedTemplates()) {
      final v = t.getObject(CDOMObjectKey.getConstant<String>('VISIBLE'));
      if (v == 'NO' || v == 'DISPLAY') continue;
      byKey[t.getKeyName()] = t;
    }
    return byKey.values.toList()..sort((a, b) => a.getKeyName().compareTo(b.getKeyName()));
  }

  /// Java OutputNameFormatting.getOutputName (templates, classes).
  String _templateOutputName(PObject t) {
    final display = t.getDisplayName();
    var out = t.getString(StringKey.outputName);
    if (out == null) return display;
    if (out.toUpperCase() == '[BASE]' && display.contains('(')) {
      out = display.substring(0, display.indexOf('(')).trim();
    }
    return out.contains('[NAME]') ? out.replaceAll('[NAME]', _preFormattedOutputName(display)) : out;
  }

  String _template(List<String> parts) {
    if (_dataset is DataSet && parts.length >= 2) {
      // Java TemplateToken: TEMPLATE.n[.field], the output-visible templates.
      // FP-74 point 3: the fields as Java (before FP-74 only the name).
      final rows = _templateRows();
      final idx = int.tryParse(parts[1]);
      if (idx == null || idx < 0 || idx >= rows.length) return '';
      final t = rows[idx];
      final field = parts.length > 2 ? parts[2] : 'NAME';
      switch (field) {
        case 'NAME':
        case 'OUTPUTNAME':
          return _templateOutputName(t);
        case 'APPLIEDNAME':
          // Java: the FACT AppliedName, else the template's name.
          return t.getDisplayName();
        case 'SA':
          return _pc.templateSA(t);
        case 'FEAT':
          // Java: the feats the template (and its level/HD templates) gave
          // by FEAT:; the port keeps no such list ('' in every sample).
          return '';
        case 'SR':
          return _pc.templateSR(t).toString();
        case 'CR':
          return _pc.templateCR(t).toString();
        case 'DR':
          // Java: the character's whole DR (calcDR), not the template's.
          return _data('dr') as String? ?? '';
      }
      // Java getModToken: <STAT>MOD for each of the game mode's stats; any
      // other field (BONUSLIST, ...) gives ''.
      final ds = _dataset;
      for (final s in ds.stats) {
        if ('${s.getKeyName()}MOD' == field) return _pc.templateStatMod(t, s.getKeyName()).toString();
      }
      return '';
    }
    final tmpl = _pc.getAppliedTemplateKeys();
    if (parts.length < 2) return tmpl.join(', ');
    final idx = int.tryParse(parts[1]);
    if (idx == null || idx >= tmpl.length) return '';
    return tmpl[idx];
  }

  // ─── Spell system ─────────────────────────────────────────────────────────

  // Cached list of casting classes with their progression data.
  List<_SpellCls>? _spellClsCache;

  List<_SpellCls> _spellClasses() {
    if (_spellClsCache != null) return _spellClsCache!;
    final result = <_SpellCls>[];
    try {
      final dataset = _dataset;
      if (dataset == null) return _spellClsCache = result;
      // FP-185: Java getSpellClassList (6407): the race first when it has
      // innate spells (getCharacterSpells(race) not empty).
      final race = _pc.getRaceRef().get();
      if (race is CDOMObject && _pc.innateSpells().isNotEmpty) {
        result.add(_SpellCls(race.getKeyName(), race, 0, '', '', false, isRace: true));
      }
      final classLevels = _data('classLevels') as List? ?? [];
      final counts = <String, int>{};
      final order  = <String>[];
      // FP-129: first the classes a saved ADD:SPELLCASTER added at level 0
      // (Java's class list has them, the race's before the classes).
      final zero = _pc.spellcasterZeroLevelClasses;
      order.addAll(zero);
      for (final l in classLevels) {
        if (l is Map) {
          final k = l['classKey'] as String? ?? '';
          if (!order.contains(k)) order.add(k);
          counts[k] = (counts[k] ?? 0) + 1;
        }
      }
      final classes = (dataset as dynamic).classes as List? ?? [];
      for (final key in order) {
        for (final cls in classes) {
          if ((cls as dynamic).getKeyName() != key) continue;
          // FP-86 review F1: Java's getSpellClassList takes every class with
          // FACT:SpellType, in the order taken, whatever its caster level
          // (a Paladin 2 has a block with 0 slots, and is index 0 before a
          // Wizard taken after it). The port also asked for CAST tables and
          // a caster level above 0.
          final st = ((cls as dynamic).getSpellType() as String? ?? '').trim();
          if (st.isEmpty || st.toUpperCase() == 'NONE') break;
          // FP-68: the caster level as Java (class level when no
          // BONUS:CASTERLEVEL names the class, plus PCLEVEL and CL bonuses).
          // Before, the class level was added to getCasterLevel, which with
          // BONUS:CASTERLEVEL|Wizard|CL already held it (twice).
          final ownLevel = counts[key] ?? 0;
          if (ownLevel <= 0 && !zero.contains(key)) break;
          final effLevel = _pc.getCasterLevel(key);
          final stat = (cls as dynamic).getSpellStat() as String? ?? 'INT';
          final type = (cls as dynamic).getSpellType() as String? ?? '';
          // Memorizes if the MEMORIZE_SPELLS CDOMObjectKey is set to true, OR
          // if no KNOWN: rows are defined (prepared casters don't have known lists).
          bool memorizes = false;
          try {
            final mem = (cls as dynamic).getSafeObject(
                _cdkMemorize ??= _getCDKMemorize()) as bool?;
            memorizes = mem ?? true; // default true (prepared) if unspecified
          } catch (_) { memorizes = true; }
          result.add(_SpellCls(key, cls, effLevel, stat, type, memorizes));
          break;
        }
      }
    } catch (_) {}
    return _spellClsCache = result;
  }

  // Lazily cached CDOMObjectKey for MEMORIZE_SPELLS to avoid repeated lookups.
  dynamic _cdkMemorize;
  static dynamic _getCDKMemorize() {
    try {
      // Use the existing CDOMObjectKey.getConstant infrastructure
      return null; // will use try/catch path in each call
    } catch (_) { return null; }
  }

  /// SPELLLISTCLASS.N[.CASTERLEVEL|.LEVEL] as Java's SpellListClassToken
  /// (FP-86): N is the spell-class index (getSpellClassAtIndex), not the
  /// class list's; the name, the caster level (getCasterLevelForClass; the
  /// port gave the class name, cause 5), or the class level plus
  /// BONUS:PCLEVEL. CONCENTRATION is left empty (Java gives it only when the
  /// game mode has a spell base concentration).
  String _spellClass(List<String> parts) {
    final clses = _spellClasses();
    if (parts.length < 2) return clses.firstOrNull?.key ?? '';
    final idx = int.tryParse(parts[1]);
    if (idx == null) return '';
    final sc = _spellClsByIdx(idx);
    if (sc == null) return '';
    final field = parts.length > 2 ? parts[2].toUpperCase() : '';
    if (sc.isRace) {
      // FP-185 R1 (review F1): Java SpellListClassToken prints only when
      // the spell class is a PCClass (`if (aClass != null)`); for the race
      // at index 0 every field is empty.
      return '';
    }
    switch (field) {
      case 'CASTERLEVEL':
        return '${_pc.getCasterLevel(sc.key)}';
      case 'LEVEL':
        return '${_pc.spellTableLevel(sc.cls)}';
      case 'CONCENTRATION':
        return '';
    }
    final name = (sc.cls as dynamic).getDisplayName() as String? ?? '';
    return name.isNotEmpty ? name : sc.key;
  }

  String _spellClassType(List<String> parts) {
    final clses = _spellClasses();
    if (parts.length < 2) return clses.firstOrNull?.spellType ?? '';
    final idx = int.tryParse(parts[1]);
    if (idx == null || idx >= clses.length) return '';
    return clses[idx].spellType;
  }

  // SPELLLISTKNOWN.classIdx.level — spells known at level (spontaneous casters).
  // For prepared casters returns '*' (infinite — they can prepare any known spell).
  String _spellListKnown(List<String> parts) {
    if (parts.length < 3) return '0';
    final idx   = int.tryParse(parts[1]) ?? 0;
    final level = int.tryParse(parts[2]) ?? 0;
    final sc = _spellClsByIdx(idx);
    if (sc == null || sc.isRace) return '0';
    // FP-86 (ac-check): Java's getKnownForLevel reads the class's KNOWN
    // table at the class level for a prepared caster too (none: 0); the port
    // printed an infinity sign.
    try {
      final known = (sc.cls as dynamic).getKnownSlotsAt(_pc.spellTableLevel(sc.cls)) as List?;
      if (known != null && level < known.length) return known[level].toString();
    } catch (_) {}
    return '0';
  }

  // SPELLLISTCAST.classIdx.level — spell slots per day.
  String _spellListCast(List<String> parts) {
    if (parts.length < 3) return '0';
    final idx   = int.tryParse(parts[1]) ?? 0;
    final level = int.tryParse(parts[2]) ?? 0;
    final sc = _spellClsByIdx(idx);
    if (sc == null || sc.isRace) return '0';
    // FP-86: the facade's rule, the one the Spells tab shows (the table at
    // the class level, bonus spells 1 + (mod - level) / 4). Before, a copy
    // here read the table at the caster level and gave at most 1 bonus.
    // FP-89: with Java's bonus string, the domain "+1" (getCastString).
    return _pc.getCastString(sc.key, level);
  }

  // SPELLLISTMEMORIZE.classIdx — 1 if class prepares spells, 0 if spontaneous.
  String _spellListMemorize(List<String> parts) {
    if (parts.length < 2) return '0';
    final idx = int.tryParse(parts[1]) ?? 0;
    final sc = _spellClsByIdx(idx);
    return (sc?.memorizes ?? false) ? '1' : '0';
  }

  /// The spell class at Java's spell-class index (FP-86,
  /// PlayerCharacter.getSpellClassAtIndex: the classes with spells, in the
  /// order taken; FP-185: the race first when it has innate spells). Before, the index
  /// was read as the character's class list's, so a Fighter / Cleric's
  /// Cleric was block 1 where Java has 0, and SPELLLISTTYPE (already by
  /// spell class) disagreed with the others.
  _SpellCls? _spellClsByIdx(int idx) {
    final clses = _spellClasses();
    return idx >= 0 && idx < clses.length ? clses[idx] : null;
  }

  // MAXSPELLLEVEL.classIdx — highest spell level available at current level.
  String _maxSpellLevel(List<String> parts) {
    if (parts.length < 2) return '0';
    final idx = int.tryParse(parts[1]) ?? 0;
    final sc = _spellClsByIdx(idx);
    if (sc == null || sc.isRace) return '0';
    try {
      final slots = (sc.cls as dynamic).getSpellsPerDayAt(_pc.spellTableLevel(sc.cls)) as List?;
      if (slots == null || slots.isEmpty) return '0';
      // Max level is the highest index with a non-negative entry.
      for (int i = slots.length - 1; i >= 0; i--) {
        if (((slots[i] as num?)?.toInt() ?? -1) >= 0) return i.toString();
      }
    } catch (_) {}
    return '0';
  }

  // ─── Spellbook / prepared spell data ──────────────────────────────────────

  // FP-86 (ac-check): the spell books as Java's. PlayerCharacter always has
  // its two default books, "Known Spells" (0) and "Innate" (1); then come
  // the character's own books in the order read (its SPELLBOOK lines, then
  // any book a prepared spell names, as the PCG reader adds them). Before,
  // the port made a "<class> Spellbook" per spell class at 2 and up, so the
  // known block (book 0) had no spell and the memorized section printed
  // where Java prints <memorized_spells/>. The character data is not changed:
  // the books are only numbered here.

  /// Java's spell book names, by book number.
  List<String> _spellBookNames() {
    const known = 'Known Spells', innate = 'Innate';
    final names = <String>[known, innate];
    void add(String n) {
      if (n.isNotEmpty && !names.contains(n)) names.add(n);
    }
    for (final l in (_data('spellBooks') as List? ?? const [])) {
      add(EntityEncoder.decode(l.toString().split('|').first.trim()));
    }
    for (final sp in (_data('preparedSpells') as List? ?? const [])) {
      if (sp is Map) add((sp['book'] ?? defaultPreparedBook).toString());
    }
    // FP-185: the innate spells' books (Java ActiveSpellsFacet.process:
    // pc.addSpellBook, a book already there is kept where it is).
    for (final s in _pc.innateSpells()) {
      add(s.book);
    }
    return names;
  }

  /// COUNT[SPELLBOOKS]: the two default books and the character's own.
  int _countSpellbooks() => _spellBookNames().length;

  /// SPELLBOOKNAME.n (Java SpellBookNameToken): the book's name.
  String _spellBookName(List<String> parts) {
    if (parts.length < 2) return '';
    final idx = int.tryParse(parts[1]) ?? 0;
    final names = _spellBookNames();
    return idx >= 0 && idx < names.length ? names[idx] : '';
  }

  /// The spells of spell class [classGlobalIdx] in book [spellbook] at
  /// [level], as Java's getCharacterSpells (sorted by name): book 0 holds
  /// the known spells (the PCG's `BOOK:Known Spells` lines), any other book
  /// the prepared spells written to it. Book 1 (Innate) holds the race's
  /// spells, which the port does not list here.
  List<Map> _bookSpells(int classGlobalIdx, int spellbook, int level) {
    final sc = _spellClsByIdx(classGlobalIdx);
    if (sc == null) return const [];
    final names = _spellBookNames();
    if (spellbook < 0 || spellbook >= names.length) return const [];
    final book = names[spellbook];
    if (sc.isRace) {
      // FP-185: the race's innate spells in [book], all at level 0 (Java
      // getCharacterSpells(race, null, book, level); -1 is every level),
      // in Java's order ([CharacterFacadeImpl.innateSpells]).
      if (level > 0) return const [];
      return [
        for (final s in _pc.innateSpells())
          if (s.book == book)
            {'name': s.spell.getDisplayName(), 'key': s.spell.getKeyName(), 'times': s.times, 'level': 0, 'book': book, 'innate': s},
      ];
    }
    if (spellbook == 1) return const [];
    final clsName = ((sc.cls as dynamic).getDisplayName() as String? ?? '').toLowerCase();
    bool ofClass(Map s) {
      final c = (s['class'] ?? '').toString().toLowerCase();
      return c == sc.key.toLowerCase() || c == clsName;
    }
    // FP-89: book 0 also holds the spells the class knows from its whole
    // list (Java's calculateKnownSpellsForClassLevel).
    final source = spellbook == 0 ? _pc.getKnownSpellEntries() : _data('preparedSpells');
    final out = [
      for (final s in (source as List? ?? const []))
        if (s is Map &&
            ofClass(s) &&
            ((s['level'] as num?)?.toInt() ?? 0) == level &&
            (spellbook == 0 || (s['book'] ?? defaultPreparedBook).toString() == book))
          s,
    ];
    out.sort((a, b) => (a['name'] ?? '').toString().toLowerCase()
        .compareTo((b['name'] ?? '').toString().toLowerCase()));
    return out;
  }

  /// COUNT[SPELLSINBOOK.class.book.level].
  int _countSpellsInBook(int classGlobalIdx, int spellbook, int level) =>
      _bookSpells(classGlobalIdx, spellbook, level).length;

  /// SPELLMEM.class.book.level.n.FIELD, as Java's SpellMemToken (FP-86;
  /// FP-89 part 2: range, components, casting time, duration, effect,
  /// target, SR, description and the source fields, from the facade's
  /// spellFields, which the Spells tab shows too).
  Map<String, String> _spellMemData(int classGlobalIdx, int spellbook, int level, int spellIdx) {
    final list = _bookSpells(classGlobalIdx, spellbook, level);
    if (spellIdx < 0 || spellIdx >= list.length) return const {};
    final sc = _spellClsByIdx(classGlobalIdx)!;
    final entry = list[spellIdx];
    final name = (entry['name'] ?? '').toString();
    Spell? spell;
    final ds = _dataset;
    if (ds is DataSet) {
      final key = (entry['key'] ?? '').toString().toLowerCase();
      final lower = name.toLowerCase();
      for (final sp in ds.spells) {
        if (sp.getKeyName().toLowerCase() == lower ||
            sp.getDisplayName().toLowerCase() == lower ||
            sp.getKeyName().toLowerCase() == key) {
          spell = sp;
          break;
        }
      }
    }
    String str(StringKey k) => spell?.getString(k) ?? '';
    final save = str(StringKey.convertName);
    // FP-185: the loader keeps SCHOOL/SUBSCHOOL/DESCRIPTOR as written
    // ("Evocation|Divination"); Java's getListAsString joins the list with
    // ", ".
    String listStr(StringKey k) => str(k).split('|').map((x) => x.trim()).where((x) => x.isNotEmpty).join(', ');
    final school = listStr(StringKey.genre), sub = listStr(StringKey.setting), desc = listStr(StringKey.dataFormat);
    var full = school;
    if (sub.isNotEmpty && sub.toUpperCase() != 'NONE') full += ' ($sub)';
    if (desc.isNotEmpty) full += ' [$desc]';
    final times = (entry['times'] as num?)?.toInt() ?? 1;
    // FP-185: an innate spell has its own caster level and DC (Java
    // getCasterLevelForSpell, getDC with the fixed DC).
    final innate = entry['innate'];
    final innateCl = innate is InnateSpell ? _pc.innateCasterLevel(innate) : null;
    // FP-89: Java prints OutputNameFormatting.getOutputName(spell): the
    // spell's OUTPUTNAME ("Dispel Magic, Greater" for the key "Dispel Magic
    // (Greater)"). Metamagic's " [feat] " after NAME is not done yet.
    final shown = spell == null ? name : OutputNameFormatting.getOutputName(spell);
    return {
      'NAME': shown,
      'OUTPUTNAME': shown,
      'BASENAME': shown,
      'TIMES': times == -1 ? 'At Will' : '$times',
      'CASTERLEVEL': '${innateCl ?? _pc.getCasterLevel(sc.key)}',
      'DC': save.isNotEmpty && save != 'None' && save != 'No'
          ? '${innate is InnateSpell ? _pc.innateDC(innate) : _pc.getSpellSaveDC(level, sc.key)}'
          : '',
      if (innate is InnateSpell) 'TIMEUNIT': innate.timeUnit,
      'SAVEINFO': save,
      'SCHOOL': school,
      'SUBSCHOOL': sub,
      'DESCRIPTOR': desc,
      'FULLSCHOOL': full,
      // Java appends the page as is: "null" when the spell has none.
      'SOURCEPAGE': spell == null ? '' : spell.getString(StringKey.sourcePage) ?? 'null',
      'BONUSSPELL': '',
      if (spell != null) ...{
        ..._pc.spellFields(spell, classKey: sc.key, casterLevel: innateCl),
        'SOURCE': SourceFormat.getFormattedString(spell, SourceFormat.long_, true),
        'SOURCESHORT': SourceFormat.formatShort(spell, 8),
        'SOURCELINK': str(StringKey.sourceLink),
        'SOURCEWEB': str(StringKey.sourceWeb),
      },
    };
  }

  // ─── SPELL token dispatcher ────────────────────────────────────────────────

  String _spell(List<String> parts) {
    // SPELLMEM.class.spellbook.level.spell.FIELD
    if (parts.length < 6) return '';
    final classIdx   = int.tryParse(parts[1]) ?? 0;
    final spellbook  = int.tryParse(parts[2]) ?? 0;
    final level      = int.tryParse(parts[3]) ?? 0;
    final spellIdx   = int.tryParse(parts[4]) ?? 0;
    final field      = parts[5].toUpperCase();
    final data = _spellMemData(classIdx, spellbook, level, spellIdx);
    return data[field] ?? '';
  }

  // Extend COUNT[...] to handle spell book counts.
  int _countSpellsinBook(String inner) {
    // FP-185: as Java's PCCountSpellsInbookTermEvaluator and
    // countSpellsInBook (6347): the text from the 2nd character after
    // "SPELLSINBOOK" (TermUtilities.extractContentsOfBrackets at 19), split
    // at '.' (StringTokenizer: no empty parts), is class.book[.level], no
    // level being every level. So COUNT[SPELLSINBOOK0.2.0] reads ".2.0":
    // class 2, book 0, every level, as Java (base.xml.ftl's race check).
    // Before, the legacy form was read as class 0.
    if (inner.length < 13) return 0;
    final parts = [for (final p in inner.substring(13).split('.')) if (p.isNotEmpty) p];
    if (parts.length < 2) return 0;
    final classIdx = int.tryParse(parts[0]), spellbook = int.tryParse(parts[1]);
    if (classIdx == null || spellbook == null) return 0;
    if (spellbook >= _spellBookNames().length) return 0;
    if (parts.length > 2) {
      final level = int.tryParse(parts[2]);
      return level == null ? 0 : _countSpellsInBook(classIdx, spellbook, level);
    }
    var n = 0;
    for (var l = 0; l <= 9; l++) {
      n += _countSpellsInBook(classIdx, spellbook, l);
    }
    return n;
  }

  // ─── Equipment tokens ─────────────────────────────────────────────────────

  // ─── Equipment / armor / EQ tokens ───────────────────────────────────────

  // EQ.Not.Coin.NOT.Gem.N.* — all non-coin non-gem gear
  String _equipItem(List<String> parts) {
    final fromSet = _eqRowToken(parts);
    if (fromSet != null) return fromSet;
    // Detect format: EQUIP.N.FIELD  or  EQ.Not.Coin.NOT.Gem.N.FIELD
    // We normalise both to gear[idx].field
    final gear = (_data('gear') as List? ?? []).whereType<Map>().toList();
    int? idx;
    String field = '';
    if (parts.length >= 3 && int.tryParse(parts[1]) != null) {
      idx   = int.tryParse(parts[1]);
      field = parts.length > 2 ? parts[2] : 'NAME';
    } else {
      // EQ.Not.Coin.NOT.Gem.N.FIELD — find the numeric part
      for (int i = 1; i < parts.length; i++) {
        final n = int.tryParse(parts[i]);
        if (n != null) {
          idx   = n;
          field = parts.length > i + 1 ? parts[i + 1] : 'NAME';
          break;
        }
      }
    }
    if (idx == null || idx >= gear.length) return '';
    final item = gear[idx];
    return _gearField(item, field);
  }

  // ─── FP-70: equipment rows as Java's export ─────────────────────────────
  // Java EqToken: EQ[.MERGEx](.NOT|.IS|.ADD.type)*.n.FIELD over
  // pc.getEquipmentListInOutputOrder(merge): the active equipment set's
  // items (PlayerCharacter.setCalcEquipmentList, one per set line, located by
  // EquipSet.equipItem), sorted by output index (unset or 0 last), then name
  // ignoring case, merged (CoreUtility.mergeEquipmentList: MERGELOC joins the
  // same item in the same place), without those at output index -1. Before
  // FP-70 the port listed the PCG's EQUIPNAME lines, once each, by key name.

  final Map<String, List<Map<String, dynamic>>> _eqRowCache = {};

  static String _trimZeros(num n) {
    // Six places first, so a sum such as 0.02 + 6 * 0.02 is 0.14.
    final s = double.parse(n.toDouble().toStringAsFixed(6)).toString();
    if (!s.contains('.')) return s;
    final t = s.replaceFirst(RegExp(r'0+$'), '');
    return t.endsWith('.') ? t.substring(0, t.length - 1) : t;
  }

  Equipment? _eqByKey(String key) {
    final ds = _dataset;
    if (ds is! DataSet || key.isEmpty) return null;
    final lower = key.toLowerCase();
    for (final e in ds.equipment) {
      if (e.getKeyName().toLowerCase() == lower) return e;
    }
    for (final e in ds.equipment) {
      if (e.getPlainName().toLowerCase() == lower) return e;
    }
    return null;
  }

  /// The item a set line's VALUE names, as Java PCGVer2Parser
  /// parseEquipmentSetLine: the character's own item of that name (ignoring
  /// case, getEquipmentNamed), else a copy of the data item with that key.
  /// A data item's output order is that of the character's item with the
  /// data item's name, else 0 (setCalcEquipmentList); so an item a set line
  /// names by a key that is not the character's item's name sorts last.
  Map? _gearFor(List<Map> gear, String value) {
    final v = value.toLowerCase();
    Map? named(String n) {
      final l = n.toLowerCase();
      for (final g in gear) {
        if (_eqPlainName(g).toLowerCase() == l) return g;
      }
      return null;
    }
    final own = named(value);
    if (own != null) return own;
    final d = _eqByKeyOnly(v);
    if (d == null) return null;
    final plain = d.getPlainName();
    return {
      'name': plain,
      'key': d.getKeyName(),
      'cost': double.tryParse(d.getString(StringKey.cost) ?? '') ?? 0,
      'weight': d.getSafeObject(CDOMObjectKey.getConstant<double>('WEIGHT')) ?? 0,
      'outputOrder': named(plain)?['outputOrder'] ?? 0,
      'fromData': true,
    };
  }

  Equipment? _eqByKeyOnly(String lowerKey) {
    final ds = _dataset;
    if (ds is! DataSet) return null;
    for (final e in ds.equipment) {
      if (e.getKeyName().toLowerCase() == lowerKey) return e;
    }
    return null;
  }

  /// Java Equipment.getName: a customized item's own name (DATA:NAME), else
  /// the data item's name (the PCG's EQUIPNAME is read as a key, so "Blanket
  /// (Winter)" is the item "Blanket, Winter"), else the PCG's name.
  /// A natural weapon's name without Java's modified name (NaturalattacksLst
  /// setModifiedName "Natural/Primary" / "Natural/Secondary"); any other
  /// name as it is.
  static String _naturalBaseName(String name) =>
      RegExp(r'^(.*) \(Natural/(?:Primary|Secondary)\)$').firstMatch(name)?.group(1) ?? name;

  String _eqPlainName(Map g) {
    if (g['fromData'] == true) return g['name'] as String? ?? '';
    final custom = g['customName'] as String? ?? '';
    if (custom.isNotEmpty) return custom;
    final e = _eqByKey(g['key'] as String? ?? '') ?? _eqByKey(g['name'] as String? ?? '') ??
        _eqByKey(g['baseItem'] as String? ?? '');
    return e?.getPlainName() ?? g['name'] as String? ?? '';
  }

  /// Java Equipment.getOutputName (OutputNameFormatting): a customized item
  /// with its own name (DATA:NAME) is written by that name; else the data
  /// item's OUTPUTNAME ([NAME] and [BASE] as Java), else its name.
  String _eqOutputName(Map g) {
    // Java NaturalattacksLst: a natural weapon is named "Claw" with the
    // modified name "Natural/Primary"; its output name has no suffix.
    final natural = _naturalBaseName(g['name'] as String? ?? '');
    if (natural != (g['name'] as String? ?? '')) return natural;
    final base = _eqByKey(g['baseItem'] as String? ?? '') ?? _eqByKey(g['key'] as String? ?? '') ??
        _eqByKey(g['name'] as String? ?? '');
    final custom = g['customName'] as String? ?? '';
    if (custom.isNotEmpty && (base == null || custom.toLowerCase() != base.getPlainName().toLowerCase())) {
      return custom;
    }
    if (base == null) return g['name'] as String? ?? '';
    final out = base.getString(StringKey.outputName);
    final display = base.getPlainName();
    if (out == null || out.isEmpty) return display;
    if (out.toLowerCase() == '[base]' && display.contains('(')) {
      return display.substring(0, display.indexOf('(')).trim();
    }
    return out.replaceAll('[NAME]', _preFormattedOutputName(display));
  }

  /// Java OutputNameFormatting.getPreFormattedOutputName: the parts in the
  /// name's parentheses, last first ("Clothing Outfit (Formal)" -> "Formal").
  static String _preFormattedOutputName(String name) {
    final open = name.indexOf('('), close = name.lastIndexOf(')');
    if (open < 0 || close < open) return name;
    return name.substring(open + 1, close).split('/').where((p) => p.isNotEmpty).toList().reversed.join(' ');
  }

  /// A container's name as its contents' LOCATION (Java getParentName:
  /// Equipment.toString, the output name).
  String _containerName(Map g) => _eqOutputName(g);

  /// The rows, or null when the character has no equipment set lines (the
  /// old one-row-per-EQUIPNAME list then stands).
  List<Map<String, dynamic>>? _eqRows(String merge) {
    final cached = _eqRowCache[merge];
    if (cached != null) return cached;
    final data = _pc.toJson();
    final gear = (data['gear'] as List? ?? []).whereType<Map>().toList();
    final lines = EquipSets.activeLines(data);
    if (lines.isEmpty) return null;
    final byId = {for (final l in lines) l['id'] as String? ?? '': l};
    final ids = byId.keys.toList()..sort(_compareIdPath);
    final hasChildren = {for (final id in ids) EquipSets.parentOf(id)};
    final childrenOf = <String, List<String>>{};
    for (final id in ids) {
      (childrenOf[EquipSets.parentOf(id)] ??= []).add(id);
    }
    // Java getContentWeightTokenDouble: what a line holds, each at its unit
    // weight times its quantity, with what that holds in turn.
    double contentWeight(String id) {
      var w = 0.0;
      for (final c in childrenOf[id] ?? const <String>[]) {
        final cg = _gearFor(gear, byId[c]!['value'] as String? ?? '');
        final q = double.tryParse('${byId[c]!['qty'] ?? '1'}') ?? 1;
        if (cg != null) w += _eqUnitWeight(cg) * q;
        w += contentWeight(c);
      }
      return w;
    }
    final rows = <Map<String, dynamic>>[];
    for (final id in ids) {
      final line = byId[id]!;
      final value = line['value'] as String? ?? '';
      if (value.isEmpty) continue;
      final g = _gearFor(gear, value);
      if (g == null) continue;
      final qty = double.tryParse('${line['qty'] ?? '1'}') ?? 1;
      final path = id.split('.');
      String place; // equipped, carried, notCarried, contained
      Map? parent;
      if (path.length > 3) {
        final root = byId[path.take(3).join('.')]?['slot'] as String? ?? '';
        place = root.startsWith('Carried')
            ? 'carried'
            : root.startsWith('Not Carried')
                ? 'notCarried'
                : root.startsWith('Equipped')
                    ? 'carriedEquippedRoot'
                    : 'contained';
        final p = byId[EquipSets.parentOf(id)];
        if (p != null) parent = _gearFor(gear, p['value'] as String? ?? '');
      } else {
        final slot = line['slot'] as String? ?? '';
        place = slot.startsWith('Carried')
            ? 'carried'
            : slot.startsWith('Not Carried')
                ? 'notCarried'
                : 'equipped';
      }
      final equipped = place == 'equipped';
      final carried = place == 'notCarried' ? 0.0 : qty;
      final parentName = parent == null ? null : _containerName(parent);
      rows.add({
        'gear': g,
        'name': _eqPlainName(g),
        'out': _eqOutputName(g),
        'parent': parentName,
        // Java Equipment.getParentName.
        'location': parentName ?? (equipped ? 'Equipped' : carried > 0 ? 'Carried' : ''),
        'place': place,
        'slot': path.length > 3 ? '' : line['slot'] as String? ?? '', // FP-116
        'qty': qty,
        'carried': carried,
        'equipped': equipped,
        'container': hasChildren.contains(id) || (_eqByKey(g['baseItem'] as String? ?? '') ??
                _eqByKey(g['key'] as String? ?? ''))?.isContainer() == true,
        'order': (g['outputOrder'] as int?) ?? 0,
        // FP-120: Java's output sub-index (a natural weapon's place in its
        // NATURALATTACKS list), compared after the order, before the name.
        'subindex': _pc.naturalOutputSubindex(g['name'] as String? ?? ''),
        'contents': [
          for (final c in childrenOf[id] ?? const <String>[])
            if (_gearFor(gear, byId[c]!['value'] as String? ?? '') case final cg?)
              '${_trimZeros(double.tryParse('${byId[c]!['qty'] ?? '1'}') ?? 1)} ${_eqOutputName(cg)}'
        ],
        'contentWeight': contentWeight(id),
        'seq': rows.length, // FP-116: the line's place in id order
      });
    }
    // Java setCalcEquipmentList with temporary bonuses (the set's
    // USETEMPMODS): an equipped weapon a bonus is on gets a temporary copy,
    // weighing nothing, after the set's items; it is never merged. (For any
    // other item the copy takes the item's place: still one row.)
    final top = (EquipSets.entries(data)).where((e) => e['id'] == EquipSets.activeId(data)).firstOrNull;
    if (top?['useTempMods'] == true) {
      for (final t in (data['tempBonusTargets'] as List? ?? const []).cast<String>()) {
        final r = rows.where((r) => r['equipped'] == true && (r['name'] as String).toLowerCase() == t.toLowerCase())
            .firstOrNull;
        final g = r?['gear'] as Map?;
        if (r == null || g == null) continue;
        final e = _eqByKey(g['baseItem'] as String? ?? '') ?? _eqByKey(g['key'] as String? ?? '');
        if (e == null || !e.isType('Weapon')) continue;
        rows.add({...r, 'temporary': true});
      }
    }
    // CoreUtility.EQUIPMENT_COMPARATOR (stable, as Java's List.sort).
    int ord(Map r) => (r['order'] as int) == 0 ? 999 : r['order'] as int;
    final indexed = rows.asMap().entries.toList()
      ..sort((a, b) {
        var c = ord(a.value).compareTo(ord(b.value));
        if (c == 0) c = (a.value['subindex'] as int? ?? 0).compareTo(b.value['subindex'] as int? ?? 0);
        if (c == 0) c = (a.value['name'] as String).toLowerCase().compareTo((b.value['name'] as String).toLowerCase());
        if (c == 0) {
          c = (a.value['location'] as String).toLowerCase().compareTo((b.value['location'] as String).toLowerCase());
        }
        return c != 0 ? c : a.key.compareTo(b.key);
      });
    final sorted = [for (final e in indexed) e.value];
    final out = <Map<String, dynamic>>[];
    for (final r in sorted) {
      if (merge != 'MERGENONE' && r['container'] != true && r['temporary'] != true) {
        final same = out.where((o) =>
            o['container'] != true &&
            o['temporary'] != true &&
            o['name'] == r['name'] &&
            (merge == 'MERGEALL' || (o['place'] == r['place'] && o['parent'] == r['parent'])));
        if (same.isNotEmpty) {
          final o = same.first;
          o['qty'] = (o['qty'] as double) + (r['qty'] as double);
          o['carried'] = (o['carried'] as double) + (r['carried'] as double);
          // FP-116: Java's one Equipment for both lines has the location of
          // the line it met last (in id order): WEAPON.n.HAND.
          if ((r['seq'] as int) > (o['handSeq'] as int? ?? o['seq'] as int)) {
            o['handSeq'] = r['seq'];
            o['handPlace'] = r['place'];
            o['handSlot'] = r['slot'];
          }
          continue;
        }
      }
      out.add(r);
    }
    out.removeWhere((r) => r['order'] == -1);
    return _eqRowCache[merge] = out;
  }

  static const _sizeNames = {
    'F': 'Fine', 'D': 'Diminutive', 'T': 'Tiny', 'S': 'Small', 'M': 'Medium',
    'L': 'Large', 'H': 'Huge', 'G': 'Gargantuan', 'C': 'Colossal',
  };

  /// The item's size: its customization's SIZE, else the data item's, else M.
  String _eqSize(Map g) {
    final custom = g['customSize'] as String? ?? '';
    if (custom.isNotEmpty) return custom.toUpperCase();
    final e = _eqByKey(g['baseItem'] as String? ?? '') ?? _eqByKey(g['key'] as String? ?? '');
    final s = e?.getSafeObject(CDOMObjectKey.getConstant<String>('RACE_SIZE'));
    return s is String && s.isNotEmpty ? s.substring(0, 1).toUpperCase() : 'M';
  }

  /// One unit's weight as Java's WT: the data item's WT for an item as the
  /// data has it; a customized item's own (the PCG's WT).
  double _eqUnitWeight(Map g) {
    if ((g['customName'] as String? ?? '').isEmpty && (g['baseItem'] as String? ?? '').isEmpty) {
      final e = _eqByKey(g['key'] as String? ?? '') ?? _eqByKey(g['name'] as String? ?? '');
      final Object? w = e?.getSafeObject(CDOMObjectKey.getConstant<double>('WEIGHT'));
      if (w is num) return w.toDouble();
    }
    return (g['weight'] as num?)?.toDouble() ?? 0;
  }

  /// EquipSet order: the id path compared part by part as numbers.
  static int _compareIdPath(String a, String b) {
    final x = a.split('.'), y = b.split('.');
    for (var i = 0; i < x.length && i < y.length; i++) {
      final c = (int.tryParse(x[i]) ?? 0).compareTo(int.tryParse(y[i]) ?? 0);
      if (c != 0) return c;
    }
    return x.length.compareTo(y.length);
  }

  /// EQ token over the rows; null when the character has no set lines.
  String? _eqRowToken(List<String> parts) {
    var i = 1;
    var merge = 'MERGEALL';
    if (i < parts.length && parts[i].toUpperCase().contains('MERGE')) {
      final m = parts[i].toUpperCase();
      merge = m.contains('LOC') ? 'MERGELOC' : m.contains('NONE') ? 'MERGENONE' : 'MERGEALL';
      i++;
    }
    final all = _eqRows(merge);
    if (all == null) return null;
    var rows = all;
    int? idx;
    while (i < parts.length) {
      final t = parts[i].toUpperCase();
      if ((t == 'NOT' || t == 'IS' || t == 'ADD') && i + 1 < parts.length) {
        final type = parts[i + 1];
        bool isType(Map r) {
          final g = r['gear'] as Map;
          final e = _eqByKey(g['baseItem'] as String? ?? '') ?? _eqByKey(g['key'] as String? ?? '');
          return e != null && e.isType(type);
        }
        if (t == 'NOT') rows = rows.where((r) => !isType(r)).toList();
        if (t == 'IS') rows = rows.where(isType).toList();
        if (t == 'ADD') {
          // Java PlayerCharacter.addEqType (FP-74 point 5; before, ignored):
          // appends every item of the character of that type, or with a
          // parent for CONTAINED, unmerged, even one already listed. Java
          // walks its equipment facet; the port the equipment set's lines.
          rows = [
            ...rows,
            for (final r in _eqRows('MERGENONE') ?? const <Map<String, dynamic>>[])
              if (r['temporary'] != true &&
                  (isType(r) || (type.toUpperCase() == 'CONTAINED' && r['parent'] != null)))
                r,
          ];
        }
        i += 2;
        continue;
      }
      idx = int.tryParse(parts[i]);
      i++;
      break;
    }
    if (idx == null) return rows.length.toString();
    if (idx < 0 || idx >= rows.length || i >= parts.length) return '';
    final r = rows[idx];
    final g = r['gear'] as Map;
    switch (parts[i].toUpperCase()) {
      case 'NAME':
        return r['out'] as String;
      case 'LONGNAME':
        return r['name'] as String;
      case 'LOCATION':
        return r['location'] as String;
      case 'EQUIPPED':
        return r['equipped'] == true ? 'Y' : 'N';
      case 'CARRIED':
        return (r['carried'] as double).toString();
      case 'QTY':
        return _trimZeros(r['qty'] as double);
      case 'CHECKBOXES':
        final e = _eqByKey(g['baseItem'] as String? ?? '') ?? _eqByKey(g['key'] as String? ?? '');
        final base = e?.getSafeObject(CDOMObjectKey.getConstant<int>('BASE_QTY')) ?? 1;
        return _trimZeros((r['qty'] as double) * base);
      case 'COST':
        return _trimZeros((g['cost'] as num?) ?? 0);
      case 'WT':
        return r['temporary'] == true ? '0' : _trimZeros(_eqUnitWeight(g));
      case 'CONTENTSNUM':
        return (r['contents'] as List).length.toString();
      case 'CONTENTWEIGHT':
        return _trimZeros(r['contentWeight'] as double);
      case 'CONTENTS':
        // Java Equipment.getContainerContentsString: "W lbs., 1 A, 2 B".
        if (r['container'] != true) return '';
        return ['${_trimZeros(r['contentWeight'] as double)} lbs.', ...(r['contents'] as List).cast<String>()]
            .join(', ');
      case 'CHARGES':
        // Java: the remaining charges, '' when the item has none.
        final ch = g['charges'] as num?;
        return ch == null || ch < 0 ? '' : ch.toString();
      case 'MAXCHARGES':
        return '0';
      case 'SIZE':
        return _eqSize(g);
      case 'SIZELONG':
        return _sizeNames[_eqSize(g)] ?? _eqSize(g);
      case 'TYPE':
        final e = _eqByKey(g['baseItem'] as String? ?? '') ?? _eqByKey(g['key'] as String? ?? '');
        return e == null ? '' : e.getType().toUpperCase();
      default:
        return _gearField({...g, 'qty': r['qty']}, parts[i]);
    }
  }

  // ARMOR.N.* and ARMOR.EQUIPPED.N.* both use the equipped armor list.
  // The template checks ARMOR.N.NAME to see if slot N is filled, then
  // reads ARMOR.EQUIPPED.N.* for the actual values — both must use the
  // same list or empty slots appear incorrectly as filled.
  String _armorEquipped(List<String> parts) {
    if (parts.length < 2) return '';
    final equipped = _equippedArmor();
    int? idx;
    String field = 'NAME';
    if (parts[1].toUpperCase() == 'EQUIPPED') {
      idx   = parts.length > 2 ? int.tryParse(parts[2]) : null;
      field = parts.length > 3 ? parts[3] : 'NAME';
    } else {
      idx   = int.tryParse(parts[1]);
      field = parts.length > 2 ? parts[2] : 'NAME';
    }
    if (idx == null || idx >= equipped.length) {
      loop?.noMoreItems = true; // ArmorToken.java:244 (whatever existsOnly)
      return '';
    }
    return _gearField(equipped[idx], field);
  }

  List<Map> _equippedArmor() {
    final equippedSlots = _data('equippedSlots') as Map? ?? {};
    final armorSlot = equippedSlots['Armor'] as String?;
    final shieldSlot = equippedSlots['Off Hand'] as String?;
    final gear = (_data('gear') as List? ?? []).whereType<Map>().toList();
    final result = <Map>[];
    for (final item in gear) {
      final key = item['key'] as String? ?? item['name'] as String? ?? '';
      if (key == armorSlot || key == shieldSlot) result.add(item);
    }
    return result;
  }

  String _gearField(Map item, String field) {
    switch (field.toUpperCase()) {
      case 'NAME':      return item['name'] as String? ?? '';
      case 'WT':
      case 'WEIGHT':    return (item['weight'] as num?)?.toString() ?? '0';
      case 'QTY':       return (item['qty'] as num?)?.toString() ?? '1';
      case 'COST':      return (item['cost'] as num?)?.toString() ?? '0';
      case 'CARRIED':   return '1';
      case 'LOCATION': {
        final key = item['key'] as String? ?? '';
        if (key.isNotEmpty) {
          final slots = _data('equippedSlots') as Map? ?? {};
          for (final entry in slots.entries) {
            if (entry.value == key) return entry.key as String? ?? 'Equipped';
          }
        }
        return 'Carried';
      }
      case 'CHARGES':    return (item['charges'] as num?)?.toString() ?? '0';
      case 'CHECKBOXES': return '0';
      case 'NOTE':      return item['note'] as String? ?? '';
      case 'QUALITY':   return item['quality'] as String? ?? '';
      case 'SPROP':     return item['sprop'] as String? ?? '';
      case 'FUMBLERANGE': return _fumbleRange(item);
      // Armor-specific fields — look up Equipment domain object for accurate values
      case 'TOTALAC': {
        final eq = _findEquipmentObj(item);
        if (eq != null) {
          try {
            final stored = item['acBonus'] as num?;
            if (stored != null) return stored.toString();
          } catch (_) {}
        }
        return _pc.getArmorBonus().toString();
      }
      case 'MAXDEX': {
        final eq = _findEquipmentObj(item);
        if (eq != null) {
          try {
            final md = (eq as dynamic).getMaxDex() as int?;
            if (md != null) return '+$md';
          } catch (_) {}
        }
        return '';
      }
      case 'ACCHECK': {
        final eq = _findEquipmentObj(item);
        if (eq != null) {
          try { return ((eq as dynamic).getAcCheck() as int? ?? 0).toString(); } catch (_) {}
        }
        return '0';
      }
      case 'SPELLFAIL':
      case 'SPELLFAILURE':
      case 'ARCANE': {
        final eq = _findEquipmentObj(item);
        if (eq != null) {
          try { return ((eq as dynamic).getSpellFailure() as int? ?? 0).toString(); } catch (_) {}
        }
        return '0';
      }
      case 'TYPE': {
        final eq = _findEquipmentObj(item);
        if (eq != null) {
          try { return (eq as dynamic).getArmorType() as String? ?? ''; } catch (_) {}
        }
        return item['type'] as String? ?? '';
      }
      case 'PLUS':
      case 'ENHANCEMENT': return (item['plus'] as num?)?.toString() ?? '0';
      case 'MAGIC':       return ((item['plus'] as num?)?.toInt() ?? 0) > 0 ? '1' : '0';
      case 'CONTENTS':    return '0'; // no container contents tracking yet
      case 'CANEQUIP':    return '1';
      case 'EQMOD':       return item['eqmod'] as String? ?? '';
      case 'REACH':       return '5';
      case 'RANGE':       return item['range'] as String? ?? '0';
      case 'SIZE':        return item['size'] as String? ?? 'M';
      case 'LONGNAME':    return item['name'] as String? ?? '';
    }
    return _stub('GEAR field: $field');
  }

  // ─── Primary-hand weapon (WEAPONH) ───────────────────────────────────────

  String _weaponH(List<String> parts) {
    final field = parts.length > 1 ? parts[1].toUpperCase() : 'NAME';
    // FP-87: the unarmed strike's own values, as Java's WeaponhToken.
    switch (field) {
      case 'NAME':      return 'Unarmed Strike';
      case 'TOTALHIT':
      case 'BASEHIT':   return _unarmedHit();
      case 'CRIT':      return '20';
      case 'MULT':      return '2';
      case 'HAND':      return 'Primary';
      case 'ISRANGED':  return '0';
      case 'CATEGORY':  return 'Melee';
      case 'BASICDAMAGE':
        return _pc.weaponHDamageDice();
      case 'DAMAGE': {
        // FP-87: the dice (UDAM, [weaponHDamageDice]) plus the melee damage
        // bonuses and the Unarmed Strike proficiency's, as a melee weapon's.
        final dice = _pc.weaponHDamageDice();
        final mod = _pc.getDamageBonusMelee() + _pc.getWeaponTypeDamageBonus('Unarmed Strike');
        return mod > 0 ? '$dice+$mod' : mod < 0 ? '$dice$mod' : dice;
      }
    }
    final weapons = _equippedWeapons();
    if (weapons.isEmpty) return '';
    final w = weapons.first;
    switch (field) {
      case 'BASICDAMAGE':
      case 'DAMAGE':    return w['damage'] as String? ?? '';
      case 'CRIT':      return w['crit'] as String? ?? '';
      case 'MULT': {
        // Extract from crit string e.g. '20/×2'
        final crit = w['crit'] as String? ?? '20/×2';
        final slash = crit.lastIndexOf('/');
        return slash >= 0 ? crit.substring(slash + 1) : '×2';
      }
      case 'TYPE':      return w['type'] as String? ?? '';
      case 'HAND':      return 'Primary';
      case 'REACH': {
        final types = (w['typeList'] as List?)?.cast<String>() ?? [];
        return types.any((t) => t.toLowerCase() == 'reach') ? '10' : '5';
      }
      case 'SPROP':     return w['sprop'] as String? ?? '';
      case 'ISRANGED':  return (w['isRanged'] as bool? ?? false) ? '1' : '0';
      case 'CATEGORY':  return (w['isRanged'] as bool? ?? false) ? 'Ranged' : 'Melee';
    }
    return _stub('WEAPONH field: ${parts.join(".")}');
  }

  // ─── Color / length / move / pool tokens ─────────────────────────────────

  String _color(List<String> parts) {
    if (parts.length < 2) return '';
    switch (parts[1]) {
      case 'EYE':  return _pc.getEyeColor();
      case 'HAIR': return _pc.getHairColor();
      case 'SKIN': return _pc.getSkinColor();
    }
    return '';
  }

  String _length(List<String> parts) {
    if (parts.length < 2) return '';
    switch (parts[1]) {
      case 'HAIR': return _data('hairStyle') as String? ?? '';
    }
    return _stub('LENGTH field: ${parts.join(".")}');
  }

  /// MOVE.N / MOVE.N.NAME / .RATE / .SQUARES (FP-64, Java MoveToken): the
  /// character's speeds (CharacterFacadeImpl.getMovementValues), a rate in
  /// the game mode's distance unit ("20 ft.").
  String _move(List<String> parts) {
    if (parts.length < 2) return '';
    final idx = int.tryParse(parts[1]);
    final moves = _pc.getMovementValues().entries.toList();
    if (idx == null || idx < 0 || idx >= moves.length) return '';
    final m = moves[idx];
    if (parts.length < 3) return '${m.key} ${_distanceText(m.value)}';
    switch (parts[2]) {
      case 'NAME': return m.key;
      case 'RATE': return _distanceText(m.value);
      case 'SQUARES': return '${m.value ~/ 5}';
    }
    return _movementSummary();
  }

  /// MOVEMENT (Java MovementToken): "Walk 20 ft., Fly 40 ft.", empty when
  /// the character has no speed.
  String _movementSummary() => _pc.getMovementSummary();

  /// VISION / VISION.N (FP-64, Java VisionToken): all senses, or the Nth,
  /// as "Darkvision (60 ft.)", a kind without a range by its name.
  String _vision(List<String> parts) {
    final list = _pc.getVisionList();
    var from = 0, to = list.length;
    if (parts.length > 1) {
      final i = int.tryParse(parts[1]);
      if (i != null) {
        from = i < 0 ? 0 : i;
        to = i + 1;
      }
    }
    if (list.isEmpty || from >= list.length) return '';
    return [
      for (final v in list.sublist(from, to > list.length ? list.length : to))
        v.distance > 0 ? '${v.type} (${_distanceText(v.distance)})' : v.type
    ].join(', ');
  }

  /// A distance in feet in the game mode's unit set, as Java's
  /// displayDistanceInUnitSet + getDistanceUnit ("60 ft."); feet if the game
  /// mode has none.
  String _distanceText(num feet) => _pc.distanceText(feet);

  /// FAVOREDLIST — comma-separated list of favored classes.
  /// In 3.5e this is the highest-level class; in PF it can be multiple.
  String _favoredClassList() {
    // Check character data first (stored from PCG FAVOREDCLASS: tag)
    final stored = _data('favoredClass') as String? ?? '';
    if (stored.isNotEmpty) return stored;
    // Fallback: derive from class levels — highest-level class is favored
    final classLevels = _data('classLevels') as List? ?? [];
    final counts = <String, int>{};
    for (final l in classLevels) {
      if (l is Map) {
        final k = l['classKey'] as String? ?? '';
        if (k.isNotEmpty) counts[k] = (counts[k] ?? 0) + 1;
      }
    }
    if (counts.isEmpty) return '';
    // Return the class with the most levels (or first if tied)
    final top = counts.entries.reduce((a, b) => a.value >= b.value ? a : b);
    return top.key;
  }

  String _pool(List<String> parts) {
    if (parts.length < 2) return '';
    switch (parts[1]) {
      case 'COST': return _pc.getStatBuyCost().toString();
    }
    return _stub('POOL field: ${parts.join(".")}');
  }

  String _sizeToLong(String abbr) {
    const map = {
      'F': 'Fine', 'D': 'Diminutive', 'T': 'Tiny', 'S': 'Small',
      'M': 'Medium', 'L': 'Large', 'H': 'Huge', 'G': 'Gargantuan', 'C': 'Colossal',
    };
    return map[abbr.toUpperCase()] ?? abbr;
  }

  // ─── COUNT[...] ────────────────────────────────────────────────────────────

  int _count(String what) {
    final w = what.toUpperCase().trim();
    if (w == 'CLASSES' || w == 'CLASS') {
      final classLevels = _data('classLevels') as List? ?? [];
      final seen = <String>{};
      for (final l in classLevels) {
        if (l is Map) seen.add(l['classKey'] as String? ?? '');
      }
      return seen.length;
    }
    if (w == 'STATS') {
      try { return (_dataset?.stats as List?)?.length ?? _statOrder.length; }
      catch (_) { return _statOrder.length; }
    }
    if (w == 'SKILLS') return _countSkills();
    if (w == 'VISION') {
      return _pc.getVisionList().length;
    }
    if (w == 'MOVE') {
      return _pc.getMovementValues().length;
    }
    if (_dataset is DataSet) {
      final n = _countFeatsNature(w);
      if (n != null) return n;
    }
    if (w.startsWith('ABILITY.FEAT') || w == 'FEATS') {
      return _abilitiesForCat('FEAT').length;
    }
    if (w.startsWith('ABILITY.')) {
      final cat = what.split('.').skip(1).first;
      return _abilitiesForCat(cat).length;
    }
    if (w.startsWith('ABILITIES.')) {
      final cat = what.split('.').skip(1).first;
      return _abilitiesForCat(cat).length;
    }
    if (w == 'CHECKS' || w == 'SAVES') return _saveNames.length;
    if (w == 'SA') return _pc.getSpecialAbilityTimesList().length;
    if (w == 'TEMPBONUSNAMES' || w == 'TEMPBONUS') {
      return (_data('tempBonuses') as List? ?? []).length;
    }
    if (w == 'NOTES') return (_pc.getNotes().isNotEmpty) ? 1 : 0;
    if (w == 'FOLLOWERS' || w.startsWith('FOLLOWERTYPE.')) return 0;
    if (w == 'WEAPONS') return _equippedWeapons().length;
    if (w.startsWith('EQTYPE.')) {
      final type = what.substring(7).toLowerCase();
      if (type == 'weapon') return _equippedWeapons().length;
      // For other types: count gear matching the type
      final gear = (_data('gear') as List? ?? []).whereType<Map>();
      return gear.where((g) =>
          (g['type'] as String? ?? '').toLowerCase().contains(type)).length;
    }
    if (w == 'DOMAINS') return _pc.getSelectedDomainKeys().length;
    if (w == 'TEMPLATES') {
      return _dataset is DataSet ? _templateRows().length : _pc.getAppliedTemplateKeys().length;
    }
    if (w == 'GEAR' || w == 'EQUIP') {
      return (_data('gear') as List? ?? []).length;
    }
    if (w.startsWith('EQUIPMENT.')) {
      // Java PCCountEquipmentTermEvaluator: the same list as EQ (FP-70).
      final n = _eqRowToken(['EQ', ...what.substring(10).split('.')]);
      if (n != null) return int.tryParse(n) ?? 0;
      return (_data('gear') as List? ?? []).length;
    }
    if (w == 'WEAPONPROFS') return _pc.getSortedWeaponProficiencies().length;
    if (w == 'SAVES') return _saveNames.length;
    if (w == 'SPELLBOOKS') return _countSpellbooks();
    // FP-185: Java PCCountSpellRaceTermEvaluator: 1 when spell class 0 is
    // the race.
    if (w == 'SPELLRACE')  return (_spellClsByIdx(0)?.isRace ?? false) ? 1 : 0;
    if (w.startsWith('SPELLSINBOOK')) return _countSpellsinBook(what);
    if (w.startsWith('SPELLLISTCAST.')) {
      // COUNT[SPELLLISTCAST.class.level] — used for rendering spell slot boxes (☐)
      final parts = what.split('.');
      if (parts.length >= 3) {
        final slots = int.tryParse(_spellListCast(parts).split('+').first) ?? 0;
        return slots;
      }
      return 0;
    }
    // COUNT[A]+COUNT[B] compound expressions
    final plusIdx = what.indexOf('+');
    if (plusIdx > 0) {
      return _count(what.substring(0, plusIdx).trim()) +
             _count(what.substring(plusIdx + 1).trim());
    }
    // COUNT[expr]-N arithmetic — e.g. COUNT[STATS]-1
    final dashIdx = what.indexOf('-');
    if (dashIdx > 0) {
      final base = _count(what.substring(0, dashIdx));
      final sub  = int.tryParse(what.substring(dashIdx + 1).trim()) ?? 0;
      return base - sub;
    }
    return 0;
  }

  /// [token] with every `COUNT[...]` replaced by [count] of its inside and
  /// the arithmetic left worked out (+ - * / and brackets), as a whole
  /// number; null when [token] is a single term with nothing after it, or
  /// anything other than numbers and operators is left (FP-86).
  @visibleForTesting
  static String? countArithmetic(String token, int Function(String inner) count) {
    final term = RegExp(r'COUNT\[([^\]]*)\]');
    final ms = term.allMatches(token).toList();
    if (ms.isEmpty) return null;
    if (ms.length == 1 && token.substring(ms.first.end).trim().isEmpty) return null;
    final expr = token.replaceAllMapped(term, (m) => '(${count(m.group(1)!)})');
    if (!RegExp(r'^[0-9+\-*/()\s.]+$').hasMatch(expr)) return null;
    return FormulaEvaluator.evaluate(expr, const FormulaContext()).truncate().toString();
  }

  // ─── Export / meta tokens ──────────────────────────────────────────────────

  // FP-163: Java's ExportToken: EXPORT.DATE is LocalDate.now(Clock.systemUTC())
  // and EXPORT.TIME LocalTime.now(Clock.systemUTC()), each as its toString.
  // Before, the local date and the local HH:mm, so a save-and-reload check
  // saw one changed line whenever a minute turned between the two exports.
  String _export(List<String> parts) {
    if (parts.length < 2) return '';
    final now = exportClock().toUtc();
    switch (parts[1]) {
      case 'DATE':    return javaLocalDateText(now);
      case 'TIME':    return javaLocalTimeText(now);
      // FP-211a: Java's PCGenPropBundle.getVersionNumber() (ExportToken 62-64),
      // here the PCGen release the port follows, then the app's name and
      // version, from their one source (exportVersion). Before, a fixed
      // "7.0.0-alpha", so every sheet claimed a PCGen release.
      case 'VERSION': return exportVersion();
    }
    return '';
  }

  String _paperinfo(List<String> parts) {
    if (parts.length < 2) return '';
    switch (parts[1]) {
      case 'NAME':         return 'Letter';
      case 'HEIGHT':       return '11in';
      case 'WIDTH':        return '8.5in';
      case 'MARGINTOP':    return '0.5in';
      case 'MARGINBOTTOM': return '0.5in';
      case 'MARGINLEFT':   return '0.5in';
      case 'MARGINRIGHT':  return '0.5in';
    }
    return '';
  }

  String _unitset(List<String> parts) {
    if (parts.length < 2) return 'Imperial';
    switch (parts[1]) {
      case 'HEIGHTUNIT':   return 'in';
      case 'DISTANCEUNIT': return 'ft';
      case 'WEIGHTUNIT':   return 'lbs';
    }
    return '';
  }

  // ─── Biographical / misc tokens ───────────────────────────────────────────

  String _weightToken(List<String> parts) {
    // WEIGHT.<load> (LIGHT, MEDIUM, HEAVY, OVERHEAD, OFFGROUND, PUSHDRAG),
    // as Java's WeightToken: the max load times that load's multiplier, in
    // whole pounds (FP-105). Before, guessed from the STR modifier.
    if (parts.length > 1 && parts[1].toUpperCase() != 'NOUNIT') {
      return _pc.weightText(_pc.loadLimit(parts.last));
    }
    // FP-186, Java WeightToken: WEIGHT with the unit ("145 lbs."), WEIGHT.NOUNIT
    // without; both in the unit set. Before, the pounds alone.
    return _pc.weightText(_pc.getWeight(), unit: parts.length == 1);
  }

  String _goldToken(List<String> parts) {
    final sub = parts.length > 1 ? parts[1].toUpperCase() : '';
    if (sub == 'TRUNC') return _pc.getFunds().floor().toString();
    return _pc.getFunds().toStringAsFixed(2);
  }

  String _note(List<String> parts) {
    // NOTE.N.NAME or NOTE.N.VALUE — character notes stored in _data['notes']
    // We store one blob of notes text; expose it as a single entry.
    if (parts.length < 3) return '';
    final idx = int.tryParse(parts[1]) ?? 0;
    if (idx != 0) return '';
    switch (parts[2].toUpperCase()) {
      case 'NAME':  return 'Notes';
      case 'VALUE': return _pc.getNotes();
    }
    return '';
  }

  String _tempBonus(List<String> parts) {
    // TEMPBONUS.N — name of the Nth active temp bonus
    if (parts.length < 2) return '';
    final idx = int.tryParse(parts[1]) ?? -1;
    final bonuses = _data('tempBonuses') as List? ?? [];
    if (idx < 0 || idx >= bonuses.length) return '';
    final b = bonuses[idx];
    if (b is Map) return b['source'] as String? ?? '';
    return '';
  }

  /// Java SpecialAbilityToken: SPECIALABILITY[.n][.DESCRIPTION], the n-th
  /// of CharacterFacadeImpl.getSpecialAbilityTimesList (FP-74; before, the
  /// "Special Ability" abilities); DESCRIPTION is always ''.
  String _specialAbility(List<String> parts) {
    final idx = parts.length > 1 ? int.tryParse(parts[1]) ?? -1 : 0;
    if (parts.length > 2 && parts[2] == 'DESCRIPTION') return '';
    final sas = _pc.getSpecialAbilityTimesList();
    if (idx < 0 || idx >= sas.length) return '';
    return sas[idx];
  }

  /// Java SpecialListToken: the same list joined by what follows
  /// "SPECIALLIST" in the token (", " when nothing).
  String _specialList(String token) {
    var delim = token.length > 11 ? token.substring(11) : '';
    if (delim.isEmpty) delim = ', ';
    return _pc.getSpecialAbilityTimesList().join(delim);
  }

  /// Java ProhibitedListToken: for each class the character has a level
  /// in, the values of its PROHIBITED SpellProhibitors (FP-143) and of the
  /// schools chosen for it (the PCG's CLASS PROHIBITED), sorted as Java's
  /// TreeSet and joined with the text after the token's last ',' (else
  /// ","). Before, it read strings nothing stored, and joined with ", ".
  String _prohibitedList(String token) {
    final comma = token.lastIndexOf(',');
    final join = comma >= 0 ? token.substring(comma + 1) : ',';
    final classLevels = _data('classLevels') as List? ?? [];
    final prohibited = <String>{};
    final dataset = _dataset;
    if (dataset != null) {
      try {
        final counts = <String>{};
        for (final l in classLevels) {
          if (l is Map) {
            final k = l['classKey'] as String? ?? '';
            if (k.isNotEmpty) counts.add(k);
          }
        }
        for (final cls in (dataset as dynamic).classes as List) {
          final key = (cls as dynamic).getKeyName() as String? ?? '';
          if (!counts.contains(key)) continue;
          if (cls is! PCClass) continue;
          for (final sp in cls.getSafeListFor(ListKey.getConstant<SpellProhibitor>('PROHIBITED_SPELLS'))) {
            prohibited.addAll(sp.valueList);
          }
          prohibited.addAll(_pc.prohibitedSchoolsOf(cls));
        }
      } catch (_) {}
    }
    return (prohibited.toList()..sort()).join(join);
  }

  String _abilityList(List<String> parts) {
    // ABILITYLIST.CategoryName — comma-separated list of abilities in that category
    if (parts.length < 2) return '';
    final cat = parts.sublist(1).join('.');
    final abilities = _abilitiesForCat(cat);
    return abilities.map(_displayName).join(', ');
  }

  String _followerType(List<String> parts) {
    // FOLLOWERTYPE.TYPE.N.FIELD — stats for companion of TYPE at index N
    // e.g. FOLLOWERTYPE.ANIMAL COMPANION.0.NAME
    // We serve from _data('companions') list filtered by type.
    if (parts.length < 4) return '';
    // parts[1..N-2] are the type words, then idx, then field
    // Find the numeric index
    int? idx;
    int fieldStart = parts.length - 1;
    for (int i = 2; i < parts.length; i++) {
      if (int.tryParse(parts[i]) != null) {
        idx = int.tryParse(parts[i]);
        fieldStart = i + 1;
        break;
      }
    }
    if (idx == null) return '';
    final typeName = parts.sublist(1, fieldStart - 1).join(' ').toUpperCase();
    final field = parts.sublist(fieldStart).join('.').toUpperCase();
    final companions = (_data('companions') as List? ?? [])
        .whereType<Map>()
        .where((c) => (c['type'] as String? ?? '').toUpperCase() == typeName)
        .toList();
    if (idx >= companions.length) return '';
    final c = companions[idx];
    switch (field) {
      case 'NAME':         return c['name'] as String? ?? '';
      case 'RACE':         return c['race'] as String? ?? '';
      case 'HP':           return (c['hp'] as num?)?.toString() ?? '0';
      case 'INITIATIVEMOD':return (c['initiative'] as num?)?.toString() ?? '+0';
      case 'SPECIALLIST':  return c['specialList'] as String? ?? '';
      case 'CHECK.2.TOTAL':
      case 'CHECK.FORTITUDE.TOTAL': return (c['fortSave'] as num?)?.toString() ?? '+0';
      case 'CHECK.REFLEX.TOTAL':    return (c['refSave'] as num?)?.toString() ?? '+0';
      default: return '';
    }
  }

  String _eqType(List<String> parts) {
    // EQTYPE.TypeName.N.FIELD — gear filtered by type
    // e.g. EQTYPE.LightSource.ADD.Light Source.0.NAME
    //      EQTYPE.Gem.%.QTY
    if (parts.length < 2) return '';
    final typeName = parts[1].toLowerCase();
    final gear = (_data('gear') as List? ?? []).whereType<Map>().toList();
    // Filter gear by type matching
    final filtered = gear.where((g) {
      final t = (g['type'] as String? ?? '').toLowerCase();
      return t.contains(typeName);
    }).toList();
    // Find numeric index
    int? idx;
    int fieldStart = parts.length - 1;
    for (int i = 2; i < parts.length; i++) {
      if (int.tryParse(parts[i]) != null) {
        idx = int.tryParse(parts[i]);
        fieldStart = i + 1;
        break;
      }
    }
    if (idx == null || idx >= filtered.length) return '';
    final item = filtered[idx];
    final field = parts.sublist(fieldStart).join('.').toUpperCase();
    return _gearField(item, field);
  }

  /// Looks up the Equipment domain object for a gear Map entry.
  /// Returns null if the dataset or item can't be found.
  /// FP-143: Java EqToken.getFumbleRangeToken (no FUMBLERANGE code
  /// control): the first of the item's modifiers with a FUMBLERANGE, the
  /// primary head's then the alternate head's, else the item's own, else
  /// "". A customised item's modifiers are its saved list.
  String _fumbleRange(Map item) {
    final dataset = _dataset;
    if (dataset is! DataSet) return '';
    final base = (item['baseItem'] ?? item['dsKey'] ?? item['key'] ?? item['name'])?.toString() ?? '';
    final eq = dataset.equipment.where((e) => e.getKeyName() == base).firstOrNull;
    String? fr(dynamic o) => (o as dynamic)?.getString(StringKey.fumbleRange) as String?;
    final mods = {
      for (final e in dataset.equipment)
        if (e is EqModEquipment) e.getKeyName().toUpperCase(): e,
    };
    List<String> keys(String listKey) => [
          for (final k in eq?.getSafeListFor(ListKey.getConstant<String>(listKey)) ?? const []) '$k',
        ];
    final primary = item.containsKey('baseItem')
        ? [for (final k in item['eqmods'] as List? ?? const []) '$k']
        : keys('EQMOD_KEYS');
    for (final k in [...primary, ...keys('ALT_EQMOD_KEYS')]) {
      final v = fr(mods[k.toUpperCase()]);
      if (v != null) return v;
    }
    return fr(eq) ?? '';
  }

  dynamic _findEquipmentObj(Map item) {
    try {
      final dataset = _dataset;
      if (dataset == null) return null;
      final equipment = (dataset as dynamic).equipment as List? ?? [];
      final key = item['key'] as String? ?? item['name'] as String? ?? '';
      for (final eq in equipment) {
        if ((eq as dynamic).getKeyName() == key) return eq;
      }
    } catch (_) {}
    return null;
  }

  // ─── Helpers ───────────────────────────────────────────────────────────────

  String _raceName() {
    try { return (_pc.getRaceRef().get() as dynamic)?.getDisplayName() as String? ?? _pc.getRaceKey(); }
    catch (_) { return _pc.getRaceKey(); }
  }

  dynamic _data(String key) => (_pc.toJson())[key];

  String _signed(int n) => n >= 0 ? '+$n' : '$n';


  String _displayName(String stored) {
    final sep = stored.indexOf('|');
    return sep >= 0 ? stored.substring(0, sep) : stored;
  }

  /// Log a stub call and return ''. Use for tokens that should eventually
  /// produce real output so we can see which ones fire at runtime.
  String _stub(String context) {
    // ignore: avoid_print
    print('PCGen STUB: $context');
    return '';
  }

  /// Apply VAR format suffixes starting at [suffixIdx] in [parts].
  /// Handles: INTVAL (truncate), SIGN (prefix +), NOZERO (hide zero).
  String _applyVarSuffixes(List<String> parts, int suffixIdx, double val) {
    // Collect all suffix words
    final suffixes = parts.length > suffixIdx
        ? parts.sublist(suffixIdx).map((s) => s.toUpperCase()).toSet()
        : const <String>{};
    if (suffixes.contains('NOZERO') && val == 0) return '';
    final intVal = val.toInt();
    final numStr = suffixes.contains('INTVAL') ? '$intVal' : val.toString();
    if (suffixes.contains('SIGN')) {
      final n = suffixes.contains('INTVAL') ? intVal : val.round();
      return n >= 0 ? '+$n' : '$n';
    }
    // Plain INTVAL without SIGN
    if (suffixes.contains('INTVAL')) return '$intVal';
    return numStr;
  }
}

// ─── Spell class descriptor ────────────────────────────────────────────────────

class _SpellCls {
  final String  key;
  final dynamic cls;           // PCClass domain object
  final int     effectiveLevel; // caster level (including prestige bonuses)
  final String  spellStat;     // INT, WIS, CHA
  final String  spellType;     // Arcane, Divine, Psionic
  final bool    memorizes;     // true = prepared, false = spontaneous
  /// FP-185: the race, Java's spell class 0 when it has innate spells.
  final bool    isRace;
  const _SpellCls(this.key, this.cls, this.effectiveLevel,
      this.spellStat, this.spellType, this.memorizes, {this.isRace = false});
}

/// FP-70: one ability in Java's export lists, with its PCG lines
/// ("key" or "key|choice,choice").
class _AbRow {
  final String category;
  final String key;
  final Ability? ability;
  final List<String> stores = [];
  /// The natures of the row's lines (Java's CNAbility natures): NORMAL,
  /// VIRTUAL from the PCG, AUTOMATIC from the grants (FP-64).
  final Set<String> natures = {};
  /// The nature of each line in [stores], in the same order (FP-68).
  final List<String> storeNatures = [];
  _AbRow(this.category, this.key, this.ability);

  String get sortName => ability?.getString(StringKey.sortKey) ?? ability?.getDisplayName() ?? key;

  /// The choices of all its lines (APPLIEDTO), as Java's associations.
  List<String> get associations => [
        for (final s in stores)
          if (s.contains('|')) ...s.substring(s.indexOf('|') + 1).split(','),
      ];
}

/// FP-211a and R1: EXPORT.VERSION, the PCGen release the port follows, then
/// the app's name and version, for example 6.09.08 (PCGenApp 0.1.171-alpha), so
/// the sheets' "Created using PCGen |EXPORT.VERSION|" reads right. From
/// app_identity and version.dart.
String exportVersion() => '$pcgenFollowedVersion ($appDisplayName $kVersionString)';
