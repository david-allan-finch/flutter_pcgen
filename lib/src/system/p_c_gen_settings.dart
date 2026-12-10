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
// Translation of pcgen.system.PCGenSettings

import 'dart:io';

import 'package:path/path.dart' as p;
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

  /// FP-192a: Java's location keys (PCGenSettings.java:77-80, 90-92).
  static const String pcgSavePath = 'pcgen.files.characters';
  static const String pcpSavePath = 'pcgen.files.parties';
  static const String charPortraitsPath = 'pcgen.files.portaits'; // sic, Java's key
  static const String backupPcgPath = 'pcgen.files.characters.backup';
  static const String vendorDataDir = 'pcgen.files.vendordataPath';
  static const String homebrewDataDir = 'pcgen.files.homebrewdataPath';
  static const String customDataDir = 'pcgen.files.customPath';

  /// Java's constructor defaults (PCGenSettings.java:104-113). The character
  /// folders' default (Java defaultCharactersDir,
  /// `<Documents>/PCGen/characters`) needs the documents folder, so [getPcgDir] and the others
  /// give it when the key is unset.
  PCGenSettings._() : super(fileName) {
    setProperty(vendorDataDir, '@vendordata');
    setProperty(homebrewDataDir, '@homebrewdata');
    setProperty(customDataDir, '@data${Platform.pathSeparator}customsources');
  }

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

  /// FP-192a: Java getVendorDataDir: the setting, `@` resolved. Before, the
  /// key 'vendordataPath' with no default, so it was never scanned.
  static String getVendorDataDir() =>
      ConfigurationSettings.resolve(_instance.getProperty(vendorDataDir) ?? '@vendordata');

  static String getHomebrewDataDir() =>
      ConfigurationSettings.resolve(_instance.getProperty(homebrewDataDir) ?? '@homebrewdata');

  /// Java defaultCharactersDir (PCGenSettings.java:122-143): `PCGen/
  /// characters` in the documents folder. Never a Java install's folder.
  static Future<String> defaultCharactersDir() async =>
      p.join((await UserFolders.documents()).path, 'PCGen', 'characters');

  static Future<String> _pathOrDefault(String key) async {
    final v = _instance.getProperty(key);
    return v == null || v.isEmpty ? defaultCharactersDir() : v;
  }

  /// Java getPcgDir: where characters are saved.
  static Future<String> getPcgDir() => _pathOrDefault(pcgSavePath);

  static Future<String> getBackupPcgDir() => _pathOrDefault(backupPcgPath);

  static Future<String> getPortraitsDir() => _pathOrDefault(charPortraitsPath);

  /// Java getCustomDir, `@` resolved; when that is a read-only folder (the
  /// default `@data/customsources` of a Java install), the app's own
  /// `customsources` folder instead ([ConfigurationSettings.packRoot], the
  /// app data folder; FP-192 D7: the install is never written).
  static String getCustomDir() {
    final dir = ConfigurationSettings.resolve(_instance.getProperty(customDataDir) ?? '@data/customsources');
    final own = ConfigurationSettings.packRoot;
    if (!ConfigurationSettings.isReadOnlyPath(dir) || own == null) return dir;
    return p.join(own, 'customsources');
  }

  /// FP-192a: vendor and homebrew data read from the Java install [dir]
  /// (Java's folder names), alongside ConfigurationSettings.useJavaInstall.
  static void useJavaInstall(String dir) {
    _instance.setProperty(vendorDataDir, p.join(dir, 'vendordata'));
    _instance.setProperty(homebrewDataDir, p.join(dir, 'homebrewdata'));
  }
}
