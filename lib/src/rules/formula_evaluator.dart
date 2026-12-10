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

/// Evaluates PCGen LST formula strings.
///
/// Handles arithmetic, comparison operators (returning 0/1), built-in
/// functions (min, max, floor, ceil, abs, if), and named variable resolution
/// via a [FormulaContext].
///
/// Examples of supported formulas:
///   "STR"                         → stat modifier for STR
///   "CL/2+2"                      → class level / 2 + 2
///   "min(CL, 20)"                 → min of class level and 20
///   "floor(TL/3)"                 → floor of total level / 3
///   "1+(TL>=5)"                   → 1 if TL < 5, 2 if TL >= 5
///   "max(CHA, 0)"                 → CHA modifier, floored at 0
///   "STRSCORE-10"                 → raw STR score minus 10
///   "classlevel(\"Fighter\")"     → levels in the Fighter class
///   "0.5*(STR>=0)"                → 0.5 if STR modifier non-negative, else 0

library;

class FormulaContext {
  /// Stat modifiers keyed by abbreviation: 'STR', 'DEX', 'CON', 'INT', 'WIS', 'CHA'
  final Map<String, int> statMods;

  /// Raw stat scores: 'STRSCORE', 'DEXSCORE', etc.
  final Map<String, int> statScores;

  /// Total character level.
  final int totalLevel;

  /// Class level by class key/name (lower-cased for lookup).
  final Map<String, int> classLevels;

  /// Named variables defined via DEFINE: tokens (VAR storage).
  final Map<String, double> variables;

  /// When evaluating a bonus from a specific class object, this is set to
  /// that class's level so classlevel("APPLIEDAS=NONEPIC") returns correctly.
  final int currentClassLevel;

  /// FP-132: the same class's levels taken while the character was at or
  /// below the game mode's MAXNONEPICLEVEL, for classlevel("APPLIEDAS=NONEPIC")
  /// (Java ClassLevelCommand: BEFORELEVEL=max+1, PlayerCharacter.getLevelBefore
  /// counts the class in the first levels, in the order they were taken).
  /// -1: not known, [currentClassLevel] is used.
  final int nonEpicClassLevel;

  /// FP-132 R1: Java's HD term (COMPLETE_PC_HD, PCHDTermEvaluator ->
  /// totalHitDice -> LevelFacet.getMonsterLevelCount): the levels of the
  /// monster classes only, 0 for a PC race. The 35e check lines' epic term
  /// `max(((TL-HD)-20)/2,0)` reads it. -1: not known, the total level is
  /// used (as before).
  final int monsterLevels;

  /// Optional callback for charbonusto("CATEGORY","TARGET") — returns the
  /// total bonus value from the character's bonus accumulator.
  final double Function(String category, String target)? charbonusto;

  /// Optional callback for count("CLASSES") etc.
  final double Function(String what)? countFn;

  /// Optional callback for count("WHAT", filter, ...) with every argument
  /// (FP-79: count("ABILITIES","CATEGORY=...","TYPE=...") as Java's
  /// JepCountType). When set, it answers count() before [countFn].
  final double Function(List<String> args)? countArgs;

  /// Optional callback for skillinfo("SkillName") — returns skill total.
  final double Function(String skillName)? skillinfo;

  /// FP-107: Java's skillinfo("PROP", "Skill") (SkillInfoCommand: MODIFIER,
  /// RANK, TOTALRANK, TOTAL, STAT, MISC). Before, the first argument was
  /// taken as the skill, so skillinfo("TOTALRANK","Craft (Alchemy)") was 0.
  final double Function(String prop, String skillName)? skillinfo2;

  /// Optional callback for a Java term such as `COUNT[EQTYPE.ARMOR.IS.HEAVY]`
  /// (FP-65 C), bare or as `var("...")`; null when it does not know it.
  final double? Function(String term)? termFn;

  const FormulaContext({
    this.statMods = const {},
    this.statScores = const {},
    this.totalLevel = 0,
    this.classLevels = const {},
    this.variables = const {},
    this.currentClassLevel = 0,
    this.nonEpicClassLevel = -1,
    this.monsterLevels = -1,
    this.charbonusto,
    this.countFn,
    this.countArgs,
    this.skillinfo,
    this.skillinfo2,
    this.termFn,
  });

