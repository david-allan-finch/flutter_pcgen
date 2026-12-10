// Copyright 2010 Connor Petty <cpmeister@users.sourceforge.net>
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
// Translation of pcgen.facade.util.event.ListEvent

import 'package:flutter_pcgen/src/facade/util/event/facade_event.dart';

/// Event fired when a ListFacade changes.
class ListEvent<E> extends FacadeEvent {
  static const int elementAdded = 0;
  static const int elementRemoved = 1;
  static const int elementsChanged = 2;
  static const int elementModified = 3;

  final E? element;
  final int type;
  final int index;

  /// Shortcut constructor for an ELEMENTS_CHANGED event.
  ListEvent.changed(Object source)
      : this(source, elementsChanged, null, -1);

  const ListEvent(Object source, this.type, this.element, this.index)
      : super(source);

  E? getElement() => element;
  int getType() => type;
  int getIndex() => index;
}
