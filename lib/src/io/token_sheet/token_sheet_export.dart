// Copyright 2002 (C) Thomas Behr <ravenlock@gmx.de>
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

// FP-212: Java's token output sheets (pcgen.io.ExportHandler and
// PCGenExportHandler at 798dca368e): csheet_*/psheet_* templates that are not
// FreeMarker, with |TOKEN| fields, |FOR|, |IIF| and |%| blocks.
//
// The token values come from the port's token resolver (PcgenTokenContext,
// the same one the .ftl sheets use): in Java, the .ftl pcstring goes through
// this same ExportHandler.replaceToken (CharacterExportAction.java:50).
//
// Part 1 is the engine's core: the template read and split as Java's, the
// FOR/IIF tree, the root loop, each line's text and tokens, the output filter
// and Java's own tokens of the engine. Part 2: the FOR blocks and the
// one-line |FOR.| / |DFOR.| tokens, with their bounds (getVarValue) and the
// list tokens' "no more items" (TokenLoopState). Not yet (later parts; they
// write nothing until then):
//   - IIF blocks and |OIF(| (part 3);
//   - math mode and ${...} (part 4a), the %filter tokens (part 4b);
//   - party sheets (part 6).

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_pcgen/src/base/logging/pcgen_logging.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/filters/export_pattern_filter.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/token_sheet/java_token_names.dart';
import 'package:flutter_pcgen/src/io/token_sheet/token_jep.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:path/path.dart' as p;

/// A FOR block of a template (Java FORNode): its variable, bounds, whether
/// it stops at the first missing item, and its lines and nested blocks.
class TokenForNode {
  TokenForNode(this.variable, this.min, this.max, this.step, this.exists);
  final String? variable;
  final String min, max, step;
  final bool exists;
  final List<Object> children = [];
}

/// An IIF block of a template (Java IIFNode): its expression and the lines
/// and blocks of each case.
class TokenIifNode {
  TokenIifNode(this.expression);
  final String expression;
  final List<Object> trueChildren = [], falseChildren = [];
}

/// Java's StringTokenizer(text, delimiters, false): the runs between any of
/// [delimiters], empty ones dropped.
List<String> javaTokenize(String text, String delimiters) {
  final out = <String>[];
  final b = StringBuffer();
  for (final r in text.runes) {
    final c = String.fromCharCode(r);
    if (delimiters.contains(c)) {
      if (b.isNotEmpty) out.add(b.toString());
      b.clear();
    } else {
      b.write(c);
    }
  }
  if (b.isNotEmpty) out.add(b.toString());
  return out;
}

/// ExportHandler.processCountEquipmentTokens (255): `COUNT[EQ.` or
/// `COUNT[EQ<digit>` ... `]` becomes the output of the EQ (or, when it has
/// EQTYPE, EqType) token inside the brackets; `COUNT[EQTYPE...]` and
/// `COUNT[EQUIPMENT...]` are left to the formula's COUNT, as Java (the 9th
/// character is a letter). [token] is the port's token output.
String countEquipmentTokens(String s, String Function(String) token) {
  var i = s.indexOf('COUNT[EQ');
  while (i >= 0) {
    if (i + 8 < s.length) {
      final c = s.codeUnitAt(i + 8);
      if (c == 0x2e || (c >= 0x30 && c <= 0x39)) {
        final close = s.indexOf(']', i + 8);
        if (close >= 0) {
          s = s.substring(0, i) + token(s.substring(i + 6, close)) + s.substring(close + 1);
        }
      }
    }
    i = i + 1 <= s.length ? s.indexOf('COUNT[EQ', i + 1) : -1; // Java's indexOf past the end: -1
  }
  return s;
}

/// The engine for one template (Java PCGenExportHandler).
class TokenSheetExport {
  TokenSheetExport(this.templatePath);
  final String templatePath;

  /// The loop passes one export may make, all loops together (see _Run).
  static int maxLoopPasses = 1000000;

  /// For the measure only: the Java bugs (JB-n, pcgen-bugs.md) to copy, so
  /// that the lines each one changes can be counted as deliberate
  /// differences. Empty (the port's correct reading) everywhere else.
  @visibleForTesting
  static Set<String> javaBugs = {};

  /// The skill index of an `...UNTRAINED` expression: `SKILL<n>.` or
  /// `SKILL.<n>.`; with [javaBug] only the first, as Java (JB-32).
  static int? untrainedIndex(String e, {bool javaBug = false}) {
    final parts = e.split('.');
    final index = parts.first.length > 5 ? parts.first.substring(5) : (parts.length > 2 && !javaBug ? parts[1] : '');
    final n = _Run._javaParseInt(index);
    return n == null || n < 0 ? null : n;
  }