  /// Resolve a variable name to a numeric value.
  /// Returns null if the name is not recognised.
  double? resolve(String name) {
    final upper = name.toUpperCase();

    // Stat modifiers: STR, DEX, CON, INT, WIS, CHA
    if (statMods.containsKey(upper)) return statMods[upper]!.toDouble();

    // Raw scores: STRSCORE, DEXSCORE, ...
    if (upper.endsWith('SCORE')) {
      final abb = upper.substring(0, upper.length - 5);
      if (statScores.containsKey(abb)) return statScores[abb]!.toDouble();
    }

    // FP-79: a bare CL is the level of the class the formula is in (Java
    // TermEvaluatorBuilderPCVar START_PC_CL: "may only be used in a
    // Class"). Before, it was the total level, so a Sorcerer 19 / Rogue 4's
    // `BONUS:VAR|RogueLVL|CL` gave RogueLVL 23; hidden while a formula read
    // other variables as 0.
    if (upper == 'CL' && currentClassLevel > 0) return currentClassLevel.toDouble();
    // Total level aliases
    // FP-68: CL in a class's own bonus is that class's level (Java's CL
    // term); before it was the total level, so a Wizard 2 / Cleric 1 had
    // BONUS:CASTERLEVEL|Wizard|CL = 3. Outside a class it stays the total.
    if (upper == 'CL' && currentClassLevel > 0) return currentClassLevel.toDouble();
    if (upper == 'HD' && monsterLevels >= 0) return monsterLevels.toDouble();
    if (upper == 'TL' || upper == 'CL' || upper == 'HD' || upper == 'ECL') {
      return totalLevel.toDouble();
    }

    // Named variables
    if (variables.containsKey(name)) return variables[name]!;
    if (variables.containsKey(upper)) return variables[upper]!;

    // Unknown — default to 0 (many DEFINE: vars may not be set yet)
    return 0.0;
  }

  /// Class level for a specific class (case-insensitive partial match).
  /// Special argument "APPLIEDAS=NONEPIC" means "this class's current level"
  /// — uses [currentClassLevel] when set, otherwise [totalLevel].
  double classLevel([String? className]) {
    if (className == null || className.isEmpty) {
      return (currentClassLevel > 0 ? currentClassLevel : totalLevel).toDouble();
    }
    final upper = className.toUpperCase();
    if (upper == 'APPLIEDAS=NONEPIC' && nonEpicClassLevel >= 0) return nonEpicClassLevel.toDouble();
    // PCGen special forms: return current class level context
    if (upper.startsWith('APPLIEDAS=') || upper == 'CL' || upper.isEmpty) {
      return (currentClassLevel > 0 ? currentClassLevel : totalLevel).toDouble();
    }
    final lower = className.toLowerCase();
    for (final entry in classLevels.entries) {
      if (entry.key.toLowerCase() == lower ||
          entry.key.toLowerCase().contains(lower)) {
        return entry.value.toDouble();
      }
    }
    return 0.0;
  }
}

// ---------------------------------------------------------------------------
// Public API
// ---------------------------------------------------------------------------

class FormulaEvaluator {
  /// Evaluate [formula] against the given [context].
  /// Returns 0.0 on any parse/evaluation error.
  /// FP-63 part B: Java's MASTERVAR("name") (MasterVarCommand): the
  /// variable's value on the character's open master. Set by a companion's
  /// facade while its bonuses are worked out; null (MASTERVAR unknown, 0)
  /// otherwise, as Java's "PC had no master".
  static double? Function(String name)? masterVar;

