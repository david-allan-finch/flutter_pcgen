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
// Translation of pcgen.base.formatmanager.SimpleFormatManagerLibrary

import 'package:flutter_pcgen/src/base/util/format_manager.dart';
import 'package:flutter_pcgen/src/base/formatmanager/format_manager_library.dart';

class SimpleFormatManagerLibrary implements FormatManagerLibrary {
  final Map<String, FormatManager<dynamic>> _managers = {};

  void addFormatManager(FormatManager<dynamic> manager) {
    _managers[manager.getIdentifierType()] = manager;
  }

  @override
  FormatManager<dynamic>? getFormatManager(String formatName) =>
      _managers[formatName];

  @override
  bool hasFormatManager(String formatName) => _managers.containsKey(formatName);
}
