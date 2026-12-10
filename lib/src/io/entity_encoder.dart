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

// Translation of pcgen.io.EntityEncoder (pcgen-java 798dca368e), exact:
// the same entities, and the same results for odd input, because Java's
// StringTokenizer (delimiters returned as tokens, no empty tokens) is
// reproduced by [_tokens].

/// Encodes and decodes the characters PCG files cannot hold literally.
///
/// ```text
/// "\n" <-> "&nl;"     "\r" <-> "&cr;"      "\f" <-> "&lf;"
/// ":"  <-> "&colon;"  "|"  <-> "&pipe;"    "&"  <-> "&amp;"
/// "["  <-> "&lbracket;"                    "]"  <-> "&rbracket;"
/// ```
/// [encodeLight] maps only `\n`, `\r`, `\f`, `|` and `&`.
/// A backslash is a delimiter in Java's ENCODE strings but has no entity, so
/// it is written as it is.
class EntityEncoder {
  EntityEncoder._();

  static const String _encodeChars = '\\\n\r\f:|[]&';
  static const String _encodeLightChars = '\\\n\r\f|&';

  static final _EntityMap _entities = _EntityMap()
    ..put('\n', '&nl;')
    ..put('\r', '&cr;')
    ..put('\f', '&lf;')
    ..put(':', '&colon;')
    ..put('|', '&pipe;')
    ..put('[', '&lbracket;')
    ..put(']', '&rbracket;')
    ..put('&', '&amp;');

  static final _EntityMap _entitiesLight = _EntityMap()
    ..put('\n', '&nl;')
    ..put('\r', '&cr;')
    ..put('\f', '&lf;')
    ..put('|', '&pipe;')
    ..put('&', '&amp;');

  /// Java's `StringTokenizer(s, delims, true)`: each delimiter character is
  /// its own token, the text between delimiters is one token, and there are
  /// no empty tokens.
  static List<String> _tokens(String s, String delims) {
    final out = <String>[];
    final run = StringBuffer();
    for (final ch in s.split('')) {
      if (delims.contains(ch)) {
        if (run.isNotEmpty) {
          out.add(run.toString());
          run.clear();
        }
        out.add(ch);
      } else {
        run.write(ch);
      }
    }
    if (run.isNotEmpty) out.add(run.toString());
    return out;
  }

  /// Decodes entities. An `&` starts an entity made of it and the next two
  /// tokens; if they are not a known entity they are kept as they are, and
  /// an `&` near the end with fewer than two tokens after it is kept too.
  static String decode(String s) {
    final buffer = StringBuffer();
    final tokens = _tokens(s, '&;');
    var i = 0;
    while (i < tokens.length) {
      final cToken = tokens[i++];
      if (cToken == '&') {
        if (i + 1 < tokens.length) {
          final tok1 = tokens[i++];
          final tok2 = tokens[i++];
          buffer.write(_entities.get(cToken + tok1 + tok2));
        } else {
          // NoSuchElementException in Java: keep what was there.
          buffer.write(cToken);
          if (i < tokens.length) buffer.write(tokens[i++]);
        }
      } else {
        buffer.write(cToken);
      }
    }
    return buffer.toString();
  }

  /// Encodes `\n \r \f : | [ ] &`. A null string gives ''.
  static String encode(String? s) {
    if (s == null) return '';
    final buffer = StringBuffer();
    for (final t in _tokens(s, _encodeChars)) {
      buffer.write(_entities.get(t));
    }
    return buffer.toString();
  }

  /// Encodes only `\n \r \f | &` (Java's encodeLight). A null string gives ''.
  static String encodeLight(String? s) {
    if (s == null) return '';
    final buffer = StringBuffer();
    for (final t in _tokens(s, _encodeLightChars)) {
      buffer.write(_entitiesLight.get(t));
    }
    return buffer.toString();
  }
}

/// Java's EntityMap: a two-way map whose get returns the key itself when it
/// has no entry.
class _EntityMap {
  final Map<String, String> _map = {};

  String get(String key) => _map[key] ?? key;

  void put(String key, String value) {
    _map[key] = value;
    _map[value] = key;
  }
}