  static double evaluate(String formula, FormulaContext context) {
    final trimmed = formula.trim();
    if (trimmed.isEmpty) return 0.0;

    // Fast path: pure integer
    final asInt = int.tryParse(trimmed);
    if (asInt != null) return asInt.toDouble();

    // Fast path: pure double
    final asDouble = double.tryParse(trimmed);
    if (asDouble != null) return asDouble;

    try {
      final parser = _Parser(trimmed, context);
      final v = parser.parseExpr();
      // FP-151 N2: a comma outside any function call is a syntax error in
      // Java's JEP too; Java then takes VariableProcessor's legacy parser
      // (processBrokenParser). XCrawl's Fame STATMOD
      // `...-(max(floor((SCORE-91)/10)),0)+...` is 0 there for every score;
      // before, the port kept the part before the comma (10).
      if (parser._pos < trimmed.length && trimmed[parser._pos] == ',') {
        return _legacy(trimmed, context);
      }
      return v;
    } catch (_) {
      return 0.0;
    }
  }

  /// FP-139: [evaluate], but any text the parser leaves over (not only a
  /// comma) sends the whole formula to the legacy parser, as Java's
  /// getVariableValue does when JEP fails on it (VariableProcessor
  /// processBrokenParser). A spell's "(1 pint)" is then 0, so
  /// parseSpellString prints "[1 pint]" as Java; [evaluate] keeps the "1".
  static double evaluateWhole(String formula, FormulaContext context) {
    final trimmed = formula.trim();
    if (trimmed.isEmpty) return 0.0;
    final asDouble = double.tryParse(trimmed);
    if (asDouble != null) return asDouble;
    try {
      final parser = _Parser(trimmed, context);
      final v = parser.parseExpr();
      if (parser._pos < trimmed.length) return _legacy(trimmed, context);
      return v;
    } catch (_) {
      return 0.0;
    }
  }

  /// Java getVariableValue for a part of a legacy formula: the parser
  /// when it reads all of [s], else the legacy parser.
  static double _javaValue(String s, FormulaContext context) {
    final asDouble = double.tryParse(s.trim());
    if (asDouble != null) return asDouble;
    try {
      final parser = _Parser(s.trim(), context, legacy: true);
      final v = parser.parseExpr();
      if (parser._pos >= s.trim().length) return v;
    } catch (_) {}
    return _legacy(s, context);
  }

  /// FP-151 N2: Java VariableProcessor.processBrokenParser (no `.IF.`
  /// form): upper-cased; the last innermost bracket (CoreUtility
  /// innerMostStringStart/End) is replaced by its value until none is
  /// left, so a function's own brackets go too (FLOOR(5.9) becomes
  /// FLOOR5.9, a name worth 0); then + - * / from left to right, no
  /// precedence; a term is a variable's value or a number, else 0.
  static double _legacy(String formula, FormulaContext context) {
    var s = formula.toUpperCase();
    while (s.contains('(')) {
      var x = 0, y = 0, hi = 0, cur = 0;
      for (var i = 0; i < s.length; i++) {
        if (s[i] == '(') {
          cur++;
          if (cur >= hi) {
            hi = cur;
            x = i;
          }
        } else if (s[i] == ')') {
          cur--;
        }
      }
      hi = 0;
      cur = 0;
      for (var i = 0; i < s.length; i++) {
        if (s[i] == '(') {
          cur++;
          if (cur > hi) hi = cur;
        } else if (s[i] == ')') {
          if (cur == hi) y = i;
          cur--;
        }
      }
      if (y < x) return 0; // Java: "Missing closing parenthesis"
      final v = _javaValue(s.substring(x + 1, y), context);
      s = s.substring(0, x) + _javaFloat(v) + s.substring(y + 1);
    }
    const delimiter = '+-/*';
    var total = 0.0, val = '';
    var mode = '+', next = '+';
    for (var i = 0; i < s.length; i++) {
      final c = s[i];
      val += c;
      final isDelim = delimiter.contains(c);
      if (i != s.length - 1 && !isDelim) continue;
      if (val.length == 1 && isDelim) continue;
      if (isDelim) {
        val = val.substring(0, val.length - 1);
        next = c;
      }
      if (val.isNotEmpty) {
        final f = double.tryParse(val) ?? _legacyTerm(val, context);
        total = switch (mode) {
          '-' => total - f,
          '*' => total * f,
          '/' => total / f,
          _ => total + f,
        };
      }
      mode = next;
      next = '+';
      val = '';
    }
    return total;
  }

