// Copyright 2007 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.cdom.enumeration.Gender

// Represents genders available in PCGen.
enum Gender {
  male,
  female,
  neuter,
  host,
  unknown;

  static Gender getDefaultValue() => Gender.male;

  /// Java's Gender.getGenderByName: the shown name (toString) or name(),
  /// both "Male", "Female", ... in English, exact; else Java's valueOf
  /// throws. FP-164: before, any case and Unknown for anything else.
  static Gender getGenderByName(String name) =>
      byJavaName(name) ?? (throw ArgumentError('No enum constant Gender.$name'));

  /// The gender whose Java name is [name] exactly, or null.
  static Gender? byJavaName(String name) {
    for (final g in values) {
      if (g.javaName == name) return g;
    }
    return null;
  }

  /// FP-164: Java's PCGVer2Parser.parseGenderLine: "M", "F", or a name for
  /// getGenderByName; anything else (an empty value too) is
  /// getDefaultValue() (Male), and Java warns "Gender could not be found".
  static Gender fromPcg(String text) => tryFromPcg(text) ?? getDefaultValue();

  /// The gender parseGenderLine finds for [text]: the short forms "M" and
  /// "F", else a gender's name; null where Java warns "Gender could not be
  /// found" and takes the default.
  static Gender? tryFromPcg(String text) => switch (text) {
        'M' => Gender.male,
        'F' => Gender.female,
        _ => byJavaName(text),
      };

  /// Java's name() (and its English toString): "Male", "Female", ...
  String get javaName => getDisplayName();

  String getDisplayName() {
    return name[0].toUpperCase() + name.substring(1);
  }
}
