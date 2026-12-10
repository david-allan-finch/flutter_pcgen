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

// FP-63 (G2): Java's HITDIE token (race, template and class level line):
// the hit die a class level gets, as plugin.lsttokens.template.HitdieToken
// parses it and HitDieLock / HitDieFormula / HitDieStep apply it.
//
//   HITDIE:<n>          the die is n (HitDieLock)
//   HITDIE:%/n %*n %+n %-n   the die divided (integer), times, plus, minus n
//   HITDIE:%upn %downn  n steps up / down the game mode's DIESIZES, not past
//                       12 / 4; %Hupn %Hdownn the same with no limit
//   ...|CLASS=<key> or ...|CLASS.TYPE=<a.b>   only for that class (types)

/// [die] after the HITDIE value [lock], for a level of the class with key
/// [classKey] and types [classTypes]; [dieSizes] are the game mode's
/// DIESIZES. A lock that does not parse, or names another class, leaves
/// [die] as it is.
int applyHitDieLock(String lock, int die, String classKey, Iterable<String> classTypes, List<int> dieSizes) {
  var value = lock.trim();
  final pipe = value.indexOf('|');
  if (pipe >= 0) {
    final owner = value.substring(pipe + 1);
    value = value.substring(0, pipe);
    final up = owner.toUpperCase();
    if (up.startsWith('CLASS.TYPE=')) {
      final want = owner.substring(11).split('.').where((t) => t.isNotEmpty).map((t) => t.toUpperCase());
      final have = {for (final t in classTypes) t.toUpperCase()};
      if (want.isEmpty || !want.every(have.contains)) return die;
    } else if (up.startsWith('CLASS=')) {
      if (owner.substring(6).toLowerCase() != classKey.toLowerCase()) return die;
    } else {
      return die;
    }
  }
  int? n(String s) => int.tryParse(s.trim());
  int step(int steps, int? limit) {
    var cur = die;
    while (steps != 0) {
      if (limit != null && cur == limit) return cur;
      final i = dieSizes.indexOf(cur);
      if (i < 0) return cur;
      if (steps > 0) {
        if (i == dieSizes.length - 1) return cur;
        cur = dieSizes[i + 1];
        steps--;
      } else {
        if (i == 0) return cur;
        cur = dieSizes[i - 1];
        steps++;
      }
    }
    return cur;
  }

  if (value.startsWith('%/')) {
    final d = n(value.substring(2));
    return d == null || d <= 0 ? die : die ~/ d;
  }
  if (value.startsWith('%*')) {
    final m = n(value.substring(2));
    return m == null || m <= 0 ? die : die * m;
  }
  if (value.startsWith('%+')) {
    final a = n(value.substring(2));
    return a == null || a <= 0 ? die : die + a;
  }
  if (value.startsWith('%-')) {
    final s = n(value.substring(2));
    return s == null || s <= 0 ? die : die - s;
  }
  if (value.startsWith('%Hup')) {
    final s = n(value.substring(4));
    return s == null || s <= 0 ? die : step(s, null);
  }
  if (value.startsWith('%up')) {
    final s = n(value.substring(3));
    return s == null || s <= 0 || s >= 5 ? die : step(s, 12);
  }
  if (value.startsWith('%Hdown')) {
    final s = n(value.substring(6));
    return s == null || s <= 0 ? die : step(-s, null);
  }
  if (value.startsWith('%down')) {
    final s = n(value.substring(5));
    return s == null || s <= 0 || s >= 5 ? die : step(-s, 4);
  }
  final fixed = n(value);
  return fixed == null || fixed <= 0 ? die : fixed;
}
