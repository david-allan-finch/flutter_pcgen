// Copyright 2007 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.base.util.TripleKeyMapToList

import 'package:flutter_pcgen/src/base/util/triple_key_map.dart';

class TripleKeyMapToList<K1, K2, K3, V> {
  final TripleKeyMap<K1, K2, K3, List<V>> _map = TripleKeyMap();

  void addToListFor(K1 key1, K2 key2, K3 key3, V value) {
    var list = _map.get(key1, key2, key3);
    if (list == null) {
      list = <V>[];
      _map.put(key1, key2, key3, list);
    }
    list.add(value);
  }

  List<V>? getListFor(K1 key1, K2 key2, K3 key3) {
    final list = _map.get(key1, key2, key3);
    return list == null ? null : List<V>.from(list);
  }

  List<V> getSafeListFor(K1 key1, K2 key2, K3 key3) =>
      getListFor(key1, key2, key3) ?? [];

  bool containsListFor(K1 key1, K2 key2, K3 key3) =>
      _map.containsKey(key1, key2, key3);

  bool removeFromListFor(K1 key1, K2 key2, K3 key3, V value) {
    final list = _map.get(key1, key2, key3);
    if (list == null) return false;
    final removed = list.remove(value);
    if (removed && list.isEmpty) _map.remove(key1, key2, key3);
    return removed;
  }

  Set<K1> getKeySet() => _map.getKeySet();

  void clear() => _map.clear();
}
