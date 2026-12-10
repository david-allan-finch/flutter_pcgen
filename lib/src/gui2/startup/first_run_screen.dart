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

// FP-192a (FP-192 criterion 6): on a desktop with no game data, the app
// shows this screen instead of starting empty. Three ways to get data:
//   - install a data file (.pcglst, or Java's .zip/.pcz) into the app's own
//     data folder (DataManager.installFromFile);
//   - use an existing Java PCGen install, read only (FP-192 D7);
//   - choose a folder that holds system/ and data/.
// FP-192c adds the fourth: download data sets (DataPacksScreen). On Android
// and iOS the screen offers only the download and the file (no Java install
// or folder to point at). Java has no such screen: it ships its data. The
// texts are the port's own fp_ keys.

import 'dart:io';

import 'package:file_selector/file_selector.dart' as fs;
import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_manager.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_packs_screen.dart';
import 'package:flutter_pcgen/src/gui2/ui_text.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/system/p_c_gen_settings.dart';

/// FP-192a R1 N4: the app data folder could not be set up. A release build
/// stops here: it has no other folder that is safe to use (started from
/// Explorer, the working folder is the exe folder, which holds Flutter's
/// own data folder). A development build goes on with the working folder.
class DataFolderErrorScreen extends StatelessWidget {
  const DataFolderErrorScreen({super.key, required this.message});

  final String message;

  /// Whether a failure to set up the app data folder stops the start.
  static bool blocks(Object error) => !ConfigurationSettings.devLookup;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(tr('fp_dataFolderError', [message, applicationName]), key: const ValueKey('dataFolderError'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          ),
        ),
      );
}

class FirstRunScreen extends StatefulWidget {
  /// Called once data is in place; the app then loads it.
  final VoidCallback onComplete;

  const FirstRunScreen({super.key, required this.onComplete});

  /// Tests answer the file and folder dialogs.
  @visibleForTesting
  static Future<String?> Function()? pickFileForTest, pickFolderForTest;

  /// Android or iOS: data goes only into the app's own folder.
  static bool get mobile => mobileForTest ?? (Platform.isAndroid || Platform.isIOS);
  @visibleForTesting
  static bool? mobileForTest;

  /// Uses the Java PCGen install [dir] read only, and saves the settings.
  /// Returns false when [dir] is not one.
  static Future<bool> useJavaInstall(String chosen) async {
    // FP-204: the top of a jpackage image stands for its app folder.
    final dir = ConfigurationSettings.javaInstallRootFor(chosen);
    if (dir == null) return false;
    ConfigurationSettings.useJavaInstall(dir);
    PCGenSettings.useJavaInstall(dir);
    await _save();
    return true;
  }

  /// Uses [dir], which holds system/gameModes and data, as the data folder,
  /// and saves the settings. Returns false when it does not hold them.
  /// FP-203 F2: a folder with Java PCGen's program in it is a Java install,
  /// used read only as [useJavaInstall] does.
  static Future<bool> useDataFolder(String chosen) async {
    final dir = ConfigurationSettings.javaInstallRootFor(chosen);
    if (dir == null) return false;
    // FP-204: a jpackage image's app folder counts as a Java install too.
    if (dir != chosen || ConfigurationSettings.isJavaProgramFolder(dir)) return useJavaInstall(dir);
    ConfigurationSettings.useDataFolder(dir);
    await _save();
    return true;
  }

  static Future<void> _save() async {
    await ConfigurationSettings.save();
    await PCGenSettings.save();
  }

  @override
  State<FirstRunScreen> createState() => _FirstRunScreenState();
}

class _FirstRunScreenState extends State<FirstRunScreen> {
  bool _busy = false;
  String? _status;
  String? _error;
  String? _olderPacks;

  @override
  void initState() {
    super.initState();
    DataManager.olderPacksFolder().then((p) {
      if (mounted && p != null) setState(() => _olderPacks = p);
    }, onError: (_) {});
  }