  /// Java Constants.LINE_SEPARATOR (System.lineSeparator), which splits the
  /// template and ends each written line (BufferedWriter.newLine).
  static String get lineSeparator => Platform.isWindows ? '\r\n' : '\n';

  /// [pc] through the template (Java PCGenExportHandler.write(PlayerCharacter)).
  String character(CharacterFacadeImpl pc, {dynamic dataset}) {
    final ctx = PcgenTokenContext(pc, dataset)
      ..outputFilter = ExportPatternFilter.forTemplate(p.basename(templatePath), ConfigurationSettings.getSystemsDir());
    final run = _Run(ctx, templatePath);
    ctx.loop = run.state..javaBugs = javaBugs;
    final root = parse(File(templatePath).readAsStringSync(), source: templatePath);
    // PCGenExportHandler.java:60-72.
    run.loopVariables[null] = '0';
    run.existsOnly = false;
    run.noMoreItems = false;
    run.loopFor(root, 0, 0, 1);
    run.loopVariables.clear();
    return run.out.toString();
  }

  /// [template] as Java reads it (PCGenExportHandler prepareTemplate and
  /// parseFORsAndIIFs): `||` made `| |`, split on line ends with the empty
  /// lines dropped, then the FOR and IIF blocks.
  static TokenForNode parse(String template, {String source = 'template'}) {
    // prepareTemplate: each line, `||` -> `| |` (non-overlapping), then the
    // line separator; Java's readLine drops \r\n, \r and \n alike.
    final prepared = template.split(RegExp(r'\r\n|\r|\n')).map((l) => l.replaceAll('||', '| |')).join('\n');
    final lines = javaTokenize(prepared, '\r\n');
    var i = 0;
    String? next() => i < lines.length ? lines[i++] : null;

    bool isBlockFor(String line) {
      // `|FOR,%x,...`: a multi-line FOR (a one-line |FOR.| is a token).
      final t = javaTokenize(line, ',');
      return t.length > 1 && t[1].startsWith('%');
    }

    bool isBlockIif(String line) => line.startsWith('|IIF(') && !line.contains(',');
    String iifExpression(String line) => line.substring(5, line.lastIndexOf(')'));

    late TokenForNode Function(String) parseFor;
    late TokenIifNode Function(String) parseIif;

    // ExportHandler.parseFORs (1232).
    parseFor = (forLine) {
      final v = getParameters(forLine);
      // Java throws here (parseFORs 1235-1256) and the whole export fails; the
      // port fills the missing parts with '' and says so (review N2).
      if (v.length < 6) {
        PCGenLogging.warningPrint('$source: a FOR line with ${v.length} of 6 parts, the rest taken as empty: $forLine');
      }
      String at(int k) => k < v.length ? v[k] : '';
      final e = at(5);
      final node = TokenForNode(at(1), at(2), at(3), at(4), e.isNotEmpty && (e[0] == '1' || e[0] == '2'));
      for (var line = next(); line != null; line = next()) {
        if (line.startsWith('|FOR')) {
          node.children.add(isBlockFor(line) ? parseFor(line) : line);
        } else if (isBlockIif(line)) {
          node.children.add(parseIif(iifExpression(line)));
        } else if (line.startsWith('|ENDFOR|')) {
          return node;
        } else {
          node.children.add(line);
        }
      }
      return node;
    };

    // ExportHandler.parseIIFs (1335).
    parseIif = (expr) {
      final node = TokenIifNode(expr);
      var trueCase = true;
      void add(Object o) => (trueCase ? node.trueChildren : node.falseChildren).add(o);
      for (var line = next(); line != null; line = next()) {
        if (line.startsWith('|FOR')) {
          add(isBlockFor(line) ? parseFor(line) : line);
        } else if (isBlockIif(line)) {
          add(parseIif(iifExpression(line)));
        } else if (line.startsWith('|ELSE|')) {
          trueCase = false;
        } else if (line.startsWith('|ENDIF|')) {
          return node;
        } else {
          add(line);
        }
      }
      return node;
    };

    // PCGenExportHandler.parseFORsAndIIFs.
    final root = TokenForNode(null, '0', '0', '1', false);
    for (var line = next(); line != null; line = next()) {
      if (line.startsWith('|FOR')) {
        root.children.add(isBlockFor(line) ? parseFor(line) : line);
      } else if (isBlockIif(line)) {
        root.children.add(parseIif(iifExpression(line)));
      } else {
        root.children.add(line);
      }
    }
    return root;
  }

