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

// FP-165: one entry of a SPELLLEVEL (or SPELLKNOWN) list on an object, with
// the PRE parts Java keeps on it.
//
// Java SpelllevelLst.parseTokenWithSeparator (plugin/lsttokens/
// SpelllevelLst.java 55-130) takes the PRExxx parts off the end of the token
// and subParse (132-197) gives every spell of the token all of them
// (tpr.addAllPrerequisites). AvailableSpellInputFacet puts an entry with
// PREs into ConditionallyAvailableSpellFacet (an AbstractQualifiedListFacet:
// getQualifiedSet keeps those whose PREs pass for the character, with the
// granting object as the source), and ConditionallyGrantedAvailableSpellFacet
// adds the qualified ones to the character's spell lists.
//
// The object lists hold strings: `name|level|spell` (SPELLLEVEL_CLASS,
// SPELLLEVEL_DOMAIN, SPELLKNOWN_CLASS) or `level:spell` (DOMAIN_SPELLS),
// then each PRE after a tab. Only this class writes and reads that form.

/// A list entry: the list's owner (class or domain name; empty in the
/// `level:spell` form), the spell level, the spell, and its PREs.
class SpellLevelEntry {
  final String owner;
  final int level;
  final String spell;
  final List<String> prereqs;

  const SpellLevelEntry(this.owner, this.level, this.spell, [this.prereqs = const []]);

  static const _sep = '\t';

  /// `owner|level|spell`, then the PREs.
  String format() => [('$owner|$level|$spell'), ...prereqs].join(_sep);

  /// `level:spell`, then the PREs (a domain's own DOMAIN_SPELLS).
  String formatLevelSpell() => [('$level:$spell'), ...prereqs].join(_sep);

  /// [e] in the `owner|level|spell` form; null when it is not one.
  static SpellLevelEntry? parse(String e) {
    final f = e.split(_sep);
    final p = f.first.split('|');
    final l = p.length < 3 ? null : int.tryParse(p[1]);
    if (l == null) return null;
    return SpellLevelEntry(p[0], l, p.sublist(2).join('|'), f.sublist(1));
  }

  /// [e] in the `level:spell` form; null when it is not one.
  static SpellLevelEntry? parseLevelSpell(String e) {
    final f = e.split(_sep);
    final c = f.first.indexOf(':');
    final l = c <= 0 ? null : int.tryParse(f.first.substring(0, c));
    if (l == null) return null;
    return SpellLevelEntry('', l, f.first.substring(c + 1).trim(), f.sublist(1));
  }

  /// Whether every PRE passes ([passes] judges one PRE text), as Java's
  /// PrerequisiteUtilities.passesAll on the entry.
  bool qualifies(bool Function(String prereq) passes) => prereqs.every(passes);
}
