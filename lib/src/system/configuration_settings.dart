//
// Copyright 2009 Connor Petty <cpmeister@users.sourceforge.net>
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
// Translation of pcgen.system.ConfigurationSettings

import 'dart:io';
import 'package:flutter_pcgen/src/system/java_properties.dart';
import 'package:flutter_pcgen/src/system/property_context.dart';
import 'package:flutter_pcgen/src/system/user_folders.dart';

/// Holds directory and other configuration settings for PCGen.
class ConfigurationSettings extends PropertyContext {
  /// FP-175a: Java's keys (USER_LANGUAGE "language", USER_COUNTRY
  /// "country"). Before, 'userLanguage' and 'userCountry', which nothing read.
  static const String userLanguage = 'language';
  static const String userCountry = 'country';

  /// FP-175a: Java's config file name (ConfigurationSettings.getInstance).
  static const String configFileName = 'config.ini';
  static const String systemsDir = 'systemPath';
  static const String outputSheetsDir = 'osPath';
  static const String previewDir = 'previewPath';
  static const String vendorDataDir = 'vendordataPath';
  static const String homebrewDataDir = 'homebrewdataPath';
  static const String docsDir = 'docsPath';
  static const String pccFilesDir = 'pccFilesPath';
  static const String customDataDir = 'customPath';

  static ConfigurationSettings? _instance;

  /// When set, all '@relative' tokens resolve under this root instead of
  /// looking next to the executable. Used on Android (and other mobile
  /// platforms) where data is downloaded to the app documents directory.
  static String? _dataRoot;

  /// Call this during app startup on platforms where the data files are not
  /// bundled next to the executable (e.g. Android/iOS after download).
  static void setDataRoot(String path) => _dataRoot = path;

  static String? get dataRoot => _dataRoot;

  /// FP-69: the folder Install Data extracts data packs into
  /// (DataManager.baseDir, `<documents>/pcgen`), set at start-up and by each
  /// install. Its `data` folder is scanned for campaigns as Java scans the
  /// folder its Install Data wrote to (data, vendor data or homebrew), so a
  /// pack just installed is found with no restart. On Android and iOS it is
  /// also the data root, so its `data` folder is `@data` itself.
  static String? _packRoot;

  static void setPackRoot(String? path) => _packRoot = path;

  static String? get packRoot => _packRoot;

  /// The `data` folder of [packRoot], or null when no pack folder is set.
  static String? getPackDataDir() =>
      _packRoot == null ? null : '$_packRoot${Platform.pathSeparator}data';

  ConfigurationSettings._(String configFileName) : super(configFileName) {
    // Java: the system's language and country (SystemUtils.USER_LANGUAGE,
    // USER_COUNTRY) until the user chooses.
    final locale = RegExp(r'^([A-Za-z]+)(?:[_-]([A-Za-z]+))?').firstMatch(Platform.localeName);
    setProperty(userLanguage, (locale?.group(1) ?? 'en').toLowerCase());
    setProperty(userCountry, (locale?.group(2) ?? '').toUpperCase());
    setProperty(systemsDir, '@system');
    setProperty(outputSheetsDir, '@outputsheets');
    setProperty(previewDir, '@preview');
    setProperty(docsDir, '@docs');
    setProperty(pccFilesDir, '@data');
  }

  static ConfigurationSettings getInstance() {
    _instance ??= ConfigurationSettings._(configFileName);
    return _instance!;
  }

  static void reset() => _instance = null;

  // ---------------------------------------------------------------------------
  // FP-175a: language and country (Java getLanguage/setLanguage,
  // getCountry/setCountry), kept in the settings file.
  // ---------------------------------------------------------------------------

  static String? getLanguage() => getInstance().getProperty(userLanguage);

  static void setLanguage(String language) => getInstance().setProperty(userLanguage, language);

  static String? getCountry() => getInstance().getProperty(userCountry);

  static void setCountry(String country) => getInstance().setProperty(userCountry, country);

  /// The settings file: `config.ini` in [UserFolders.settings].
  static Future<File> configFile() async => File('${(await UserFolders.settings()).path}${Platform.pathSeparator}$configFileName');

  /// Reads the settings file, when there is one, over the defaults (Java
  /// PropertyContextFactory.registerAndLoadPropertyContext).
  static Future<void> load() async {
    final f = await configFile();
    if (!f.existsSync()) return;
    final props = parseJavaProperties(f.readAsStringSync());
    final s = getInstance();
    for (final e in props.entries) {
      s.setProperty(e.key, e.value);
    }
  }

