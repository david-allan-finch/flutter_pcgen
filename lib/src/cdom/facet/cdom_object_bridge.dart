// Copyright (c) Thomas Parker, 2010.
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
// Translation of pcgen.cdom.facet.CDOMObjectBridge

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_sourced_list_facet.dart';

/// Breaks cycles in the facet graph by acting as the single underlying storage
/// for both [CDOMObjectConsolidationFacet] and [CDOMObjectSourceFacet].
///
/// When objects are added (e.g. Templates), they may trigger addition of more
/// objects of the same type, creating self-referencing cycles. This bridge
/// decouples the two listener facets so cycles can be avoided while sharing the
/// same data store.
final class CDOMObjectBridge
    extends AbstractSourcedListFacet<CharID, CDOMObject> {}
