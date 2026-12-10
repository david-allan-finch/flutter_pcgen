// Copyright 2009 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.base.util.IdentityList

// A list that uses identity (reference) equality for contains/remove checks.
class IdentityList<T> {
  final List<T> _list = [];

  void add(T item) => _list.add(item);

  bool contains(T item) => _list.any((e) => identical(e, item));

  bool remove(T item) {
    for (int i = 0; i < _list.length; i++) {
      if (identical(_list[i], item)) {
        _list.removeAt(i);
        return true;
      }
    }
    return false;
  }

  int get length => _list.length;
  bool get isEmpty => _list.isEmpty;
  T operator [](int index) => _list[index];
  List<T> toList() => List<T>.from(_list);
  Iterable<T> get iterable => _list;
}
