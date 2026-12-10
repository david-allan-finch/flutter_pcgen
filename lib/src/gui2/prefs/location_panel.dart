// Copyright 2010(C) James Dempsey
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
// Based on PCGen (pcgen.org)

// FP-192a: Preferences > Location as Java's LocationPreferencesPanelController
// (pcgen/gui3/preferences, at 798dca368e) and LocationPreferencesPanel.fxml:
// three groups (character files, data sources, application files) with a
// "..." chooser per folder, Java's keys and texts. The settings-folder
// choice (Java's three radio buttons) is shown only: the port's settings
// always live in its own folder (FP-175a), never Java's or the documents.
// Added for FP-192 D7: "Use an existing Java PCGen install".

import 'dart:io';

import 'package:file_selector/file_selector.dart' as fs;
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:flutter_pcgen/src/gui2/ui_text.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/system/language_bundle.dart';
import 'package:flutter_pcgen/src/system/p_c_gen_settings.dart';
import 'package:flutter_pcgen/src/system/user_folders.dart';

/// One folder of the panel: its label and chooser title (Java's keys), the
/// setting it is kept in, Java's default, and whether the app writes there.
class LocationField {
  const LocationField(
    this.id,
    this.labelKey,
    this.titleKey,
    this.key, {
    required this.inConfig,
    required this.javaDefault,
    this.written = false,
    this.installFolder,
  });

  final String id;
  final String labelKey;
  final String titleKey;
  final String key;

  /// True: config.ini (ConfigurationSettings), false: options.ini.
  final bool inConfig;

  /// Java's default (a token, or '' for the character folders' default).
  final String javaDefault;

  /// The app writes into this folder (characters, backups, portraits,
  /// custom data): it must not be a read-only folder.
  final bool written;

  /// The folder of a Java install this field points at, if any.
  final String? installFolder;
}

/// The panel's folders, in Java's order (LocationPreferencesPanel.fxml).
const List<LocationField> locationFields = [
  LocationField(
    'characters',
    'in_Prefs_pcgenCharacterDir',
    'in_Prefs_pcgenCharacterDirTitle',
    PCGenSettings.pcgSavePath,
    inConfig: false,
    javaDefault: '',
    written: true,
  ),
  LocationField(
    'portraits',
    'in_Prefs_pcgenPortraitsDir',
    'in_Prefs_pcgenPortraitDirTitle',
    PCGenSettings.charPortraitsPath,
    inConfig: false,
    javaDefault: '',
    written: true,
  ),
  LocationField(
    'backups',
    'in_Prefs_pcgenBackupCharacterDir',
    'in_Prefs_pcgenBackupCharacterDirTitle',
    PCGenSettings.backupPcgPath,
    inConfig: false,
    javaDefault: '',
    written: true,
  ),
  LocationField(
    'data',
    'in_Prefs_pcgenDataDir',
    'in_Prefs_pcgenDataDirTitle',
    ConfigurationSettings.pccFilesDir,
    inConfig: true,
    javaDefault: '@data',
    installFolder: 'data',
  ),
  LocationField(
    'custom',
    'in_Prefs_pcgenCustomDir',
    'in_Prefs_pcgenCustomDirTitle',
    PCGenSettings.customDataDir,
    inConfig: false,
    javaDefault: '@data/customsources',
    written: true,
  ),
  LocationField(
    'vendor',
    'in_Prefs_pcgenVendorDataDir',
    'in_Prefs_pcgenVendorDataDirTitle',
    PCGenSettings.vendorDataDir,
    inConfig: false,
    javaDefault: '@vendordata',
    installFolder: 'vendordata',
  ),
  LocationField(
    'homebrew',
    'in_Prefs_pcgenHomebrewDataDir',
    'in_Prefs_pcgenHomebrewDataDirTitle',
    PCGenSettings.homebrewDataDir,
    inConfig: false,
    javaDefault: '@homebrewdata',
    installFolder: 'homebrewdata',
  ),
  LocationField(
    'docs',
    'in_Prefs_pcgenDocsDir',
    'in_Prefs_pcgenDocsDirTitle',
    ConfigurationSettings.docsDir,
    inConfig: true,
    javaDefault: '@docs',
    installFolder: 'docs',
  ),
  LocationField(
    'system',
    'in_Prefs_pcgenSystemDir',
    'in_Prefs_pcgenSystemDirTitle',
    ConfigurationSettings.systemsDir,
    inConfig: true,
    javaDefault: '@system',
    installFolder: 'system',
  ),
  LocationField(
    'outputsheets',
    'in_Prefs_pcgenOutputSheetDir',
    'in_Prefs_pcgenOutputSheetDirTitle',
    ConfigurationSettings.outputSheetsDir,
    inConfig: true,
    javaDefault: '@outputsheets',
    installFolder: 'outputsheets',
  ),
  LocationField(
    'preview',
    'in_Prefs_pcgenPreviewDir',
    'in_Prefs_pcgenPreviewDirTitle',
    ConfigurationSettings.previewDir,
    inConfig: true,
    javaDefault: '@preview',
    installFolder: 'preview',
  ),
];

