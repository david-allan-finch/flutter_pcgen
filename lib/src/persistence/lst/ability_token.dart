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

// The ABILITY token's parts, as Java's plugin.lsttokens.AbilityLst reads
// them (pcgen-java 798dca368e): `ABILITY:<category>|<nature>|<item>|...`
// followed by PRExxx tokens that apply to every item. An item is an ability
// key (or `TYPE=`), `%LIST`, `.CLEAR` or `.CLEAR.<item>`. FP-50.

final RegExp _preToken = RegExp(r'^!?PRE[A-Z]+:');

typedef AbilityTokenParts = ({
  String category,
  String nature,
  List<String> items,
  List<String> prereqs,
});

/// The parts of an ABILITY token value, or null when it has no category,
/// nature and item (Java: a parse failure).
AbilityTokenParts? parseAbilityToken(String value) {
  final parts = value.split('|');
  if (parts.length < 3) return null;
  final items = <String>[];
  final prereqs = <String>[];
  for (final raw in parts.skip(2)) {
    final p = raw.trim();
    if (p.isEmpty) continue;
    // Java: items until the first PRExxx; the rest are its prerequisites.
    if (prereqs.isNotEmpty || _preToken.hasMatch(p)) {
      prereqs.add(p);
    } else {
      items.add(p);
    }
  }
  if (items.isEmpty) return null; // Java: "Cannot have only PRExxx subtoken"
  return (category: parts[0].trim(), nature: parts[1].trim().toUpperCase(), items: items, prereqs: prereqs);
}

/// Java AbilityLst's rules for `.CLEAR`: only as the first item, never
/// `.CLEAR.` with nothing after it, and not with PRExxx. False: the token
/// is refused.
bool abilityClearsValid(AbilityTokenParts t) {
  if (!t.items.any((i) => i.startsWith('.CLEAR'))) return true;
  if (t.prereqs.isNotEmpty) return false;
  if (t.items.indexOf('.CLEAR') > 0) return false;
  return !t.items.any((i) => i == '.CLEAR.');
}

/// The items of [t] that name abilities (not `%LIST`, `.CLEAR...` or a
/// `TYPE=` group).
List<String> abilityKeysOf(AbilityTokenParts t) => [
      for (final i in t.items)
        if (i != '%LIST' && !i.startsWith('.CLEAR') && !i.toUpperCase().startsWith('TYPE=')) i,
    ];

/// The keys an AUTOMATIC ABILITY token grants: every key on the line, as
/// Java; the token's PRExxx are the condition of each grant (judged where
/// the grant is used, FP-21).
List<String> automaticKeys(AbilityTokenParts t) =>
    t.nature == 'AUTOMATIC' ? abilityKeysOf(t) : const [];

/// One stored entry per item, so no key is lost:
/// `<category>|<nature>|<item>[|<PRExxx>...]`.
List<String> abilityTokenEntries(AbilityTokenParts t) => [
      for (final i in t.items) [t.category, t.nature, i, ...t.prereqs].join('|'),
    ];