  /// Writes every setting to the settings file, in java.util.Properties
  /// form (Java savePropertyContexts).
  static Future<void> save() async {
    storeProperties(await configFile(), getInstance().toMap(), 'PCGen config');
  }

  /// Writes [map] to [f] in java.util.Properties form, keys sorted, after a
  /// `#`[comment] line; makes the folder when it is missing. The writer of
  /// every settings file (config.ini, legacy.ini).
  static void storeProperties(File f, Map<String, String> map, String comment) {
    f.parent.createSync(recursive: true);
    final b = StringBuffer('#$comment$_nl');
    for (final k in map.keys.toList()..sort()) {
      b.write('${escapeProperty(k, key: true)}=${escapeProperty(map[k]!)}$_nl');
    }
    f.writeAsStringSync(b.toString());
  }

  static const String _nl = '\n';

  /// [s] escaped as java.util.Properties.store writes it: `\`, tab, line
  /// breaks and form feed escaped; `=`, `:`, `#` and `!` escaped; a blank
  /// escaped in a key and at the start of a value; any other character
  /// outside printable ASCII as `\uXXXX`.
  static String escapeProperty(String s, {bool key = false}) {
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final c = s.codeUnitAt(i);
      final ch = s[i];
      if (ch == '\\') {
        b.write(r'\\');
      } else if (ch == ' ' && (key || i == 0)) {
        b.write(r'\ ');
      } else if (ch == '\t') {
        b.write(r'\t');
      } else if (ch == '\n') {
        b.write(r'\n');
      } else if (ch == '\r') {
        b.write(r'\r');
      } else if (ch == '\f') {
        b.write(r'\f');
      } else if ('=:#!'.contains(ch)) {
        b.write('\\$ch');
      } else if (c < 0x20 || c > 0x7e) {
        b.write('\\u${c.toRadixString(16).toUpperCase().padLeft(4, '0')}');
      } else {
        b.write(ch);
      }
    }
    return b.toString();
  }

  // ---------------------------------------------------------------------------
  // Resolved path accessors
  // ---------------------------------------------------------------------------

  static String getSystemsDir() =>
      _resolve(getInstance().getProperty(systemsDir) ?? '@system');

  static String getPccFilesDir() =>
      _resolve(getInstance().getProperty(pccFilesDir) ?? '@data');

  static String getOutputSheetsDir() =>
      _resolve(getInstance().getProperty(outputSheetsDir) ?? '@outputsheets');

  static String getPreviewDir() =>
      _resolve(getInstance().getProperty(previewDir) ?? '@preview');

  static String getDocsDir() =>
      _resolve(getInstance().getProperty(docsDir) ?? '@docs');

  static String getCustomDataDir() =>
      _resolve(getInstance().getProperty(customDataDir) ?? '@custom');

  /// Resolves a path token. Tokens starting with '@' are treated as directory
  /// names relative to the data root.
  ///
  /// Resolution order:
  ///   0. Pre-configured [_dataRoot] (Android/iOS — set after data download).
  ///   1. CWD — project directory when running via `flutter run`.
  ///   2. Sibling pcgen repo — dev convenience.
  ///   3. Next to the executable — production desktop build.
  static String _resolve(String path) {
    if (!path.startsWith('@')) return path;
    final relative = path.substring(1);
    final sep = Platform.pathSeparator;

    // 0. Explicit data root (mobile platforms after download).
    if (_dataRoot != null) {
      return '$_dataRoot$sep$relative';
    }

    // 1. CWD — project directory when running via `flutter run`.
    final fromCwd = '${Directory.current.path}$sep$relative';
    if (Directory(fromCwd).existsSync()) return fromCwd;

    // 2. Sibling pcgen repo — dev convenience so data/ doesn't need to be copied.
    final sibling = Directory(
        '${Directory.current.path}$sep..${sep}pcgen$sep$relative');
    if (sibling.existsSync()) return sibling.resolveSymbolicLinksSync();

    // 3. Next to the executable — production (released binary).
    final execDir = File(Platform.resolvedExecutable).parent.path;
    final fromExec = '$execDir$sep$relative';
    if (Directory(fromExec).existsSync()) return fromExec;

    print('PCGen: "$relative" not found in CWD (${Directory.current.path}), '
        'sibling pcgen repo, or next to executable ($execDir)');
    return fromCwd;
  }
}