  /// FP-151 review F1: a name in a legacy formula, as Java
  /// VariableProcessor.lookupVariable: a variable (any case; the formula is
  /// upper-cased), else an internal term (STR, CL, TL) or an export term.
  /// Before, only a variable stored in upper case was found.
  static double _legacyTerm(String name, FormulaContext context) {
    for (final e in context.variables.entries) {
      if (e.key.toUpperCase() == name) return e.value;
    }
    return context.termFn?.call(name) ?? context.resolve(name) ?? 0.0;
  }

  /// Java Float.toString for the values put back into a legacy formula
  /// (always with a decimal point: 5 gives "5.0").
  static String _javaFloat(double v) {
    if (v.isNaN || v.isInfinite) return v.toString();
    return v == v.truncateToDouble() && v.abs() < 1e7 ? '${v.toInt()}.0' : v.toString();
  }

  /// [formula]'s value, or null when the evaluator meets anything it does
  /// not know (FP-65 C: a PREVAR operand is judged only then): a function
  /// it has no rule or callback for, a term [FormulaContext.termFn] does not
  /// know, a bare string, or text left over. A variable that is not set
  /// counts as 0, as everywhere else.
  static double? tryEvaluate(String formula, FormulaContext context) {
    final trimmed = formula.trim();
    if (trimmed.isEmpty) return null;
    final asDouble = double.tryParse(trimmed);
    if (asDouble != null) return asDouble;
    try {
      final parser = _Parser(trimmed, context);
      final v = parser.parseExpr();
      if (parser._unknown || parser._pos < trimmed.length) return null;
      return v;
    } catch (_) {
      return null;
    }
  }
}

// ---------------------------------------------------------------------------
// Recursive-descent parser
// ---------------------------------------------------------------------------

class _Parser {
  final String _src;
  final FormulaContext _ctx;
  int _pos = 0;

  /// Set when the formula holds something this evaluator does not know
  /// (FormulaEvaluator.tryEvaluate).
  bool _unknown = false;

  /// FP-151 review F1: a part of a legacy formula (upper-cased by Java's
  /// processBrokenParser): its names are found as [FormulaEvaluator._legacyTerm]
  /// finds them, a variable in any case first.
  final bool legacy;

  _Parser(this._src, this._ctx, {this.legacy = false});

  // ---- Entry ---------------------------------------------------------------

  double parseExpr() {
    final v = _parseOr();
    _skipWs();
    return v;
  }

  // ---- FP-151 G6: JEP's levels below additive (org.nfunk.jep Parser.jjt:
  // OrExpression, AndExpression, EqualExpression, RelationalExpression).
  // A comparison is 1 or 0. Before, a comparison was read only right after
  // a bare variable (`CL>=4`), so `classlevel("...")==15` or `(a+b)>=c`
  // stopped the formula there (Spycraft's base saves came out wrong).

  double _parseOr() {
    var left = _parseAnd();
    while (true) {
      _skipWs();
      if (_at('||')) {
        _pos += 2;
        final right = _parseAnd();
        left = (left != 0 || right != 0) ? 1.0 : 0.0;
      } else {
        return left;
      }
    }
  }

  double _parseAnd() {
    var left = _parseEquality();
    while (true) {
      _skipWs();
      if (_at('&&')) {
        _pos += 2;
        final right = _parseEquality();
        left = (left != 0 && right != 0) ? 1.0 : 0.0;
      } else {
        return left;
      }
    }
  }

  double _parseEquality() {
    var left = _parseRelational();
    while (true) {
      _skipWs();
      if (_at('==')) {
        _pos += 2;
        left = left == _parseRelational() ? 1.0 : 0.0;
      } else if (_at('!=')) {
        _pos += 2;
        left = left != _parseRelational() ? 1.0 : 0.0;
      } else {
        return left;
      }
    }
  }

  double _parseRelational() {
    var left = _parseAdditive();
    while (true) {
      _skipWs();
      if (_at('>=')) {
        _pos += 2;
        left = left >= _parseAdditive() ? 1.0 : 0.0;
      } else if (_at('<=')) {
        _pos += 2;
        left = left <= _parseAdditive() ? 1.0 : 0.0;
      } else if (_cur() == '>') {
        _pos++;
        left = left > _parseAdditive() ? 1.0 : 0.0;
      } else if (_cur() == '<') {
        _pos++;
        left = left < _parseAdditive() ? 1.0 : 0.0;
      } else {
        return left;
      }
    }
  }

