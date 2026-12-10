// Copyright 2010(C) James Dempsey <jdempsey@users.sourceforge.net>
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
// Translation of pcgen.system.LegacySettings

import 'dart:io';

import 'package:flutter_pcgen/src/core/settings_handler.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/system/java_properties.dart';
import 'package:flutter_pcgen/src/system/property_context.dart';
import 'package:flutter_pcgen/src/system/user_folders.dart';

/// Holds the settings of Java's SettingsHandler.getOptions(), which Java
/// keeps in the settings file legacy.ini (LegacySettings, a PropertyContext
/// named "legacy.ini"). The port keeps them in its own settings folder
/// ([UserFolders.settings], next to config.ini), never in a Java PCGen one.
/// FP-186: each game mode's unit set,
/// `pcgen.options.gameMode.<mode>.unitSetName`. Keys the port does not use
/// are kept as read and written back.
final class LegacySettings extends PropertyContext {
  static LegacySettings _instance = LegacySettings._();

  LegacySettings._() : super(fileName);

  static const String fileName = 'legacy.ini';

  static LegacySettings getInstance() => _instance;

  /// A fresh instance with no settings (for tests, as ConfigurationSettings.reset).
  static void reset() => _instance = LegacySettings._();

  /// The settings file: `legacy.ini` in [UserFolders.settings].
  static Future<File> file() async => File('${(await UserFolders.settings()).path}${Platform.pathSeparator}$fileName');

  /// Reads the settings file, when there is one (Java
  /// PropertyContextFactory.loadPropertyContexts).
  static Future<void> load() async {
    final f = await file();
    if (!f.existsSync()) return;
    final s = getInstance();
    for (final e in parseJavaProperties(f.readAsStringSync()).entries) {
      s.setProperty(e.key, e.value);
    }
  }

  /// Writes the settings file (Java savePropertyContext): first the
  /// current values (Java beforePropertiesSaved: SettingsHandler.setOptionsProperties).
  static Future<void> save() async {
    SettingsHandler.setUnitSetOptions();
    ConfigurationSettings.storeProperties(await file(), getInstance().toMap(), 'PCGen legacy settings');
  }
}
