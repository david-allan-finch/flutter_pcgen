// Copyright (c) Thomas Parker, 2009.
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
// Translation of pcgen.cdom.facet.base.AbstractItemFacet

import 'package:flutter_pcgen/src/cdom/base/pcgen_identifier.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_data_facet.dart';

/// An AbstractItemFacet is a DataFacet that contains information about Objects
/// that are contained in a PlayerCharacter when a PlayerCharacter may have only
/// one of that type of Object (e.g. Race, Deity).
abstract class AbstractItemFacet<IDT extends PCGenIdentifier, T>
    extends AbstractDataFacet<IDT, T> {
  /// Sets the item for this facet. Ignores null values (logs error).
  /// Returns true if the item was set; false otherwise.
  bool set(IDT id, T obj) {
    // ignore null: Dart generics prevent null unless T is nullable
    final T? old = get(id);
    if (identical(old, obj)) {
      return false;
    } else {
      if (old != null) {
        fireDataFacetChangeEvent(id, old, DataFacetChangeEvent.dataRemoved);
      }
      setCache(id, obj);
      fireDataFacetChangeEvent(id, obj, DataFacetChangeEvent.dataAdded);
      return true;
    }
  }

  /// Removes the item for this facet. Returns the old value or null.
  T? remove(IDT id) {
    final T? old = removeCache(id) as T?;
    if (old != null) {
      fireDataFacetChangeEvent(id, old, DataFacetChangeEvent.dataRemoved);
    }
    return old;
  }

  /// Returns the current item for the given id. May be null if not set.
  T? get(IDT id) {
    return getCache(id) as T?;
  }

  /// Returns true if the item for the given id matches the given value.
  /// null may be used to test that no value is set.
  bool matches(IDT id, T? obj) {
    final T? current = get(id);
    return (obj == null && current == null) ||
        (obj != null && obj == current);
  }

  @override
  void copyContents(IDT source, IDT copy) {
    final T? obj = get(source);
    if (obj != null) {
      setCache(copy, obj);
    }
  }
}
