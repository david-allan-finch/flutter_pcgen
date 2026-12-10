// CompanionInfoTab.java Copyright 2012 Connor Petty <cpmeister@users.sourceforge.net>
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
// Translation of pcgen.gui2.tabs.CompanionInfoTab

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/gui2/ui_text.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/csheet/ftl_widget_renderer.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/pc_gen_frame.dart';
import 'package:flutter_pcgen/src/io/freemarker/ftl_engine.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/system/character_manager.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:path/path.dart' as p;

/// Java's in_companionLoadCompanionMessage, without its HTML.
String get companionLoadMessage => plainText(tr('in_companionLoadCompanionMessage'));

/// Tab panel for managing character companions (animal companion, familiar, etc.).
class CompanionInfoTab extends StatefulWidget {
  const CompanionInfoTab({super.key});

  @override
  State<CompanionInfoTab> createState() => CompanionInfoTabState();
}

class CompanionInfoTabState extends State<CompanionInfoTab> {
  dynamic _character;

  /// FP-154 (app check N1): the selected companion's row (Java
  /// LoadButtonAndSheetHandler.selectedRow), -1 for none.
  int _selected = -1;
  Object? _selectedFor; // the character [_selected] belongs to

  /// Load Companion's open, for a tab tested without the frame.
  @visibleForTesting
  static Future<void> Function(String path)? openFileForTest;

  void setCharacter(dynamic character) => setState(() => _character = character);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: currentCharacter,
      builder: (context, character, _) {
        final companions = _getCompanions(character);
        if (!identical(_selectedFor, character) || _selected >= companions.length) _selected = -1;
        final list = Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Text(tr('fp_comp_companions'),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ],
              ),
            ),
            // FP-134: each list the character can have companions in, in
            // Java's order, as Java's "Type (count/max)" row; a "Create New"
            // on each row with room (app check F2: none on a full row). The
            // rules are the facade's.
            if (character is CharacterFacadeImpl)
              for (final type in character.getCompanionTypes())
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  child: Row(
                    children: [
                      Text(character.companionTypeLabel(type)),
                      const Spacer(),
                      if (character.canAddCompanion(type))
                        TextButton.icon(
                          key: ValueKey('companion-create-$type'),
                          icon: const Icon(Icons.add, size: 16),
                          label: Text(tr('in_companionCreateNew')),
                          onPressed: () => _showAddCompanionDialog(context, character, type),
                        ),
                    ],
                  ),
                ),
            const Divider(height: 1),
            Expanded(
              child: companions.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.pets, size: 48, color: Colors.grey),
                          const SizedBox(height: 8),
                          Text(
                            character == null
                                ? tr('fp_comp_noCharacterSelected')
                                : tr('fp_comp_noCompanions'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                color: Colors.grey, fontStyle: FontStyle.italic),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      itemCount: companions.length,
                      itemBuilder: (context, i) {
                        final comp = companions[i];
                        final name = comp['name'] as String? ?? tr('fp_comp_companion');
                        final type = comp['type'] as String? ?? tr('fp_comp_companion');
                        return Card(
                          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          child: ListTile(
                            key: ValueKey('companion-row-$i'),
                            leading: const Icon(Icons.pets),
                            title: Text(name),
                            subtitle: Text(type),
                            selected: i == _selected,
                            onTap: () => setState(() {
                              _selected = i;
                              _selectedFor = character;
                            }),
                            trailing: IconButton(
                              key: ValueKey('companion-remove-$i'),
                              tooltip: tr('in_remove'),
                              icon: const Icon(Icons.delete_outline, color: Colors.red),
                              onPressed: character == null
                                  ? null
                                  : () => _confirmRemove(context, character, i, name),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
        final comp = _selected >= 0 ? companions[_selected] : null;
        final open = comp == null ? null : openCompanion(comp);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 3, child: list),
            const VerticalDivider(width: 1),
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(8),
                    // Java configureButton: enabled with a companion
                    // selected; "Switch To" when it is open, else "Load
                    // Companion".
                    child: ElevatedButton(
                      key: const ValueKey('companion-load'),
                      onPressed: comp == null ? null : () => _loadOrSwitch(context, comp),
                      child: Text(open != null ? tr('in_companionSwitchTo') : tr('in_companionLoadComp')),
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: comp == null
                        ? const SizedBox.shrink()
                        : open != null
                            ? _CompanionPreview(key: ValueKey(open), character: open)
                            : Padding(
                                padding: const EdgeInsets.all(12),
                                child: Text(companionLoadMessage, key: const ValueKey('companion-message')),
                              ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// FP-154: Java isCompanionOpen + CharacterManager.getCharacterMatching:
  /// the open character whose file is the companion's, else null.
  static CharacterFacadeImpl? openCompanion(Map<String, dynamic> comp) {
    final path = comp['path'] as String?;
    if (path == null || path.isEmpty) return null;
    final want = _norm(path);
    for (final c in CharacterManager.getCharacters().getContents()) {
      if (c is! CharacterFacadeImpl) continue;
      final f = c.getFilePath();
      if (f != null && f.isNotEmpty && _norm(f) == want) return c;
    }
    return null;
  }

  static String _norm(String path) {
    final a = p.normalize(File(path).absolute.path);
    return Platform.isWindows ? a.toLowerCase() : a;
  }

  /// FP-154: Java showCompanion(true): an open companion's tab is shown
  /// (frame.setCharacter); else its file is opened (loadCharacterFromFile).
  Future<void> _loadOrSwitch(BuildContext context, Map<String, dynamic> comp) async {
    final frame = context.findAncestorStateOfType<PCGenFrameState>();
    final open = openCompanion(comp);
    if (open != null) {
      if (frame != null) {
        frame.setCharacter(open);
      } else {
        currentCharacter.value = open;
      }
      return;
    }
    final path = comp['path'] as String?;
    final messenger = ScaffoldMessenger.maybeOf(context);
    void notFound() => messenger?.showSnackBar(SnackBar(
        content: Text(tr('fp_comp_fileNotFound', [comp['name'] ?? tr('fp_comp_theCompanion')]))));
    if (path == null || path.isEmpty) {
      notFound();
      return;
    }
    // Review N2: the file can be gone since it was read (Java shows an
    // error when the load fails).
    try {
      if (frame != null) {
        await frame.openCharacterFile(path);
      } else {
        await openFileForTest?.call(path);
      }
    } on FileSystemException {
      notFound();
    }
    if (mounted) setState(() {});
  }

  /// FP-154: Java ButtonCellEditor REMOVE: "Confirm Removal", "Are you sure
  /// you want to remove {0} as a companion?", Yes / No.
  Future<void> _confirmRemove(BuildContext context, dynamic character, int index, String name) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('in_companionConfirmRemoval')),
        content: Text(tr('in_companionConfirmRemovalMsg', [name])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('in_yes'))),
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('in_no'))),
        ],
      ),
    );
    if (yes == true) {
      _removeCompanion(character, index);
      // Review N1: the selection stays on the same companion when a row
      // above it goes.
      if (_selected == index) {
        _selected = -1;
      } else if (_selected > index) {
        _selected--;
      }
    }
  }

  List<Map<String, dynamic>> _getCompanions(dynamic character) {
    if (character == null) return [];
    try {
      final data = (character as dynamic).toJson() as Map<String, dynamic>;
      final list = data['companions'];
      if (list is List) return list.cast<Map<String, dynamic>>();
    } catch (_) {}
    return [];
  }

  void _removeCompanion(dynamic character, int index) {
    try {
      final data = (character as dynamic).toJson() as Map<String, dynamic>;
      final list = data['companions'] as List?;
      if (list != null && index < list.length) {
        list.removeAt(index);
        currentCharacter.notifyListeners();
        setState(() {});
      }
    } catch (_) {}
  }

  /// FP-134: a new companion of the row's [type] (before: a fixed list of
  /// types to pick from).
  void _showAddCompanionDialog(BuildContext context, dynamic character, String type) {
    final nameController = TextEditingController();

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(tr('fp_comp_new0', [type])),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: tr('fp_comp_companionNameEGRex'),
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(buttonText('in_cancel')),
            ),
            ElevatedButton(
              onPressed: () {
                if (nameController.text.isNotEmpty) {
                  _addCompanion(character, nameController.text, type);
                  Navigator.pop(ctx);
                }
              },
              child: Text(tr('in_add')),
            ),
          ],
        ),
      ),
    );
  }

  void _addCompanion(dynamic character, String name, String type) {
    try {
      final data = (character as dynamic).toJson() as Map<String, dynamic>;
      final list = (data['companions'] ??= <Map<String, dynamic>>[]) as List;
      list.add({'name': name, 'type': type});
      currentCharacter.notifyListeners();
      setState(() {});
    } catch (_) {}
  }
}

