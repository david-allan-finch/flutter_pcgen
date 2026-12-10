// Copyright (c) Thomas Parker, 2007, 2008.
//  portions derived from CoreUtility.java
//    Copyright 2002 (C) Bryan McRoberts <merton_monk@yahoo.com>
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
// Translation of pcgen.base.lang.StringUtil

class StringUtil {
  static const List<String> emptyStringArray = [];

  StringUtil._();

  static String joinCollection(Iterable<Object?> collection, String separator) {
    return collection.map((o) => o.toString()).join(separator);
  }

  static String joinChar(Iterable<Object?> collection, String separator) =>
      joinCollection(collection, separator);

  static String joinArray(List<String?> array, String separator) {
    if (array.isEmpty) return '';
    return array.join(separator);
  }

  static String replaceAll(String original, String find, String replace) {
    return original.replaceAll(find, replace);
  }

  static bool hasBalancedParens(String string) {
    int level = 0;
    for (final ch in string.split('')) {
      if (ch == ')') {
        level--;
      } else if (ch == '(') {
        level++;
      }
      if (level < 0) return false;
    }
    return level == 0;
  }

  static bool hasValidSeparators(String value, String separator) {
    return !value.startsWith(separator) &&
        !value.endsWith(separator) &&
        !value.contains('$separator$separator');
  }

  static List<String> split(String inputStr, String separator) {
    return inputStr.split(RegExp(RegExp.escape(separator)));
  }
}