  bool _at(String op) => _src.startsWith(op, _pos);

  // ---- Additive: expr + expr  |  expr - expr --------------------------------

  double _parseAdditive() {
    var left = _parseMultiplicative();
    while (true) {
      _skipWs();
      if (_cur() == '+') {
        _pos++;
        left += _parseMultiplicative();
      } else if (_cur() == '-' && !_isUnaryMinus()) {
        _pos++;
        left -= _parseMultiplicative();
      } else {
        break;
      }
    }
    return left;
  }

  // ---- Multiplicative: expr * expr  |  expr / expr -------------------------

  double _parseMultiplicative() {
    var left = _parseUnary();
    while (true) {
      _skipWs();
      if (_cur() == '*') {
        _pos++;
        left *= _parseUnary();
      } else if (_cur() == '/') {
        _pos++;
        final right = _parseUnary();
        left = right != 0 ? left / right : 0;
      } else {
        break;
      }
    }
    return left;
  }

  // ---- Unary: -expr, +expr -------------------------------------------------

  double _parseUnary() {
    _skipWs();
    if (_cur() == '-') {
      _pos++;
      return -_parseUnary();
    }
    // FP-96 part 2 review N1: a unary plus, as JEP's. A signed choice
    // ("+4") in 100*%CHOICE gave 100*0 + 4.
    if (_cur() == '+') {
      _pos++;
      return _parseUnary();
    }
    return _parsePrimary();
  }

  // ---- Primary: number | '(' expr ')' | function | identifier --------------

  double _parsePrimary() {
    _skipWs();
    final c = _cur();

    if (c == '(') {
      _pos++; // consume '('
      final v = parseExpr();
      _skipWs();
      if (_cur() == ')') _pos++;
      return v;
    }

    // Number literal (possibly with leading '-' handled by unary)
    if (_isDigit(c) || c == '.') {
      return _parseNumber();
    }

    // String literal: "ClassName" — used as argument to classlevel() etc.
    // Treat as class level lookup directly.
    if (c == '"' || c == "'") {
      final quote = c;
      _pos++;
      final start = _pos;
      while (_pos < _src.length && _src[_pos] != quote) _pos++;
      final str = _src.substring(start, _pos);
      if (_pos < _src.length) _pos++; // consume closing quote
      // Return class level for the named class
      _unknown = true;
      return _ctx.classLevel(str);
    }

    // Identifier / function call
    if (_isAlpha(c) || c == '_') {
      return _parseIdentifierOrCall();
    }

    return 0.0;
  }

  // ---- Number literal -------------------------------------------------------

  double _parseNumber() {
    final start = _pos;
    while (_pos < _src.length && (_isDigit(_src[_pos]) || _src[_pos] == '.')) {
      _pos++;
    }
    return double.tryParse(_src.substring(start, _pos)) ?? 0.0;
  }

  // ---- Identifier or function call -----------------------------------------

