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
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:flutter_pcgen/src/app_identity.dart';
import 'package:flutter_pcgen/src/system/java_properties.dart';
import 'package:flutter_pcgen/src/system/language_bundle.dart';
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
  /// FP-192a: Java's key (SYSTEMS_DIR "systemsPath", ConfigurationSettings
  /// .java:37). Before, 'systemPath', which Java does not read.
  static const String systemsDir = 'systemsPath';
  static const String outputSheetsDir = 'osPath';
  static const String previewDir = 'previewPath';
  static const String vendorDataDir = 'vendordataPath';
  static const String homebrewDataDir = 'homebrewdataPath';
  static const String docsDir = 'docsPath';
  static const String pccFilesDir = 'pccFilesPath';
  static const String customDataDir = 'customPath';

  /// FP-192a (FP-192 D7): the Java PCGen install the user chose to read
  /// from, or unset. The port's own key (Java has no such setting). The
  /// folders the app reads from it are never written ([isReadOnlyPath]).
  static const String javaInstallPath = 'fpJavaInstallPath';

  /// FP-192c (FP-192 D2): the one base address data set zips are
  /// downloaded from (https, a local folder or file://). The port's own key;
  /// empty until the hosting is chosen (FP-193).
  static const String dataBaseUrl = 'fpDataBaseUrl';

  static String getDataBaseUrl() => getInstance().getProperty(dataBaseUrl) ?? '';

  static void setDataBaseUrl(String url) => getInstance().setProperty(dataBaseUrl, url.trim());

  /// FP-192d (D1b): which data the app reads: `tested` (the data this app
  /// version was tested with) or `latest` (PCGen's newest, not tested). The
  /// port's own key.
  static const String dataChannel = 'fpDataChannel';

  static bool usesLatest() => getInstance().getProperty(dataChannel) == 'latest';

  static void setUseLatest(bool latest) => getInstance().setProperty(dataChannel, latest ? 'latest' : 'tested');

  /// FP-192d: the data sets whose licence the user accepted before their
  /// first download (set ids, comma separated). The port's own key.
  static const String licenceAccepted = 'fpLicenceAccepted';

  static Set<String> licencesAccepted() =>
      {for (final s in (getInstance().getProperty(licenceAccepted) ?? '').split(',')) if (s.trim().isNotEmpty) s.trim()};

  static void acceptLicence(String setId) =>
      getInstance().setProperty(licenceAccepted, ({...licencesAccepted(), setId}.toList()..sort()).join(','));

  /// FP-192a: the folders of an install the app reads, under Java's names
  /// (the `@` tokens of ConfigurationSettings and PCGenSettings).
  static const List<String> installFolders = [
    'system', 'data', 'outputsheets', 'preview', 'docs', 'vendordata', 'homebrewdata',
  ];

  static ConfigurationSettings? _instance;

  /// When set, all '@relative' tokens resolve under this root instead of
  /// looking next to the executable. Used on Android (and other mobile
  /// platforms) where data is downloaded to the app documents directory.
  static String? _dataRoot;

  /// Call this during app startup on platforms where the data files are not
  /// bundled next to the executable (e.g. Android/iOS after download).
  static void setDataRoot(String? path) => _dataRoot = path;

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
    checkWritable(f.path); // FP-204 (FP-203 ac-check L1): never into a Java install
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

  /// [path] resolved (Java expandRelativePath); public for the settings
  /// that hold `@` tokens in PCGenSettings (vendor, homebrew, custom data).
  static String resolve(String path) => _resolve(path);

  // ---------------------------------------------------------------------------
  // FP-192a: where `@` folders are looked up (FP-192 criterion 5)
  // ---------------------------------------------------------------------------

  /// True when the working folder and `../pcgen` are looked in: tests and
  /// debug/profile builds (development, the compat/dd harness), never a
  /// release build.
  static bool devLookup = !kReleaseMode;

  /// The working folder and the executable's folder tests use.
  @visibleForTesting
  static String? cwdForTest, exeDirForTest;

  static String get _cwd => cwdForTest ?? Directory.current.path;

  /// FP-195: the environment variable naming a PCGen checkout (or install)
  /// whose system/, data/, outputsheets/, preview/ and docs/ a development
  /// run uses before the working folder. Unset: nothing changes.
  static const String pcgenRootVariable = 'FP_PCGEN_ROOT';

  /// The environment tests read instead of the process's.
  @visibleForTesting
  static Map<String, String>? environmentForTest;

  /// The PCGen root of [pcgenRootVariable], or null. Development only
  /// ([devLookup]): a release build never reads the variable. A value that
  /// is not a data root ([isDataRoot]) is reported once and not used.
  static String? get pcgenRoot {
    if (!devLookup) return null;
    final v = (environmentForTest ?? Platform.environment)[pcgenRootVariable]?.trim();
    if (v == null || v.isEmpty) return null;
    if (!isDataRoot(v)) {
      if (_reportedRoot != v) {
        _reportedRoot = v;
        // ignore: avoid_print
        print('PCGen: $pcgenRootVariable=$v has no system/gameModes; not used');
      }
      return null;
    }
    return v;
  }

  static String? _reportedRoot;

  static String get _exeDir => exeDirForTest ?? File(Platform.resolvedExecutable).parent.path;

  /// True when [dir] holds PCGen's game modes (`system/gameModes`): the mark
  /// of a data root. Flutter's own `<exe>/data` (flutter_assets, icudtl.dat,
  /// windows/CMakeLists.txt:72) does not have it.
  static bool isDataRoot(String dir) =>
      Directory(p.join(dir, 'system', 'gameModes')).existsSync();

  /// The roots an `@` path is looked up in, in order, each with whether it
  /// must be a data root ([isDataRoot]) to count:
  ///   0. [dataRoot] (Android/iOS after a download): the only root;
  ///   0b. [pcgenRoot], a PCGen checkout named by FP_PCGEN_ROOT
  ///      (development only, FP-195);
  ///   1. the app's own data folder ([packRoot], FP-192 D4), when a data root;
  ///   2. the working folder (development only, [devLookup]);
  ///   3. the sibling `../pcgen` (development only);
  ///   4. next to the executable, when a data root (never Flutter's
  ///      `<exe>/data` by accident).
  static List<(String, bool)> lookupRoots() {
    if (_dataRoot != null) return [(_dataRoot!, false)];
    final pcgen = pcgenRoot;
    return [
      if (pcgen != null) (pcgen, true),
      if (_packRoot != null) (_packRoot!, true),
      if (devLookup) (_cwd, false),
      if (devLookup) (p.join(_cwd, '..', 'pcgen'), false),
      (_exeDir, true),
    ];
  }

  /// Resolves a path token. A token starting with '@' is a folder name
  /// looked up in [lookupRoots]: the first root that counts and holds the
  /// folder gives it. Any other path is used as it is (a folder the user
  /// chose, or a Java install's).
  static String _resolve(String path) {
    if (!path.startsWith('@')) return path;
    final relative = path.substring(1);
    if (_dataRoot != null) return p.join(_dataRoot!, relative);
    final roots = lookupRoots();
    for (final (root, mustBeDataRoot) in roots) {
      if (mustBeDataRoot && !isDataRoot(root)) continue;
      final dir = Directory(p.join(root, relative));
      if (dir.existsSync()) {
        // The sibling repo's path without its `..` (as before).
        return root == p.join(_cwd, '..', 'pcgen') ? dir.resolveSymbolicLinksSync() : dir.path;
      }
    }
    if (relative == 'system' || relative == 'data') {
      // ignore: avoid_print
      print('PCGen: "$relative" not found in ${roots.map((r) => r.$1).join(', ')}');
    }
    // Not found: a path under the app's own data folder (once set at start);
    // never the executable's folder, which holds Flutter's own data folder.
    // Without the app folder a development build uses the working folder as
    // before; a release build stops instead (FP-192a R1 N4): started from
    // Explorer its working folder is the exe folder, and a custom data path
    // there would write into the app bundle. The app shows the failure
    // (DataFolderErrorScreen) before anything is resolved.
    final root = _packRoot;
    if (root != null) return p.join(root, relative);
    if (devLookup) return p.join(_cwd, relative);
    throw StateError('$appDisplayName has no data folder: "$relative" was not found and the app data folder is not set');
  }

  /// FP-192a: true when the app has data to load: the game modes folder
  /// resolves to one that exists. On a desktop without, the first-run screen
  /// shows (FP-192 criterion 6).
  static bool hasData() =>
      Directory(p.join(getSystemsDir(), 'gameModes')).existsSync() &&
      Directory(getPccFilesDir()).existsSync();

  // ---------------------------------------------------------------------------
  // FP-192a: a Java PCGen install, read only (FP-192 D7, criterion 4)
  // ---------------------------------------------------------------------------

  /// True when [dir] looks like a Java PCGen install: its `system/gameModes`
  /// and `data` folders exist.
  static bool isJavaInstall(String dir) =>
      isDataRoot(dir) && Directory(p.join(dir, 'data')).existsSync();

  /// FP-203 F2: true when [dir] holds Java PCGen's program, which a data
  /// folder never does: pcgen.jar, pcgen.bat and pcgen.sh (build.gradle
  /// copyToOutput 545-565), the libs and plugins folders
  /// (distribution.gradle libsDistsImage, programScriptImage 42-58), or the
  /// installers' pcgen.exe.
  static bool isJavaProgramFolder(String dir) =>
      javaProgramFiles.any((f) => File(p.join(dir, f)).existsSync()) ||
      javaProgramFolders.any((f) => Directory(p.join(dir, f)).existsSync()) ||
      isJpackageApp(dir);

  /// FP-204 (FP-203 review N1): true when [dir] is the `app` folder of a
  /// jpackage image, which Java uses as its install root
  /// (ConfigurationSettings.findInstallRoot 278-290 and BUNDLE_APP_DIR 54 at
  /// 798dca368e; build.gradle 318-319, 394-420, 457-467: the assets are staged
  /// in a folder named app and given to jpackage with --app-content). Its
  /// parent holds jpackage's `runtime` folder (Windows `<image>/app`, Linux
  /// `<image>/lib/app`, macOS `PcGen.app/Contents/app`), or the launcher:
  /// `PcGen.exe` beside it (Windows), `bin/PcGen` above it (Linux),
  /// `MacOS/` beside it (macOS).
  static bool isJpackageApp(String dir) {
    final d = p.normalize(p.absolute(dir));
    if (p.basename(d).toLowerCase() != 'app') return false;
    final parent = p.dirname(d);
    return Directory(p.join(parent, 'runtime')).existsSync() ||
        File(p.join(parent, '$jpackageLauncher.exe')).existsSync() ||
        File(p.join(p.dirname(parent), 'bin', jpackageLauncher)).existsSync() ||
        (p.basename(parent) == 'Contents' && Directory(p.join(parent, 'MacOS')).existsSync());
  }

  /// The jpackage image name (build.gradle 420, imageName "PcGen").
  static const String jpackageLauncher = 'PcGen';

  /// FP-204: the data root of the Java install the user pointed at: [dir]
  /// itself when it holds system/gameModes and data, else the `app` folder of
  /// a jpackage image [dir] is the top of (as Java's findInstallRoot looks
  /// at each folder and its `app`). Null when neither.
  static String? javaInstallRootFor(String dir) {
    if (isJavaInstall(dir)) return dir;
    for (final a in [p.join(dir, 'app'), p.join(dir, 'lib', 'app'), p.join(dir, 'Contents', 'app')]) {
      if (isJavaInstall(a) && isJpackageApp(a)) return a;
    }
    return null;
  }

  /// The files and folders of [isJavaProgramFolder].
  static const List<String> javaProgramFiles = ['pcgen.jar', 'pcgen.exe', 'pcgen.bat', 'pcgen.sh'];
  static const List<String> javaProgramFolders = ['libs', 'plugins'];

  /// The Java install the app reads from, or null.
  static String? getJavaInstall() {
    final v = getInstance().getProperty(javaInstallPath);
    return v == null || v.isEmpty ? null : v;
  }

  /// Points the data, system, output sheets, preview and docs folders at
  /// the Java install [dir] (Java's keys), and marks its folders read only.
  /// The character folders are left as they are: they never default into
  /// the install. Vendor, homebrew and custom data: see PCGenSettings
  /// .useJavaInstall.
  static void useJavaInstall(String dir) {
    final s = getInstance();
    s.setProperty(javaInstallPath, dir);
    s.setProperty(pccFilesDir, p.join(dir, 'data'));
    s.setProperty(systemsDir, p.join(dir, 'system'));
    s.setProperty(outputSheetsDir, p.join(dir, 'outputsheets'));
    s.setProperty(previewDir, p.join(dir, 'preview'));
    s.setProperty(docsDir, p.join(dir, 'docs'));
  }

  /// Uses [dir], a folder the user chose that holds `system` and `data`, as
  /// the data root (writable, so not marked read only).
  static void useDataFolder(String dir) {
    final s = getInstance();
    s.setProperty(javaInstallPath, '');
    s.setProperty(pccFilesDir, p.join(dir, 'data'));
    s.setProperty(systemsDir, p.join(dir, 'system'));
    s.setProperty(outputSheetsDir, p.join(dir, 'outputsheets'));
    s.setProperty(previewDir, p.join(dir, 'preview'));
    s.setProperty(docsDir, p.join(dir, 'docs'));
  }

  /// The folders the app must never write: the whole chosen Java install
  /// (FP-203 F1, FP-192 D7: "the app only reads those folders and never
  /// writes to them"), not only the [installFolders] it reads: also, for
  /// example, `<install>/characters` and `<install>/settings` (Java's
  /// settings folder, ConfigurationSettings.java:362).
  ///
  /// FP-195 R1 (review N1): also the PCGen checkout of [pcgenRoot], so
  /// getCustomDir and every writer that checks ([checkWritable]) never write
  /// into the checkout (its customsources included).
  static List<String> readOnlyFolders() {
    final install = getJavaInstall();
    final pcgen = pcgenRoot;
    return [if (install != null) install, if (pcgen != null) pcgen];
  }

  /// True when [path] is in, or is, a read-only folder.
  static bool isReadOnlyPath(String path) => readOnlyInstallFor(path) != null;

  /// The read-only folder [path] is in, or null. FP-204 (FP-203 review N2):
  /// links and junctions are resolved on both sides first, so a path that
  /// reaches the install through a link is caught too.
  static String? readOnlyInstallFor(String path) {
    final a = realPath(path);
    for (final f in readOnlyFolders()) {
      final b = realPath(f);
      if (p.equals(a, b) || p.isWithin(b, a)) return f;
    }
    return null;
  }

  /// [path] with every link and junction resolved: the longest part that
  /// exists is resolved, and the rest (not made yet) joined back on.
  static String realPath(String path) {
    var head = p.normalize(p.absolute(path));
    final tail = <String>[];
    while (true) {
      final type = FileSystemEntity.typeSync(head, followLinks: false);
      if (type != FileSystemEntityType.notFound) {
        try {
          head = Directory(head).resolveSymbolicLinksSync();
        } on FileSystemException {
          // unreadable: compare as written
        }
        break;
      }
      final up = p.dirname(head);
      if (up == head) break;
      tail.insert(0, p.basename(head));
      head = up;
    }
    return p.normalize(p.joinAll([head, ...tail]));
  }

  /// The write guard: throws when [path] is in a read-only folder (a Java
  /// install the app only reads). Every writer of data or character files
  /// calls it before writing.
  static void checkWritable(String path) {
    final install = readOnlyInstallFor(path);
    if (install != null) throw ReadOnlyInstallException(path, install);
  }
}

/// FP-204 (FP-203 review M1): a write refused because [path] is in the Java
/// PCGen install [install] the app only reads. Its message names the folder
/// and says where to choose another (Tools > Preferences > Location, from
/// Java's own texts), so every screen that shows the error gives that.
class ReadOnlyInstallException extends FileSystemException {
  ReadOnlyInstallException(String path, this.install) : super(_text(path, install), path);

  /// The Java install the path is in.
  final String install;

  static String _text(String path, String install) {
    String label(String key) {
      final s = LanguageBundle.getString(key);
      final i = s.indexOf('_');
      return i < 0 ? s : s.replaceRange(i, i + 1, '');
    }

    final where = [label('in_mnuTools'), label('in_mnuToolsPreferences'), label('in_Prefs_location')].join(' > ');
    return LanguageBundle.getFormattedString('fp_readOnlyInstall', [path, install, where, appDisplayName]);
  }

  @override
  String toString() => message;
}
