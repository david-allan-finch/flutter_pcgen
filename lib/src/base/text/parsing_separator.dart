// Copyright 2008-16 (C) Tom Parker <thpr@sourceforge.net>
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
// Translation of pcgen.base.text.ParsingSeparator

// Parses a String separated by a given character, respecting parentheses nesting.
class ParsingSeparator {
  final String _input;
  final String _separator;
  int _index = 0;

  ParsingSeparator(this._input, this._separator);

  bool hasNext() => _index <= _input.length;

  String next() {
    if (_index > _input.length) throw StateError('No more tokens');
    int depth = 0;
    final buf = StringBuffer();
    int start = _index;
    while (_index < _input.length) {
      final ch = _input[_index];
      if (ch == '(') depth++;
      if (ch == ')') depth--;
      if (depth == 0 && _input.startsWith(_separator, _index)) {
        _index += _separator.length;
        return buf.toString();
      }
      buf.write(ch);
      _index++;
    }
    _index++; // mark as exhausted
    return buf.toString();
  }

  static List<String> split(String input, String separator) {
    final ps = ParsingSeparator(input, separator);
    final result = <String>[];
    while (ps.hasNext()) {
      result.add(ps.next());
    }
    return result;
  }
}
