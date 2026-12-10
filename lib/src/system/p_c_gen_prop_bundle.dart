// Copyright 2001 (C) Tom Epperly <tomepperly@home.com>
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
// Translation of pcgen.system.PCGenPropBundle

/// Manages properties for the PCGen application.
class PCGenPropBundle {
  static final Map<String, String> _properties = {};

  PCGenPropBundle._();

  static String? getProperty(String key) => _properties[key];

  static void setProperty(String key, String value) =>
      _properties[key] = value;

  static bool hasProperty(String key) => _properties.containsKey(key);
}
