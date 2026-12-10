// Copyright (c) 2006-15 Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.base.math.OrderedPair

class OrderedPair {
  final num x;
  final num y;

  const OrderedPair(this.x, this.y);

  static OrderedPair? fromString(String value) {
    final parts = value.split(',');
    if (parts.length != 2) return null;
    final x = num.tryParse(parts[0].trim());
    final y = num.tryParse(parts[1].trim());
    if (x == null || y == null) return null;
    return OrderedPair(x, y);
  }

  @override
  String toString() => '$x,$y';

  @override
  bool operator ==(Object other) =>
      other is OrderedPair && x == other.x && y == other.y;

  @override
  int get hashCode => Object.hash(x, y);
}
