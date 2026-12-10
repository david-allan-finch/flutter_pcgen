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
// Translation of pcgen.cdom.format.table.TableColumn

import 'package:flutter_pcgen/src/cdom/base/loadable.dart';

/// A TableColumn is a name/format pair indicating a column within a DataTable.
class TableColumn implements Loadable {
  String? _sourceUri;
  String? _name;
  dynamic _formatManager;

  void setFormatManager(dynamic formatManager) {
    _formatManager = formatManager;
  }

  dynamic getFormatManager() => _formatManager;

  @override
  void setName(String name) => _name = name;

  String? getName() => _name;

  @override
  String getKeyName() => _name ?? '';

  @override
  String getDisplayName() => _name ?? '';

  @override
  String? getSourceURI() => _sourceUri;

  @override
  void setSourceURI(String source) => _sourceUri = source;

  @override
  bool isInternal() => false;

  @override
  bool isType(String type) => false;
}
