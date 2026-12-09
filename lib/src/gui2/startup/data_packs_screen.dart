// Data Packs management screen.
// Shows installed packs, the data sets to download (FP-192c: the list the
// app carries, from the one download address), and installing a data set
// from a file (.pcglst, or Java's .zip/.pcz).

import 'dart:io';
import 'package:file_selector/file_selector.dart' as fs;
import 'package:flutter/material.dart';

import 'package:flutter_pcgen/src/data_pack/pack_downloader.dart';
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

  @override
  State<DataPacksScreen> createState() => _DataPacksScreenState();
}

class _DataPacksScreenState extends State<DataPacksScreen> {
  final _mgr = DataManager();
  List<InstalledPack> _installed = [];
  bool _loading = true;
  String? _installDir; // FP-69: where packs are written
  PackList? _list; // FP-192c: the data sets the app offers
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

  bool _isInstalled(String id) => _installed.any((p) => p.metadata.id == id);

  /// FP-69 (auditor, point 6): a data set's game mode already has data
  /// here (the app's own data, or a pack installed before).
  bool _gameModeHasData(String? mode) {
    if (mode == null) return false;
    final gm = ListKey.getConstant<String>('GAMEMODES');
    return Globals.getCampaignList().any((c) =>
        (c.getListFor(gm)?.cast<String>() ?? const <String>[])
            .any((m) => m.toLowerCase() == mode.toLowerCase()));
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

    setState(() => _downloadStates['_import'] = _DownloadState(null, 'Reading…'));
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
                ListTile(
                  key: const Key('packs_folder_note'),
                  leading: const Icon(Icons.info_outline),
                  title: Text(_installDir == null
                      ? tr('fp_packsFolderDefault')
                      : tr('fp_packsFolder', [_installDir])),
                  subtitle: Text(tr('fp_packsReadFrom', [ConfigurationSettings.getPccFilesDir()])),
                ),
                ListTile(
                  key: const Key('install_from_file'),
                  leading: const Icon(Icons.folder_open),
                  title: Text(tr('fp_packsInstallFile')),
                  subtitle: Text(tr('fp_packsInstallFileInfo')),
                  onTap: _importFile,
                ),
                if (_installed.isNotEmpty) ...[
                  _sectionHeader(tr('fp_packsInstalled')),
                  ..._installed.map(_buildInstalledTile),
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
                if (_downloadStates.containsKey('_import'))
                  _buildProgressTile('Importing…', _downloadStates['_import']!),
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

  /// FP-192c: one data set of the app's list. Its size counts every zip it
  /// installs (its own, system, the port additions).
  Widget _buildSetTile(PackSet set) {
    final ds = _downloadStates[set.id];
    final installed = _isInstalled(set.id);
    // FP-69: data for its game mode is here already, not from this set.
    final present = !installed && _gameModeHasData(set.gameMode);

    if (ds != null) return _buildProgressTile(set.name, ds);
    final size = (DataDownloads.zipsFor(_list!, set.id).fold<int>(0, (n, z) => n + z.size) / 1048576).toStringAsFixed(1);
    final canDownload = ConfigurationSettings.getDataBaseUrl().isNotEmpty && !installed;
    return ListTile(
      key: Key('pack_set_${set.id}'),
      leading: Icon(installed || present ? Icons.check_circle : Icons.download_outlined,
          color: installed || present ? Colors.green : Colors.blue),
      title: Text(set.name),
      subtitle: Text(present ? tr('fp_packsPresent', [set.gameMode]) : tr('fp_packsSetDetail', [size, set.licence]),
          maxLines: 2),
      trailing: installed || present
          ? Text(tr('fp_packsInstalledShort'))
          : TextButton(
              key: Key('download_${set.id}'),
              onPressed: canDownload ? () => _download(set) : null,
              child: Text(tr('fp_packsDownload')),
            ),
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