  /// Java ExportHandler.getParameters (1293): [forToken] split on ',', a
  /// formula's commas kept (a part with a '(' before any ')' runs to the
  /// part with the ')').
  static List<String> getParameters(String forToken) {
    final result = <String>[];
    var buf = StringBuffer();
    var inFormula = false;
    for (final s in javaSplit(forToken, ',')) {
      if (s.contains('(') && s.indexOf(')') < s.indexOf('(')) {
        inFormula = true;
        buf.write(s);
      } else if (inFormula && s.contains(')')) {
        inFormula = false;
        buf
          ..write(',')
          ..write(s);
        result.add(buf.toString());
        buf = StringBuffer();
      } else if (inFormula) {
        buf
          ..write(',')
          ..write(s);
      } else {
        result.add(s);
      }
    }
    return result;
  }

  /// Java String.split([sep]) with a one-character literal: trailing empty
  /// parts dropped.
  static List<String> javaSplit(String s, String sep) {
    final parts = s.split(sep);
    while (parts.isNotEmpty && parts.last.isEmpty) {
      parts.removeLast();
    }
    return parts.isEmpty ? [''] : parts;
  }
}

/// One export's state (the fields of Java's ExportHandler).
class _Run {
  _Run(this.ctx, this.source);
  final PcgenTokenContext ctx;

  /// The template, for the warnings.
  final String source;
  StringBuffer out = StringBuffer();

  /// The loop passes one export may make, all loops together (review N1:
  /// one budget, so nested loops cannot multiply). Past it every loop stops
  /// (Java would run on; a bound gone wrong would hang the export).
  int passes = 0;

  /// Counts one loop pass; false when the export's budget is spent, which
  /// is said once (review N3).
  bool _pass() {
    if (++passes <= TokenSheetExport.maxLoopPasses) return true;
    if (passes == TokenSheetExport.maxLoopPasses + 1) {
      PCGenLogging.warningPrint('$source: the export\'s ${TokenSheetExport.maxLoopPasses} loop passes are spent; '
          'the loops left are cut short (a bound gone wrong?)');
    }
    return false;
  }

  final Map<Object?, Object> loopVariables = {};
  final Map<Object?, Object> loopParameters = {};

  /// existsOnly, noMoreItems and checkBefore, shared with the list tokens.
  final TokenLoopState state = TokenLoopState();
  bool get existsOnly => state.existsOnly;
  set existsOnly(bool v) => state.existsOnly = v;
  bool get noMoreItems => state.noMoreItems;
  set noMoreItems(bool v) => state.noMoreItems = v;
  bool get checkBefore => state.checkBefore;
  set checkBefore(bool v) => state.checkBefore = v;
  bool canWrite = true; // ExportHandler.java:152
  bool manualWhitespace = false;
  bool skipMath = false;
  String csheetTag2 = r'\';
  int maxLength = -1; // FileAccess.maxLength

  /// FileAccess.write: [s] cut to [maxLength] when that is set.
  void write(String? s) {
    if (s == null) return;
    out.write(maxLength > 0 && s.length > maxLength ? s.substring(0, maxLength) : s);
  }

  /// FileAccess.encodeWrite: through the template's output filter.
  void encodeWrite(String s) => write(ctx.outputFilter.filterString(s));

  /// ExportHandler.loopFOR (821). A step of 0 runs once (Java would hang).
  void loopFor(TokenForNode node, int start, int end, int step) {
    for (var x = start; step < 0 ? x >= end : x <= end; x += step) {
      if (!_pass() || processLoop(node, x)) break;
      if (step == 0) break;
    }
  }

  /// ExportHandler.processLoop (842).
  bool processLoop(TokenForNode node, int index) {
    loopVariables[node.variable] = index;
    for (final child in node.children) {
      if (child is TokenForNode) {
        final v = child.variable;
        loopVariables[v] = 0;
        existsOnly = child.exists;
        String bound(String s) => replaceVariables(replaceVariables(s, loopParameters), loopVariables);
        final varMin = getVarValue(bound(child.min));
        final varMax = getVarValue(bound(child.max));
        final varStep = getVarValue(bound(child.step));
        loopParameters['$v!MIN'] = varMin;
        loopParameters['$v!MAX'] = varMax;
        // Java stores the max here (ExportHandler.java:868); the port stores the
        // step (JB-31, pcgen-bugs.md). No shipped sheet uses !STEP.
        loopParameters['$v!STEP'] = TokenSheetExport.javaBugs.contains('JB-31') ? varMax : varStep;
        loopFor(child, varMin, varMax, varStep);
        loopParameters.remove('$v!MIN');
        loopParameters.remove('$v!MAX');
        loopParameters.remove('$v!STEP');
        existsOnly = node.exists;
        loopVariables.remove(v);
      } else if (child is TokenIifNode) {
        evaluateIif(child);
      } else {
        final line = replaceVariables(replaceVariables(child as String, loopParameters), loopVariables);
        noMoreItems = false;
        replaceLine(line);
        if (canWrite && !manualWhitespace) out.write(TokenSheetExport.lineSeparator);
        if (existsOnly && noMoreItems) return true;
      }
    }
    return false;
  }

