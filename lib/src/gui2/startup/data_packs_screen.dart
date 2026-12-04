// Data Packs management screen.
// Shows installed packs, available catalogue packs to download,
// and an option to import a .pcglst file directly.

import 'dart:io';
import 'package:file_selector/file_selector.dart' as fs;
import 'package:flutter/material.dart';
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

  @override
  State<DataPacksScreen> createState() => _DataPacksScreenState();
}

class _DataPacksScreenState extends State<DataPacksScreen> {
  final _mgr = DataManager();
  List<InstalledPack> _installed = [];
  bool _loading = true;
  String? _installDir; // FP-69: where packs are written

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
      _installDir = await DataManager.installedDataDir;
    } catch (_) {
      _installDir = null;
    }
    if (mounted) setState(() => _loading = false);
  }

  bool _isInstalled(String id) => _installed.any((p) => p.metadata.id == id);

  /// FP-69 (auditor, point 6): a catalogue pack's game mode already has data
  /// here (the app's own data, or a pack installed before).
  bool _gameModeHasData(String? mode) {
    if (mode == null) return false;
    final gm = ListKey.getConstant<String>('GAMEMODES');
    return Globals.getCampaignList().any((c) =>
        (c.getListFor(gm)?.cast<String>() ?? const <String>[])
            .any((m) => m.toLowerCase() == mode.toLowerCase()));
  }

  Future<void> _download(CatalogueEntry entry) async {
    setState(() => _downloadStates[entry.metadata.id] = _DownloadState(null, 'Starting…'));
    try {
      await _mgr.downloadAndInstall(
        entry.url,
        onProgress: (p, s) {
          if (mounted) setState(() => _downloadStates[entry.metadata.id] = _DownloadState(p, s));
        },
      );
      await _reload();
    } catch (e) {
      if (mounted) {
        setState(() => _downloadStates.remove(entry.metadata.id));
        _showError('Download failed: $e');
      }
    }
  }

  /// The file to install: the platform's file dialog on desktop, a path
  /// typed in on Android and iOS.
  Future<String?> _pickFile() async {
    final forTest = DataPacksScreen.pickFileForTest;
    if (forTest != null) return forTest();
    if (Platform.isAndroid || Platform.isIOS) return _showPathDialog();
    final f = await fs.openFile(acceptedTypeGroups: const [
      fs.XTypeGroup(label: 'Data sets (.pcglst, .zip, .pcz)', extensions: ['pcglst', 'zip', 'pcz']),
    ]);
    return f?.path;
  }

  Future<void> _importFile() async {
    final path = await _pickFile();
    if (path == null || path.isEmpty) return;
    final f = File(path);
    if (!f.existsSync()) { _showError('File not found: $path'); return; }

    setState(() => _downloadStates['_import'] = _DownloadState(null, 'Reading…'));
    try {
      final meta = await _mgr.installFromFile(path, onProgress: (p, s) {
        if (mounted) setState(() => _downloadStates['_import'] = _DownloadState(p, s));
      });
      _downloadStates.remove('_import');
      await _reload();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Installed ${meta.name}'
                '${meta.description != null && meta.id.startsWith('java-data-set:') ? ' (${meta.description})' : ''}')));
      }
    } catch (e) {
      if (mounted) {
        setState(() => _downloadStates.remove('_import'));
        _showError('Import failed: $e');
      }
    }
  }

  Future<void> _removePack(InstalledPack pack) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Remove Pack'),
        content: Text('Remove "${pack.metadata.name}"?\n\n'
            'Note: extracted files are kept — reinstall to refresh them.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true),
              child: const Text('Remove', style: TextStyle(color: Colors.red))),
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
        title: const Text('Data Packs'),
        actions: [
          IconButton(
            icon: const Icon(Icons.folder_open),
            tooltip: 'Install a data set from a file (.pcglst, .zip, .pcz)',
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
                      ? 'Packs are installed in the documents folder (pcgen).'
                      : 'Packs are installed into $_installDir'),
                  subtitle: Text('Sources are read from there and from the '
                      "app's data folder (${ConfigurationSettings.getPccFilesDir()})."),
                ),
                ListTile(
                  key: const Key('install_from_file'),
                  leading: const Icon(Icons.folder_open),
                  title: const Text('Install from a file...'),
                  subtitle: const Text(
                      "A .pcglst pack, or a Java PCGen data set (.zip or .pcz with install.lst)"),
                  onTap: _importFile,
                ),
                if (_installed.isNotEmpty) ...[
                  _sectionHeader('Installed Packs'),
                  ..._installed.map(_buildInstalledTile),
                ],
                _sectionHeader('Available Packs'),
                ...DataManager.catalogue.map(_buildCatalogueTile),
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
      subtitle: Text('v${m.version}  •  installed ${_fmtDate(pack.installedAt)}'),
      trailing: IconButton(
        icon: const Icon(Icons.delete_outline, color: Colors.red),
        tooltip: 'Remove',
        onPressed: () => _removePack(pack),
      ),
    );
  }

  Widget _buildCatalogueTile(CatalogueEntry entry) {
    final m = entry.metadata;
    final ds = _downloadStates[m.id];
    final installed = _isInstalled(m.id);
    // FP-69: data for its game mode is here already, not from this pack.
    final present = !installed && _gameModeHasData(m.gameMode);

    if (ds != null) return _buildProgressTile(m.name, ds);
    if (present) {
      return ListTile(
        key: Key('pack_present_${m.id}'),
        leading: const Icon(Icons.check_circle, color: Colors.green),
        title: Text(m.name),
        subtitle: Text('Installed: ${m.gameMode} data is already here'),
        trailing: const Text('Installed'),
      );
    }

    return ListTile(
      leading: Icon(
        installed ? Icons.refresh : Icons.download_outlined,
        color: installed ? Colors.orange : Colors.blue,
      ),
      title: Text(m.name),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (m.description != null) Text(m.description!, maxLines: 2),
          Text('${entry.sizeMb}  •  v${m.version}',
              style: const TextStyle(fontSize: 11, color: Colors.grey)),
        ],
      ),
      isThreeLine: m.description != null,
      trailing: TextButton(
        onPressed: () => _download(entry),
        child: Text(installed ? 'Update' : 'Install'),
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
        title: const Text('Import .pcglst File'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'File path',
            hintText: '/path/to/pack.pcglst',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, ctrl.text),
              child: const Text('Import')),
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
