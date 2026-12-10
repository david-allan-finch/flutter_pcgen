// Copyright 2008 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.base.util.FixedStringList

// An unmodifiable fixed-size list of strings.
class FixedStringList {
  final List<String> _list;

  FixedStringList(List<String> list) : _list = List.unmodifiable(list);

  String operator [](int index) => _list[index];

  int get length => _list.length;

  bool get isEmpty => _list.isEmpty;

  List<String> toList() => List<String>.from(_list);

  @override
  String toString() => _list.toString();

  @override
  bool operator ==(Object other) =>
      other is FixedStringList && _listEquals(_list, other._list);

  static bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_list);
}
