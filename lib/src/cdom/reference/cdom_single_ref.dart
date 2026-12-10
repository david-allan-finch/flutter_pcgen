// Copyright (c) 2007-18 Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.cdom.reference.CDOMSingleRef

import 'package:flutter_pcgen/src/cdom/base/cdom_reference.dart';

// A reference to a single CDOMObject by key name.
abstract interface class CDOMSingleRef<T> implements CDOMReference<T> {
  // Gets the resolved object (may throw if not resolved).
  T get();

  // Returns true if the referenced object has been resolved.
  bool hasBeenResolved();
}
