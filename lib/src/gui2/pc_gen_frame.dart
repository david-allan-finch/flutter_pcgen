//
// Copyright 2008 Connor Petty <cpmeister@users.sourceforge.net>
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
// Translation of pcgen.gui2.PCGenFrame

import 'dart:convert' show JsonEncoder;
import 'dart:io';
import 'package:file_selector/file_selector.dart' as fs;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:flutter_pcgen/src/gui2/character_file_groups.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_manager.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_packs_screen.dart';
import 'package:flutter_pcgen/src/gui2/startup/pack_metadata.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/gui2/startup/character_archive_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_pcgen/src/gui2/ui_context.dart';
import 'package:flutter_pcgen/src/gui2/ui_property_context.dart';
import 'package:flutter_pcgen/src/gui2/pc_gen_action_map.dart';
import 'package:flutter_pcgen/src/gui2/pc_gen_menu_bar.dart';
import 'package:flutter_pcgen/src/gui2/pc_gen_status_bar.dart';
import 'package:flutter_pcgen/src/gui2/character_tabs.dart';
import 'package:flutter_pcgen/src/gui2/info_guide_pane.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/facade/core/character_facade.dart';
import 'package:flutter_pcgen/src/facade/core/source_selection_facade.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/data_set_facade.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/facade/util/default_reference_facade.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/sources/source_selection_dialog.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/io/character_saver.dart';
import 'package:flutter_pcgen/src/io/character_text_export.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';

import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/system/character_manager.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/system/campaign_match.dart';
import 'package:flutter_pcgen/src/io/migration/migration_utils.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/version.dart';

/// The main window for PCGen. Also responsible for global UI functions
/// such as message dialogs.
class PCGenFrame extends StatefulWidget {
  final UIContext uiContext;

  const PCGenFrame(this.uiContext, {super.key});

  @override
  State<PCGenFrame> createState() => PCGenFrameState();
}

class PCGenFrameState extends State<PCGenFrame> {
  late final PCGenActionMap actionMap;
  late final GlobalKey<PCGenStatusBarState> _statusBarKey;
  late final GlobalKey<CharacterTabsState> _characterTabsKey;

  final DefaultReferenceFacade<CharacterFacade> _currentCharacterRef =
      DefaultReferenceFacade();
  final DefaultReferenceFacade<DataSetFacade> _currentDataSetRef =
      DefaultReferenceFacade();

  String? _title;

  /// Saves characters as Java PCGen does (FP-7): back to their own file,
  /// through a chooser otherwise, asking before overwriting, keeping a .bak.
  late final CharacterSaver _saver = CharacterSaver(
    ui: _FrameSaveUi(this),
    defaultDirectory: CharacterFileIO.getCharDir,
  );

  @override
  void initState() {
    super.initState();
    _statusBarKey = GlobalKey();
    _characterTabsKey = GlobalKey();
    actionMap = PCGenActionMap(this, widget.uiContext);
    _updateTitle();
    // Reactively update the window title whenever the current character's name changes.
    currentCharacter.addListener(_updateTitle);
    WidgetsBinding.instance.addPostFrameCallback((_) => startPCGenFrame());
  }

  @override
  void dispose() {
    currentCharacter.removeListener(_updateTitle);
    super.dispose();
  }

  void startPCGenFrame() {
    // Perform startup tasks: maybe load campaign, character, or sources
    _doStartup();
  }

  void _doStartup() {
    // Delay so the OS window is fully focused before we show a dialog.
    Future.delayed(const Duration(milliseconds: 300), _showStartList);
  }

