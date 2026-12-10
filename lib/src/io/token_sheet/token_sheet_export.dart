// FP-212: Java's token output sheets (pcgen.io.ExportHandler and
// PCGenExportHandler at 798dca368e): csheet_*/psheet_* templates that are not
// FreeMarker, with |TOKEN| fields, |FOR|, |IIF| and |%| blocks.
//
// The token values come from the port's token resolver (PcgenTokenContext,
// the same one the .ftl sheets use): in Java, the .ftl pcstring goes through
// this same ExportHandler.replaceToken (CharacterExportAction.java:50).
//
// Part 1 (this file so far) is the engine's core: the template read and split
// as Java's, the FOR/IIF tree, the root loop, each line's text and tokens,
// the output filter and Java's own tokens of the engine. Not yet (later
// parts; they write nothing until then):
//   - a multi-line FOR (part 2) and a one-line |FOR.| / |DFOR.| (part 2);
//   - IIF blocks and |OIF(| (part 3);
//   - math mode and ${...} (part 4a), the %filter tokens (part 4b);
//   - party sheets (part 6).

import 'dart:io';

import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/filters/export_pattern_filter.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/token_sheet/java_token_names.dart';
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

/// The engine for one template (Java PCGenExportHandler).
class TokenSheetExport {
  TokenSheetExport(this.templatePath);
  final String templatePath;

  /// Java Constants.LINE_SEPARATOR (System.lineSeparator), which splits the
  /// template and ends each written line (BufferedWriter.newLine).
  static String get lineSeparator => Platform.isWindows ? '\r\n' : '\n';

  /// [pc] through the template (Java PCGenExportHandler.write(PlayerCharacter)).
  String character(CharacterFacadeImpl pc, {dynamic dataset}) {
    final run = _Run(PcgenTokenContext(pc, dataset)
      ..outputFilter = ExportPatternFilter.forTemplate(p.basename(templatePath), ConfigurationSettings.getSystemsDir()));
    final root = parse(File(templatePath).readAsStringSync());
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
  static TokenForNode parse(String template) {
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
  _Run(this.ctx);
  final PcgenTokenContext ctx;
  final StringBuffer out = StringBuffer();

  final Map<Object?, Object> loopVariables = {};
  bool existsOnly = false, noMoreItems = false;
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

  /// ExportHandler.loopFOR (821).
  void loopFor(TokenForNode node, int start, int end, int step) {
    for (var x = start; step < 0 ? x >= end : x <= end; x += step) {
      if (processLoop(node, x)) break;
    }
  }

  /// ExportHandler.processLoop (842). A nested multi-line FOR and an IIF
  /// block are parts 2 and 3: nothing is written for them yet.
  bool processLoop(TokenForNode node, int index) {
    loopVariables[node.variable] = index;
    for (final child in node.children) {
      if (child is TokenForNode || child is TokenIifNode) continue; // parts 2, 3
      final line = child as String;
      noMoreItems = false;
      replaceLine(line);
      if (canWrite && !manualWhitespace) out.write(TokenSheetExport.lineSeparator);
      if (existsOnly && noMoreItems) return true;
    }
    return false;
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
      final first = javaTokenize(token, '.,').firstOrNull ?? '';
      var test = token;
      if (test.contains(',')) test = test.substring(0, test.indexOf(','));
      if (test.contains('~')) test = test.substring(0, test.indexOf('~'));
      if (token.startsWith('FOR.') || token.startsWith('DFOR.')) {
        maxLength = -1;
        return; // part 2
      } else if (token.startsWith('OIF(')) {
        // part 3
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
  }
}
