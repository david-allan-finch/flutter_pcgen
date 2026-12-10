// Copyright 2004, 2005 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.base.util.MapToList

abstract interface class MapToList<K, V> {
  void initializeListFor(K key);
  void addToListFor(K key, V valueElement);
  void addAllToListFor(K key, Iterable<V> values);
  void addAllLists(MapToList<K, V> mtl);
  bool containsListFor(K key);
  bool containsInList(K key, V valueElement);
  int sizeOfListFor(K key);
  List<V>? getListFor(K key);
  List<V> getSafeListFor(K key);
  bool removeFromListFor(K key, V valueElement);
  List<V>? removeListFor(K key);
  bool isEmpty();
  int size();
  V getElementInList(K key, int index);
  void clear();
  Set<K> getKeySet();
}