/// The panel's state, kept by the Preferences dialog so OK and Apply can
/// store it (as LanguagePrefs).
class LocationPrefs {
  final Map<String, TextEditingController> controllers = {
    for (final f in locationFields) f.id: TextEditingController(),
  };
  final Map<String, String> _shown = {};
  bool createBackup = true;
  String settingsFolder = '';

  /// A Java install chosen in the panel, stored on apply.
  String? javaInstall;

  /// True once [reset] has filled the fields.
  bool loaded = false;

  static String _resolved(LocationField f) {
    final ctx = f.inConfig ? ConfigurationSettings.getInstance() : PCGenSettings.getInstance();
    return ConfigurationSettings.resolve(ctx.getProperty(f.key) ?? f.javaDefault);
  }

  /// Java reset(): the fields show the folders in use (resolved, as Java's
  /// getters give them), and the backup option.
  Future<void> reset() async {
    for (final f in locationFields) {
      final v = switch (f.id) {
        'characters' => await PCGenSettings.getPcgDir(),
        'portraits' => await PCGenSettings.getPortraitsDir(),
        'backups' => await PCGenSettings.getBackupPcgDir(),
        'custom' => PCGenSettings.getCustomDir(),
        _ => _resolved(f),
      };
      controllers[f.id]!.text = v;
      _shown[f.id] = v;
    }
    createBackup = PCGenSettings.optionsContext.getBoolean(PCGenSettings.optionCreatePcgBackup, true);
    settingsFolder = (await UserFolders.settings()).path;
    javaInstall = null;
    loaded = true;
  }

  /// The port's "Defaults": Java's default for every folder (the character
  /// folders' default is the documents folder's PCGen/characters).
  Future<void> defaults() async {
    final chars = await PCGenSettings.defaultCharactersDir();
    for (final f in locationFields) {
      controllers[f.id]!.text = f.javaDefault.isEmpty ? chars : f.javaDefault;
    }
    javaInstall = null;
    _clearInstall = true;
  }

  /// "Defaults" was pressed: apply also forgets the stored Java install
  /// (FP-192a R1 N5), so its folders are no longer read only.
  bool _clearInstall = false;

  /// Fills the read folders from the Java install [dir] (FP-192 D7). False
  /// when [dir] is not one.
  bool useJavaInstall(String chosen) {
    // FP-204: the top of a jpackage image stands for its app folder.
    final dir = ConfigurationSettings.javaInstallRootFor(chosen);
    if (dir == null) return false;
    for (final f in locationFields) {
      if (f.installFolder != null) controllers[f.id]!.text = p.join(dir, f.installFolder!);
    }
    javaInstall = dir;
    _clearInstall = false;
    return true;
  }

  /// FP-204 (FP-203 ac-check L2): a Data folder typed by hand as
  /// `<install>/data` of a Java install (its program is there, or it is a
  /// jpackage image's app folder) marks that install read only, as choosing
  /// it does (FirstRunScreen.useDataFolder).
  @visibleForTesting
  static bool caseFreeNames = Platform.isWindows || Platform.isMacOS;

  void detectTypedInstall() {
    if (javaInstall != null) return;
    for (final f in locationFields) {
      if (f.installFolder != 'data') continue;
      final v = controllers[f.id]!.text.trim();
      // FP-204 R1 (review N4): Windows and macOS names ignore case.
      var name = p.basename(p.normalize(v));
      if (caseFreeNames) name = name.toLowerCase();
      if (v.isEmpty || v == _shown[f.id] || name != 'data') continue;
      final root = p.dirname(p.normalize(v));
      if (ConfigurationSettings.isJavaInstall(root) && ConfigurationSettings.isJavaProgramFolder(root)) {
        javaInstall = root;
        _clearInstall = false;
      }
    }
  }

  /// The labels of the folders the app writes that the fields put in a
  /// read-only folder (a Java install's); [apply] must not store them.
  List<String> refusedFields() {
    detectTypedInstall();
    final install = javaInstall;
    bool readOnly(String path) {
      if (ConfigurationSettings.isReadOnlyPath(path)) return true;
      if (install == null) return false;
      // FP-203 F1: anywhere in the install, as ConfigurationSettings
      // .readOnlyFolders.
      final a = p.normalize(p.absolute(path));
      final b = p.normalize(p.absolute(install));
      return p.equals(a, b) || p.isWithin(b, a);
    }

    return [
      for (final f in locationFields)
        if (f.written && controllers[f.id]!.text.isNotEmpty && readOnly(controllers[f.id]!.text))
          LanguageBundle.getString(f.labelKey),
    ];
  }

