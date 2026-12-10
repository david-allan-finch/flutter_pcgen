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
// Translation of pcgen.cdom.format.table.TableFormatManager

import 'package:flutter_pcgen/src/cdom/format/table/data_table.dart';

/// A FormatManager for DataTable objects, scoped to a specific lookup column format.
class TableFormatManager {
  final dynamic tableFormat;
  final dynamic lookupFormat;

  TableFormatManager(this.tableFormat, this.lookupFormat);

  DataTable convert(String inputStr) => tableFormat.convert(inputStr) as DataTable;

  dynamic convertIndirect(String inputStr) => tableFormat.convertIndirect(inputStr);

  String unconvert(DataTable table) => table.getKeyName();

  Type get managedClass => DataTable;

  String get identifierType => 'TABLE[${lookupFormat.identifierType}]';

  dynamic get componentManager => null;

  @override
  bool operator ==(Object other) =>
      other is TableFormatManager && lookupFormat == other.lookupFormat;

  @override
  int get hashCode => lookupFormat.hashCode + 33;
}
