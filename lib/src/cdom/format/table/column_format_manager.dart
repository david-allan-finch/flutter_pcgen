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
// Translation of pcgen.cdom.format.table.ColumnFormatManager

import 'package:flutter_pcgen/src/cdom/format/table/table_column.dart';

/// A FormatManager for TableColumn objects with a specific underlying column format.
class ColumnFormatManager<T> {
  final dynamic columnFormat;
  final dynamic underlying;

  ColumnFormatManager(this.columnFormat, this.underlying);

  TableColumn convert(String inputStr) => columnFormat.convert(inputStr) as TableColumn;

  dynamic convertIndirect(String inputStr) => columnFormat.convertIndirect(inputStr);

  String unconvert(TableColumn table) => table.getName() ?? '';

  Type get managedClass => TableColumn;

  String get identifierType => 'COLUMN[${underlying.identifierType}]';

  dynamic get componentManager => underlying;

  bool get isDirect => false;

  @override
  bool operator ==(Object other) =>
      other is ColumnFormatManager && underlying == other.underlying;

  @override
  int get hashCode => underlying.hashCode ^ 29;
}