  /// Java apply(): stores the folders with Java's keys. Unlike Java, only a
  /// changed field is written (Java writes every shown, resolved path, which
  /// would pin an `@` token to today's folder). Returns true when a data or
  /// application folder changed (the data loads again after a restart).
  /// The caller checks [refusedFields] first.
  bool apply() {
    if (!loaded) return false;
    detectTypedInstall();
    var dataChanged = false;
    if (javaInstall != null) {
      ConfigurationSettings.getInstance().setProperty(ConfigurationSettings.javaInstallPath, javaInstall!);
    } else if (_clearInstall) {
      ConfigurationSettings.getInstance().setProperty(ConfigurationSettings.javaInstallPath, '');
    }
    _clearInstall = false;
    for (final f in locationFields) {
      final v = controllers[f.id]!.text.trim();
      if (v == _shown[f.id]) continue;
      final ctx = f.inConfig ? ConfigurationSettings.getInstance() : PCGenSettings.getInstance();
      ctx.setProperty(f.key, v.isEmpty ? f.javaDefault : v);
      _shown[f.id] = v;
      if (!f.written) dataChanged = true;
    }
    PCGenSettings.optionsContext.setBoolean(PCGenSettings.optionCreatePcgBackup, createBackup);
    javaInstall = null;
    return dataChanged;
  }

  void dispose() {
    for (final c in controllers.values) {
      c.dispose();
    }
  }
}

/// Preferences panel for file locations (Java LocationPreferencesPanel).
class LocationPanel extends StatefulWidget {
  const LocationPanel(this.prefs, {super.key});

  final LocationPrefs prefs;

  /// Tests answer the folder chooser.
  @visibleForTesting
  static Future<String?> Function(String title)? pickFolderForTest;

  @override
  State<LocationPanel> createState() => _LocationPanelState();
}

class _LocationPanelState extends State<LocationPanel> {
  String? _message;

  LocationPrefs get _prefs => widget.prefs;

  @override
  void initState() {
    super.initState();
    if (!_prefs.loaded) {
      _prefs.reset().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  Future<String?> _pick(String title) async {
    final forTest = LocationPanel.pickFolderForTest;
    if (forTest != null) return forTest(title);
    return fs.getDirectoryPath(confirmButtonText: title);
  }

  Future<void> _choose(LocationField f) async {
    final dir = await _pick(LanguageBundle.getString(f.titleKey));
    if (dir != null && dir.isNotEmpty) setState(() => _prefs.controllers[f.id]!.text = dir);
  }

  Future<void> _javaInstall() async {
    final dir = await _pick(tr('fp_firstRunJava'));
    if (dir == null || dir.isEmpty) return;
    setState(() => _message = _prefs.useJavaInstall(dir) ? null : tr('fp_firstRunNotInstall', [dir]));
  }

  Widget _row(LocationField f) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      children: [
        SizedBox(width: 130, child: Text(LanguageBundle.getString(f.labelKey))),
        Expanded(
          child: TextField(
            key: ValueKey('location_${f.id}'),
            controller: _prefs.controllers[f.id],
            decoration: const InputDecoration(isDense: true),
          ),
        ),
        TextButton(key: ValueKey('location_${f.id}_choose'), onPressed: () => _choose(f), child: const Text('...')),
      ],
    ),
  );

  Widget _group(String key) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 4),
    child: Text(LanguageBundle.getString(key), style: const TextStyle(fontWeight: FontWeight.bold)),
  );

  @override
  Widget build(BuildContext context) {
    if (!_prefs.loaded) return const Center(child: CircularProgressIndicator());
    final byId = {for (final f in locationFields) f.id: f};
    return SingleChildScrollView(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _group('in_Prefs_locationCharacterFiles'),
          _row(byId['characters']!),
          _row(byId['portraits']!),
          CheckboxListTile(
            key: const ValueKey('location_createBackup'),
            dense: true,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(LanguageBundle.getString('in_Prefs_pcgenCreateBackupCharacter')),
            value: _prefs.createBackup,
            onChanged: (v) => setState(() => _prefs.createBackup = v ?? true),
          ),
          _row(byId['backups']!),
          _group('in_Prefs_locationDataSources'),
          _row(byId['data']!),
          _row(byId['custom']!),
          _row(byId['vendor']!),
          _row(byId['homebrew']!),
          _group('in_Prefs_locationApplicationFiles'),
          _row(byId['docs']!),
          _row(byId['system']!),
          _row(byId['outputsheets']!),
          _row(byId['preview']!),
          _group('in_Prefs_locationSettings'),
          Row(
            children: [
              SizedBox(width: 130, child: Text(LanguageBundle.getString('in_Prefs_pcgenFilesDir'))),
              Expanded(child: SelectableText(_prefs.settingsFolder, key: const ValueKey('location_settings'))),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(
                key: const ValueKey('location_javaInstall'),
                onPressed: _javaInstall,
                child: Text(tr('fp_firstRunJava')),
              ),
              OutlinedButton(
                key: const ValueKey('location_defaults'),
                onPressed: () async {
                  await _prefs.defaults();
                  if (mounted) setState(() {});
                },
                child: Text(tr('fp_locationDefaults')),
              ),
            ],
          ),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_message!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
        ],
      ),
    );
  }
}
