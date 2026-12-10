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

// FreeMarker's white-space rules, applied to the template text before it is
// parsed (FP-9). FreeMarker applies them to the template, not the output:
//
// - White-space stripping (on unless <#ftl strip_whitespace=false>): in a line
//   that holds only FTL tags (<#...>, </#...>, <@...>, </@...>) and FTL
//   comments, the indentation and the trailing white-space with the line break
//   are dropped.
// - <#t>: drop the leading and trailing white-space of its line (the trailing
//   part includes the line break). <#lt>: only the leading part. <#rt>: only
//   the trailing part. <#nt>: no stripping in this line. Where the directive
//   stands in the line does not matter; the directive itself prints nothing.
//
// Reference: FreeMarker manual, "White-space stripping" and "t, lt, rt".

/// Where the FTL tag that starts at [from] (its '<') ends: the index of its
/// closing '>', or -1. A '>' inside quotes, parentheses or brackets does not
/// end the tag, as in FreeMarker (so <#if (a > 0)> works).
int ftlTagEnd(String src, int from) {
  var depth = 0;
  String? quote;
  for (var i = from + 1; i < src.length; i++) {
    final c = src[i];
    if (quote != null) {
      if (c == r'\') {
        i++;
      } else if (c == quote) {
        quote = null;
      }
      continue;
    }
    if (c == '"' || c == "'") {
      quote = c;
    } else if (c == '(' || c == '[' || c == '{') {
      depth++;
    } else if (c == ')' || c == ']' || c == '}') {
      if (depth > 0) depth--;
    } else if (c == '>' && depth == 0) {
      return i;
    }
  }
  return -1;
}

/// The end (index of the closing '}') of the interpolation starting at
/// [from] (its '$'), or -1.
int ftlInterpolationEnd(String src, int from) {
  var depth = 0;
  String? quote;
  for (var i = from + 2; i < src.length; i++) {
    final c = src[i];
    if (quote != null) {
      if (c == r'\') {
        i++;
      } else if (c == quote) {
        quote = null;
      }
      continue;
    }
    if (c == '"' || c == "'") {
      quote = c;
    } else if (c == '{' || c == '(' || c == '[') {
      depth++;
    } else if (c == ')' || c == ']') {
      if (depth > 0) depth--;
    } else if (c == '}') {
      if (depth == 0) return i;
      depth--;
    }
  }
  return -1;
}

enum _Kind { tag, comment, interpolation, trim, leftTrim, rightTrim, noTrim }

class _Span {
  _Span(this.start, this.end, this.kind);
  final int start; // first char
  final int end; // one past the last char
  final _Kind kind;
  bool get isTrimDirective =>
      kind == _Kind.trim || kind == _Kind.leftTrim ||
      kind == _Kind.rightTrim || kind == _Kind.noTrim;
}

final _directiveStart = RegExp(r'<(#|/#|@|/@)');
final _trimDirective = RegExp(r'^<#(t|lt|rt|nt)\s*/?>$');

List<_Span> _spans(String src) {
  final spans = <_Span>[];
  var i = 0;
  while (i < src.length) {
    final c = src[i];
    if (c == '<' && src.startsWith('<#--', i)) {
      final e = src.indexOf('-->', i + 4);
      final end = e < 0 ? src.length : e + 3;
      spans.add(_Span(i, end, _Kind.comment));
      i = end;
      continue;
    }
    if (c == '<' && _directiveStart.matchAsPrefix(src, i) != null) {
      final e = ftlTagEnd(src, i);
      final end = e < 0 ? src.length : e + 1;
      final text = src.substring(i, end);
      final m = _trimDirective.firstMatch(text);
      final kind = m == null
          ? _Kind.tag
          : switch (m.group(1)) {
              't' => _Kind.trim,
              'lt' => _Kind.leftTrim,
              'rt' => _Kind.rightTrim,
              _ => _Kind.noTrim,
            };
      spans.add(_Span(i, end, kind));
      i = end;
      continue;
    }
    if (c == r'$' && i + 1 < src.length && src[i + 1] == '{') {
      final e = ftlInterpolationEnd(src, i);
      final end = e < 0 ? src.length : e + 1;
      spans.add(_Span(i, end, _Kind.interpolation));
      i = end;
      continue;
    }
    i++;
  }
  return spans;
}

bool _isSpace(String c) => c == ' ' || c == '\t' || c == '\r' || c == '\n' ||
    c == '\f' || c == String.fromCharCode(0xA0);

/// [src] with FreeMarker's white-space stripping and the <#t>, <#lt>, <#rt>,
/// <#nt> directives applied, and those four directives removed.
String applyFtlWhitespace(String src) {
  final strip = !RegExp(r'^\s*<#ftl\b[^>]*strip_whitespace\s*=\s*false')
      .hasMatch(src);
  final spans = _spans(src);
  final drop = List<bool>.filled(src.length, false);
  final inSpan = List<int>.filled(src.length, -1); // span index per char
  for (var k = 0; k < spans.length; k++) {
    final s = spans[k];
    for (var i = s.start; i < s.end; i++) {
      inSpan[i] = k;
    }
    if (s.isTrimDirective) {
      for (var i = s.start; i < s.end; i++) {
        drop[i] = true;
      }
    }
  }

  var ls = 0;
  while (ls < src.length) {
    var nl = src.indexOf('\n', ls);
    final lineEnd = nl < 0 ? src.length : nl + 1; // includes the line break
    var hasTag = false, hasContent = false;
    var t = false, lt = false, rt = false, nt = false;
    for (var i = ls; i < lineEnd; i++) {
      final k = inSpan[i];
      if (k < 0) {
        if (!_isSpace(src[i])) hasContent = true;
        continue;
      }
      final s = spans[k];
      switch (s.kind) {
        case _Kind.interpolation:
          hasContent = true;
        case _Kind.tag:
        case _Kind.comment:
          hasTag = true;
        case _Kind.trim:
          if (s.start >= ls) t = true;
        case _Kind.leftTrim:
          if (s.start >= ls) lt = true;
        case _Kind.rightTrim:
          if (s.start >= ls) rt = true;
        case _Kind.noTrim:
          if (s.start >= ls) nt = true;
      }
    }
    final anyTrim = t || lt || rt;
    if (strip && !nt && hasTag && !hasContent) {
      for (var i = ls; i < lineEnd; i++) {
        if (inSpan[i] < 0) drop[i] = true;
      }
    } else if (anyTrim) {
      if (t || lt) {
        for (var i = ls; i < lineEnd; i++) {
          final k = inSpan[i];
          if (k >= 0 && spans[k].isTrimDirective) continue;
          if (k >= 0 || !_isSpace(src[i]) || src[i] == '\n') break;
          drop[i] = true;
        }
      }
      if (t || rt) {
        for (var i = lineEnd - 1; i >= ls; i--) {
          final k = inSpan[i];
          if (k >= 0 && spans[k].isTrimDirective) continue;
          if (k >= 0 || !_isSpace(src[i])) break;
          drop[i] = true;
        }
      }
    }
    ls = lineEnd;
  }

  final out = StringBuffer();
  for (var i = 0; i < src.length; i++) {
    if (!drop[i]) out.write(src[i]);
  }
  return out.toString();
}
