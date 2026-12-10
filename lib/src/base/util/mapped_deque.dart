// Copyright 2016 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.base.util.MappedDeque

// A deque (double-ended queue) where elements are also indexed by key.
class MappedDeque<K, V> {
  final List<V> _list = [];
  final Map<K, V> _map = {};
  final K Function(V) _keyOf;

  MappedDeque(this._keyOf);

  void addFirst(V value) {
    _list.insert(0, value);
    _map[_keyOf(value)] = value;
  }

  void addLast(V value) {
    _list.add(value);
    _map[_keyOf(value)] = value;
  }

  V? removeFirst() {
    if (_list.isEmpty) return null;
    final value = _list.removeAt(0);
    _map.remove(_keyOf(value));
    return value;
  }

  V? removeLast() {
    if (_list.isEmpty) return null;
    final value = _list.removeLast();
    _map.remove(_keyOf(value));
    return value;
  }

  V? get(K key) => _map[key];

  bool containsKey(K key) => _map.containsKey(key);

  int get size => _list.length;

  bool get isEmpty => _list.isEmpty;

  List<V> toList() => List<V>.from(_list);
}
