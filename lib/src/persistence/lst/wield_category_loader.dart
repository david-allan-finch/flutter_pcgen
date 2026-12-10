// Missing License Header, Copyright 2016 (C) Andrew Maitland <amaitland@users.sourceforge.net>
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
// Translation of pcgen.persistence.lst.WieldCategoryLoader

import 'package:flutter_pcgen/src/rules/context/load_context.dart';
import 'package:flutter_pcgen/src/persistence/lst/simple_loader.dart';

/// Loads WieldCategory objects from wieldcategory .lst files.
///
/// WieldCategories define how weapons can be wielded (Light, One-Handed,
/// Two-Handed, etc.) and the switching rules between them.
class WieldCategoryLoader extends SimpleLoader<dynamic> {
  WieldCategoryLoader() : super(dynamic);

  @override
  dynamic getLoadable(dynamic context, String firstToken, Uri sourceUri) {
    if (firstToken.isEmpty) return null;
    // TODO: construct WieldCategory via context.getReferenceContext()
    // and register it. Full implementation requires WieldCategoryLstToken dispatch.
    return null;
  }
}
