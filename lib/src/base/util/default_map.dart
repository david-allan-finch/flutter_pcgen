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
// Translation of pcgen.base.util.DefaultMap

// A map that returns a default value when a key is not found.
class DefaultMap<K, V> {
  final Map<K, V> _map = {};
  final V Function() _defaultFactory;

  DefaultMap(this._defaultFactory);

  V get(K key) => _map.putIfAbsent(key, _defaultFactory);

  V? getOrNull(K key) => _map[key];

  void put(K key, V value) => _map[key] = value;

  bool containsKey(K key) => _map.containsKey(key);

  V? remove(K key) => _map.remove(key);

  Set<K> keySet() => Set<K>.from(_map.keys);

  Iterable<V> get values => _map.values;

  void clear() => _map.clear();

  bool get isEmpty => _map.isEmpty;

  int get size => _map.length;
}