  /// ExportHandler.evaluateIIF (720): the expression with ';' made ',' (a
  /// comma would end the FOR's parameters), then the case's children.
  void evaluateIif(TokenIifNode node) {
    final expr = node.expression.replaceAll(';', ',');
    evaluateIifChildren(evaluateExpression(expr) ? node.trueChildren : node.falseChildren);
  }

  /// ExportHandler.evaluateIIFChildren (746): as processLoop's children,
  /// but a line neither clears nor checks "no more items", and after a FOR
  /// existsOnly is that FOR's own (Java 782).
  void evaluateIifChildren(List<Object> children) {
    for (final child in children) {
      if (child is TokenForNode) {
        final v = child.variable;
        loopVariables[v] = 0;
        existsOnly = child.exists;
        String bound(String s) => replaceVariables(replaceVariables(s, loopParameters), loopVariables);
        final varMin = getVarValue(bound(child.min));
        final varMax = getVarValue(bound(child.max));
        final varStep = getVarValue(bound(child.step));
        loopParameters['$v!MIN'] = varMin;
        loopParameters['$v!MAX'] = varMax;
        loopParameters['$v!STEP'] = varStep; // Java 772: the step here
        loopFor(child, varMin, varMax, varStep);
        loopParameters.remove('$v!MIN');
        loopParameters.remove('$v!MAX');
        loopParameters.remove('$v!STEP');
        existsOnly = child.exists;
        loopVariables.remove(v);
      } else if (child is TokenIifNode) {
        evaluateIif(child);
      } else {
        replaceLine(replaceVariables(replaceVariables(child as String, loopParameters), loopVariables));
        if (canWrite && !manualWhitespace) out.write(TokenSheetExport.lineSeparator);
      }
    }
  }

  /// ExportHandler.evaluateExpression (408).
  bool evaluateExpression(String expr) {
    // .AND. before .OR., each only past the first character, as Java.
    final and = expr.indexOf('.AND.');
    if (and > 0) {
      final left = evaluateExpression(expr.substring(0, and));
      return left && evaluateExpression(expr.substring(and + 5));
    }
    final or = expr.indexOf('.OR.');
    if (or > 0) {
      final left = evaluateExpression(expr.substring(0, or));
      return left || evaluateExpression(expr.substring(or + 4));
    }
    final e = replaceVariables(replaceVariables(expr, loopParameters), loopVariables);
    if (e.startsWith('HASVAR:')) return _intValue(variableValue(e.substring(7).trim())) > 0;
    if (e.startsWith('HASFEAT:')) return ctx.hasFeatKeyed(e.substring(8).trim());
    if (e.startsWith('HASSA:')) return ctx.hasSpecialAbility(e.substring(6).trim());
    if (e.startsWith('HASEQUIP:')) return ctx.hasEquipmentNamed(e.substring(9).trim());
    if (e.startsWith('SPELLCASTER:')) {
      // No shipped sheet uses it; not ported (Java processSpellcasterExpression).
      PCGenLogging.warningPrint('IIF: SPELLCASTER: is not ported yet: $e');
      return false;
    }
    if (e.startsWith('EVEN:')) {
      final i = _javaParseInt(e.substring(5).trim());
      // Java logs and takes it as true.
      if (i == null) return true;
      return i % 2 == 0;
    }
    if (e.endsWith('UNTRAINED') && !e.startsWith('SKILLSIT.')) return _untrained(e);
    final res = jepOnlyValue(e);
    if (res != null) return toJavaFloat(res) == 1.0; // res.equals(JEP_TRUE)
    final parts = javaTokenize(e, ':');
    final String leftToken, rightToken;
    if (parts.length == 1) {
      leftToken = e;
      rightToken = 'TRUE';
    } else if (parts.length != 2) {
      PCGenLogging.warningPrint('evaluateExpression: Incorrect syntax (missing parameter): $e');
      return false;
    } else {
      leftToken = parts[0];
      rightToken = parts[1];
    }
    final leftString = leftToken.startsWith('VAR.') ? javaFloatString(toJavaFloat(variableValue(leftToken.substring(4)))) : tokenText(leftToken);
    final rightString =
        rightToken.startsWith('VAR.') ? javaFloatString(toJavaFloat(variableValue(rightToken.substring(4)))) : tokenText(rightToken);
    final left = _javaParseInt(leftString), right = _javaParseInt(rightString);
    if (left != null && right != null) return left == right;
    // Strings: "=x" the exact text, else x anywhere in it, case ignored.
    if (rightString.startsWith('=')) return leftString == rightString.substring(1);
    return leftString.toUpperCase().contains(rightString.toUpperCase());
  }