  /// The start list. It closes itself when a character is picked; when that
  /// character is not opened (FP-58: Cancel on the missing-sources
  /// question), it is shown again, so the user is not left with an empty
  /// frame.
  void _showStartList() {
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CharacterLauncherDialog(
        onLoadCharacter: (path, header) async {
          final opened = await _loadCharacterWithSources(path, header);
          if (!opened && mounted) _showStartList();
        },
        onNewCharacter: newCharacterFromStart,
      ),
    );
  }

  /// The start list's "New Character..." (FP-64, auditor point 9): with
  /// sources loaded, a new character at once; else the sources dialog, and a
  /// new character on the sources it loads. Before, it only opened the
  /// sources dialog, so New Character had to be pressed again.
  void newCharacterFromStart() {
    if (lastLoadedDataSet != null || loadedDataSet.value != null) {
      createNewCharacter(null);
      return;
    }
    showSourceSelectionDialog(onLoaded: createNewCharacter);
  }

  /// FP-154: Java PCGenFrame.loadCharacterFromFile from the Companions
  /// tab's Load Companion: the file opened by the open flow (its sources
  /// asked for as File > Open does).
  Future<bool> openCharacterFile(String path) async {
    final header = PCGCharacterIO.peekHeader(await File(path).readAsString());
    return _loadCharacterWithSources(path, header);
  }

  /// The open flow, for tests (FP-47): as the open dialog calls it.
  @visibleForTesting
  Future<bool> openCharacterForTest(String path, Map<String, String> header) =>
      _loadCharacterWithSources(path, header);

  /// FP-58: what "Install sources..." does in place of the Install Data
  /// screen, for tests (it needs the platform's documents folder and the
  /// network). The rescan of the campaign folders after it is the real one
  /// (FP-69), so a pack a test installs is found as in the app.
  @visibleForTesting
  static Future<void> Function(BuildContext context)? installSourcesForTest;

  /// FP-58: opens Install Data and waits for it to close, then scans the
  /// campaign folders again (a known campaign is skipped), so a source just
  /// installed is found.
  Future<void> _installSourcesThenRescan() async {
    final forTest = installSourcesForTest;
    if (forTest != null) {
      await forTest(context);
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const DataPacksScreen()),
      );
    }
    await CampaignFileLoader().run();
  }

  /// A failed install or rescan (FP-58 review N1) is shown, and the user is
  /// asked again; it never ends the open flow unanswered.
  Future<void> _showInstallProblem(Object error) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        key: const Key('install_problem_dialog'),
        title: const Text('Install sources'),
        content: Text('The sources could not be installed or found:\n$error'),
        actions: [
          TextButton(onPressed: () => closeOwnRoute(ctx), child: const Text('OK')),
        ],
      ),
    );
  }

  /// Load sources matching the PCG file's CAMPAIGN header then load the
  /// character. False when nothing was opened (FP-58: Cancel, or no answer).
  Future<bool> _loadCharacterWithSources(String path, Map<String, String> header) async {
    if (!mounted) return false;
    final gameModeName  = header['gameMode'] ?? '35e';
    final gameModeKey   = gameModeName.toLowerCase();
    final campaignNames = (header['campaigns'] ?? '').split('|')
        .map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    final pcgVersion = MigrationUtils.convertVersionToNumber(header['pcgenVersion']);

    // Match the character's CAMPAIGN: lines to the installed campaigns as
    // Java does: by KEY (FP-53; a display name only for the port's older
    // saves, and only when unique within the game mode).
    var match = matchFileCampaigns(campaignNames, gameModeName,
        Globals.getCampaignList(), pcgVersion: pcgVersion);

    // FP-58 (David, Q19: "Open if there else give the option to install"):
    // before anything is loaded, a file with missing sources asks: install
    // them (then check again), open anyway (FP-53: with what is installed,
    // the file's own source list kept), or cancel (nothing is opened).
    while (match.missing.isNotEmpty) {
      if (!mounted) return false;
      final fallback = match.found.isEmpty
          ? _bestFallbackCampaign(Globals.getCampaignList(), gameModeName)
          : null;
      final choice = await _askMissingSources(
          header['name'] ?? '', match.missing, match.found, fallback);
      if (!mounted) return false;
      if (choice == MissingSourcesChoice.openAnyway) break;
      if (choice != MissingSourcesChoice.install) return false; // Cancel
      try {
        await _installSourcesThenRescan();
      } catch (e) {
        if (!mounted) return false;
        await _showInstallProblem(e);
      }
      if (!mounted) return false;
      match = matchFileCampaigns(campaignNames, gameModeName,
          Globals.getCampaignList(), pcgVersion: pcgVersion);
    }

    final allCampaigns = Globals.getCampaignList();
    final matched = match.found;

    // The data set this file is opened with: only the cached set whose
    // campaigns are the file's (cachedDataSetForFile), or sources just loaded
    // for this file. Never another character's set of the same game mode
    // (FP-47 review F1).
    DataSet? fileDataSet = cachedDataSetForFile(gameModeName, campaignNames,
        matched.map((c) => c.getKeyName()));
    if (fileDataSet != null) {
      // 1. Correct dataset already loaded — reuse instantly. The shown data
      // set changes only when the character is selected (FP-47).
      fileDataSet = datasetRegistry[gameModeKey];
    } else {
      // 2. Need to load (or reload) sources for this character.
      if (matched.isNotEmpty) {
        fileDataSet = await _loadSourcesWithOverlay(matched, gameModeName);
        // _loadSources stores the result in the registry (FP-47: it does not
        // change what the current character shows).
      } else {
        // Named campaigns not found locally — try the best available fallback
        // for this game mode (e.g. proprietary "Dungeons & Dragons - Core Books"
        // maps to the nearest RSRD equivalent we have).
        final fallback = _bestFallbackCampaign(allCampaigns, gameModeName);
        if (fallback != null) {
          fileDataSet = await _loadSourcesWithOverlay([fallback], gameModeName);
        }
      }
    }

    if (!mounted) return false;
    // The character is built with its own game mode's data set, never with
    // whatever another character shows (FP-47).
    final character = await CharacterFileIO.load(path, dataset: fileDataSet);
    if (character != null) {
      CharacterManager.getCharacters().addElement(character);
      setCharacter(character);
    }
    // A file that could not be read opens nothing (FP-69, delta review N5):
    // the start list then comes back.
    return character != null;
  }

  /// The missing-sources question (FP-58; it replaces FP-53's message after
  /// opening). Asked before the character's sources are loaded.
  Future<MissingSourcesChoice?> _askMissingSources(String name,
      List<String> missing, List<Campaign> found, Campaign? fallback) {
    final who = name.trim().isEmpty ? 'This character' : name.trim();
    final String anyway;
    if (found.isNotEmpty) {
      anyway = 'Open anyway opens it with the sources that are installed: '
          '${found.map((c) => c.getDisplayName()).join(', ')}.';
    } else if (fallback != null) {
      anyway = 'Open anyway opens it with "${fallback.getDisplayName()}" '
          'instead, so some values may be wrong.';
    } else {
      anyway = 'Open anyway opens it without source data, so most values '
          'will be missing or wrong.';
    }
    // FP-69 (auditor, point 8): say which missing sources no pack on offer
    // is known to hold, and that a data set can be installed from a file.
    final notOffered = missingSourcesNotOffered(missing);
    final offer = notOffered.isEmpty
        ? ''
        : 'No pack on offer is known to hold '
            '${notOffered.length == missing.length ? 'these' : notOffered.join(', ')}; '
            'Install Data can also install a data set from a file (.pcglst, '
            "or Java's .zip or .pcz).\n\n";
    return showDialog<MissingSourcesChoice>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        key: const Key('missing_sources_dialog'),
        title: const Text('Sources not found'),
        content: Text(
          '$who uses sources that are not installed here:\n'
          '${missing.map((m) => '  • $m').join('\n')}\n\n'
          'Install sources... opens Install Data, then checks again. $offer'
          '$anyway Its source list is kept and will be saved unchanged.',
        ),
        actions: [
          // FP-57: each closes its own dialog.
          TextButton(
              key: const Key('missing_sources_install'),
              onPressed: () => closeOwnRoute(ctx, MissingSourcesChoice.install),
              child: const Text('Install sources...')),
          TextButton(
              key: const Key('missing_sources_open_anyway'),
              onPressed: () => closeOwnRoute(ctx, MissingSourcesChoice.openAnyway),
              child: const Text('Open anyway')),
          TextButton(
              key: const Key('missing_sources_cancel'),
              onPressed: () => closeOwnRoute(ctx, MissingSourcesChoice.cancel),
              child: const Text('Cancel')),
        ],
      ),
    );
  }

  /// Returns the best available campaign for [gameModeName] when the character's
  /// own campaigns are not found locally (e.g. proprietary "Dungeons & Dragons -
  /// Core Books" → nearest RSRD equivalent).  Prefers TYPE=Complete sets.
  Campaign? _bestFallbackCampaign(List<Campaign> allCampaigns, String gameModeName) {
    final modeLower = gameModeName.toLowerCase();
    final gmKey     = ListKey.getConstant<String>('GAMEMODES');
    final typeKey   = ListKey.getConstant<String>('CAMPAIGN_TYPE');

    final candidates = allCampaigns.where((c) {
      final modes = c.getListFor(gmKey)?.cast<String>() ?? [];
      return modes.any((m) => m.toLowerCase() == modeLower);
    }).toList();

    if (candidates.isEmpty) return null;

    // Prefer a campaign explicitly typed as "Complete" (the full game-mode set).
    final complete = candidates.where((c) {
      final types = c.getListFor(typeKey)?.cast<String>() ?? [];
      return types.any((t) => t.toLowerCase().contains('complete'));
    }).toList();

    return complete.isNotEmpty ? complete.first : candidates.first;
  }

  /// Load sources with a modal progress overlay so the user sees that work
  /// is happening rather than the UI appearing frozen.
  Future<DataSet?> _loadSourcesWithOverlay(
      List<Campaign> campaigns, String gameModeName) async {
    if (!mounted) return null;
    // FP-57: the load's messages (SourceFileLoader's load-error report) used
    // to open a dialog on top of this box, and the box's "pop the top route"
    // then closed that dialog instead, leaving this box, which cannot be
    // dismissed, open for ever. Now the messages wait until the box is
    // closed (as in Java: progress first, then the errors), and the box
    // closes its own route only.
    final navigator = Navigator.of(context, rootNavigator: true);
    final delegate = _DeferredUIDelegate(context);
    final route = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          key: const Key('loading_sources_box'),
          content: Row(children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 16),
            Expanded(child: Text('Loading $gameModeName sources…')),
          ]),
        ),
      ),
    );
    navigator.push(route);
    try {
      return await _loadSources(campaigns, gameModeName, delegate: delegate);
    } finally {
      if (route.isCurrent) {
        navigator.pop();
      } else if (route.isActive) {
        navigator.removeRoute(route); // not expected: nothing opens above it now
      }
      if (mounted) delegate.showPending();
    }
  }


  DefaultReferenceFacade<CharacterFacade> getSelectedCharacterRef() =>
      _currentCharacterRef;

  DefaultReferenceFacade<DataSetFacade> getLoadedDataSetRef() =>
      _currentDataSetRef;

  PCGenActionMap getActionMap() => actionMap;

  void setCharacter(CharacterFacade? character) {
    _currentCharacterRef.set(character);
    // The shown data set is always this character's own (FP-47): every tab
    // then shows and computes with the selected character's game mode. With
    // no character, it is the sources loaded last.
    showCharacter(character);
    _updateTitle();
  }

  void _updateTitle() {
    if (!mounted) return;
    final char = currentCharacter.value;
    String? name;
    try { name = (char as dynamic)?.getName() as String?; } catch (_) {}
    setState(() {
      _title = (char != null && name != null && name.isNotEmpty)
          ? 'PCGen — $name'
          : 'PCGen';
    });
  }

  void createNewCharacter(dynamic dataset) {
    // The sources the user loaded last (FP-47), not the data set the shown
    // character happens to use.
    final ds = dataset ?? lastLoadedDataSet ?? loadedDataSet.value;
    if (ds == null) {
      _showInfo('Load sources before creating a character.');
      return;
    }
    final character = CharacterManager.createNewCharacter(null, ds);
    if (character != null) {
      setCharacter(character);
    }
  }

  void showOpenCharacterChooser() {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (_) => _LoadCharacterDialog(
        onLoad: (path, header) => _loadCharacterWithSources(path, header),
      ),
    );
  }

  bool closeCharacter(CharacterFacade? character) {
    if (character == null) return false;
    if (character.isDirty()) {
      // Ask to save
    }
    CharacterManager.removeCharacter(character);
    return true;
  }

  bool closeAllCharacters() {
    final chars = List.from(CharacterManager.getCharacters());
    for (final c in chars) {
      if (!closeCharacter(c as CharacterFacade)) return false;
    }
    return true;
  }

  /// Save: back to the character's own file, else through the chooser.
  Future<bool> saveCharacter(CharacterFacade character) async {
    if (character is! CharacterFacadeImpl) return false;
    final path = await CharacterFileIO.save(_saver, character);
    _showSaved(path);
    return path != null;
  }

  /// Save As: always through the chooser.
  Future<bool> showSaveCharacterChooser(CharacterFacade? character) async {
    if (character is! CharacterFacadeImpl) return false;
    final path = await CharacterFileIO.saveAs(_saver, character);
    _showSaved(path);
    return path != null;
  }

  void _showSaved(String? path) {
    if (path != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved to $path'),
            duration: const Duration(seconds: 3)),
      );
    }
  }

  /// Show a dialog to save the character as a new file (checkpoint save).
  /// Keeps the same UUID so the browser groups it with existing saves.
  void showSaveNewVersionDialog(CharacterFacade? character) {
    if (character is! CharacterFacadeImpl || !mounted) return;
    final impl = character;

    // Build a suggested filename: Name_Lx or Name_vN
    final charName  = impl.getName().trim().isEmpty ? 'unnamed' : impl.getName().trim();
    final level     = impl.getTotalCharacterLevel();
    final nextVer   = impl.getSaveVersion() + 1;
    final suggested = level > 0 ? '${charName}_L$level' : '${charName}_v$nextVer';

    // Use a post-frame callback so the popup menu has fully closed before the
    // dialog is pushed — calling showDialog inside onSelected can otherwise
    // race with the menu's navigator pop on some platforms.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final controller = TextEditingController(text: suggested);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Save New Version'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Creates a new save file beside this character\'s file.\n'
                'The original file is kept unchanged.',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Filename (without .${CharacterSaver.saveExtension})',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onSubmitted: (_) => Navigator.pop(ctx, true),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save'),
            ),
          ],
        ),
      );
      final name = controller.text.trim();
      controller.dispose();
      if (confirmed != true || name.isEmpty) return;
      if (!mounted) return;
      final path = await CharacterFileIO.saveNewVersion(_saver, impl, name);
      if (!mounted) return;
      if (path != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Saved: ${path.split(r'\').last.split('/').last}'),
          duration: const Duration(seconds: 3),
        ));
      }
    });
  }

  /// Save All: each character as Save does, one after the other.
  Future<bool> saveAllCharacters() async {
    final chars = CharacterManager.getCharacters();
    var ok = true;
    for (int i = 0; i < chars.getSize(); i++) {
      ok &= await saveCharacter(chars.getElementAt(i));
    }
    return ok;
  }

  /// Re-save all character files on disk to update their CAMPAIGN: headers.
  /// Use this once after loading the correct sources to fix pre-build-103 saves.
  void migrateCharacterFiles() {
    if (!mounted) return;
    if (!CharacterFileIO.migrationEnabled) {
      _FrameUIDelegate(context).showErrorMessage(
          'Update Character Files',
          'This action is switched off. It re-saved every character file in '
          'the characters folder, and the character writer does not yet keep '
          'everything a file holds. Open and save characters one at a time '
          'instead.');
      return;
    }
    final dataset = loadedDataSet.value;
    if (dataset == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Load sources first before migrating character files.')));
      return;
    }
    CharacterFileIO.migrateAllCharacters().then((result) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Migration complete: ${result.migrated} updated, '
            '${result.skipped} skipped (wrong game mode), '
            '${result.failed} failed.'),
        duration: const Duration(seconds: 5),
      ));
    });
  }

  void revertCharacter(CharacterFacade? character) {
    if (character == null) return;
    // Reload from file
  }

  void showOpenPartyChooser() {
    _showInfo('Open party file');
  }

  void showSavePartyChooser() {
    _showInfo('Save party as...');
  }

  void showPrintPreviewDialog() {
    _showInfo('Print preview');
  }

  void showExportDialog() {
    final character = currentCharacter.value;
    if (character == null) { _showInfo('No character open.'); return; }
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (_) => _ExportDialog(character: character, frame: this),
    );
  }

  void saveCharacterAsJson(CharacterFacade character) {
    if (character is CharacterFacadeImpl) {
      CharacterFileIO.saveJson(_saver, character).then((path) {
        if (path != null && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Saved JSON to $path'),
              duration: const Duration(seconds: 3),
            ),
          );
        }
      });
    }
  }

  void closePCGen() {
    if (closeAllCharacters()) {
      dispose();
    }
  }

  void showKitSelectionDialog() {
    _showInfo('Kit selection');
  }

  void showPreferencesDialog() => displayPreferencesDialog();

  void displayPreferencesDialog() {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Preferences'),
        content: const SizedBox(
          width: 400,
          height: 200,
          child: Center(child: Text('Preferences dialog — not yet implemented.')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void showDebugDialog() {
    _showInfo('Debug log');
  }

  void showCalculatorDialog() {
    _showInfo('Calculator');
  }

  void showCoreViewDialog() {
    _showInfo('Core View');
  }

  void showSolverViewDialog() {
    _showInfo('Solver View');
  }

  void showDataInstallerDialog() {
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const DataPacksScreen()),
    );
  }

  void showCharacterArchiveDialog() {
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CharacterArchiveScreen(
          onImportComplete: () => setState(() {}),
        ),
      ),
    );
  }

  /// [onLoaded] (FP-64) runs with the data set the dialog loaded, after it
  /// has closed and its messages are shown; not when nothing was loaded.
  void showSourceSelectionDialog({void Function(DataSet dataset)? onLoaded}) {
    if (!mounted) return;
    // FP-57: the dialog shows the load's progress, so its messages wait
    // until it has closed (else they open on top of it).
    final delegate = _DeferredUIDelegate(context);
    DataSet? loaded;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => SourceSelectionDialog(
        uiContext: widget.uiContext,
        onLoad: (campaigns, gameModeName) async {
          final ds = await _loadSources(campaigns, gameModeName, delegate: delegate);
          if (ds != null) loaded = ds;
        },
      ),
    ).then((_) {
      if (!mounted) return;
      delegate.showPending();
      final ds = loaded;
      if (ds != null && onLoaded != null) onLoaded(ds);
    });
  }

  /// Loads [campaigns] for [gameModeName]; returns the data set, or null.
  Future<DataSet?> _loadSources(
      List<Campaign> campaigns, String gameModeName, {UIDelegate? delegate}) async {
    final loader = SourceFileLoader(delegate ?? _FrameUIDelegate(context), campaigns, gameModeName);
    await loader.run();
    final dataset = loader.getDataSetFacade();
    if (dataset != null) {
      // A shown character keeps its own data set (FP-47).
      // By KEY (FP-53): display names are not unique ("Core Rulebook").
      registerLoadedSources(gameModeName, dataset, campaigns.map((c) => c.getKeyName()));
      GenericLoader.flushUnknownTagReport();
    }
    return dataset;
  }

  bool loadSourceSelection(SourceSelectionFacade sources) {
    widget.uiContext.getCurrentSourceSelectionRef().set(sources);
    return true;
  }

  void reloadSources() {
    final sources = widget.uiContext.getCurrentSourceSelectionRef().get();
    if (sources != null) {
      unloadSources();
      loadSourceSelection(sources);
    }
  }

  void unloadSources() {
    widget.uiContext.getCurrentSourceSelectionRef().set(null);
    _currentDataSetRef.set(null);
  }

  void showHelpDocs() {
    _showInfo('Opening documentation...');
  }

  void showOGLDialog() {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (_) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600, maxHeight: 500),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Open Game License v1.0a',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                const Expanded(
                  child: SingleChildScrollView(
                    child: Text(
                      'This application is built using content released under the '
                      'Open Game License v1.0a (OGL). The PCGen data files '
                      'contain SECTION 15 copyright notices in each .pcc file. '
                      '\n\nPCGen and its contributors are not affiliated with Wizards '
                      'of the Coast or Paizo Publishing.',
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void showTipsOfTheDay() {
    if (!mounted) return;
    final tips = [
      'Use the Point Buy tab to set ability scores using the standard 28-point system.',
      'Save your character with Ctrl+S. Files are stored in Documents/PCGen/characters/',
      'The Race tab shows Size, Speed, and CR for each race.',
      'Class skills are highlighted with ★ in the Skills tab.',
      'Use File > Export to copy a formatted character sheet to the clipboard.',
      'Add class levels in the Class tab, then check the Summary for HP.',
    ];
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Tip of the Day'),
        content: Text(tips[(DateTime.now().day % tips.length)]),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void showAboutDialog() {
    if (!mounted) return;
    final ds = loadedDataSet.value;
    final dataLine = ds != null
        ? '${ds.races.length} races • ${ds.classes.length} classes • '
          '${ds.skills.length} skills • ${ds.spells.length} spells'
        : 'No sources loaded';
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('About PCGen Flutter'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Image.asset('assets/images/pcgen_logo.png', height: 64, width: 64),
                const SizedBox(width: 12),
                const Text('PCGen — Character Generator',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ],
            ),
            const SizedBox(height: 4),
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.amber.shade100,
                  border: Border.all(color: Colors.amber.shade600),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(kVersionString,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.amber.shade900,
                    )),
              ),
            ]),
            const SizedBox(height: 8),
            const Text('Flutter/Dart port of the Java PCGen application.\n'
                'Based on PCGen 6.09.08 (Java).'),
            const SizedBox(height: 8),
            Text(dataLine),
            const SizedBox(height: 8),
            const Text('Original PCGen: https://pcgen.org',
                style: TextStyle(color: Colors.blue)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void loadCharacterFromFile(String path) {
    final character = CharacterManager.loadCharacterFromFile(path);
    if (character != null) _currentCharacterRef.set(character);
  }

  void loadPartyFromFile(String path) {
    CharacterManager.loadPartyFromFile(path);
  }

  void _showInfo(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: {
        const SingleActivator(LogicalKeyboardKey.keyS, control: true):
            const _SaveIntent(),
        const SingleActivator(LogicalKeyboardKey.keyN, control: true):
            const _NewIntent(),
        const SingleActivator(LogicalKeyboardKey.keyO, control: true):
            const _OpenIntent(),
      },
      child: Actions(
        actions: {
          _SaveIntent: CallbackAction<_SaveIntent>(
            onInvoke: (_) {
              final pc = getSelectedCharacterRef().get();
              if (pc != null) saveCharacter(pc);
              return null;
            },
          ),
          _NewIntent: CallbackAction<_NewIntent>(
            onInvoke: (_) { createNewCharacter(null); return null; },
          ),
          _OpenIntent: CallbackAction<_OpenIntent>(
            onInvoke: (_) { showOpenCharacterChooser(); return null; },
          ),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            appBar: AppBar(
              title: Row(
                children: [
                  Image.asset('assets/images/pcgen_logo.png', height: 28, width: 28),
                  const SizedBox(width: 8),
                  Text(_title ?? 'PCGen 7 α'),
                  const SizedBox(width: 8),
                  Text(kVersionBadge, style: const TextStyle(fontSize: 10, color: Colors.white54)),
                ],
              ),
              actions: [
                PCGenMenuBar(frame: this, uiContext: widget.uiContext),
              ],
            ),
            body: Column(
              children: [
                Expanded(
                  child: CharacterTabs(
                    key: _characterTabsKey,
                    frame: this,
                  ),
                ),
                PCGenStatusBar(key: _statusBarKey, frame: this),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// UIDelegate implementation backed by the current BuildContext
// ---------------------------------------------------------------------------

/// The save chooser and questions of the running app (FP-7).
class _FrameSaveUi implements SaveUi {
  _FrameSaveUi(this._frame);
  final PCGenFrameState _frame;

  @override
  Future<String?> chooseSaveFile({
    required String initialDirectory,
    required String suggestedName,
    required String extension,
  }) async {
    final loc = await fs.getSaveLocation(
      initialDirectory: initialDirectory,
      suggestedName: suggestedName,
      acceptedTypeGroups: [
        fs.XTypeGroup(label: '.$extension files', extensions: [extension]),
      ],
    );
    return loc?.path;
  }

  @override
  Future<bool> confirmOverwrite(String path) async {
    if (!_frame.mounted) return false;
    final yes = await showDialog<bool>(
      context: _frame.context,
      builder: (ctx) => AlertDialog(
        title: const Text('Replace file?'),
        content: Text('${p.basename(path)} already exists in\n'
            '${p.dirname(path)}.\n\nReplace it? The old file is kept as '
            '${p.basename(path)}.bak.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('No')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Replace')),
        ],
      ),
    );
    return yes == true;
  }

  @override
  void showError(String message) {
    if (_frame.mounted) {
      _FrameUIDelegate(_frame.context).showErrorMessage('Save', message);
    }
  }

  @override
  void showInfo(String message) {
    if (_frame.mounted) {
      ScaffoldMessenger.maybeOf(_frame.context)?.showSnackBar(SnackBar(
          content: Text(message), duration: const Duration(seconds: 6)));
    }
  }
}

class _FrameUIDelegate implements UIDelegate {
  final BuildContext _context;
  _FrameUIDelegate(this._context);

  @override
  bool showWarningConfirm(String title, String message) => true;

  @override
  void showWarningMessage(String title, String message) {
    if (!_context.mounted) return;
    ScaffoldMessenger.of(_context).showSnackBar(
      SnackBar(content: Text('$title: $message')),
    );
  }

  @override
  void showErrorMessage(String title, String message) {
    if (!_context.mounted) return;
    showDialog(
      context: _context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            // FP-57: close this dialog, not whatever is on top of the frame.
            onPressed: () => closeOwnRoute(dialogContext),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  void showInfoMessage(String title, String message) => showWarningMessage(title, message);

  @override
  void showLevelUpInfo(dynamic character, int oldLevel) {}

  @override
  bool showGeneralChooser(dynamic chooserFacade) => false;

  @override
  CustomEquipResult showCustomEquipDialog(dynamic character, dynamic equipBuilder) =>
      CustomEquipResult.cancelled;

  @override
  bool showCustomSpellDialog(dynamic spellBuilderFacade) => false;
}

/// The missing sources no pack in Install Data's catalogue lists in its
/// contents (FP-69). A catalogue pack names what it holds by campaign key.
List<String> missingSourcesNotOffered(List<String> missing,
    [List<CatalogueEntry> catalogue = DataManager.catalogue]) {
  bool offered(String m) => catalogue.any((e) =>
      e.metadata.contents.any((c) => c.toLowerCase() == m.toLowerCase()));
  return [for (final m in missing) if (!offered(m)) m];
}

/// FP-58: the answers to "Sources not found", asked before opening.
enum MissingSourcesChoice { install, openAnyway, cancel }

/// FP-57: closes the route [context] is in, and only that one. Navigator.pop
/// closes the top route, whichever context it is given, so a dialog's OK
/// would close another dialog opened over it. [result] is what the route
/// returns when it is the top one (FP-58).
void closeOwnRoute(BuildContext context, [Object? result]) {
  final route = ModalRoute.of(context);
  if (route == null) return;
  final navigator = Navigator.of(context);
  if (route.isCurrent) {
    navigator.pop(result);
  } else if (route.isActive) {
    navigator.removeRoute(route);
  }
}

/// FP-57: holds the messages shown while the loading box is up, and shows
/// them once it has closed ([showPending]), so no dialog opens on top of it.
class _DeferredUIDelegate extends _FrameUIDelegate {
  _DeferredUIDelegate(super.context);
  final _pending = <void Function()>[];

  @override
  void showErrorMessage(String title, String message) =>
      _pending.add(() => super.showErrorMessage(title, message));

  @override
  void showWarningMessage(String title, String message) =>
      _pending.add(() => super.showWarningMessage(title, message));

  void showPending() {
    final shown = List.of(_pending);
    _pending.clear();
    for (final show in shown) {
      show();
    }
  }
}

// ---------------------------------------------------------------------------
// Export dialog — shows plaintext character sheet, copy to clipboard
// ---------------------------------------------------------------------------

class _ExportDialog extends StatefulWidget {
  final dynamic character;
  final dynamic frame; // PCGenFrameState
  const _ExportDialog({required this.character, required this.frame});

  @override
  State<_ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends State<_ExportDialog> {
  // 0 = plain text, 1 = PCG, 2 = JSON
  int _tab = 0;

  String get _textContent => widget.character is CharacterFacadeImpl
      ? CharacterTextExport.export(widget.character as CharacterFacadeImpl)
      : 'Cannot export: unsupported character type.';

  String get _pcgContent => widget.character is CharacterFacadeImpl
      ? PCGCharacterIO.write(widget.character as CharacterFacadeImpl)
      : '';

  String get _jsonContent {
    if (widget.character is! CharacterFacadeImpl) return '';
    try {
      return const JsonEncoder.withIndent('  ').convert(
          CharacterFileIO.sanitiseForJson(
              (widget.character as CharacterFacadeImpl).toJson()));
    } catch (e) {
      return 'JSON error: $e';
    }
  }

  String get _currentContent =>
      _tab == 0 ? _textContent : _tab == 1 ? _pcgContent : _jsonContent;

  String get _currentLabel =>
      _tab == 0 ? 'Text' : _tab == 1 ? 'PCG' : 'JSON';

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700, maxHeight: 640),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Export Character',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              // Format tabs
              Row(
                children: [
                  _fmtBtn('Plain Text', 0),
                  const SizedBox(width: 8),
                  _fmtBtn('PCG (Java PCGen)', 1),
                  const SizedBox(width: 8),
                  _fmtBtn('JSON', 2),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(8),
                    child: SelectableText(
                      _currentContent,
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  // Save to file
                  if (widget.character is CharacterFacadeImpl) ...[
                    OutlinedButton.icon(
                      icon: const Icon(Icons.save, size: 16),
                      label: Text('Save as $_currentLabel'),
                      onPressed: () {
                        Navigator.pop(context);
                        if (_tab == 1) {
                          widget.frame.saveCharacter(widget.character);
                        } else if (_tab == 2) {
                          widget.frame.saveCharacterAsJson(widget.character);
                        } else {
                          // Plain text — just copy
                          Clipboard.setData(ClipboardData(text: _currentContent));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Copied to clipboard')),
                          );
                        }
                      },
                    ),
                    const SizedBox(width: 8),
                  ],
                  OutlinedButton.icon(
                    icon: const Icon(Icons.copy, size: 16),
                    label: const Text('Copy to Clipboard'),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: _currentContent));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Copied to clipboard'),
                          duration: Duration(seconds: 2),
                        ),
                      );
                    },
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fmtBtn(String label, int idx) {
    final selected = _tab == idx;
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        backgroundColor: selected ? Theme.of(context).colorScheme.primaryContainer : null,
        side: selected
            ? BorderSide(color: Theme.of(context).colorScheme.primary, width: 2)
            : null,
      ),
      onPressed: () => setState(() => _tab = idx),
      child: Text(label, style: const TextStyle(fontSize: 12)),
    );
  }
}

// ---------------------------------------------------------------------------
// Load Character dialog — lists saved .pcg, .pcgft and .json files
// ---------------------------------------------------------------------------

class _LoadCharacterDialog extends StatefulWidget {
  final Future<void> Function(String path, Map<String, String> header) onLoad;
  const _LoadCharacterDialog({required this.onLoad});

  @override
  State<_LoadCharacterDialog> createState() => _LoadCharacterDialogState();
}

class _LoadCharacterDialogState extends State<_LoadCharacterDialog> {
  List<File> _allFiles = [];
  // Cache of file path → {name, gameMode, race, primaryClass, totalLevel}
  final Map<String, Map<String, String>> _headerCache = {};
  // Groups expanded by character name
  final Set<String> _expanded = {};
  bool _loading = false;
  bool _scanning = true;
  String _dir = '';
  final TextEditingController _dirController = TextEditingController();
  final TextEditingController _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadFromDir(null);
  }

  @override
  void dispose() {
    _dirController.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadFromDir(String? override) async {
    setState(() { _scanning = true; _allFiles = []; _headerCache.clear(); });
    try {
      final dirPath = override ?? await CharacterFileIO.getCharDir();
      final dir = Directory(dirPath);
      if (await dir.exists()) {
        final files = dir
            .listSync()
            .whereType<File>()
            .where((f) => CharacterSaver.isCharacterFile(f.path) || f.path.endsWith('.json'))
            .toList()
          ..sort((a, b) {
            final an = p.basenameWithoutExtension(a.path).toLowerCase();
            final bn = p.basenameWithoutExtension(b.path).toLowerCase();
            return an.compareTo(bn);
          });
        setState(() {
          _dir = dirPath;
          _dirController.text = dirPath;
          _allFiles = files;
        });
        // Peek headers asynchronously so the list appears immediately
        for (final file in files) {
          try {
            final content = await file.readAsString();
            final header = PCGCharacterIO.peekHeader(content);
            if (mounted) {
              setState(() => _headerCache[file.path] = header);
            }
          } catch (_) {}
        }
      } else {
        setState(() {
          _dir = dirPath;
          _dirController.text = dirPath;
        });
      }
    } catch (_) {}
    if (mounted) setState(() => _scanning = false);
  }

  // Group files by character UUID (FLUTTERPCG_UUID) when available, otherwise
  // by character name. Within each group, sort newest-first by:
  //   1. FLUTTERPCG_SAVEVERSION (highest = most recent) when present
  //   2. FLUTTERPCG_SAVED timestamp when present
  //   3. File system modification time as final fallback
  // FP-30 R1: one grouping for both lists (character_file_groups.dart);
  // a Java .pcg and the port's .pcgft are separate, labelled rows.
  Map<String, List<File>> get _groups =>
      groupCharacterFiles(_allFiles, _headerCache, query: _search.text);

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 560),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Title
              Text('Open Character',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 10),

              // Folder row
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _dirController,
                      style: const TextStyle(fontSize: 12),
                      decoration: const InputDecoration(
                        labelText: 'Folder',
                        border: OutlineInputBorder(),
                        isDense: true,
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                      ),
                      onSubmitted: (v) => _loadFromDir(v.trim()),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: 'Reload folder',
                    icon: const Icon(Icons.refresh),
                    onPressed: () => _loadFromDir(_dirController.text.trim()),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Search
              TextField(
                controller: _search,
                autofocus: true,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search, size: 18),
                  hintText: 'Search characters…',
                  border: OutlineInputBorder(),
                  isDense: true,
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 6),

              // Count label
              Builder(builder: (context) {
                final g = _groups;
                final total = g.values.fold(0, (s, v) => s + v.length);
                return Text(
                  _scanning
                      ? 'Scanning…'
                      : '${g.length} character${g.length == 1 ? '' : 's'}'
                        '${total != g.length ? ' · $total files' : ''}',
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                );
              }),
              const SizedBox(height: 4),

              // Character tree
              Expanded(
                child: _scanning
                    ? const Center(child: CircularProgressIndicator())
                    : _groups.isEmpty
                        ? Center(
                            child: Text(
                              _allFiles.isEmpty
                                  ? 'No characters found in this folder.'
                                  : 'No matches for "${_search.text}".',
                              style: const TextStyle(color: Colors.grey),
                              textAlign: TextAlign.center,
                            ),
                          )
                        : ListView(
                            children: _groups.entries.map((entry) =>
                                _buildGroup(entry.key, entry.value)).toList(),
                          ),
              ),

              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Tree helpers ────────────────────────────────────────────────────────

  Widget _buildGroup(String charName, List<File> files) {
    if (files.length == 1) {
      return _buildFileTile(files.first, charName: charName);
    }
    // Primary: most recently modified (already sorted newest-first by _groups getter)
    final primary      = files.first;
    final header       = _headerCache[primary.path];
    final race         = header?['race'] ?? '';
    final primaryClass = header?['primaryClass'] ?? '';
    final totalLevel   = header?['totalLevel'] ?? '';
    final gameMode     = header?['gameMode'] ?? '';
    // Check the registry — any loaded game mode shows green, not just the active one.
    final modeMatch  = gameMode.isNotEmpty &&
        datasetRegistry.containsKey(gameMode.toLowerCase());
    final noSources  = gameMode.isNotEmpty && datasetRegistry.isEmpty;
    final mismatched = gameMode.isNotEmpty && !modeMatch && !noSources;
    final summaryParts = <String>[
      if (race.isNotEmpty) race,
      if ((header?['classList'] ?? '').isNotEmpty) header!['classList']! // FP-154 N4: Java's CLASSLIST
      else if (primaryClass.isNotEmpty && totalLevel.isNotEmpty) '$primaryClass $totalLevel'
      else if (primaryClass.isNotEmpty) primaryClass,
    ];
    final summary = summaryParts.join(' · ');
    final isOpen  = _expanded.contains(charName);
    final modLabel = _fmtDate(primary.lastModifiedSync());

    // Tapping the group header opens the newest file directly.
    // The expand button (chevron) is a separate hit target.
    Future<void> openNewest() => _openFile(primary, header ?? {});

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 2),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: BorderSide(color: mismatched || noSources
            ? Colors.orange.shade300 : Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Group header row
          InkWell(
            borderRadius: BorderRadius.vertical(
                top: const Radius.circular(6),
                bottom: isOpen ? Radius.zero : const Radius.circular(6)),
            onTap: _loading ? null : openNewest,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
              child: Row(
                children: [
                  Icon(Icons.people,
                      size: 20,
                      color: mismatched || noSources
                          ? Colors.orange.shade400
                          : Theme.of(context).colorScheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(charName,
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        if (summary.isNotEmpty)
                          Text(summary,
                              style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic)),
                        Row(children: [
                          if (gameMode.isNotEmpty) ...[
                            Icon(
                              mismatched || noSources
                                  ? Icons.warning_amber_rounded
                                  : modeMatch ? Icons.check_circle : Icons.circle_outlined,
                              size: 10,
                              color: mismatched || noSources ? Colors.orange.shade600
                                  : modeMatch ? Colors.green.shade600 : Colors.grey.shade500,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              mismatched ? '$gameMode  ⚠ not loaded' : gameMode,
                              style: TextStyle(
                                fontSize: 10,
                                color: mismatched || noSources ? Colors.orange.shade700
                                    : modeMatch ? Colors.green.shade700 : Colors.grey.shade600,
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Text(modLabel,
                              style: TextStyle(fontSize: 10, color: Colors.grey.shade500)),
                        ]),
                      ],
                    ),
                  ),
                  // Expand/collapse button — separate from the load tap target
                  IconButton(
                    tooltip: isOpen ? 'Hide saves' : '${files.length} saves — show all',
                    icon: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('${files.length}',
                          style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
                      Icon(isOpen ? Icons.expand_less : Icons.expand_more,
                          size: 18, color: Colors.grey.shade600),
                    ]),
                    onPressed: () => setState(() {
                      if (isOpen) _expanded.remove(charName);
                      else _expanded.add(charName);
                    }),
                  ),
                ],
              ),
            ),
          ),
          // Save list — shown when expanded
          if (isOpen) ...[
            Divider(height: 1, color: Colors.grey.shade200),
            Column(
              children: files.map((f) => _buildFileTile(f, indented: true)).toList(),
            ),
          ],
        ],
      ),
    );
  }

  /// Open a file — sources are auto-loaded by _loadCharacterWithSources if
  /// the required campaigns are discoverable. No blocking dialog needed here.
  Future<void> _openFile(File file, Map<String, String> header) async {
    // FP-57: close first, as the start list's _select does. Closing after the
    // load popped whatever the load had opened on top (its error dialog, or
    // "Sources not found") and left this dialog open. The open flow shows its
    // own "Loading ... sources" box while it loads.
    setState(() => _loading = true);
    final onLoad = widget.onLoad;
    Navigator.pop(context);
    await onLoad(file.path, header);
  }

  Widget _buildFileTile(File file, {String? charName, bool indented = false}) {
    final header       = _headerCache[file.path];
    final name         = charName ?? (header?['name']?.isNotEmpty == true
        ? header!['name']! : p.basenameWithoutExtension(file.path));
    final fileName     = p.basename(file.path);
    final gameMode     = header?['gameMode'] ?? '';
    final race         = header?['race'] ?? '';
    final primaryClass = header?['primaryClass'] ?? '';
    final totalLevel   = header?['totalLevel'] ?? '';
    final ext          = p.extension(file.path);
    final modified     = file.lastModifiedSync();

    // Check the registry — any loaded game mode shows green, not just the active one.
    final modeMatch  = gameMode.isNotEmpty &&
        datasetRegistry.containsKey(gameMode.toLowerCase());
    final noSources  = gameMode.isNotEmpty && datasetRegistry.isEmpty;
    final mismatched = gameMode.isNotEmpty && !modeMatch && !noSources;

    final summaryParts = <String>[
      if (!indented && race.isNotEmpty) race,
      if ((header?['classList'] ?? '').isNotEmpty) header!['classList']! // FP-154 N4: Java's CLASSLIST
      else if (primaryClass.isNotEmpty && totalLevel.isNotEmpty) '$primaryClass $totalLevel'
      else if (primaryClass.isNotEmpty) primaryClass,
    ];
    final summary     = summaryParts.join(' · ');
    final saveVersion = header?['saveVersion'] ?? '';
    final savedAt     = header?['savedAt'] ?? '';
    // Prefer embedded save timestamp over filesystem mtime
    final modLabel = savedAt.isNotEmpty
        ? _fmtDate(DateTime.tryParse(savedAt)?.toLocal() ?? modified)
        : _fmtDate(modified);
    final versionLabel = saveVersion.isNotEmpty ? 'v$saveVersion' : '';

    final tile = ListTile(
      dense: true,
      contentPadding: EdgeInsets.only(
          left: indented ? 36 : 12, right: 12, top: 2, bottom: 2),
      leading: Icon(
        ext == '.json' ? Icons.data_object : Icons.description,
        size: indented ? 18 : 22,
        color: mismatched ? Colors.orange.shade400
            : indented ? Colors.grey.shade500 : null,
      ),
      title: Text(indented ? fileName : name,
          style: TextStyle(
              fontSize: indented ? 12 : 13,
              fontWeight: indented ? FontWeight.normal : FontWeight.w600)),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (summary.isNotEmpty)
            Text(summary,
                style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic)),
          Row(children: [
            if (gameMode.isNotEmpty) ...[
              Icon(
                mismatched || noSources ? Icons.warning_amber_rounded
                    : modeMatch ? Icons.check_circle : Icons.circle_outlined,
                size: 10,
                color: mismatched || noSources ? Colors.orange.shade600
                    : modeMatch ? Colors.green.shade600 : Colors.grey.shade500,
              ),
              const SizedBox(width: 3),
              Text(
                mismatched ? '$gameMode  ⚠ not loaded' : gameMode,
                style: TextStyle(
                  fontSize: 10,
                  color: mismatched || noSources ? Colors.orange.shade700
                      : modeMatch ? Colors.green.shade700 : Colors.grey.shade600,
                ),
              ),
              const SizedBox(width: 8),
            ],
            Text(modLabel,
                style: TextStyle(fontSize: 10, color: Colors.grey.shade500)),
            if (versionLabel.isNotEmpty) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(versionLabel,
                    style: TextStyle(fontSize: 9, color: Colors.grey.shade700)),
              ),
            ],
          ]),
        ],
      ),
      trailing: _loading
          ? const SizedBox(width: 16, height: 16,
              child: CircularProgressIndicator(strokeWidth: 2))
          : null,
      onTap: _loading ? null : () => _openFile(file, header ?? {}),
    );

    if (indented) return tile;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 2),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: BorderSide(color: Colors.grey.shade300),
      ),
      child: tile,
    );
  }

  String _fmtDate(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inDays == 0) return 'Today ${dt.hour.toString().padLeft(2,'0')}:${dt.minute.toString().padLeft(2,'0')}';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7)  return '${diff.inDays} days ago';
    return '${dt.year}-${dt.month.toString().padLeft(2,'0')}-${dt.day.toString().padLeft(2,'0')}';
  }
}

