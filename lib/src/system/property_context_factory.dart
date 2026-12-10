// Copyright 2010 Connor Petty <cpmeister@users.sourceforge.net>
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
// Translation of pcgen.system.PropertyContextFactory

import 'dart:io';

import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/system/java_properties.dart';
import 'package:flutter_pcgen/src/system/property_context.dart';

/// Creates and manages PropertyContext instances, loading/saving them
/// from a specified directory.
class PropertyContextFactory {
  static PropertyContextFactory? _defaultFactory;

  final String dir;
  final Map<String, PropertyContext> _contextMap = {};

  PropertyContextFactory(this.dir);

  static PropertyContextFactory? getDefaultFactory() => _defaultFactory;

  static void setDefaultFactory(String dir) {
    _defaultFactory = PropertyContextFactory(dir);
  }

  /// FP-192a: as Java (PropertyContextFactory.registerAndLoadPropertyContext):
  /// registers [context] and reads its file, `<dir>/<context.name>` (e.g.
  /// config.ini, options.ini), when there is one. Before, a TODO: settings
  /// lived in memory only.
  void registerAndLoadPropertyContext(PropertyContext context) {
    _contextMap[context.name] = context;
    _load(context);
  }

  /// Java loadPropertyContexts: reads every registered context's file.
  void loadPropertyContexts() => _contextMap.values.forEach(_load);

  /// Java savePropertyContexts: writes every registered context to its file.
  void savePropertyContexts() {
    for (final c in _contextMap.values) {
      ConfigurationSettings.storeProperties(File('$dir${Platform.pathSeparator}${c.name}'), c.toMap(), 'PCGen ${c.name}');
    }
  }

  void _load(PropertyContext context) {
    final f = File('$dir${Platform.pathSeparator}${context.name}');
    if (!f.existsSync()) return;
    for (final e in parseJavaProperties(f.readAsStringSync()).entries) {
      context.setProperty(e.key, e.value);
    }
  }

  PropertyContext? getPropertyContext(String name) => _contextMap[name];
}