  /// The skill's UNTRAINED (Java: the skill's USE_UNTRAINED). Java reads the
  /// index only from `SKILL<n>` (the part before the first '.' cut after 5
  /// characters), so the sheets' `SKILL.%skill.UNTRAINED` is false there for
  /// every skill; the port reads `SKILL.<n>` too (JB-32, not copied). The
  /// flag is the skill's own (review R1 F1; before, the SKILL token's text,
  /// which was "1" for every skill); past the last skill it is false.
  bool _untrained(String e) {
    final n = TokenSheetExport.untrainedIndex(e, javaBug: TokenSheetExport.javaBugs.contains('JB-32'));
    if (n == null) return false;
    return ctx.skillUseUntrained(n) ?? false;
  }

  /// Java Integer.parseInt, or null where it throws.
  static int? _javaParseInt(String s) {
    if (!RegExp(r'^[+-]?[0-9]+$').hasMatch(s)) return null;
    final v = int.tryParse(s);
    if (v == null || v > 2147483647 || v < -2147483648) return null;
    return v;
  }

  /// Java Float.intValue.
  static int _intValue(double d) {
    if (d.isNaN) return 0;
    if (d >= 2147483647) return 2147483647;
    if (d <= -2147483648) return -2147483648;
    return d.truncate();
  }

  /// The text [token] writes (Java replaceToken into a StringWriter).
  String tokenText(String token) {
    final saved = out;
    out = StringBuffer();
    try {
      replaceToken(token);
      return out.toString();
    } finally {
      out = saved;
    }
  }

  /// VariableProcessor.lookupVariable: a defined variable, else the export
  /// token's value as a number (getExportVariable, convertToFloat); null
  /// when neither.
  double? lookupVariable(String name) {
    if (ctx.hasVariable(name)) return ctx.variable(name);
    final t = ctx.pcstring(name).trim();
    if (t.isEmpty || t == name) return null;
    final d = double.tryParse(t);
    return d == null || d.isNaN ? null : d; // convertToFloat: NaN is no number (review R1 N2)
  }

  /// getJepOnlyVariableValue: a number, else the formula as PJEP, or null.
  double? jepOnlyValue(String formula) {
    final n = double.tryParse(formula);
    if (n != null) return n; // Float.valueOf
    return TokenJep(formula, term: lookupVariable, varValue: variableValue, count: (call) {
      final v = ctx.pcstring(call).trim();
      return double.tryParse(v);
    }).value();
  }

  /// PlayerCharacter.getVariableValue: the formula as JEP, else the port's
  /// legacy formula (_Formula) with tokens for terms; 0 when neither.
  double variableValue(String formula) {
    final j = jepOnlyValue(formula);
    if (j != null) return j;
    final d = _Formula(formula, (t) => lookupVariable(t) ?? 0).value();
    return d.isNaN ? 0 : d;
  }

  /// ExportHandler.replaceTokenOIF (2753): OIF(expr,true,false) writes the
  /// case's text; anything after the closing ')' is written too.
  void oif(String s) {
    var paren = 0, count = 0, start = 4;
    final parts = <String>['', '', ''];
    for (var i = start; i < s.length && count != 3; i++) {
      final c = s[i];
      if (c == '(') {
        paren++;
      } else if (c == ')') {
        paren--;
        if (paren == -1) {
          if (count == 2) {
            parts[count++] = s.substring(start, i).trim();
            start = i + 1;
          } else {
            PCGenLogging.warningPrint('OIF: not enough parameters ($count): $s');
          }
        }
      } else if (c == ',' && paren == 0) {
        if (count < 2) {
          parts[count] = s.substring(start, i).trim();
          start = i + 1;
        } else {
          PCGenLogging.warningPrint('OIF: too many parameters: $s');
        }
        count++;
      }
    }
    var remainder = '';
    if (count != 3) {
      PCGenLogging.warningPrint('OIF: invalid parameter count: $count');
    } else {
      remainder = s.substring(start);
      write(parts[evaluateExpression(parts[0]) ? 1 : 2]);
    }
    if (remainder.isNotEmpty) {
      PCGenLogging.warningPrint('OIF: extra characters on line: $remainder');
      write(remainder);
    }
  }

