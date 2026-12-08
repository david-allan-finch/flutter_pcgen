//
// Copyright 2010 Connor Petty <cpmeister@users.sourceforge.net>
//
// This library is free software; you can redistribute it and/or
// modify it under the terms of the GNU Lesser General Public
// License as published by the Free Software Foundation; either
// version 2.1 of the License, or (at your option) any later version.
//
// This library is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
// Lesser General Public License for more details.
//
// You should have received a copy of the GNU Lesser General Public
// License along with this library; if not, write to the Free Software
// Foundation, Inc., 59 Temple Place, Suite 330, Boston, MA 02111-1307 USA
//
// Translation of pcgen.system.PCGenSettings

import 'dart:io';

import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/system/java_properties.dart';
import 'package:flutter_pcgen/src/system/property_context.dart';
import 'package:flutter_pcgen/src/system/user_folders.dart';

/// Application-level PCGen settings / options. As Java, kept in the
/// settings file options.ini (FP-192e), in the port's own settings folder
/// ([UserFolders.settings], next to config.ini and legacy.ini), never a
/// Java PCGen one. [optionsContext] keys are `pcgen.options.<key>`.
final class PCGenSettings extends PropertyContext {
  static PCGenSettings _instance = PCGenSettings._();

  static PropertyContext optionsContext =
      _instance.createChildContext('pcgen.options');

  static const String optionSaveCustomEquipment = 'saveCustomInLst';
  static const String optionAllowedInSources = 'optionAllowedInSources';
  static const String optionSourcesAllowMultiLine = 'optionSourcesAllowMultiLine';
  static const String optionShowLicense = 'showLicense';
  static const String optionShowMatureOnLoad = 'showMatureOnLoad';
  static const String optionCreatePcgBackup = 'createPcgBackup';
  static const String optionShowWarningAtFirstLevelUp = 'showWarningAtFirstLevelUp';
  static const String optionAutoResizeEquip = 'autoResizeEquip';
  static const String optionAutoloadSourcesAtStart = 'autoloadSourcesAtStart';
  static const String optionAutoloadSourcesWithPc = 'autoloadSourcesWithPC';
  static const String optionAllowOverrideDuplicates = 'allowOverrideDuplicates';

  PCGenSettings._() : super(fileName);

  static const String fileName = 'options.ini';

  static PCGenSettings getInstance() => _instance;

  /// A fresh instance with no settings (for tests).
  static void reset() {
    _instance = PCGenSettings._();
    optionsContext = _instance.createChildContext('pcgen.options');
  }

  /// The settings file: `options.ini` in [UserFolders.settings].
  static Future<File> file() async => File('${(await UserFolders.settings()).path}${Platform.pathSeparator}$fileName');

  /// Reads the settings file, when there is one (Java Main.loadProperties:
  /// PropertyContextFactory.loadPropertyContexts).
  static Future<void> load() async {
    final f = await file();
    if (!f.existsSync()) return;
    for (final e in parseJavaProperties(f.readAsStringSync()).entries) {
      _instance.setProperty(e.key, e.value);
    }
  }

  /// Writes the settings file (Java savePropertyContexts).
  static Future<void> save() async {
    ConfigurationSettings.storeProperties(await file(), _instance.toMap(), 'PCGen options');
  }

  static String getVendorDataDir() =>
      _instance.getProperty('vendordataPath') ?? '';

  static String getHomebrewDataDir() =>
      _instance.getProperty('homebrewdataPath') ?? '';
}