  double _parseIdentifierOrCall() {
    final start = _pos;
    // Allow alphanumeric, underscore, dot (for STAT.MOD etc.)
    while (_pos < _src.length &&
        (_isAlphaNum(_src[_pos]) || _src[_pos] == '_' || _src[_pos] == '.')) {
      _pos++;
    }
    final name = _src.substring(start, _pos);

    // FP-91: the Java term SKILLRANK=<skill> / SKILLRANK.<skill> written
    // bare (BONUS:SKILLRANK|x|SKILLRANK=Poetry): the skill name runs to the
    // end of the formula or an unmatched ')', spaces included.
    final nameUp = name.toUpperCase();
    if (nameUp.startsWith('SKILLRANK') &&
        ((nameUp.length == 9 && _cur() == '=') || (nameUp.length > 9 && nameUp[9] == '.'))) {
      _pos = start + 10;
      final from = _pos;
      var depth = 0;
      while (_pos < _src.length) {
        final ch = _src[_pos];
        if (ch == '(') depth++;
        if (ch == ')' && depth-- == 0) break;
        _pos++;
      }
      final v = _ctx.termFn?.call('SKILLRANK=${_src.substring(from, _pos).trim()}');
      if (v == null) _unknown = true;
      return v ?? 0.0;
    }

    // FP-65 C: a Java term with brackets, e.g. COUNT[EQTYPE.ARMOR.EQUIPPED].
    if (_cur() == '[') {
      var depth = 0;
      final from = _pos;
      while (_pos < _src.length) {
        final ch = _src[_pos++];
        if (ch == '[') depth++;
        if (ch == ']' && --depth == 0) break;
      }
      final v = _ctx.termFn?.call(name + _src.substring(from, _pos));
      if (v == null) _unknown = true;
      return v ?? 0.0;
    }

    _skipWs();

    // Function call?
    if (_cur() == '(') {
      _pos++; // consume '('

      // Special case: classlevel("ClassName") and mastervar("VarName") —
      // we need the raw string argument, not a numeric evaluation.
      final nameLower = name.toLowerCase();
      if (nameLower == 'charbonusto' || nameLower == 'skillinfo' || nameLower == 'count' ||
          nameLower == 'mastervar') {
        // Functions that take string arguments and access character state.
        final strArgs = <String>[];
        _skipWs();
        while (_cur() != ')' && _pos < _src.length) {
          if (_cur() == '"' || _cur() == "'") {
            final q = _cur(); _pos++;
            final s = _pos;
            while (_pos < _src.length && _src[_pos] != q) _pos++;
            strArgs.add(_src.substring(s, _pos));
            if (_pos < _src.length) _pos++;
          } else if (_cur() == ',') {
            _pos++;
          } else {
            _pos++;
          }
          _skipWs();
        }
        if (_cur() == ')') _pos++;
        if (nameLower == 'charbonusto' && strArgs.length >= 2 && _ctx.charbonusto != null) {
          return _ctx.charbonusto!(strArgs[0], strArgs[1]);
        }
        if (nameLower == 'skillinfo' && strArgs.length >= 2 && _ctx.skillinfo2 != null) {
          return _ctx.skillinfo2!(strArgs[0], strArgs[1]);
        }
        if (nameLower == 'skillinfo' && strArgs.isNotEmpty && _ctx.skillinfo != null) {
          return _ctx.skillinfo!(strArgs[0]);
        }
        if (nameLower == 'mastervar' && strArgs.isNotEmpty) {
          final v = FormulaEvaluator.masterVar?.call(strArgs[0]);
          if (v != null) return v;
        }
        if (nameLower == 'count' && strArgs.isNotEmpty) {
          final withArgs = _ctx.countArgs;
          if (withArgs != null) return withArgs(strArgs);
          if (_ctx.countFn != null) return _ctx.countFn!(strArgs[0]);
        }
        _unknown = true;
        return 0.0;
      }

      if (nameLower == 'classlevel' || nameLower == 'mastervar' || nameLower == 'var') {
        _skipWs();
        double result = 0;
        if (_cur() == '"' || _cur() == "'") {
          final quote = _cur();
          _pos++;
          final start = _pos;
          while (_pos < _src.length && _src[_pos] != quote) _pos++;
          final str = _src.substring(start, _pos);
          if (_pos < _src.length) _pos++;
          if (nameLower == 'classlevel') {
            result = _ctx.classLevel(str);
          } else if (nameLower == 'var' && !RegExp(r'^[A-Za-z_][A-Za-z0-9_.]*$').hasMatch(str)) {
            // FP-65 C: var("COUNT[EQTYPE...]") and other Java terms.
            final t = _ctx.termFn?.call(str);
            if (t == null) _unknown = true;
            result = t ?? 0.0;
          } else {
            if (nameLower == 'mastervar') _unknown = true;
            // FP-151 G7: a dotted name that is no variable is a Java term
            // too (var("SKILL.Balance.MISC"), Spycraft's display skills).
            // Before, only one with a space or a bracket reached termFn.
            final term = nameLower == 'var' &&
                    str.contains('.') &&
                    !_ctx.variables.containsKey(str) &&
                    !_ctx.variables.containsKey(str.toUpperCase())
                ? _ctx.termFn?.call(str)
                : null;
            result = term ?? _ctx.resolve(str) ?? 0.0;
          }
        } else if (_cur() != ')') {
          result = parseExpr();
        } else if (nameLower == 'classlevel') {
          // classlevel() with no argument → current class level context
          result = _ctx.classLevel();
        }
        _skipWs();
        if (_cur() == ')') _pos++;
        return result;
      }

      final args = <double>[];
      _skipWs();
      if (_cur() != ')') {
        args.add(parseExpr());
        _skipWs();
        while (_cur() == ',') {
          _pos++;
          args.add(parseExpr());
          _skipWs();
        }
      }
      if (_cur() == ')') _pos++;
      return _callFunction(nameLower, args);
    }

    // Variable resolved from context. Comparisons are read by parseExpr's
    // levels (FP-151 G6).
    return _resolveVariable(name);
  }