  /// ExportHandler.replaceVariables (391): each key's text replaced by its
  /// value, the longest keys first, then in String order (VariableComparator).
  static String replaceVariables(String expr, Map<Object?, Object> variables) {
    final keys = [for (final k in variables.keys) if (k != null) k.toString()]
      ..sort((a, b) => a.length != b.length ? b.length - a.length : a.compareTo(b));
    for (final k in keys) {
      expr = expr.replaceAll(k, variables[k].toString());
    }
    return expr;
  }

  /// ExportHandler.getVarValue (229): STRLEN[token] made the length of the
  /// token's output, ${...} unwrapped (';' -> ','), then the value as
  /// Java's getVariableValue(...).intValue(). The terms of the formula are
  /// the port's own values (pcvar); COUNT[EQ...] is the resolver's COUNT.
  int getVarValue(String varString) {
    var v = countEquipmentTokens(varString, ctx.pcstring);
    v = _stringLengths(v);
    if (varString.startsWith(r'${') && varString.endsWith('}')) {
      v = varString.substring(2, varString.length - 1).replaceAll(';', ',');
    }
    final d = _Formula(v, ctx.pcvar).value();
    // Java Float.intValue: NaN 0, otherwise cut to a whole number and held
    // in int32 (review N4b).
    if (d.isNaN) return 0;
    if (d >= 2147483647) return 2147483647;
    if (d <= -2147483648) return -2147483648;
    return d.truncate();
  }

  /// processStringLengthTokens (301).
  String _stringLengths(String s) {
    var i = s.indexOf('STRLEN[');
    while (i >= 0) {
      final close = s.indexOf(']', i + 7);
      if (close >= 0) {
        final saved = out;
        out = StringBuffer();
        replaceToken(s.substring(i + 7, close));
        final n = out.length;
        out = saved;
        s = '${s.substring(0, i)}$n${s.substring(close + 1)}';
      }
      i = s.indexOf('STRLEN[', i + 1);
    }
    return s;
  }

  /// processLoopToken (1790) and replaceTokenForDfor (2521): a one-line
  /// |FOR.min,max,step,text,start,end,exists| or |DFOR.min,max,step,
  /// lineMax,lineStep,text,start,end,exists|.
  void forToken(String aString) {
    maxLength = -1;
    existsOnly = false;
    noMoreItems = false;
    checkBefore = false;
    _dfor(aString);
    existsOnly = false;
    noMoreItems = false;
  }

  void _dfor(String aString) {
    final isDforToken = aString.startsWith('DFOR.');
    final toks = javaTokenize(aString.substring(isDforToken ? 5 : 4), ',');
    var t = 0;
    var cMin = 0, cMax = 100, cStep = 1, cStepLine = 1, cStepLineMax = 0;
    var cString = '', cStartLineString = '', cEndLineString = '';
    var isDFor = false;
    var i = 0;
    while (t < toks.length) {
      final tokA = toks[t++];
      switch (i) {
        case 0:
          cMin = getVarValue(tokA);
        case 1:
          cMax = getVarValue(tokA);
        case 2:
          cStep = getVarValue(tokA);
          if (isDforToken) {
            isDFor = true;
            cStepLineMax = t < toks.length ? getVarValue(toks[t++]) : 0;
            cStepLine = t < toks.length ? getVarValue(toks[t++]) : 0;
          }
        case 3:
          cString = tokA;
        case 4:
          cStartLineString = tokA;
        case 5:
          cEndLineString = tokA;
        case 6:
          existsOnly = tokA != '0';
          if (tokA == '2') checkBefore = true;
        default:
          break; // Java logs too many parameters
      }
      i++;
    }
    String special(String s) => switch (s) {
          'COMMA' => ',',
          'NONE' => '',
          'CRLF' => TokenSheetExport.lineSeparator,
          _ => s,
        };
    cStartLineString = special(cStartLineString);
    cEndLineString = special(cEndLineString);

    var iStart = cMin;
    var x = 0;
    while (iStart < cMax) {
      if (!_pass()) return;
      if (x == 0) write(cStartLineString);
      x++;
      var iNow = iStart;
      if (!isDFor) cStepLineMax = iNow + cStep;
      if (cStepLineMax > cMax && !isDFor) cStepLineMax = cMax;
      while (iNow < cStepLineMax || (isDFor && iNow < cMax)) {
        if (!_pass()) return;
        var insideToken = cString.startsWith(csheetTag2);
        final parts = javaTokenize(cString, csheetTag2);
        var j = 0;
        for (final eString in parts) {
          var gString = '';
          var hString = eString;
          var index = 0;
          // A '%' (not the first character) followed by '.' or at the end
          // is the loop index (2653-2677, with Java's eString bound).
          while (hString.indexOf('%', index) > 0) {
            index = hString.indexOf('%', index);
            if (index < hString.length - 1 && hString[index + 1] != '.') {
              index++;
              continue;
            }
            final fString = hString.substring(0, index);
            if (index + 1 < eString.length) gString = hString.substring(index + 1);
            hString = '$fString$iNow$gString';
          }
          if (eString == '%0' || eString == '%1') {
            write('${iNow + int.parse(eString.substring(1))}');
          } else if (insideToken) {
            replaceToken(hString);
          } else {
            final oldSkipMath = skipMath;
            skipMath = true;
            replaceToken(hString);
            skipMath = oldSkipMath;
          }
          if (checkBefore && noMoreItems) {
            iNow = cMax;
            iStart = cMax;
            if (j == 0) existsOnly = false;
            break;
          }
          ++j;
          insideToken = !insideToken;
        }
        iNow += cStepLine;
        if (cStepLine == 0) break;
      }
      if (cStepLine > 0 || (cStepLine == 0 && x == cStep) || existsOnly == noMoreItems) {
        write(cEndLineString);
        x = 0;
        if (existsOnly && noMoreItems) return;
      }
      iStart += cStep;
      if (cStep <= 0) return; // Java would hang
    }
  }