// ---------------------------------------------------------------------------
// Keyboard shortcut intents
// ---------------------------------------------------------------------------

class _SaveIntent extends Intent { const _SaveIntent(); }
class _NewIntent  extends Intent { const _NewIntent(); }
class _OpenIntent extends Intent { const _OpenIntent(); }

// ---------------------------------------------------------------------------
// Character Launcher — startup dialog replacing source selection
// ---------------------------------------------------------------------------

class _CharacterLauncherDialog extends StatefulWidget {
  /// Called when user selects a character to load.
  final Future<void> Function(String path, Map<String, String> header) onLoadCharacter;
  /// Called when user wants to create a new character (shows source selection).
  final VoidCallback onNewCharacter;

  const _CharacterLauncherDialog({
    required this.onLoadCharacter,
    required this.onNewCharacter,
  });

  @override
  State<_CharacterLauncherDialog> createState() => _CharacterLauncherDialogState();
}

class _CharacterLauncherDialogState extends State<_CharacterLauncherDialog> {
  List<File> _files = [];
  final Map<String, Map<String, String>> _headers = {};
  bool _scanning = true;
  bool _loading  = false;
  String _loadingMsg = '';
  final _search = TextEditingController();
  final Set<String> _expanded = {};

  @override
  void initState() {
    super.initState();
    _scan();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    setState(() { _scanning = true; _files = []; _headers.clear(); });
    try {
      final dir = Directory(await CharacterFileIO.getCharDir());
      if (await dir.exists()) {
        final files = dir.listSync().whereType<File>()
            .where((f) => CharacterSaver.isCharacterFile(f.path) || f.path.endsWith('.json'))
            .toList()
          ..sort((a, b) => p.basenameWithoutExtension(a.path)
              .toLowerCase()
              .compareTo(p.basenameWithoutExtension(b.path).toLowerCase()));
        if (mounted) setState(() => _files = files);
        for (final file in files) {
          try {
            final h = PCGCharacterIO.peekHeader(await file.readAsString());
            if (mounted) setState(() => _headers[file.path] = h);
          } catch (_) {}
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _scanning = false);
  }

  // FP-30 R1: one grouping for both lists (character_file_groups.dart);
  // a Java .pcg and the port's .pcgft are separate, labelled rows.
  Map<String, List<File>> get _groups =>
      groupCharacterFiles(_files, _headers, query: _search.text);

  Future<void> _select(File file) async {
    final header = _headers[file.path] ?? {};
    final name = header['name'] ?? p.basenameWithoutExtension(file.path);
    final campaigns = header['campaigns'] ?? '';
    final gameMode  = header['gameMode']  ?? '';
    setState(() {
      _loading = true;
      _loadingMsg = 'Loading sources for $name…';
    });
    Navigator.of(context).pop();
    await widget.onLoadCharacter(file.path, header);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 680),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Container(
              color: theme.colorScheme.primaryContainer,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Row(
                children: [
                  const Icon(Icons.menu_book, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('PCGen', style: theme.textTheme.headlineSmall),
                        Text('Open a character or create a new one',
                            style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // New Character button
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: OutlinedButton.icon(
                icon: const Icon(Icons.add, size: 18),
                label: const Text('New Character…'),
                style: OutlinedButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                onPressed: () {
                  Navigator.of(context).pop();
                  widget.onNewCharacter();
                },
              ),
            ),

            const Divider(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text('Recent Characters',
                  style: theme.textTheme.labelLarge?.copyWith(color: Colors.grey)),
            ),
            const SizedBox(height: 6),

            // Search
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _search,
                decoration: const InputDecoration(
                  isDense: true,
                  hintText: 'Filter…',
                  prefixIcon: Icon(Icons.search, size: 18),
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(vertical: 8),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(height: 8),

            // Character list
            Expanded(
              child: Builder(builder: (context) {
                if (_scanning) return const Center(child: CircularProgressIndicator());
                final g = _groups;
                if (g.isEmpty) {
                  return Center(
                    child: Text(
                      _files.isEmpty ? 'No saved characters found.' : 'No matches.',
                      style: const TextStyle(color: Colors.grey),
                    ),
                  );
                }
                return ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  children: g.entries.map((e) => _buildGroup(e.key, e.value)).toList(),
                );
              }),
            ),

            // Footer
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Skip'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGroup(String charName, List<File> files) {
    if (files.length == 1) {
      return _buildFileTile(files.first, charName: charName);
    }
    final primary      = files.first;
    final header       = _headers[primary.path];
    final race         = header?['race'] ?? '';
    final primaryClass = header?['primaryClass'] ?? '';
    final totalLevel   = header?['totalLevel'] ?? '';
    final gameMode     = header?['gameMode'] ?? '';
    final modeMatch    = gameMode.isNotEmpty &&
        datasetRegistry.containsKey(gameMode.toLowerCase());
    final noSources    = gameMode.isNotEmpty && datasetRegistry.isEmpty;
    final mismatched   = gameMode.isNotEmpty && !modeMatch && !noSources;
    final summaryParts = <String>[
      if (race.isNotEmpty) race,
      if ((header?['classList'] ?? '').isNotEmpty) header!['classList']! // FP-154 N4: Java's CLASSLIST
      else if (primaryClass.isNotEmpty && totalLevel.isNotEmpty) '$primaryClass $totalLevel'
      else if (primaryClass.isNotEmpty) primaryClass,
    ];
    final summary  = summaryParts.join(' · ');
    final isOpen   = _expanded.contains(charName);
    final modLabel = _fmtDate(primary.lastModifiedSync());

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 2),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: BorderSide(color: mismatched || noSources
            ? Colors.orange.shade300 : Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.vertical(
                top: const Radius.circular(6),
                bottom: isOpen ? Radius.zero : const Radius.circular(6)),
            onTap: _loading ? null : () => _select(primary),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
              child: Row(
                children: [
                  Icon(Icons.people,
                      size: 20,
                      color: mismatched || noSources
                          ? Colors.orange.shade400
                          : Theme.of(context).colorScheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(charName,
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        if (summary.isNotEmpty)
                          Text(summary,
                              style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic)),
                        Row(children: [
                          if (gameMode.isNotEmpty) ...[
                            Icon(
                              mismatched || noSources
                                  ? Icons.warning_amber_rounded
                                  : modeMatch ? Icons.check_circle : Icons.circle_outlined,
                              size: 10,
                              color: mismatched || noSources ? Colors.orange.shade600
                                  : modeMatch ? Colors.green.shade600 : Colors.grey.shade500,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              mismatched ? '$gameMode  ⚠ not loaded' : gameMode,
                              style: TextStyle(
                                fontSize: 10,
                                color: mismatched || noSources ? Colors.orange.shade700
                                    : modeMatch ? Colors.green.shade700 : Colors.grey.shade600,
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Text(modLabel,
                              style: TextStyle(fontSize: 10, color: Colors.grey.shade500)),
                        ]),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: isOpen ? 'Hide saves' : '${files.length} saves — show all',
                    icon: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('${files.length}',
                          style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
                      Icon(isOpen ? Icons.expand_less : Icons.expand_more,
                          size: 18, color: Colors.grey.shade600),
                    ]),
                    onPressed: () => setState(() {
                      if (isOpen) _expanded.remove(charName);
                      else _expanded.add(charName);
                    }),
                  ),
                ],
              ),
            ),
          ),
          if (isOpen) ...[
            Divider(height: 1, color: Colors.grey.shade200),
            Column(
              children: files.map((f) => _buildFileTile(f, indented: true)).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFileTile(File file, {String? charName, bool indented = false}) {
    final header       = _headers[file.path];
    final name         = charName ?? (header?['name']?.isNotEmpty == true
        ? header!['name']! : p.basenameWithoutExtension(file.path));
    final fileName     = p.basename(file.path);
    final gameMode     = header?['gameMode'] ?? '';
    final race         = header?['race'] ?? '';
    final primaryClass = header?['primaryClass'] ?? '';
    final totalLevel   = header?['totalLevel'] ?? '';
    final ext          = p.extension(file.path);
    final modified     = file.lastModifiedSync();
    final modeMatch    = gameMode.isNotEmpty &&
        datasetRegistry.containsKey(gameMode.toLowerCase());
    final noSources    = gameMode.isNotEmpty && datasetRegistry.isEmpty;
    final mismatched   = gameMode.isNotEmpty && !modeMatch && !noSources;

    final summaryParts = <String>[
      if (!indented && race.isNotEmpty) race,
      if ((header?['classList'] ?? '').isNotEmpty) header!['classList']! // FP-154 N4: Java's CLASSLIST
      else if (primaryClass.isNotEmpty && totalLevel.isNotEmpty) '$primaryClass $totalLevel'
      else if (primaryClass.isNotEmpty) primaryClass,
    ];
    final summary      = summaryParts.join(' · ');
    final saveVersion  = header?['saveVersion'] ?? '';
    final savedAt      = header?['savedAt'] ?? '';
    final modLabel = savedAt.isNotEmpty
        ? _fmtDate(DateTime.tryParse(savedAt)?.toLocal() ?? modified)
        : _fmtDate(modified);
    final versionLabel = saveVersion.isNotEmpty ? 'v$saveVersion' : '';

    final tile = ListTile(
      dense: true,
      contentPadding: EdgeInsets.only(
          left: indented ? 36 : 12, right: 12, top: 2, bottom: 2),
      leading: Icon(
        ext == '.json' ? Icons.data_object : Icons.description,
        size: indented ? 18 : 22,
        color: mismatched ? Colors.orange.shade400
            : indented ? Colors.grey.shade500 : null,
      ),
      title: Text(indented ? fileName : name,
          style: TextStyle(
              fontSize: indented ? 12 : 13,
              fontWeight: indented ? FontWeight.normal : FontWeight.w600)),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (summary.isNotEmpty)
            Text(summary,
                style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic)),
          Row(children: [
            if (gameMode.isNotEmpty) ...[
              Icon(
                mismatched || noSources ? Icons.warning_amber_rounded
                    : modeMatch ? Icons.check_circle : Icons.circle_outlined,
                size: 10,
                color: mismatched || noSources ? Colors.orange.shade600
                    : modeMatch ? Colors.green.shade600 : Colors.grey.shade500,
              ),
              const SizedBox(width: 3),
              Text(
                mismatched ? '$gameMode  ⚠ not loaded' : gameMode,
                style: TextStyle(
                  fontSize: 10,
                  color: mismatched || noSources ? Colors.orange.shade700
                      : modeMatch ? Colors.green.shade700 : Colors.grey.shade600,
                ),
              ),
              const SizedBox(width: 8),
            ],
            Text(modLabel,
                style: TextStyle(fontSize: 10, color: Colors.grey.shade500)),
            if (versionLabel.isNotEmpty) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(versionLabel,
                    style: TextStyle(fontSize: 9, color: Colors.grey.shade700)),
              ),
            ],
          ]),
        ],
      ),
      trailing: _loading
          ? const SizedBox(width: 16, height: 16,
              child: CircularProgressIndicator(strokeWidth: 2))
          : null,
      onTap: _loading || header == null ? null : () => _select(file),
    );

    if (indented) return tile;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 2),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: BorderSide(color: Colors.grey.shade300),
      ),
      child: tile,
    );
  }

  String _fmtDate(DateTime dt) {
    final now  = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inDays == 0) return 'Today ${dt.hour.toString().padLeft(2,'0')}:${dt.minute.toString().padLeft(2,'0')}';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7)  return '${diff.inDays} days ago';
    return '${dt.year}-${dt.month.toString().padLeft(2,'0')}-${dt.day.toString().padLeft(2,'0')}';
  }
}
