// Copyright 2008-18 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.base.util.KeyMap

// A map where the key is derived from the value itself.
class KeyMap<K, V> {
  final Map<K, V> _map = {};
  final K Function(V) _keyOf;

  KeyMap(this._keyOf);

  V? put(V value) {
    final key = _keyOf(value);
    final old = _map[key];
    _map[key] = value;
    return old;
  }

  V? get(K key) => _map[key];

  bool containsKey(K key) => _map.containsKey(key);

  V? remove(K key) => _map.remove(key);

  Set<K> keySet() => Set<K>.from(_map.keys);

  Iterable<V> get values => _map.values;

  void clear() => _map.clear();

  bool get isEmpty => _map.isEmpty;

  int get size => _map.length;
}