  /// ExportHandler.replaceLine (1451): the text between pipes is a token,
  /// the rest is written as it is.
  void replaceLine(String line) {
    final last = line.lastIndexOf('|');
    if (last < 0 && line.isNotEmpty) outputNonToken(line);
    if (last >= 1) {
      final toks = javaTokenize(line, '|');
      var inPipe = line.startsWith('|');
      final lastIsPipe = line.endsWith('|');
      for (var k = 0; k < toks.length; k++) {
        final more = k + 1 < toks.length;
        if (inPipe) {
          if (more || lastIsPipe) replaceToken(toks[k]);
        } else {
          outputNonToken(toks[k]);
        }
        if (more) inPipe = !inPipe;
      }
    }
  }

  /// ExportHandler.outputNonToken (1205).
  void outputNonToken(String text) {
    if (canWrite && text.isNotEmpty) {
      write(manualWhitespace ? text.replaceAll(RegExp(r'[ \t]'), '') : text);
    }
  }

  /// ExportHandler.replaceToken (1524), part 1.
  void replaceToken(String s) {
    try {
      // isPlainText (1693).
      if (s.isEmpty || (!canWrite && s[0] != '%')) return;
      if (s == '%') {
        canWrite = true;
        return;
      }
      if (s.startsWith(r'${') && s.endsWith('}')) return; // part 4a
      maxLength = -1;
      // isFilterToken (1710): %X without < or > (part 4b).
      if (s[0] == '%' && s.length > 1 && !s.contains('<') && !s.contains('>')) return;
      var token = s;
      // isValidSubToken (1722) / replaceSubToken (1757): SUBn.X writes X cut to n.
      if (token.startsWith('SUB') && token.indexOf('.') > 3) {
        final dot = token.indexOf('.');
        final n = int.tryParse(token.substring(3, dot)) ?? -1;
        if (n > 0) {
          token = token.substring(dot + 1);
          maxLength = n;
        }
      }
      final firstOrNull = javaTokenize(token, '.,').firstOrNull;
      // A token of only '.' and ',': Java's nextToken throws; it logs and
      // writes nothing (review N1).
      if (firstOrNull == null) {
        maxLength = -1;
        return;
      }
      final first = firstOrNull;
      var test = token;
      if (test.contains(',')) test = test.substring(0, test.indexOf(','));
      if (test.contains('~')) test = test.substring(0, test.indexOf('~'));
      if (token.startsWith('FOR.') || token.startsWith('DFOR.')) {
        forToken(token);
        return;
      } else if (token.startsWith('OIF(')) {
        oif(token);
      } else if (_math(test) && !skipMath) {
        maxLength = -1;
        return; // part 4a
      } else if (token.startsWith('CSHEETTAG2.')) {
        csheetTag2 = token.substring(11, 12);
        maxLength = -1;
        return;
      } else if (token.contains('.INFO.')) {
        // INFO tokens: part 5 (Java PlayerCharacter.getInfoToken).
      } else if (javaTokenNames.contains(first)) {
        writeKnownToken(first, token);
      } else {
        final len = token.trim().length;
        if (manualWhitespace) {
          if (len > 0) write(token.replaceAll(RegExp(r'[ \t]'), ''));
        } else {
          write(token);
        }
      }
      maxLength = -1;
    } catch (e) {
      // Java logs "Error replacing" and goes on.
      maxLength = -1;
    }
  }

