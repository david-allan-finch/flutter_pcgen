// FP-175b: finds display text written into widgets (literal strings) in Dart
// source, for the test that keeps lib/src/gui2 reading its text from
// LanguageBundle. A small lexer: comments, string literals (raw, triple,
// adjacent, with ${} interpolation) and brackets, so that a string's place
// is known: the call it is an argument of, and the named argument it is
// the value of.

import 'dart:io';

/// One literal display string found.
class UiLiteral {
  UiLiteral(this.file, this.line, this.text, this.where);

  final String file;
  final int line;

  /// The literal's text without its interpolations (`Level $n` -> `Level `).
  final String text;

  /// The call or named argument that makes it display text.
  final String where;

  @override
  String toString() => '$file:$line [$where] "$text"';
}

/// Calls whose positional (or `text:`) string is shown to the user: Flutter's
/// text widgets, and the port's helpers that put their arguments on screen.
const displayCalls = {
  'Text', 'SelectableText', 'TextSpan', 'Tab', 'Tooltip', 'SnackBar',
  '_showInfo', '_showError', 'showErrorMessage', 'showWarningMessage', 'showInfoMessage', '_showPathDialog',
  '_sectionHeader', '_fmtBtn',
};

/// Named arguments whose string value is shown to the user.
const displayArgs = {
  'tooltip', 'labelText', 'hintText', 'helperText', 'errorText', 'prefixText', 'suffixText', 'counterText',
  'message', 'semanticLabel', 'semanticsLabel', 'title', 'label', 'text', 'subtitle', 'applicationName',
  'barrierLabel', 'confirmText', 'cancelText', 'helpText', 'fieldLabelText', 'fieldHintText', 'tooltipMessage',
};

class _Frame {
  _Frame(this.callee);
  final String? callee; // the identifier before '(' (null for other brackets)
  String? namedArg; // the named argument being read at this depth
}

