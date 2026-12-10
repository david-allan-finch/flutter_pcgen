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

// Data Packs management screen.
// Shows installed packs, the data sets to download (FP-192c: the list the
// app carries, from the one download address), and installing a data set
// from a file (.pcglst, or Java's .zip/.pcz).

import 'dart:io';
import 'package:file_selector/file_selector.dart' as fs;
import 'package:flutter/material.dart';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_pcgen/src/data_pack/latest_data.dart';
import 'package:flutter_pcgen/src/data_pack/pack_downloader.dart';
import 'package:flutter_pcgen/src/data_pack/set_closure.dart';
import 'package:flutter_pcgen/src/gui2/dialog/license_dialog.dart';
import 'package:flutter_pcgen/src/data_pack/pack_list.dart';
import 'package:flutter_pcgen/src/gui2/ui_text.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_manager.dart';
import 'package:flutter_pcgen/src/gui2/startup/pack_metadata.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';

class DataPacksScreen extends StatefulWidget {
  const DataPacksScreen({super.key});

  /// FP-69: picks the file "Install from a file..." installs, in tests (the
  /// platform's file dialog cannot be driven there).
  @visibleForTesting
  static Future<String?> Function()? pickFileForTest;

  /// FP-192c: tests give the app's data set list here.
  @visibleForTesting
  static AssetBundle? bundleForTest;

  /// The app's copy of the OGL 1.0a (PCGen's system/opengaminglicense.10a.txt
  /// at the pin): shown before the data is downloaded.
  static const String oglAsset = 'assets/licences/ogl_1.0a.txt';

  @override
  State<DataPacksScreen> createState() => _DataPacksScreenState();
}

class _DataPacksScreenState extends State<DataPacksScreen> {
  final _mgr = DataManager();
  List<InstalledPack> _installed = [];
  bool _loading = true;
  String? _installDir; // FP-69: where packs are written
  PackList? _list; // FP-192c: the data sets the app offers
  final Set<String> _chosen = {}; // FP-192d: sets ticked for download
  String? _latestCommit; // FP-192d: the latest copy's commit, if any
  String? _listError;

