// Copyright 2008 (C) James Dempsey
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
// Translation of pcgen.rules.persistence.token.AbstractSpellListToken

import 'package:flutter_pcgen/src/rules/context/load_context.dart';
import 'package:flutter_pcgen/src/rules/persistence/token/abstract_token_with_separator.dart';

/// Abstract base for tokens that manage spell lists (used by class and domain
/// spell-list tokens).
///
/// Uses '|' as the separator and provides two helper methods shared by
/// concrete subclasses:
///
///   - [getMap] – collects added spell references for a set of changed lists
///     into a [TripleKey] structure grouped by prerequisite string, level, and
///     list reference.
///
///   - [processUnparse] – formats the collected spell map back into an LST
///     string fragment.
///
/// TODO: The following Java types have not yet been ported:
///   - CDOMObject (use dynamic)
///   - CDOMList<Spell>, CDOMReference<Spell>, CDOMReference<CDOMList<?>>
///   - AssociatedPrereqObject, AssociationKey.SPELL_LEVEL, AssociationKey.KNOWN
///   - AssociatedChanges<CDOMReference<Spell>>
///   - MapToList, TripleKeyMapToList
///   - context.getListContext().getChangesInList
///   - Constants.PIPE, Constants.EQUALS
///
/// Mirrors Java: AbstractSpellListToken extends AbstractTokenWithSeparator<CDOMObject>
abstract class AbstractSpellListToken
    extends AbstractTokenWithSeparator<dynamic> {
  @override
  String separator() => '|';

  // ---------------------------------------------------------------------------
  // getMap – collects spell references grouped by prereq / level / list
  // ---------------------------------------------------------------------------

  /// Builds a map of spell references grouped by (prerequisite string, level,
  /// list reference) for all [changedLists] on [obj].
  ///
  /// Returns null if the token data includes a .CLEAR directive (not
  /// supported by spell-list tokens) and emits a write-message via [context].
  ///
  /// [knownSpells] controls whether known spells (true) or class-spell-list
  /// spells (false) are collected.
  ///
  /// TODO: implement once CDOMList, AssociatedChanges, and TripleKeyMapToList
  /// are ported. Returns dynamic (representing the Java TripleKeyMapToList) for
  /// now.
  ///
  /// TODO: parameter [changedLists] to Collection<CDOMReference<CDOMList<?>>>
  dynamic getMap(
    LoadContext context,
    dynamic obj,
    Iterable<dynamic> changedLists, // TODO: CDOMReference<CDOMList<?>>
    bool knownSpells,
  ) {
    // Java logic (summarised):
    //   TripleKeyMapToList<String, Integer, CDOMReference<? extends CDOMList<?>>,
    //       CDOMReference<Spell>> map = new TripleKeyMapToList<>();
    //   for (CDOMReference listRef : changedLists) {
    //     AssociatedChanges<CDOMReference<Spell>> changes =
    //         context.getListContext().getChangesInList(getTokenName(), obj, listRef);
    //     if (!removedItems.isEmpty || changes.includesGlobalClear()) {
    //       context.addWriteMessage(getTokenName() + " does not support .CLEAR");
    //       return null;
    //     }
    //     for each added spell reference + assoc:
    //       int lvl = assoc.getAssociation(AssociationKey.SPELL_LEVEL);
    //       String prereqString = getPrerequisiteString(context, assoc.getPrerequisiteList());
    //       Boolean known = assoc.getAssociation(AssociationKey.KNOWN);
    //       if (knownSpells == isKnown) map.addToListFor(prereqString, lvl, listRef, added);
    //   }
    //   return map;
    throw UnimplementedError(
        'AbstractSpellListToken.getMap: '
        'requires CDOMList + AssociatedChanges + TripleKeyMapToList infrastructure');
  }

  // ---------------------------------------------------------------------------
  // processUnparse – formats a spell map back to LST
  // ---------------------------------------------------------------------------

  /// Formats the spell [domainMap] for a given [type] prefix and [prereqs]
  /// string into an LST [StringBuffer].
  ///
  /// List references whose LST format starts with "TYPE=" are rewritten to use
  /// the "SPELLCASTER." prefix (e.g. "TYPE=Arcane" → "SPELLCASTER.Arcane").
  ///
  /// TODO: parameter [domainMap] to TripleKeyMapToList<String, Integer,
  ///   CDOMReference<? extends CDOMList<?>>, CDOMReference<Spell>> once ported.
  StringBuffer processUnparse(
    String type,
    dynamic domainMap, // TODO: TripleKeyMapToList
    String? prereqs,
  ) {
    // Java logic (summarised):
    //   StringBuilder sb = new StringBuilder(type);
    //   for Integer level in new TreeSet<>(domainMap.getSecondaryKeySet(prereqs)):
    //     for CDOMReference list in domainMap.getTertiaryKeySet(prereqs, level):
    //       sb.append(PIPE);
    //       String lsts = list.getLSTformat(false);
    //       if (lsts.startsWith("TYPE=")) lsts = "SPELLCASTER." + lsts.substring(5);
    //       sb.append(lsts).append(EQUALS).append(level).append(PIPE);
    //       for CDOMReference<Spell> spell in domainMap.getListFor(prereqs, level, list):
    //         if (!first) sb.append(',');
    //         sb.append(spell.getLSTformat(false));
    //   if (prereqs != null) sb.append(PIPE).append(prereqs);
    //   return sb;
    throw UnimplementedError(
        'AbstractSpellListToken.processUnparse: '
        'requires TripleKeyMapToList + CDOMReference infrastructure');
  }
}