  Future<String?> _pickFolder(String title) async {
    final forTest = FirstRunScreen.pickFolderForTest;
    if (forTest != null) return forTest();
    return fs.getDirectoryPath(confirmButtonText: tr('fp_firstRunChoose'), initialDirectory: null);
  }

  Future<String?> _pickFile() async {
    final forTest = FirstRunScreen.pickFileForTest;
    if (forTest != null) return forTest();
    final f = await fs.openFile(acceptedTypeGroups: [
      fs.XTypeGroup(label: tr('fp_packsFileTypes'), extensions: const ['pcglst', 'zip', 'pcz']),
    ]);
    return f?.path;
  }

  void _done() {
    if (ConfigurationSettings.hasData()) {
      widget.onComplete();
    } else {
      setState(() => _error = tr('fp_firstRunNoGameModes'));
    }
  }

  Future<void> _installFile() async {
    final path = await _pickFile();
    if (path == null || path.isEmpty) return;
    if (!File(path).existsSync()) {
      setState(() => _error = tr('fp_fileNotFoundPath', [path]));
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      final mgr = DataManager();
      await mgr.installFromFile(path, onProgress: (_, s) {
        if (mounted) setState(() => _status = s);
      });
      await mgr.configurePackRoot();
      if (mounted) setState(() { _busy = false; _status = null; });
      if (mounted) _done();
    } catch (e) {
      if (mounted) setState(() { _busy = false; _status = null; _error = tr('fp_importFailed', [e]); });
    }
  }

  /// FP-192c: the data set list; back here once the user leaves it.
  Future<void> _download() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const DataPacksScreen()));
    final mgr = DataManager();
    if (!await mgr.isDataReady()) return;
    if (FirstRunScreen.mobile) {
      await mgr.configureDataRoot();
    } else {
      await mgr.configurePackRoot();
    }
    if (mounted) _done();
  }

  Future<void> _javaInstall() async {
    final dir = await _pickFolder(tr('fp_firstRunJava'));
    if (dir == null || dir.isEmpty) return;
    if (await FirstRunScreen.useJavaInstall(dir)) {
      if (mounted) _done();
    } else if (mounted) {
      setState(() => _error = tr('fp_firstRunNotInstall', [dir]));
    }
  }

  Future<void> _folder() async {
    final dir = await _pickFolder(tr('fp_firstRunFolder'));
    if (dir == null || dir.isEmpty) return;
    if (await FirstRunScreen.useDataFolder(dir)) {
      if (mounted) _done();
    } else if (mounted) {
      setState(() => _error = tr('fp_firstRunNotInstall', [dir]));
    }
  }

  Widget _choice(String key, IconData icon, String title, String detail, VoidCallback onTap) => Card(
        child: ListTile(
          key: ValueKey(key),
          leading: Icon(icon),
          title: Text(title),
          subtitle: Text(detail),
          enabled: !_busy,
          onTap: onTap,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(24),
            children: [
              Text(tr('fp_welcome', [applicationName]), style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 12),
              Text(tr('fp_firstRunIntro', [applicationName])),
              const SizedBox(height: 16),
              _choice('firstRunDownload', Icons.download_outlined, tr('fp_firstRunDownload'), tr('fp_firstRunDownloadDetail'), _download),
              _choice('firstRunFile', Icons.archive_outlined, tr('fp_firstRunFile'), tr('fp_firstRunFileDetail'), _installFile),
              if (!FirstRunScreen.mobile) ...[
                _choice('firstRunJava', Icons.folder_special_outlined, tr('fp_firstRunJava'), tr('fp_firstRunJavaDetail'), _javaInstall),
                _choice('firstRunFolder', Icons.folder_open, tr('fp_firstRunFolder'), tr('fp_firstRunFolderDetail'), _folder),
              ],
              if (_busy) ...[const SizedBox(height: 12), const LinearProgressIndicator()],
              if (_status != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_status!)),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_error!, key: const ValueKey('firstRunError'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
              if (_olderPacks != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(tr('fp_firstRunOlderPacks', [_olderPacks]), key: const ValueKey('firstRunOlderPacks'),
                      style: Theme.of(context).textTheme.bodySmall),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