  // Per-entry download state: packId → progress (null=indeterminate, 1.0=done)
  final Map<String, _DownloadState> _downloadStates = {};

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() => _loading = true);
    _installed = await _mgr.getInstalledPacks();
    try {
      _latestCommit = await LatestData.installedCommit();
    } catch (_) {
      _latestCommit = null;
    }
    if (_list == null) {
      try {
        _list = await DataDownloads.appList(DataPacksScreen.bundleForTest);
      } catch (e) {
        _listError = '$e';
      }
    }
    try {
      _installDir = await DataManager.installedDataDir;
    } catch (_) {
      _installDir = null;
    }
    if (mounted) setState(() => _loading = false);
  }


  /// FP-69 (auditor, point 6): a data set's game mode already has data
  /// here (the app's own data, or a pack installed before).
  bool _gameModeHasData(String? mode) {
    if (mode == null) return false;
    final gm = ListKey.getConstant<String>('GAMEMODES');
    return Globals.getCampaignList().any((c) =>
        (c.getListFor(gm)?.cast<String>() ?? const <String>[])
            .any((m) => m.toLowerCase() == mode.toLowerCase()));
  }

  /// FP-192d (criterion 4): the licence before a set's first download (192e's
  /// dialog, accept mode). True when the user accepts (remembered per set).
  Future<bool> _licence(PackSet set) async {
    if (ConfigurationSettings.licencesAccepted().contains(set.id)) return true;
    final text = await (DataPacksScreen.bundleForTest ?? rootBundle).loadString(DataPacksScreen.oglAsset);
    if (!mounted) return false;
    // FP-209: the file is HTML-marked (<html>, <br>, <b>), as Java's
    // system/opengaminglicense.10a.txt; it goes to the dialog's HTML view as
    // it is, as Java's section15 does (PCGenFrame 1852-1855), so no tag shows.
    final html = text;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => LicenseDialog(
        notice: LicenseNotice(tr('fp_licenceTitle', [set.name]), tr('fp_licenceHeader', [set.name, set.licence]), html, '', ''),
        accept: true,
      ),
    );
    if (ok != true) return false;
    ConfigurationSettings.acceptLicence(set.id);
    await ConfigurationSettings.save();
    return true;
  }

  /// FP-192d: the ticked sets, one after the other (each after its licence).
  Future<void> _downloadChosen() async {
    final sets = [for (final s in _list!.sets) if (_chosen.contains(s.id)) s];
    setState(_chosen.clear);
    for (final s in sets) {
      if (!await _licence(s)) continue;
      await _download(s);
    }
  }

  /// FP-192d: removes an installed data set.
  Future<void> _removeSet(PackSet set) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(tr('fp_packsRemoveSetTitle', [set.name])),
        content: Text(tr('fp_packsRemoveSetMessage', [set.name])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(buttonText('in_cancel'))),
          TextButton(key: const Key('remove_confirm'), onPressed: () => Navigator.pop(context, true),
              child: Text(tr('in_remove'), style: const TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await DataDownloads.removeSet(_mgr, set.id, list: _list);
      await _configureRoot();
    } catch (e) {
      _showError(tr('fp_downloadFailed', [e]));
    }
    await _reload();
  }

  Future<void> _configureRoot() async {
    if (Platform.isAndroid || Platform.isIOS) {
      await _mgr.configureDataRoot();
    } else {
      await _mgr.configurePackRoot();
    }
  }

  /// FP-192d (criterion 3): PCGen's latest data, after the warning.
  Future<void> _downloadLatest() async {
    // The sets installed from the tested data, by the same rules (root = source).
    final tested = [
      for (final s in _list?.sets ?? const <PackSet>[])
        if (_installed.any((r) => r.metadata.id == s.id && r.pin != null)) SetSpec(s.id, s.name, s.gameMode, s.source)
    ];
    if (tested.isEmpty) {
      _showError(tr('fp_latestNoSets'));
      return;
    }
    setState(() => _downloadStates['_latest'] = _DownloadState(null, tr('fp_latestAsking')));
    final gh = GitHubSource.create();
    try {
      final commit = await gh.resolve();
      if (!mounted) return;
      setState(() => _downloadStates.remove('_latest'));
      final ok = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          key: const Key('latest_warning'),
          title: Text(tr('fp_latestWarningTitle')),
          content: Text(tr('fp_latestWarning', [commit.branch, commit.short, commit.day, _list?.pin.substring(0, 10) ?? '?'])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(buttonText('in_cancel'))),
            TextButton(key: const Key('latest_confirm'), onPressed: () => Navigator.pop(context, true),
                child: Text(tr('fp_latestConfirm'))),
          ],
        ),
      );
      if (ok != true) return;
      setState(() => _downloadStates['_latest'] = _DownloadState(null, commit.short));
      await LatestData.install(gh, commit, tested, onProgress: (p, s) {
        if (mounted) setState(() => _downloadStates['_latest'] = _DownloadState(p, s));
      });
    } catch (e) {
      _showError(tr('fp_downloadFailed', [e]));
    } finally {
      gh.close();
    }
    _downloadStates.remove('_latest');
    await _reload();
  }

  /// FP-192d: reads the latest copy ([latest]) or the tested data.
  Future<void> _useLatest(bool latest) async {
    ConfigurationSettings.setUseLatest(latest);
    await ConfigurationSettings.save();
    await _configureRoot();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('fp_latestSwitched'))));
      setState(() {});
    }
  }

  Future<void> _removeLatest() async {
    try {
      await LatestData.remove();
    } catch (e) {
      _showError(tr('fp_downloadFailed', [e]));
    }
    await _reload();
  }

  /// FP-192c: downloads and installs data set [set] from the address.
  Future<void> _download(PackSet set) async {
    setState(() => _downloadStates[set.id] = _DownloadState(null, tr('fp_starting')));
    try {
      final source = PackSource.parse(ConfigurationSettings.getDataBaseUrl());
      await DataDownloads.installSet(_mgr, _list!, set.id, source, onProgress: (p, s) {
        if (mounted) setState(() => _downloadStates[set.id] = _DownloadState(p, s));
      });
      if (Platform.isAndroid || Platform.isIOS) {
        await _mgr.configureDataRoot();
      } else {
        await _mgr.configurePackRoot();
      }
      _downloadStates.remove(set.id);
      await _reload();
    } catch (e) {
      if (mounted) {
        setState(() => _downloadStates.remove(set.id));
        _showError(tr('fp_downloadFailed', [e]));
      }
    }
  }

  /// FP-192c: sets the one download address (a setting).
  Future<void> _editAddress() async {
    final ctrl = TextEditingController(text: ConfigurationSettings.getDataBaseUrl());
    final value = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(tr('fp_packsAddress')),
        content: TextField(
          key: const Key('packs_address_field'),
          controller: ctrl,
          decoration: InputDecoration(hintText: tr('fp_packsAddressHint')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(buttonText('in_cancel'))),
          TextButton(key: const Key('packs_address_ok'), onPressed: () => Navigator.pop(context, ctrl.text), child: Text(buttonText('in_ok'))),
        ],
      ),
    );
    if (value == null) return;
    if (value.trim().isNotEmpty) {
      try {
        PackSource.parse(value);
      } on PackDownloadException catch (e) {
        _showError(tr('fp_packsAddressBad', [e]));
        return;
      }
    }
    ConfigurationSettings.setDataBaseUrl(value);
    await ConfigurationSettings.save();
    if (mounted) setState(() {});
  }

  /// The file to install: the platform's file dialog on desktop, a path
  /// typed in on Android and iOS.
  Future<String?> _pickFile() async {
    final forTest = DataPacksScreen.pickFileForTest;
    if (forTest != null) return forTest();
    if (Platform.isAndroid || Platform.isIOS) return _showPathDialog();
    final f = await fs.openFile(acceptedTypeGroups: [
      fs.XTypeGroup(label: tr('fp_packsFileTypes'), extensions: const ['pcglst', 'zip', 'pcz']),
    ]);
    return f?.path;
  }

  Future<void> _importFile() async {
    final path = await _pickFile();
    if (path == null || path.isEmpty) return;
    final f = File(path);
    if (!f.existsSync()) { _showError(tr('fp_fileNotFoundPath', [path])); return; }

    setState(() => _downloadStates['_import'] = _DownloadState(null, tr('fp_packReading')));
    try {
      final meta = await _mgr.installFromFile(path, onProgress: (p, s) {
        if (mounted) setState(() => _downloadStates['_import'] = _DownloadState(p, s));
      });
      _downloadStates.remove('_import');
      await _reload();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(tr('fp_packsInstalledName', [meta.name])
                + (meta.description != null && meta.id.startsWith('java-data-set:') ? ' (${meta.description})' : ''))));
      }
    } catch (e) {
      if (mounted) {
        setState(() => _downloadStates.remove('_import'));
        _showError(tr('fp_importFailed', [e]));
      }
    }
  }

  Future<void> _removePack(InstalledPack pack) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(tr('fp_packsRemoveTitle')),
        content: Text(tr('fp_packsRemoveMessage', [pack.metadata.name])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(buttonText('in_cancel'))),
          TextButton(onPressed: () => Navigator.pop(context, true),
              child: Text(tr('in_remove'), style: const TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirm != true) return;
    await _mgr.removePack(pack.metadata.id);
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // FP-211e: "Download selected" stays in view below the list, whatever
      // the window's height (before, it was the list's last row and was cut
      // off at the default 1060x725 window, Java PCGenFrame 233).
      bottomNavigationBar: _loading || _list == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                // A Row: an Align here would take the whole height.
                child: Row(children: [
                  FilledButton(
                    key: const Key('download_selected'),
                    onPressed: _chosen.isEmpty ? null : _downloadChosen,
                    child: Text(tr('fp_packsDownloadSelected', [_chosen.length])),
                  ),
                ]),
              ),
            ),
      appBar: AppBar(
        title: Text(tr('fp_packsTitle')),
        actions: [
          IconButton(
            icon: const Icon(Icons.folder_open),
            tooltip: tr('fp_packsInstallFileTip'),
            onPressed: _importFile,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                // FP-69 (auditor, point 7): where a pack is written, and what
                // the campaign scan reads.
                // FP-211d: the folder once; the data folder the app also
                // reads only when it is another one.
                ListTile(
                  key: const Key('packs_folder_note'),
                  leading: const Icon(Icons.info_outline),
                  title: Text(_installDir == null
                      ? tr('fp_packsFolderDefault')
                      : tr('fp_packsFolder', [_installDir])),
                  subtitle: sameFolder(_installDir, ConfigurationSettings.getPccFilesDir())
                      ? null
                      : Text(tr('fp_packsReadFrom', [ConfigurationSettings.getPccFilesDir()])),
                ),
                ListTile(
                  key: const Key('install_from_file'),
                  leading: const Icon(Icons.folder_open),
                  title: Text(tr('fp_packsInstallFile')),
                  subtitle: Text(tr('fp_packsInstallFileInfo')),
                  // FP-192c ac-check finding 1: not while an install runs (the
                  // file install also waits in the one queue).
                  enabled: _downloadStates.isEmpty && !DataDownloads.busy,
                  onTap: _importFile,
                ),
                // Packs installed from a file (the data sets have their own rows).
                if (_installed.any((r) => !_isSet(r.metadata.id))) ...[
                  _sectionHeader(tr('fp_packsInstalled')),
                  ..._installed.where((r) => !_isSet(r.metadata.id)).map(_buildInstalledTile),
                ],
                _sectionHeader(tr('fp_packsDownloadSets')),
                ListTile(
                  key: const Key('packs_address'),
                  leading: const Icon(Icons.link),
                  title: Text(tr('fp_packsAddress')),
                  subtitle: Text(ConfigurationSettings.getDataBaseUrl().isEmpty
                      ? tr('fp_packsAddressNone')
                      : ConfigurationSettings.getDataBaseUrl()),
                  onTap: _editAddress,
                ),
                if (_listError != null)
                  ListTile(key: const Key('packs_list_error'), title: Text(tr('fp_packsListError', [_listError]))),
                ...?_list?.sets.map(_buildSetTile),
                if (_list != null) _buildAdvanced(),
                if (_downloadStates.containsKey('_import'))
                  _buildProgressTile(tr('fp_packImporting'), _downloadStates['_import']!),
                const SizedBox(height: 24),
              ],
            ),
    );
  }

  Widget _sectionHeader(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(text,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13,
                color: Colors.grey)),
      );

  Widget _buildInstalledTile(InstalledPack pack) {
    final m = pack.metadata;
    return ListTile(
      leading: const Icon(Icons.check_circle, color: Colors.green),
      title: Text(m.name),
      subtitle: Text(tr('fp_packsVersionInstalled', [m.version, _fmtDate(pack.installedAt)])),
      trailing: IconButton(
        icon: const Icon(Icons.delete_outline, color: Colors.red),
        tooltip: tr('in_remove'),
        onPressed: () => _removePack(pack),
      ),
    );
  }

  bool _isSet(String id) => _list?.sets.any((s) => s.id == id) ?? false;

  /// FP-192c/FP-192d: one data set of the app's list: size (every zip it
  /// installs: its own, system, the port additions), source and licence; a
  /// box to choose it; Update and Remove once installed.
  Widget _buildSetTile(PackSet set) {
    final ds = _downloadStates[set.id];
    final record = _installed.where((r) => r.metadata.id == set.id).firstOrNull;
    final installed = record != null;
    // FP-69: data for its game mode is here already, not from this set.
    final present = !installed && _gameModeHasData(set.gameMode);

    if (ds != null) return _buildProgressTile(set.name, ds);
    final size = (DataDownloads.zipsFor(_list!, set.id).fold<int>(0, (n, z) => n + z.size) / 1048576).toStringAsFixed(1);
    final canChoose = ConfigurationSettings.getDataBaseUrl().isNotEmpty && !installed && !present;
    final update = installed && DataDownloads.updateAvailable(_list!, record) == true;
    final detail = tr('fp_packsSetSource', [size, set.source, plainLicence(set.licence)]);
    return ListTile(
      key: Key('pack_set_${set.id}'),
      leading: installed || present
          ? const Icon(Icons.check_circle, color: Colors.green)
          : Checkbox(
              key: Key('choose_${set.id}'),
              value: _chosen.contains(set.id),
              onChanged: canChoose ? (v) => setState(() => v == true ? _chosen.add(set.id) : _chosen.remove(set.id)) : null,
            ),
      title: Text(set.name),
      subtitle: Text(
          present
              ? tr('fp_packsPresent', [set.gameMode])
              : update
                  ? '$detail\n${tr('fp_packsUpdateDetail', [_list!.pin.substring(0, 10), record.metadata.version])}'
                  : detail,
          maxLines: 3),
      isThreeLine: update,
      trailing: !installed
          ? (present ? Text(tr('fp_packsInstalledShort')) : null)
          : Row(mainAxisSize: MainAxisSize.min, children: [
              if (update)
                TextButton(
                  key: Key('update_${set.id}'),
                  onPressed: ConfigurationSettings.getDataBaseUrl().isEmpty ? null : () => _download(set),
                  child: Text(tr('fp_packsUpdate')),
                )
              else
                Text(tr('fp_packsInstalledShort')),
              IconButton(
                key: Key('remove_${set.id}'),
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                tooltip: tr('in_remove'),
                onPressed: () => _removeSet(set),
              ),
            ]),
    );
  }

  /// FP-192d (criterion 3): PCGen's latest data, kept apart from the tested
  /// data, and the way back.
  Widget _buildAdvanced() {
    final latest = ConfigurationSettings.usesLatest() && _latestCommit != null;
    final ds = _downloadStates['_latest'];
    return ExpansionTile(
      key: const Key('advanced'),
      title: Text(tr('fp_advanced')),
      initiallyExpanded: _latestCommit != null,
      children: [
        ListTile(
          key: const Key('data_in_use'),
          leading: Icon(latest ? Icons.warning_amber : Icons.verified_outlined, color: latest ? Colors.orange : Colors.green),
          title: Text(latest
              ? tr('fp_dataInUseLatest', [_latestCommit!.substring(0, 10)])
              : tr('fp_dataInUseTested', [_list!.pin.substring(0, 10)])),
        ),
        if (ds != null)
          _buildProgressTile(tr('fp_latestDownload'), ds)
        else
          ListTile(
            key: const Key('latest_download'),
            leading: const Icon(Icons.cloud_download_outlined),
            title: Text(tr('fp_latestDownload')),
            subtitle: Text(tr('fp_latestDownloadDetail')),
            onTap: _downloadLatest,
          ),
        if (_latestCommit != null && !latest)
          ListTile(
            key: const Key('latest_use'),
            leading: const Icon(Icons.science_outlined),
            title: Text(tr('fp_latestUse', [_latestCommit!.substring(0, 10)])),
            onTap: () => _useLatest(true),
          ),
        if (latest)
          ListTile(
            key: const Key('latest_back'),
            leading: const Icon(Icons.undo),
            title: Text(tr('fp_latestBack')),
            onTap: () => _useLatest(false),
          ),
        if (_latestCommit != null && !latest)
          ListTile(
            key: const Key('latest_remove'),
            leading: const Icon(Icons.delete_outline),
            title: Text(tr('fp_latestRemove')),
            onTap: _removeLatest,
          ),
      ],
    );
  }

  Widget _buildProgressTile(String name, _DownloadState ds) => ListTile(
        leading: const SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        title: Text(name),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(ds.status, style: const TextStyle(fontSize: 11)),
            const SizedBox(height: 4),
            ds.progress != null
                ? LinearProgressIndicator(value: ds.progress)
                : const LinearProgressIndicator(),
          ],
        ),
        isThreeLine: true,
      );

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.red));
  }

  Future<String?> _showPathDialog() async {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(tr('fp_packsImportTitle')),
        content: TextField(
          controller: ctrl,
          decoration: InputDecoration(
            labelText: tr('fp_filePath'),
            hintText: tr('fp_packsImportHint'),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(buttonText('in_cancel'))),
          TextButton(onPressed: () => Navigator.pop(context, ctrl.text),
              child: Text(tr('fp_packsImport'))),
        ],
      ),
    );
  }

  String _fmtDate(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2,'0')}-${dt.day.toString().padLeft(2,'0')}';
}

class _DownloadState {
  final double? progress;
  final String status;
  const _DownloadState(this.progress, this.status);
}

/// FP-211d: a data set's licence as a user reads it. The list carries the
/// pack tool's record of it (what the .pcc files declare, then the OGL.txt
/// files the set holds, e.g. "OGL 1.0a; text: data/35e/.../OGL.txt", or "not
/// declared in its .pcc files; text: ..."); the screen shows the licence's
/// name only. A set with an OGL.txt is under the OGL 1.0a, the text the
/// licence dialog shows before its download.
String plainLicence(String recorded) {
  final declared = recorded.split('; text:').first.trim();
  if (declared.contains('OGL 1.0a') || recorded.contains('OGL.txt')) return 'OGL 1.0a';
  if (declared.isEmpty || declared.startsWith('not declared')) return tr('fp_packsLicenceNotStated');
  return declared;
}

/// FP-211d: [a] and [b] name the same folder (case and separators aside).
bool sameFolder(String? a, String b) {
  if (a == null) return false;
  String n(String s) => s.replaceAll(r'\', '/').replaceAll(RegExp(r'/+$'), '').toLowerCase();
  return n(a) == n(b);
}
