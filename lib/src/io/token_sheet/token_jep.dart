// Copyright 2003 (C) Greg Bingleman <byngl@hotmail.com>
// Copyright 2004 (C) Chris Ward <frugal@purplewombat.co.uk>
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

// FP-212 part 3: Java's JEP as ExportHandler.evaluateExpression reaches it
// through VariableProcessor.getJepOnlyVariableValue (PJEP with
// setAllowUndeclared, the plugin functions in lower and upper case).

import 'dart:typed_data';

/// A formula as PJEP reads it, or null when PJEP would not: a parse error,
/// a function PJEP does not have, or a name [term] does not know (Java
/// lookupVariable null, so processJepFormula gives null).
///
/// - Operators, by JEP's precedence: `||`, `&&`, `== !=`, `< > <= >=`,
///   `+ -`, `* / %`, unary `- + !`, `^`. A true comparison is 1, false 0.
/// - Names: letters, digits, `_` and `.` (`EQ.IS.CONSUMABLE.0.QTY`), through
///   [term].
/// - Functions: var/VAR (Java GetVarCommand, through [varValue]),
///   count/COUNT and countdistinct/COUNTDISTINCT (through [count], the
///   call's text with the name in lower case, as the resolver reads it),
///   if/IF, floor/FLOOR, ceil/CEIL, min/MIN, max/MAX, and JEP's abs and
///   round.
/// - Known gaps (no shipped token sheet's IIF uses them; review R1 N3): JEP's
///   other standard functions (sqrt, mod, str, ...; addStandardFunctions);
///   PJEP's cl, charbonusto, mastervar, roll, skillinfo and or; the TRUE and
///   FALSE constants (PJEP 104-105); `^` with a power that is not whole.
class TokenJep {
  TokenJep(this.s, {required this.term, required this.varValue, required this.count});

  final String s;
  final double? Function(String name) term;
  final double Function(String formula) varValue;
  final double? Function(String call) count;
  int i = 0;

  double? value() {
    try {
      final v = _or();
      _skip();
      return i < s.length ? null : v;
    } on _NotJep {
      return null;
    }
  }

  void _skip() {
    while (i < s.length && (s[i] == ' ' || s[i] == '\t')) {
      i++;
    }
  }

  bool _eat(String op) {
    _skip();
    if (!s.startsWith(op, i)) return false;
    i += op.length;
    return true;
  }

  static double _b(bool v) => v ? 1.0 : 0.0;

  double _or() {
    var v = _and();
    while (_eat('||')) {
      final r = _and();
      v = _b(v != 0 || r != 0);
    }
    return v;
  }

  double _and() {
    var v = _equality();
    while (_eat('&&')) {
      final r = _equality();
      v = _b(v != 0 && r != 0);
    }
    return v;
  }

  double _equality() {
    var v = _relational();
    while (true) {
      if (_eat('==')) {
        v = _b(v == _relational());
      } else if (_eat('!=')) {
        v = _b(v != _relational());
      } else {
        return v;
      }
    }
  }

  double _relational() {
    var v = _additive();
    while (true) {
      if (_eat('<=')) {
        v = _b(v <= _additive());
      } else if (_eat('>=')) {
        v = _b(v >= _additive());
      } else if (_eat('<')) {
        v = _b(v < _additive());
      } else if (_eat('>')) {
        v = _b(v > _additive());
      } else {
        return v;
      }
    }
  }

  double _additive() {
    var v = _multiplicative();
    while (true) {
      if (_eat('+')) {
        v += _multiplicative();
      } else if (_eat('-')) {
        v -= _multiplicative();
      } else {
        return v;
      }
    }
  }

  double _multiplicative() {
    var v = _unary();
    while (true) {
      if (_eat('*')) {
        v *= _unary();
      } else if (_eat('/')) {
        v /= _unary();
      } else if (_eat('%')) {
        v = v.remainder(_unary());
      } else {
        return v;
      }
    }
  }

  double _unary() {
    _skip();
    if (s.startsWith('!=', i)) throw const _NotJep();
    if (_eat('-')) return -_unary();
    if (_eat('+')) return _unary();
    if (_eat('!')) return _b(_unary() == 0);
    return _power();
  }

  double _power() {
    final v = _primary();
    if (_eat('^')) return _pow(v, _unary());
    return v;
  }

  static double _pow(double a, double b) {
    var r = 1.0;
    if (b == b.truncateToDouble() && b >= 0 && b < 64) {
      for (var k = 0; k < b; k++) {
        r *= a;
      }
      return r;
    }
    throw const _NotJep();
  }

  static bool _nameChar(int c) =>
      (c >= 0x30 && c <= 0x39) || (c >= 0x41 && c <= 0x5a) || (c >= 0x61 && c <= 0x7a) || c == 0x5f || c == 0x2e;

