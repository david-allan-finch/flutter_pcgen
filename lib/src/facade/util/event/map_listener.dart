// Copyright 2012 Connor Petty <cpmeister@users.sourceforge.net>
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
// Translation of pcgen.facade.util.event.MapListener

import 'package:flutter_pcgen/src/facade/util/event/map_event.dart';

/// Listener for changes to a MapFacade.
abstract interface class MapListener<K, V> {
  /// Called when a key is added for the first time along with some value.
  void keyAdded(MapEvent<K, V> e);

  /// Called when a key is removed from the map along with its value.
  void keyRemoved(MapEvent<K, V> e);

  /// Called when a key's state has somehow changed (e.g. a ReferenceFacade key changed).
  void keyModified(MapEvent<K, V> e);

  /// Called when the value for a given key has been replaced.
  void valueChanged(MapEvent<K, V> e);

  /// Called when the value for a specific key changed internally (not replaced).
  void valueModified(MapEvent<K, V> e);

  /// Called when the underlying map has undergone bulk changes.
  void keysChanged(MapEvent<K, V> e);
}
