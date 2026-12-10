// Copyright 2008 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.rules.persistence.util.Revision

/// Represents a PCGen version number (major.minor.patch), supporting comparison.
class Revision implements Comparable<Revision> {
  final int major;
  final int minor;
  final int patch;

  const Revision(this.major, this.minor, this.patch);

  @override
  int compareTo(Revision other) {
    if (major != other.major) return major > other.major ? -1 : 1;
    if (minor != other.minor) return minor > other.minor ? -1 : 1;
    if (patch != other.patch) return patch > other.patch ? -1 : 1;
    return 0;
  }

  @override
  bool operator ==(Object other) =>
      other is Revision && compareTo(other) == 0;

  @override
  int get hashCode => major * minor + patch;

  @override
  String toString() => '$major.$minor-$patch';
}
