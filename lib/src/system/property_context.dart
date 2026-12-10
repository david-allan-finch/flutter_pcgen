// Copyright 2009 Connor Petty <cpmeister@users.sourceforge.net>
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
// Translation of pcgen.system.PropertyContext

/// Hierarchical property storage. As Java's PropertyContext, a child
/// context keeps nothing itself: it reads and writes its parent's
/// `<child name>.<key>`, so its settings are saved in the parent's file.
class PropertyContext {
  final String name;
  final PropertyContext? parent;
  final Map<String, String> _properties = {};

  PropertyContext(this.name, [this.parent]);

  String? getProperty(String key) =>
      parent != null ? parent!.getProperty('$name.$key') : _properties[key];

  void setProperty(String key, String value) {
    if (parent != null) {
      parent!.setProperty('$name.$key', value);
    } else {
      _properties[key] = value;
    }
  }

  bool hasProperty(String key) =>
      parent != null ? parent!.hasProperty('$name.$key') : _properties.containsKey(key);

  /// Java initProperty: the value, after setting [defaultValue] when there is none.
  String initProperty(String key, String defaultValue) {
    final v = getProperty(key);
    if (v != null) return v;
    setProperty(key, defaultValue);
    return defaultValue;
  }

  /// Java getBoolean (Boolean.parseBoolean: only "true", any case).
  bool getBoolean(String key, [bool defaultValue = false]) =>
      (getProperty(key) ?? '$defaultValue').toLowerCase() == 'true';

  void setBoolean(String key, bool value) => setProperty(key, '$value');

  /// Java initBoolean.
  bool initBoolean(String key, bool defaultValue) =>
      initProperty(key, '$defaultValue').toLowerCase() == 'true';

  PropertyContext createChildContext(String childName) =>
      PropertyContext(childName, this);

  Map<String, String> toMap() {
    final map = <String, String>{};
    if (parent != null) map.addAll(parent!.toMap());
    map.addAll(_properties);
    return map;
  }
}
