// FP-26: a class's spell list from the spells' CLASSES entries, as Java's
// class spell lists (ClassSpellList, filled by the spell ClassesToken).
import 'package:flutter_pcgen/src/core/spell/spell.dart';

/// The level of [spell] on the spell list of the class [classKey] (or, if
/// the data names the class by its display name, [className]); null if it is
/// not on that list. `ALL` is on every list. The lowest level wins.
///
/// An entry with a PRE (`CLASSES:Cleric=5[PREDEITY:1,Cadic]`) counts when
/// [qualifies] passes it (FP-89: Java gives the entry to a character that
/// meets the PRE); without [qualifies] it is left out.
int? spellLevelForClass(Spell spell, String classKey, [String? className,
    bool Function(String prereq)? qualifies]) {
  final k = classKey.toLowerCase();
  final n = className?.toLowerCase();
  int? best;
  for (final e in spell.getClassLevels()) {
    if (e.prereq != null && (qualifies == null || !qualifies(e.prereq!))) continue;
    final c = e.classKey.toLowerCase();
    if (c == k || c == n || c == 'all') {
      if (best == null || e.level < best) best = e.level;
    }
  }
  return best;
}

/// FP-89: the level of [spell] on [domainKey]'s domain spell list (its
/// DOMAINS token), or null. Entries with a PRE as in [spellLevelForClass].
int? spellLevelForDomain(Spell spell, String domainKey,
    [bool Function(String prereq)? qualifies]) {
  final k = domainKey.toLowerCase();
  int? best;
  for (final e in spell.getDomainLevels()) {
    if (e.prereq != null && (qualifies == null || !qualifies(e.prereq!))) continue;
    if (e.classKey.toLowerCase() == k || e.classKey.toLowerCase() == 'all') {
      if (best == null || e.level < best) best = e.level;
    }
  }
  return best;
}

/// The spells on [classKey]'s list, by spell level; with [maxLevel], only
/// levels 0 to [maxLevel] (the levels the class can cast at its level).
Map<int, List<Spell>> classSpellList(Iterable<Spell> spells, String classKey,
    {String? className, int? maxLevel}) {
  final out = <int, List<Spell>>{};
  for (final s in spells) {
    final lvl = spellLevelForClass(s, classKey, className);
    if (lvl == null || (maxLevel != null && lvl > maxLevel)) continue;
    (out[lvl] ??= []).add(s);
  }
  return out;
}
