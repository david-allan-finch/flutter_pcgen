// Copyright 2001 (C) Bryan McRoberts <merton_monk@yahoo.com>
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
// Translation of pcgen.core.spell.Spell

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/pcobject.dart';

/// One class spell list a spell is on, and at what level: one entry of
/// CLASSES:Bard,Cleric=1|Wizard=2 (FP-26). [classKey] is a class key, `ALL`,
/// or `TYPE=x`, as the data gives it. [prereq] is the PRE that Java attaches
/// to every entry of the token (`CLASSES:Cleric=5[PREDEITY:1,Cadic]`).
class SpellClassLevel {
  final String classKey;
  final int level;
  final String? prereq;
  const SpellClassLevel(this.classKey, this.level, [this.prereq]);

  @override
  String toString() => '$classKey=$level${prereq == null ? '' : '[$prereq]'}';
}

/// Represents a magic spell from the game rules.
///
/// Translated from pcgen.core.spell.Spell. Spells are Ungranted (cannot be
/// directly granted to PCs) and are identified by their key name.
final class Spell extends PObject {
  static final ListKey<SpellClassLevel> classLevelsKey =
      ListKey.getConstant<SpellClassLevel>('SPELL_CLASS_LIST');

  /// The class spell lists this spell is on (FP-26), in data order.
  List<SpellClassLevel> getClassLevels() => getSafeListFor(classLevelsKey);

  /// FP-89: the domain spell lists this spell is on (its DOMAINS token, as
  /// Java's spell DomainsToken: the same form as CLASSES).
  static final ListKey<SpellClassLevel> domainLevelsKey =
      ListKey.getConstant<SpellClassLevel>('SPELL_DOMAIN_LIST');

  List<SpellClassLevel> getDomainLevels() => getSafeListFor(domainLevelsKey);

  /// FP-89 part 2: the tokens Java keeps as lists on a spell (ListKey RANGE,
  /// COMPONENTS, CASTTIME, DURATION, SAVE_INFO, SPELL_RESISTANCE), by token.
  static const listTokens = <String, String>{
    'RANGE': 'SPELL_RANGE_LIST',
    'COMPS': 'SPELL_COMPONENTS_LIST',
    'CASTTIME': 'SPELL_CASTTIME_LIST',
    'CASTINGTIME': 'SPELL_CASTTIME_LIST',
    'DURATION': 'SPELL_DURATION_LIST',
    'SAVEINFO': 'SPELL_SAVEINFO_LIST',
    'SPELLRES': 'SPELL_RESISTANCE_LIST',
  };

  /// Reads one of [listTokens] as Java's spell RangeToken and the others:
  /// `|` separates entries, each token adds to the list, and `.CLEAR` first
  /// empties it. Returns the list joined as Java's getListAsString (", ").
  String applyListToken(String token, String value) {
    final key = ListKey.getConstant<String>(listTokens[token.toUpperCase()]!);
    var first = true;
    for (final t in value.split('|')) {
      if (t.isEmpty) continue;
      if (t == '.CLEAR' && first) {
        removeListFor(key);
      } else {
        addToListFor(key, t);
      }
      first = false;
    }
    return getListString(token);
  }

  /// The list of one of [listTokens], joined with ", " (Java getListAsString).
  String getListString(String token) =>
      getSafeListFor(ListKey.getConstant<String>(listTokens[token.toUpperCase()]!)).join(', ');

  /// FP-89: reads one DOMAINS: token (`DOMAINS:Good,Luck=2|Water=7`) as
  /// [applyClassesToken] reads CLASSES.
  String? applyDomainsToken(String value) =>
      _applyLevelsToken(value, domainLevelsKey, 'DOMAINS');

  /// Reads one CLASSES: token as Java's spell ClassesToken does: `|`
  /// separates levels, `,` the classes at one level, a trailing `[PRE...]`
  /// applies to every entry, level -1 takes the classes off the spell, and
  /// `.CLEARALL` empties the list. Later tokens (.MOD lines) add to the list.
  /// Returns an error text, or null when the value was read.
  String? applyClassesToken(String value) =>
      _applyLevelsToken(value, classLevelsKey, 'CLASSES');

  String? _applyLevelsToken(String value, ListKey<SpellClassLevel> listKey, String tag) {
    if (value == '.CLEARALL') {
      removeListFor(listKey);
      return null;
    }
    var body = value;
    String? prereq;
    final open = value.indexOf('[');
    if (open >= 0) {
      if (!value.endsWith(']')) return '$tag must end with ] if it has a PRE: $value';
      if (value.lastIndexOf('|') > open) return '$tag: the PRE must be at the end: $value';
      body = value.substring(0, open);
      prereq = value.substring(open + 1, value.length - 1);
      if (prereq.isEmpty) return '$tag has an empty PRE: $value';
    }
    final add = <SpellClassLevel>[];
    final remove = <String>{};
    for (final part in body.split('|')) {
      if (part.isEmpty) continue;
      final start = part.startsWith('TYPE=') ? 5 : 0;
      final eq = part.indexOf('=', start);
      if (eq < 0) return '$tag expects an =: $part';
      if (eq != part.lastIndexOf('=')) return '$tag has more than one =: $part';
      final level = int.tryParse(part.substring(eq + 1).trim());
      if (level == null) return '$tag level is not a number: $part';
      if (level < -1) return '$tag may not use a negative level: $value';
      if (level == -1 && prereq != null) return '$tag may not use -1 with a PRE: $value';
      for (final name in part.substring(0, eq).split(',')) {
        final n = name.trim();
        if (n.isEmpty) return '$tag has an empty class name: $part';
        if (level == -1) {
          remove.add(n.toLowerCase());
        } else {
          add.add(SpellClassLevel(n, level, prereq));
        }
      }
    }
    if (remove.isNotEmpty) {
      final kept = getSafeListFor(listKey)
          .where((e) => !remove.contains(e.classKey.toLowerCase()))
          .toList();
      removeListFor(listKey);
      if (kept.isNotEmpty) addAllToListFor(listKey, kept);
    }
    if (add.isNotEmpty) addAllToListFor(listKey, add);
    return null;
  }

  /// Generate LST format text for this spell.
  String getPCCText() {
    final txt = <String>[getDisplayName()];
    // Additional fields (school, range, duration, etc.) would be serialized here
    // in the full implementation using the LoadContext unparse infrastructure.
    return txt.join('\t');
  }

  @override
  bool operator ==(Object other) =>
      other is Spell &&
      getKeyName().toLowerCase() == other.getKeyName().toLowerCase();

  /// Hashcode based on key name (case-insensitive collisions are acceptable).
  @override
  int get hashCode => getKeyName().toLowerCase().hashCode;

  @override
  String toString() => getDisplayName();
}
