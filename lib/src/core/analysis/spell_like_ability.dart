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

// FP-185: Java's SPELLS token (plugin/lsttokens/SpellsLst) as data: the
// spell-like abilities an object gives, which Java's SpellsFacet turns into
// SpellLikeAbility objects and ActiveSpellsFacet.process into race-owned
// innate spells (level 0, in the token's book).

import 'package:flutter_pcgen/src/core/spell/spell.dart';

/// One SPELLS token: `SPELLS:<book>|TIMES=x|TIMEUNIT=x|CASTERLEVEL=x|
/// <spell>[,<dc>]|...|PRExxx|...`.
class SpellsToken {
  /// The spell book the spells go in ("Innate", or any other name).
  final String book;

  /// TIMES= (default "1"), a formula; "ATWILL" is Java's -1 (At Will).
  final String times;

  /// TIMEUNIT=, null when not given (Java SpellsFacet: "Day").
  final String? timeUnit;

  /// CASTERLEVEL=, a formula; null when not given.
  final String? casterLevel;

  /// Each spell named, with its DC formula (the text after the first
  /// comma), in the order written.
  final List<({String name, String? dc})> spells;

  /// The PRExxx after the spells; each spell has them all.
  final List<String> prereqs;

  const SpellsToken(this.book, this.times, this.timeUnit, this.casterLevel, this.spells, this.prereqs);

  static bool _looksLikePre(String t) => RegExp(r'^!?PRE[A-Z]+:').hasMatch(t);

  /// [value] split at '|' outside () and [] (Java ParsingSeparator with
  /// those grouping pairs).
  static List<String> _split(String value) {
    final out = <String>[];
    var depth = 0, start = 0;
    for (var i = 0; i < value.length; i++) {
      final c = value[i];
      if (c == '(' || c == '[') {
        depth++;
      } else if (c == ')' || c == ']') {
        if (depth > 0) depth--;
      } else if (c == '|' && depth == 0) {
        out.add(value.substring(start, i));
        start = i + 1;
      }
    }
    out.add(value.substring(start));
    return out;
  }

  /// Java SpellsLst.parseNonEmptyToken: null where Java fails the token
  /// (an empty book or argument, two TIMES/TIMEUNIT/CASTERLEVEL, no spell,
  /// a spell part starting or ending with ',' or holding ",,", a spell
  /// after a PRExxx). ".CLEARALL" is the loader's, not parsed here.
  static SpellsToken? parse(String value) {
    if (value.isEmpty || value == '.CLEARALL') return null;
    final parts = _split(value);
    final book = parts.first;
    if (book.isEmpty || parts.length < 2) return null;
    String? times, timeUnit, casterLevel;
    var i = 1;
    for (; i < parts.length; i++) {
      final t = parts[i];
      String? arg(String key) => t.startsWith(key) ? t.substring(key.length) : null;
      final ti = arg('TIMES='), tu = arg('TIMEUNIT='), cl = arg('CASTERLEVEL=');
      if (ti != null) {
        if (times != null || ti.isEmpty) return null;
        times = ti;
      } else if (tu != null) {
        if (timeUnit != null || tu.isEmpty) return null;
        timeUnit = tu;
      } else if (cl != null) {
        if (casterLevel != null || cl.isEmpty) return null;
        casterLevel = cl;
      } else {
        break;
      }
    }
    if (i >= parts.length) return null; // no spell name after the settings
    final spells = <({String name, String? dc})>[];
    for (; i < parts.length && !_looksLikePre(parts[i]); i++) {
      final t = parts[i];
      if (t.isEmpty || t.startsWith(',') || t.endsWith(',') || t.contains(',,')) return null;
      final comma = t.indexOf(',');
      spells.add(comma < 0 ? (name: t, dc: null) : (name: t.substring(0, comma), dc: t.substring(comma + 1)));
    }
    if (spells.isEmpty) return null;
    final prereqs = <String>[];
    for (; i < parts.length; i++) {
      if (!_looksLikePre(parts[i])) return null; // a spell after the PRExxx
      prereqs.add(parts[i]);
    }
    return SpellsToken(book, times ?? '1', timeUnit, casterLevel, spells, prereqs);
  }
}

/// One innate spell the character has (Java's race-owned CharacterSpell
/// with its SpellInfo, made by ActiveSpellsFacet.process): level 0, in
/// [book], cast [times] per [timeUnit] (-1: At Will).
class InnateSpell {
  final Spell spell;
  final String book;
  final int times;
  final String timeUnit;

  /// The token's CASTERLEVEL= (Java's fixed caster level), or null.
  final String? casterLevelFormula;

  /// The token's DC after the spell's comma (Java's fixed DC), or null.
  final String? dcFormula;

  /// The object whose SPELLS token gave it.
  final Object source;

  const InnateSpell(this.spell, this.book, this.times, this.timeUnit, this.casterLevelFormula, this.dcFormula, this.source);
}
