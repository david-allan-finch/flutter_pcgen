// Copyright (c) 2016-18 Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.cdom.inst.DynamicCategory

import 'package:flutter_pcgen/src/cdom/inst/abstract_category.dart';
import 'package:flutter_pcgen/src/cdom/inst/dynamic.dart';

// A non-hierarchical Category used to separate typed Dynamic objects.
final class DynamicCategory extends AbstractCategory<Dynamic> {
  @override
  Type get referenceClass => Dynamic;

  @override
  String getReferenceDescription() => '${getKeyName()} (Dynamic)';

  @override
  Dynamic newInstance() {
    final instance = Dynamic();
    instance.setCDOMCategory(this);
    return instance;
  }

  @override
  String getPersistentFormat() => getKeyName().toUpperCase();
}
