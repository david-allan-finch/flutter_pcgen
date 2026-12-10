// Copyright 2010 (C) Tom Parker <thpr@sourceforge.net>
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
// Translation of pcgen.core.utils.LastGroupSeparator

/// Parses a string containing parenthesised groups, returns the content of
/// the last top-level group and accumulates everything outside into a root.
///
/// Example: "foo(bar)(baz)" → process() returns "baz", getRoot() returns "foo(bar)".
class LastGroupSeparator {
  final String startingString;
  StringBuffer? _root;

  LastGroupSeparator(this.startingString);

  /// Processes the string and returns the content of the last top-level group,
  /// or null if there are no groups. Throws [GroupingMismatchException] on
  /// unbalanced parentheses.
  String? process() {
    _root = StringBuffer();
    StringBuffer temp = StringBuffer();
    bool isValid = false;
    final expected = <String>[];
    int i = 0;

    while (i < startingString.length) {
      final ch = startingString[i];

      if (expected.isEmpty) {
        if (isValid) {
          _root!.write('(');
          _root!.write(temp);
          _root!.write(')');
        }
        temp = StringBuffer();
        isValid = false;
      }

      if (ch == '(') {
        if (expected.isNotEmpty) temp.write(ch);
        isValid = true;
        expected.add(')');
      } else if (ch == ')') {
        if (expected.isEmpty) {
          throw GroupingMismatchException(
              '$startingString did not have an open parenthesis before close: $temp');
        } else if (expected.last != ')') {
          throw GroupingMismatchException(
              '$startingString did not have matching parenthesis inside of brackets: $temp');
        } else {
          expected.removeLast();
          if (expected.isNotEmpty) temp.write(ch);
        }
      } else if (expected.isEmpty) {
        _root!.write(ch);
      } else {
        temp.write(ch);
      }

      i++;
    }

    if (expected.isEmpty) {
      if (!isValid) return null;
      return temp.toString();
    }
    throw GroupingMismatchException(
        '$startingString reached end of String while attempting to match: ${expected.last}');
  }

  /// Returns the portion of the string outside of the last parenthesised group.
  /// Must be called after [process].
  String getRoot() {
    if (_root == null) throw StateError('process() must be called first');
    return _root!.toString();
  }
}

/// Thrown when parentheses in the input string are unbalanced.
class GroupingMismatchException implements Exception {
  final String message;
  const GroupingMismatchException(this.message);
  @override
  String toString() => 'GroupingMismatchException: $message';
}
