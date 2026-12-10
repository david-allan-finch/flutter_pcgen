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
// Translation of pcgen.base.util.CaseInsensitiveMap

import 'package:flutter_pcgen/src/base/lang/case_insensitive_string.dart';

// A Map that compares String keys case-insensitively.
class CaseInsensitiveMap<V> {
  final Map<CaseInsensitiveString, V> _map = {};

  V? operator [](String key) => _map[CaseInsensitiveString(key)];
  void operator []=(String key, V value) { _map[CaseInsensitiveString(key)] = value; }

  V? put(String key, V value) {
    final k = CaseInsensitiveString(key);
    final old = _map[k];
    _map[k] = value;
    return old;
  }

  V? get(String key) => _map[CaseInsensitiveString(key)];

  bool containsKey(String key) => _map.containsKey(CaseInsensitiveString(key));

  V? remove(String key) => _map.remove(CaseInsensitiveString(key));

  Set<String> keySet() => _map.keys.map((k) => k.toString()).toSet();

  Iterable<V> get values => _map.values;

  void clear() => _map.clear();

  bool get isEmpty => _map.isEmpty;

  int get size => _map.length;

  void forEach(void Function(String key, V value) action) {
    _map.forEach((k, v) => action(k.toString(), v));
  }
}
