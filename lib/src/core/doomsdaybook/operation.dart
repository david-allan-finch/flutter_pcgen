//  Copyright (C) 2002 Devon Jones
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
// Translation of pcgen.core.doomsdaybook.Operation

/// Types of variable operations in the doomsdaybook system.
enum OperationType { set, add, subtract, multiply, divide }

/// Encapsulates a single variable operation: type, key, value, and optional name.
class Operation {
  final OperationType type;
  final String key;
  final String value;
  final String? name;

  const Operation(this.type, this.key, this.value, [this.name]);

  @override
  String toString() => 'Operation($type, $key, $value, $name)';
}