  double _primary() {
    _skip();
    if (i >= s.length) throw const _NotJep();
    final c = s.codeUnitAt(i);
    if (c == 0x28) {
      i++;
      final v = _or();
      if (!_eat(')')) throw const _NotJep();
      return v;
    }
    if ((c >= 0x30 && c <= 0x39) || c == 0x2e) {
      final m = RegExp(r'[0-9]*\.?[0-9]+([eE][+-]?[0-9]+)?|[0-9]+\.').matchAsPrefix(s, i);
      if (m == null) throw const _NotJep();
      i = m.end;
      // A digit run followed by a letter is no JEP number.
      if (i < s.length && _nameChar(s.codeUnitAt(i)) && s[i] != '.') throw const _NotJep();
      return double.parse(m[0]!);
    }
    if (!_nameChar(c)) throw const _NotJep();
    final start = i;
    while (i < s.length && _nameChar(s.codeUnitAt(i))) {
      i++;
    }
    final name = s.substring(start, i);
    _skip();
    if (i < s.length && s[i] == '(') return _call(name, start);
    final v = term(name);
    if (v == null) throw const _NotJep();
    return v;
  }

  /// One of PJEP's functions: its name all lower or all upper case.
  double _call(String name, int start) {
    final lower = name.toLowerCase();
    if (name != lower && name != name.toUpperCase()) throw const _NotJep();
    i++; // (
    if (lower == 'var' || lower == 'count' || lower == 'countdistinct') {
      final args = _stringArgs();
      if (lower == 'var') {
        if (args.length != 1) throw const _NotJep();
        return varValue(args.first);
      }
      // COUNT(...) as count(...): the resolver knows the lower-case name only.
      final v = count('$lower${s.substring(start + name.length, i)}');
      if (v == null) throw const _NotJep();
      return v;
    }
    final args = <double>[];
    if (!_eat(')')) {
      do {
        args.add(_or());
      } while (_eat(','));
      if (!_eat(')')) throw const _NotJep();
    }
    double one() => args.length == 1 ? args[0] : throw const _NotJep();
    switch (lower) {
      case 'if':
        if (args.length != 3) throw const _NotJep();
        return args[0] != 0 ? args[1] : args[2];
      case 'floor':
        return one().floorToDouble();
      case 'ceil':
        return one().ceilToDouble();
      case 'abs':
        return one().abs();
      case 'round':
        return (one() + 0.5).floorToDouble();
      case 'min':
      case 'max':
        if (args.isEmpty) throw const _NotJep();
        return args.reduce((a, b) => (lower == 'min') == (a < b) ? a : b);
      default:
        throw const _NotJep();
    }
  }

  /// The quoted arguments of var(...) or count(...), to the closing `)`.
  List<String> _stringArgs() {
    final args = <String>[];
    _skip();
    if (_eat(')')) return args;
    while (true) {
      _skip();
      if (i >= s.length || (s[i] != '"' && s[i] != "'")) throw const _NotJep();
      final q = s[i++];
      final end = s.indexOf(q, i);
      if (end < 0) throw const _NotJep();
      args.add(s.substring(i, end));
      i = end + 1;
      if (_eat(',')) continue;
      if (_eat(')')) return args;
      throw const _NotJep();
    }
  }
}

class _NotJep implements Exception {
  const _NotJep();
}

/// Java Float.toString for a value that went through a float (the export's
/// `VAR.` sides of an IIF): 1.0, 2.5, 1.0E7.
String javaFloatString(double v) {
  if (v.isNaN) return 'NaN';
  if (v.isInfinite) return v > 0 ? 'Infinity' : '-Infinity';
  if (v == 0) return v.isNegative ? '-0.0' : '0.0';
  final a = v.abs();
  if (a >= 1e-3 && a < 1e7) {
    if (v == v.truncateToDouble()) return '${v.truncate()}.0';
    // The shortest text that reads back as the same float.
    for (var p = 1; p <= 9; p++) {
      final t = v.toStringAsPrecision(p);
      if (toJavaFloat(double.parse(t)) == toJavaFloat(v)) {
        final d = double.parse(t);
        final s = d.toString();
        return s.contains('.') ? s : '$s.0';
      }
    }
    return v.toString();
  }
  final e = v.toStringAsExponential();
  final m = RegExp(r'^(-?[0-9.]+)e([+-]?)([0-9]+)$').firstMatch(e)!;
  final mant = m[1]!.contains('.') ? m[1]! : '${m[1]}.0';
  return '${mant}E${m[2] == '-' ? '-' : ''}${m[3]}';
}

/// [v] rounded to the nearest float, as Java's (float) cast.
double toJavaFloat(double v) => (Float32List(1)..[0] = v)[0];
