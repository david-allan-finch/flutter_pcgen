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
// Translation of pcgen.base.format.compound.DirectCompound

import 'package:flutter_pcgen/src/base/util/format_manager.dart';
import 'package:flutter_pcgen/src/base/format/compound/compound.dart';

class DirectCompound implements Compound {
  final Object _primary;
  final FormatManager<dynamic> _primaryFormat;
  final Map<String, Object> _secondaries;

  DirectCompound(this._primary, this._primaryFormat, [Map<String, Object>? secondaries])
      : _secondaries = secondaries ?? {};

  @override
  Object getPrimary() => _primary;

  @override
  Object? getSecondary(String key) => _secondaries[key];

  @override
  FormatManager<dynamic> getPrimaryFormatManager() => _primaryFormat;

  @override
  String toString() {
    final buf = StringBuffer(_primaryFormat.unconvert(_primary));
    for (final entry in _secondaries.entries) {
      buf.write('|${entry.key}=${entry.value}');
    }
    return buf.toString();
  }
}
