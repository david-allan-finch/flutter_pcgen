// Copyright 2004-2007 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.base.util.HashMapToInstanceList

// A map to list that uses identity equality for list element comparison.
class HashMapToInstanceList<K, V> {
  final Map<K, List<V>> _map = {};

  void addToListFor(K key, V value) {
    _map.putIfAbsent(key, () => []).add(value);
  }

  bool containsListFor(K key) => _map.containsKey(key);

  bool containsInList(K key, V value) {
    final list = _map[key];
    if (list == null) return false;
    return list.any((e) => identical(e, value));
  }

  List<V>? getListFor(K key) {
    final list = _map[key];
    return list == null ? null : List<V>.from(list);
  }

  bool removeFromListFor(K key, V value) {
    final list = _map[key];
    if (list == null) return false;
    for (int i = 0; i < list.length; i++) {
      if (identical(list[i], value)) {
        list.removeAt(i);
        if (list.isEmpty) _map.remove(key);
        return true;
      }
    }
    return false;
  }

  Set<K> getKeySet() => Set<K>.from(_map.keys);

  void clear() => _map.clear();

  bool get isEmpty => _map.isEmpty;
}