/// The display literals in [source] (the file [file]).
List<UiLiteral> scanUiLiterals(String file, String source) {
  final out = <UiLiteral>[];
  final stack = <_Frame>[_Frame(null)];
  var i = 0, line = 1;
  String? lastIdent; // the last identifier read, for "name(" and "name:"
  var lastSignificant = '';
  final n = source.length;
  bool isIdStart(String c) => RegExp(r'[A-Za-z_$]').hasMatch(c);
  bool isId(String c) => RegExp(r'[A-Za-z0-9_$]').hasMatch(c);

  // Strings at the top level of an interpolation inside a string (the
  // 'none' in `'Mode: ${m ?? 'none'}'`): shown as part of that string.
  final nested = <(int, String)>[];

  // Reads a string literal starting at i; returns its text without
  // interpolations and moves i past it.
  String readString() {
    var raw = false;
    if (source[i] == 'r') {
      raw = true;
      i++;
    }
    final q = source[i];
    final triple = i + 2 < n && source[i + 1] == q && source[i + 2] == q;
    i += triple ? 3 : 1;
    final b = StringBuffer();
    while (i < n) {
      final c = source[i];
      if (c == '\n') line++;
      if (!raw && c == '\\') {
        if (i + 1 < n && source[i + 1] == '\n') line++;
        final e = i + 1 < n ? source[i + 1] : '';
        b.write(switch (e) { 'n' => '\n', 't' => '\t', 'r' => '\r', _ => e });
        i += 2;
        continue;
      }
      if (triple ? (c == q && i + 2 < n && source[i + 1] == q && source[i + 2] == q) : c == q) {
        i += triple ? 3 : 1;
        return b.toString();
      }
      if (!raw && c == r'$') {
        if (i + 1 < n && source[i + 1] == '{') {
          // Skip the interpolated expression; a string at its top level
          // (not a call's or an index's argument) is display text too.
          var depth = 1, args = 0;
          i += 2;
          while (i < n && depth > 0) {
            final d = source[i];
            if (d == '\n') line++;
            if (d == '{') depth++;
            if (d == '}') depth--;
            if (d == '(' || d == '[') args++;
            if (d == ')' || d == ']') args--;
            final rawHere = d == 'r' && i + 1 < n && (source[i + 1] == "'" || source[i + 1] == '"') && !isId(source[i - 1]);
            if (d == "'" || d == '"' || rawHere) {
              final at = line;
              final t = readString();
              if (args == 0 && depth == 1) nested.add((at, t));
              continue;
            }
            i++;
          }
          continue;
        }
        if (i + 1 < n && isIdStart(source[i + 1])) {
          i++;
          while (i < n && isId(source[i]) && source[i] != r'$') {
            i++;
          }
          continue;
        }
      }
      b.write(c);
      i++;
    }
    return b.toString();
  }

  while (i < n) {
    final c = source[i];
    if (c == '\n') {
      line++;
      i++;
      continue;
    }
    if (c == ' ' || c == '\t' || c == '\r') {
      i++;
      continue;
    }
    if (c == '/' && i + 1 < n && source[i + 1] == '/') {
      while (i < n && source[i] != '\n') {
        i++;
      }
      continue;
    }
    if (c == '/' && i + 1 < n && source[i + 1] == '*') {
      i += 2;
      while (i + 1 < n && !(source[i] == '*' && source[i + 1] == '/')) {
        if (source[i] == '\n') line++;
        i++;
      }
      i += 2;
      continue;
    }
    final isRawString = c == 'r' && i + 1 < n && (source[i + 1] == "'" || source[i + 1] == '"') &&
        !(i > 0 && isId(source[i - 1]));
    if (c == "'" || c == '"' || isRawString) {
      final startLine = line;
      nested.clear();
      final text = readString();
      final inner = [...nested];
      final top = stack.last;
      String? where;
      if (top.namedArg != null && displayArgs.contains(top.namedArg)) {
        where = '${top.namedArg}:';
      } else if (top.namedArg == null && displayCalls.contains(top.callee)) {
        where = '${top.callee}(';
      }
      // A string directly after "import"/"export"/"part" is a URI.
      final isDirective = const {'import', 'export', 'part'}.contains(lastSignificant);
      if (where != null && !isDirective && RegExp(r'[A-Za-z]').hasMatch(text)) {
        out.add(UiLiteral(file, startLine, text, where));
      }
      if (where != null) {
        for (final (at, t) in inner) {
          if (RegExp(r'[A-Za-z]').hasMatch(t)) out.add(UiLiteral(file, at, t, where));
        }
      }
      lastIdent = null;
      lastSignificant = 'string';
      continue;
    }
    if (isIdStart(c)) {
      final s = i;
      while (i < n && isId(source[i])) {
        i++;
      }
      lastIdent = source.substring(s, i);
      lastSignificant = lastIdent;
      continue;
    }
    if (c == '(' || c == '[' || c == '{') {
      stack.add(_Frame(c == '(' ? lastIdent : null));
      lastIdent = null;
      lastSignificant = c;
      i++;
      continue;
    }
    if (c == ')' || c == ']' || c == '}') {
      if (stack.length > 1) stack.removeLast();
      lastIdent = null;
      lastSignificant = c;
      i++;
      continue;
    }
    if (c == ':' && lastIdent != null && stack.last.callee != null) {
      // "name:" inside a call: a named argument (a ternary's ':' follows an
      // expression, which is not an identifier read just now in practice).
      stack.last.namedArg = lastIdent;
      lastIdent = null;
      lastSignificant = ':';
      i++;
      continue;
    }
    if (c == ',') {
      stack.last.namedArg = null;
    }
    lastIdent = null;
    lastSignificant = c;
    i++;
  }
  return out;
}

/// The library files of the project in [root] reachable from `lib/main.dart`
/// through `import`, `export` and `part` lines (package:flutter_pcgen/ and
/// relative URIs), as `lib/...` paths with `/`. Files nothing reaches are
/// not part of the app the user sees.
Set<String> reachableLibFiles({String root = '.', String package = 'flutter_pcgen'}) {
  final seen = <String>{};
  final todo = ['lib/main.dart'];
  final directive = RegExp(r'''^\s*(?:import|export|part)\s+['"]([^'"]+)['"]''', multiLine: true);
  while (todo.isNotEmpty) {
    final f = todo.removeLast();
    if (seen.contains(f)) continue;
    final file = File('$root/$f');
    if (!file.existsSync()) continue;
    seen.add(f);
    for (final m in directive.allMatches(file.readAsStringSync())) {
      final uri = m.group(1)!;
      if (uri.startsWith('package:$package/')) {
        todo.add('lib/${uri.substring('package:$package/'.length)}');
      } else if (!uri.contains(':')) {
        todo.add(_normalise('${f.substring(0, f.lastIndexOf('/') + 1)}$uri'));
      }
    }
  }
  return seen;
}

String _normalise(String path) {
  final out = <String>[];
  for (final part in path.split('/')) {
    if (part == '..') {
      out.removeLast();
    } else if (part != '.') {
      out.add(part);
    }
  }
  return out.join('/');
}

/// The bundle keys written as whole string literals in [source]: Java's
/// (`in_...`) and the port's (`fp_...`).
Set<String> bundleKeysIn(String source) => {
      for (final m in RegExp(r'''['"]((?:in|fp)_[A-Za-z0-9_]+)['"]''').allMatches(source)) m.group(1)!,
    };