/// FP-154: the selected open companion's details (Java renders
/// preview/companions/compact_companion.htm, an old-style token sheet the
/// port cannot run). The port renders the game mode's preview sheet
/// (PREVIEWSHEET, as the Character Sheet tab) for the companion.
class _CompanionPreview extends StatelessWidget {
  final CharacterFacadeImpl character;
  const _CompanionPreview({super.key, required this.character});

  @override
  Widget build(BuildContext context) {
    final ds = dataSetFor(character);
    final gm = ds == null ? null : SystemCollections.getGameModeNamed(ds.gameModeStr);
    final sheet = gm?.getPreviewSheet() ?? '';
    final path = p.join(ConfigurationSettings.getPreviewDir(), gm?.getPreviewDir() ?? '', sheet);
    Widget body;
    if (sheet.isEmpty || !File(path).existsSync()) {
      body = Text(character.getName(), style: const TextStyle(fontWeight: FontWeight.bold));
    } else {
      try {
        final ctx = PcgenTokenContext(character, ds);
        ctx.vars['gamemodename'] = character.getGameMode();
        final sink = FtlWidgetSink(pc: character);
        FtlEngine().renderFileToSink(path, ctx, sink);
        body = sink.build();
      } catch (e) {
        body = Text(character.getName(), style: const TextStyle(fontWeight: FontWeight.bold));
      }
    }
    return SingleChildScrollView(
      key: const ValueKey('companion-details'),
      padding: const EdgeInsets.all(8),
      child: body,
    );
  }
}
