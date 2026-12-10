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

// FP-175a: reads the text of a Java `.properties` file as
// java.util.Properties.load does, for the converter of Java's
// LanguageBundle*.properties into the port's assets/lang JSON files.

/// The key/value pairs of [text], in file order (a later repeat of a key
/// replaces the value in place), as java.util.Properties.load reads them:
///
/// - a natural line ends at `\n`, `\r` or `\r\n`;
/// - a line whose first non-blank character is `#` or `!` is a comment, and
///   a blank line is skipped;
/// - a line ending in an odd number of backslashes goes on with the next
///   line, whose leading blanks are dropped;
/// - the key ends at the first unescaped `=`, `:` or blank; blanks, then one
///   `=` or `:`, then blanks are skipped before the value;
/// - escapes in keys and values: `\t`, `\n`, `\f`, `\r`, `\uXXXX`; any other
///   escaped character stands for itself.
Map<String, String> parseJavaProperties(String text) {
  final out = <String, String>{};
  final lines = text.split(RegExp(r'\r\n|\r|\n'));
  var i = 0;
  bool isBlank(String c) => c == ' ' || c == '\t' || c == '\f';
  while (i < lines.length) {
    var line = lines[i++];
    var s = 0;
    while (s < line.length && isBlank(line[s])) {
      s++;
    }
    if (s == line.length) continue;
    if (line[s] == '#' || line[s] == '!') continue;
    // Join continuation lines.
    var logical = line.substring(s);
    while (_endsWithOddBackslashes(logical)) {
      logical = logical.substring(0, logical.length - 1);
      if (i == lines.length) break;
      var next = lines[i++];
      var t = 0;
      while (t < next.length && isBlank(next[t])) {
        t++;
      }
      logical += next.substring(t);
    }
    // Split key and value.
    var k = 0;
    var precedingBackslash = false;
    var hasSep = false;
    var valueStart = logical.length;
    while (k < logical.length) {
      final c = logical[k];
      if ((c == '=' || c == ':') && !precedingBackslash) {
        valueStart = k + 1;
        hasSep = true;
        break;
      } else if (isBlank(c) && !precedingBackslash) {
        valueStart = k + 1;
        break;
      }
      precedingBackslash = c == '\\' ? !precedingBackslash : false;
      k++;
    }
    while (valueStart < logical.length) {
      final c = logical[valueStart];
      if (!isBlank(c)) {
        if (!hasSep && (c == '=' || c == ':')) {
          hasSep = true;
        } else {
          break;
        }
      }
      valueStart++;
    }
    final key = _unescape(logical.substring(0, k));
    final value = _unescape(logical.substring(valueStart.clamp(0, logical.length)));
    out[key] = value;
  }
  return out;
}

bool _endsWithOddBackslashes(String s) {
  var n = 0;
  for (var j = s.length - 1; j >= 0 && s[j] == '\\'; j--) {
    n++;
  }
  return n.isOdd;
}

String _unescape(String s) {
  if (!s.contains('\\')) return s;
  final b = StringBuffer();
  for (var j = 0; j < s.length; j++) {
    final c = s[j];
    if (c != '\\' || j + 1 >= s.length) {
      b.write(c);
      continue;
    }
    final e = s[++j];
    switch (e) {
      case 't':
        b.write('\t');
      case 'n':
        b.write('\n');
      case 'f':
        b.write('\f');
      case 'r':
        b.write('\r');
      case 'u':
        if (j + 5 > s.length) throw FormatException('Malformed \\uxxxx encoding', s, j);
        final hex = s.substring(j + 1, j + 5);
        final v = int.tryParse(hex, radix: 16);
        if (v == null || hex.length != 4) throw FormatException('Malformed \\uxxxx encoding', s, j);
        b.writeCharCode(v);
        j += 4;
      default:
        b.write(e);
    }
  }
  return b.toString();
}
