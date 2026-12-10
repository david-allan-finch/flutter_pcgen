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
// Translation of pcgen.core.Domain

import 'package:flutter_pcgen/src/cdom/enumeration/formula_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/core/analysis/spell_level_entry.dart';
import 'package:flutter_pcgen/src/core/pcobject.dart';

/// Represents a divine domain (e.g., Fire, War, Protection).
///
/// Domains can grant bonus spells, special abilities, and feat choices
/// to divine casters who select them.
final class Domain extends PObject {
  String getLocalScopeName() => 'PC.DOMAIN';

  /// Returns the CHOOSE formula, if any (for domain-granted choices).
  dynamic getChooseInfo() =>
      getSafeObject(CDOMObjectKey.getConstant<dynamic>('CHOOSE_INFO'));

  /// Returns the SELECT formula used by CHOOSE processing.
  dynamic getSelectFormula() =>
      getSafeObject(CDOMObjectKey.getConstant<dynamic>('SELECT'));

  /// Returns the CHOOSE actors list.
  List<dynamic> getActors() =>
      getSafeListFor<dynamic>(ListKey.getConstant<dynamic>('NEW_CHOOSE_ACTOR'));

  /// Returns the formula source string used by the formula engine.
  String getFormulaSource() => getKeyName();

  /// Returns the NUM_CHOICES formula.
  dynamic getNumChoices() =>
      getSafeObject(CDOMObjectKey.getConstant<dynamic>('NUM_CHOICES'));

  // ---- Domain spells & abilities -------------------------------------------

  /// Domain spells: list of 'Level:SpellName' strings from SPELLLEVEL token.
  /// E.g. ['1:Burning Hands', '2:Produce Flame', ...] for the Fire domain.
  List<String> getDomainSpellEntries() {
    try {
      final list =
          getSafeListFor(ListKey.getConstant<String>('DOMAIN_SPELLS')) as List?;
      return list?.cast<String>() ?? const [];
    } catch (_) {
      return const [];
    }
  }

  /// Returns a sorted map of level → spell name for this domain.
  /// FP-165: an entry counts only when [qualifies] passes each of its
  /// token's PREs (none given: every entry counts).
  Map<int, String> getDomainSpellMap([bool Function(String prereq)? qualifies]) {
    final result = <int, String>{};
    for (final entry in getDomainSpellEntries()) {
      final e = SpellLevelEntry.parseLevelSpell(entry);
      if (e == null || e.spell.isEmpty) continue;
      if (qualifies != null && !e.qualifies(qualifies)) continue;
      result[e.level] = e.spell;
    }
    return result;
  }

  /// Abilities automatically granted by this domain, each with its category
  /// (`ABILITY:<category>|AUTOMATIC|<key>` tokens).
  List<({String category, String key})> getAutoGrantedAbilityRefs() {
    try {
      final list = getSafeListFor(
          ListKey.getConstant<String>('AUTO_ABILITY_REFS')) as List?;
      return [
        for (final r in list?.cast<String>() ?? const <String>[])
          if (r.contains('|'))
            (category: r.substring(0, r.indexOf('|')), key: r.substring(r.indexOf('|') + 1)),
      ];
    } catch (_) {
      return const [];
    }
  }

  /// Ability names automatically granted by this domain (ABILITY:|AUTOMATIC| tokens).
  List<String> getAutoGrantedAbilities() {
    try {
      final list =
          getSafeListFor(ListKey.getConstant<String>('AUTO_ABILITIES')) as List?;
      return list?.cast<String>() ?? const [];
    } catch (_) {
      return const [];
    }
  }
}