  /// containsMathematicalToken (1744).
  static bool _math(String t) =>
      t.contains('+') ||
      t.contains('-') ||
      t.contains('.INTVAL') ||
      t.contains('.SIGN') ||
      t.contains('.NOZERO') ||
      t.contains('.TRUNC') ||
      t.contains('*') ||
      t.contains('/');

  /// A token of Java's TOKEN_MAP: the engine's own (the whitespace tokens,
  /// which set the handler's state) or the port's resolver, encoded through
  /// the output filter unless the token is not (Token.isEncoded).
  void writeKnownToken(String first, String token) {
    switch (first) {
      case 'MANUALWHITESPACE': // plugin/exporttokens/deprecated/ManualWhitespaceToken.java
        manualWhitespace = true;
        return;
      case 'ENDMANUALWHITESPACE': // .../EndManualWhitespaceToken.java
        manualWhitespace = false;
        return;
      case 'SPACE': // .../SpaceToken.java
        encodeWrite(' ');
        return;
      case 'BR': // .../BRToken.java
        encodeWrite('[BR]');
        return;
      case 'PIPE': // .../PipeToken.java
        encodeWrite('|');
        return;
    }
    write(ctx.pcstring(token));
    if (state.stopWriting) {
      state.stopWriting = false;
      canWrite = false; // WeaponToken with checkBefore (setCanWrite(false))
    }
  }
}

/// A bound's formula: numbers, + - * / and parentheses, the other terms
/// (COUNT[...], tokens, count(...)) the port's values through [term].
///
/// A .INTVAL or .TRUNC after a parenthesis cuts it to a whole number. Java
/// does not: JEP rejects the suffix, and the old parser (processBrokenParser)
/// splits on + - * / and reads `((18` and `7)).INTVAL` as 0, so Java 798
/// gives 0 for `((18-STRLEN[HEIGHT])).INTVAL` and the text sheets' padding
/// loops write nothing. The port keeps the padding the sheet asks for (JB-33,
/// pcgen-bugs.md); with JB-33 in [TokenSheetExport.javaBugs] (the measure's
/// count of deliberate differences) such a group is 0, as Java's.
class _Formula {
  _Formula(this.s, this.term);
  final String s;
  final double Function(String) term;
  int i = 0;

  double value() {
    try {
      final v = _sum();
      return i < s.length ? double.nan : v;
    } catch (_) {
      return double.nan;
    }
  }

  void _skip() {
    while (i < s.length && s[i] == ' ') {
      i++;
    }
  }

  double _sum() {
    var v = _product();
    for (_skip(); i < s.length && (s[i] == '+' || s[i] == '-'); _skip()) {
      final op = s[i++];
      final r = _product();
      v = op == '+' ? v + r : v - r;
    }
    return v;
  }

  double _product() {
    var v = _unary();
    for (_skip(); i < s.length && (s[i] == '*' || s[i] == '/'); _skip()) {
      final op = s[i++];
      final r = _unary();
      v = op == '*' ? v * r : v / r;
    }
    return v;
  }

  double _unary() {
    _skip();
    if (i < s.length && (s[i] == '-' || s[i] == '+')) {
      final neg = s[i++] == '-';
      final v = _unary();
      return neg ? -v : v;
    }
    if (i < s.length && s[i] == '(') {
      i++;
      final v = _sum();
      _skip();
      if (i >= s.length || s[i] != ')') throw const FormatException('no )');
      i++;
      for (final suffix in const ['.INTVAL', '.TRUNC']) {
        if (s.startsWith(suffix, i)) {
          i += suffix.length;
          return TokenSheetExport.javaBugs.contains('JB-33') ? 0 : v.truncateToDouble();
        }
      }
      return v;
    }
    return _atom();
  }

  /// A number, or a term up to the next operator at depth 0 (brackets,
  /// parentheses and quotes kept whole: COUNT[...], count("A","B")).
  double _atom() {
    final start = i;
    var depth = 0;
    String? quote;
    while (i < s.length) {
      final c = s[i];
      if (quote != null) {
        if (c == quote) quote = null;
      } else if (c == '"' || c == "'") {
        quote = c;
      } else if (c == '[' || c == '(') {
        depth++;
      } else if (c == ']' || c == ')') {
        if (depth == 0) break;
        depth--;
      } else if (depth == 0 && '+-*/ '.contains(c)) {
        break;
      }
      i++;
    }
    final t = s.substring(start, i);
    if (t.isEmpty) throw const FormatException('no term');
    return double.tryParse(t) ?? term(t);
  }
}
