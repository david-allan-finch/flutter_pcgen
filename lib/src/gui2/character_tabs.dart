// Copyright 2009 Connor Petty <cpmeister@users.sourceforge.net>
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
// Translation of pcgen.gui2.CharacterTabs

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/character_facade.dart';
import 'package:flutter_pcgen/src/facade/util/list_facade.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/tools/common_menu_text.dart';
import 'package:flutter_pcgen/src/gui2/ui_text.dart';
import 'package:flutter_pcgen/src/system/character_manager.dart';
import 'package:flutter_pcgen/src/gui2/tabs/info_tabbed_pane.dart';

/// The hint on the empty window: Select Sources is in the Sources menu,
/// both named as the menu names them.
String noSourcesHint() => tr('fp_noSourcesHint',
    [CommonMenuText.getName('mnuSources'), CommonMenuText.getName('mnuSourcesLoadSelect')]);

/// Tabbed pane for PCGen characters. Manages the set of open characters
/// and notifies the frame and InfoTabbedPane when selection changes.
class CharacterTabs extends StatefulWidget {
  final dynamic frame; // PCGenFrame

  const CharacterTabs({super.key, required this.frame});

  @override
  State<CharacterTabs> createState() => CharacterTabsState();
}

class CharacterTabsState extends State<CharacterTabs>
    with TickerProviderStateMixin {
  final List<CharacterFacade> _characters = [];
  late TabController _tabController;
  final GlobalKey<InfoTabbedPaneState> _infoPaneKey = GlobalKey();
  // Stored so we can pass the identical object to removeListListener.
  late final void Function(ListChangeEvent<CharacterFacade>) _charListListener;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 0, vsync: this);
    _charListListener = (_) => _onCharactersChanged();
    CharacterManager.getCharacters().addListListener(_charListListener);
    widget.frame.getSelectedCharacterRef().addListener(_onSelectedCharacterChanged);
  }

  @override
  void dispose() {
    CharacterManager.getCharacters().removeListListener(_charListListener);
    widget.frame.getSelectedCharacterRef().removeListener(_onSelectedCharacterChanged);
    _tabController.dispose();
    super.dispose();
  }

  void _onCharactersChanged([dynamic _]) {
    final list = CharacterManager.getCharacters();
    setState(() {
      _characters.clear();
      for (int i = 0; i < list.getSize(); i++) {
        _characters.add(list.getElementAt(i));
      }
      _rebuildTabController();
    });
    // FP-47: when the selected character was closed, select the one now on
    // the tab (or none), so the shown data set is that character's own and
    // not the closed one's.
    final selected = widget.frame.getSelectedCharacterRef().get();
    if (selected != null && !_characters.contains(selected)) _onTabChanged();
  }

  void _onSelectedCharacterChanged() {
    final selected = widget.frame.getSelectedCharacterRef().get();
    if (selected == null) return; // none selected (the last one was closed)
    final idx = _characters.indexOf(selected);
    if (idx >= 0 && _tabController.index != idx) {
      // FP-211 R3: set, not animated, as Java's setSelectedIndex. An
      // animateTo started where its ticker never completes (a test's
      // runAsync) left indexIsChanging true for good, and every later tab
      // tap was ignored by _onTabChanged.
      _tabController.index = idx;
    }
  }

  void addCharacter(CharacterFacade character) {
    setState(() {
      _characters.add(character);
      _rebuildTabController();
    });
  }

  void removeCharacter(CharacterFacade character) {
    setState(() {
      _characters.remove(character);
      _infoPaneKey.currentState?.characterRemoved(character);
      _rebuildTabController();
    });
  }

  void _rebuildTabController() {
    final oldIndex = _tabController.index;
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    final newLength = _characters.length;
    final newIndex = newLength == 0 ? 0 : oldIndex.clamp(0, newLength - 1);
    _tabController = TabController(
      length: newLength,
      vsync: this,
      initialIndex: newIndex,
    );
    _tabController.addListener(_onTabChanged);
  }

  void _onTabChanged() {
    if (_tabController.indexIsChanging) return;
    final idx = _tabController.index;
    final character = idx >= 0 && idx < _characters.length ? _characters[idx] : null;
    widget.frame.setCharacter(character);
    if (character != null) {
      _infoPaneKey.currentState?.setCharacter(character);
    } else {
      _infoPaneKey.currentState?.clearStateMap();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_characters.isEmpty) {
      return Column(
        children: [
          Expanded(child: _buildGuidePane()),
        ],
      );
    }
    return Column(
      children: [
        TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: _characters.map((c) => _CharacterTabLabel(
            character: c,
            onClose: () => widget.frame.closeCharacter(c),
          )).toList(),
        ),
        Expanded(
          child: InfoTabbedPane(key: _infoPaneKey),
        ),
      ],
    );
  }

  Widget _buildGuidePane() {
    return ValueListenableBuilder<DataSet?>(
      valueListenable: loadedDataSet,
      builder: (context, dataset, _) {
        if (dataset == null) {
          return Center(
            child: Text(noSourcesHint()),
          );
        }
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tr('fp_dataSetLoaded', [dataset.gameModeStr, dataset.races.length, dataset.classes.length,
                  dataset.skills.length, dataset.spells.length]),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                icon: const Icon(Icons.person_add),
                label: Text(tr('fp_newCharacter')),
                onPressed: () {
                  final character =
                      CharacterManager.createNewCharacter(null, dataset);
                  if (character != null) {
                    widget.frame.setCharacter(character);
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Tab label widget with title and close button.
class _CharacterTabLabel extends StatefulWidget {
  final CharacterFacade character;
  final VoidCallback onClose;

  const _CharacterTabLabel({required this.character, required this.onClose});

  @override
  State<_CharacterTabLabel> createState() => _CharacterTabLabelState();
}

class _CharacterTabLabelState extends State<_CharacterTabLabel> {
  late String _displayName;

  @override
  void initState() {
    super.initState();
    _updateName();
    widget.character.getTabNameRef().addListener(_updateName);
    widget.character.getNameRef().addListener(_updateName);
  }

  @override
  void dispose() {
    widget.character.getTabNameRef().removeListener(_updateName);
    widget.character.getNameRef().removeListener(_updateName);
    super.dispose();
  }

  void _updateName() {
    final tabName = widget.character.getTabNameRef().get();
    final name = widget.character.getNameRef().get();
    setState(() {
      _displayName = (tabName != null && tabName.isNotEmpty) ? tabName : (name ?? '(unnamed)');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(_displayName),
        const SizedBox(width: 4),
        InkWell(
          onTap: widget.onClose,
          borderRadius: BorderRadius.circular(8),
          child: const Icon(Icons.close, size: 14),
        ),
      ],
    );
  }
}