  // ---- Built-in functions --------------------------------------------------

  double _callFunction(String name, List<double> args) {
    switch (name) {
      case 'min':
        if (args.length < 2) return args.isEmpty ? 0 : args[0];
        return args.reduce((a, b) => a < b ? a : b);
      case 'max':
        if (args.length < 2) return args.isEmpty ? 0 : args[0];
        return args.reduce((a, b) => a > b ? a : b);
      case 'floor':
        return args.isEmpty ? 0 : args[0].floorToDouble();
      case 'ceil':
        return args.isEmpty ? 0 : args[0].ceilToDouble();
      case 'abs':
        return args.isEmpty ? 0 : args[0].abs();
      case 'if':
        // if(condition, trueVal, falseVal)
        if (args.length < 3) return 0;
        return args[0] != 0 ? args[1] : args[2];
      case 'classlevel':
        // classlevel("ClassName") or classlevel()
        // The class name arg is read as an identifier; we get 0.0 from context.
        // In practice the arg is already a resolved 0.0; we use totalLevel as fallback.
        return _ctx.classLevel();
      case 'var':
        // var("VarName") — look up a named variable
        return args.isEmpty ? 0 : args[0]; // already resolved if name was recognised
      case 'mastervar':
        _unknown = true;
        return args.isEmpty ? 0 : args[0];
      default:
        _unknown = true;
        return 0.0;
    }
  }

  // ---- Variable resolution -------------------------------------------------

  double _resolveVariable(String name) {
    // String literals inside quotes (from classlevel("Fighter") etc.)
    if (name.startsWith('"') && name.endsWith('"')) {
      final inner = name.substring(1, name.length - 1);
      return _ctx.classLevel(inner);
    }

    // Strip any .MOD, .BASE, .NOEQUIP, .NOTEMP suffixes
    var base = name;
    for (final suffix in ['.MOD', '.BASE', '.NOEQUIP', '.NOTEMP', '.INT']) {
      if (base.toUpperCase().endsWith(suffix)) {
        base = base.substring(0, base.length - suffix.length);
        break;
      }
    }

    if (legacy) return FormulaEvaluator._legacyTerm(base.toUpperCase(), _ctx);
    return _ctx.resolve(base) ?? 0.0;
  }

  // ---- Helpers -------------------------------------------------------------

  String _cur() => _pos < _src.length ? _src[_pos] : '';

  void _skipWs() {
    while (_pos < _src.length && _src[_pos] == ' ') _pos++;
  }

  bool _isDigit(String c) => c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57;
  bool _isAlpha(String c) {
    final code = c.codeUnitAt(0);
    return (code >= 65 && code <= 90) || (code >= 97 && code <= 122);
  }
  bool _isAlphaNum(String c) => _isAlpha(c) || _isDigit(c);

  // Distinguish unary minus from binary minus: unary comes after '(' or operator
  bool _isUnaryMinus() {
    if (_pos == 0) return true;
    final prev = _src[_pos - 1];
    return prev == '(' || prev == '+' || prev == '-' || prev == '*' || prev == '/';
  }
}
