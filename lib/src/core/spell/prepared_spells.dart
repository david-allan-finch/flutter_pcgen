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

// FP-68 point 3: prepared spells (Java's "Prepared Spells" tab,
// pcgen.gui2.tabs.spells.PreparedSpellsTab and SpellSupportFacadeImpl
// addPreparedSpell / removePreparedSpell).
//
// A prepared spell is a `preparedSpells` entry of the character data with
// its book (the prepared list's name), class, level and TIMES. Preparing a
// spell already on that list for that class and level adds one to TIMES, as
// Java's addSpellInfoToList; removing takes one off and drops the entry at
// zero. The PCG reader and writer (pcg_character_io.dart) keep the same
// fields, so what is prepared here is what Java reads back.

/// The prepared list a new prepared spell goes to when none is chosen
/// (Java's PreparedSpellsTab offers "Prepared Spells" as the first name).
const defaultPreparedBook = 'Prepared Spells';

/// The live `preparedSpells` list of [data] (made when missing; the list
/// itself is kept, so every holder of the character map sees the change).
List _list(Map<String, dynamic> data) =>
    (data['preparedSpells'] ??= <dynamic>[]) as List;

bool _same(Map s, String name, String cls, String book, int level) =>
    s['name'] == name &&
    (s['class'] ?? '') == cls &&
    (s['book'] ?? defaultPreparedBook) == book &&
    ((s['level'] as num?)?.toInt() ?? 0) == level;

/// Prepares [name] (a [level] spell of [cls]) once more on [book].
void prepareSpell(Map<String, dynamic> data,
    {required String name,
    String? key,
    required String cls,
    required int level,
    String book = defaultPreparedBook}) {
  final list = _list(data);
  for (final s in list.whereType<Map>()) {
    if (_same(s, name, cls, book, level)) {
      s['times'] = ((s['times'] as num?)?.toInt() ?? 1) + 1;
      return;
    }
  }
  list.add({
    'name': name,
    'key': key ?? name.toLowerCase().replaceAll(' ', '_'),
    'level': level,
    'class': cls,
    'book': book,
    'times': 1,
  });
  // A prepared list Java has not seen yet gets its SPELLBOOK line on save
  // (pcg_character_io spellLines adds `<book>|TYPE:2`).
}

/// Takes one preparation of [name] off [book]; the entry goes at zero.
void unprepareSpell(Map<String, dynamic> data,
    {required String name,
    required String cls,
    required int level,
    String book = defaultPreparedBook}) {
  final list = _list(data);
  for (var i = 0; i < list.length; i++) {
    final s = list[i];
    if (s is! Map || !_same(s, name, cls, book, level)) continue;
    final t = ((s['times'] as num?)?.toInt() ?? 1) - 1;
    if (t <= 0) {
      list.removeAt(i);
    } else {
      s['times'] = t;
    }
    return;
  }
}

/// The prepared spells as book → class → spell level → entries, books in
/// the order first seen, entries in name order (Java's tree in the
/// Prepared Spells tab).
Map<String, Map<String, Map<int, List<Map<String, dynamic>>>>> preparedTree(
    Map<String, dynamic> data) {
  final out = <String, Map<String, Map<int, List<Map<String, dynamic>>>>>{};
  for (final s in _list(data).whereType<Map<String, dynamic>>()) {
    final book = s['book'] as String? ?? defaultPreparedBook;
    final cls = s['class'] as String? ?? '';
    final lvl = (s['level'] as num?)?.toInt() ?? 0;
    ((out[book] ??= {})[cls] ??= {}).putIfAbsent(lvl, () => []).add(s);
  }
  for (final byClass in out.values) {
    for (final byLevel in byClass.values) {
      for (final l in byLevel.values) {
        l.sort((a, b) => (a['name'] as String? ?? '')
            .toLowerCase()
            .compareTo((b['name'] as String? ?? '').toLowerCase()));
      }
    }
  }
  return out;
}

/// How many spells of [level] for [cls] are prepared on [book] (TIMES
/// summed), to set against the class's spells per day.
int preparedCount(Map<String, dynamic> data,
    {required String cls, required int level, String book = defaultPreparedBook}) {
  var n = 0;
  for (final s in _list(data).whereType<Map>()) {
    if ((s['class'] ?? '') == cls &&
        (s['book'] ?? defaultPreparedBook) == book &&
        ((s['level'] as num?)?.toInt() ?? 0) == level) {
      n += (s['times'] as num?)?.toInt() ?? 1;
    }
  }
  return n;
}
