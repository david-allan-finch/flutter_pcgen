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
// Translation of pcgen.gui2.PCGenMenuBar

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/gui2/ui_context.dart';
import 'package:flutter_pcgen/src/gui2/pc_gen_action_map.dart';
import 'package:flutter_pcgen/src/gui2/tools/common_menu_text.dart';

/// The menu bar displayed in PCGen's main window.
class PCGenMenuBar extends StatefulWidget {
  final dynamic frame; // PCGenFrame
  final UIContext uiContext;

  const PCGenMenuBar({super.key, required this.frame, required this.uiContext});

  @override
  State<PCGenMenuBar> createState() => _PCGenMenuBarState();
}

class _PCGenMenuBarState extends State<PCGenMenuBar> {
  late final PCGenActionMap _actionMap;

  @override
  void initState() {
    super.initState();
    _actionMap = widget.frame.actionMap as PCGenActionMap;
  }

  void _performAction(String command) {
    _actionMap.get(command)?.perform();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // As Java's PCGenMenuBar: each menu's text from the bundle.
        _buildMenu(context, 'mnuFile', _buildFileItems(context)),
        _buildMenu(context, 'mnuEdit', _buildEditItems(context)),
        _buildMenu(context, 'mnuSources', _buildSourcesItems(context)),
        _buildMenu(context, 'mnuTools', _buildToolsItems(context)),
        _buildMenu(context, 'mnuHelp', _buildHelpItems(context)),
      ],
    );
  }

  Widget _buildMenu(BuildContext context, String prop, List<PopupMenuEntry<String>> items) {
    return PopupMenuButton<String>(
      key: Key('menu_$prop'),
      tooltip: CommonMenuText.getShortDesc(prop),
      onSelected: _performAction,
      itemBuilder: (_) => items,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Text(CommonMenuText.getName(prop)),
      ),
    );
  }

  List<PopupMenuEntry<String>> _buildFileItems(BuildContext context) => [
        _item(PCGenActionMap.newCommand),
        _item(PCGenActionMap.openCommand),
        const PopupMenuDivider(),
        _item(PCGenActionMap.closeCommand),
        _item(PCGenActionMap.closeAllCommand),
        const PopupMenuDivider(),
        _item(PCGenActionMap.saveCommand),
        _item(PCGenActionMap.saveAsCommand),
        _item(PCGenActionMap.saveNewVersionCommand),
        _item(PCGenActionMap.saveAllCommand),
        _item(PCGenActionMap.revertCommand),
        const PopupMenuDivider(),
        _item(PCGenActionMap.printCommand),
        _item(PCGenActionMap.exportCommand),
        const PopupMenuDivider(),
        _item(PCGenActionMap.exitCommand),
      ];

  List<PopupMenuEntry<String>> _buildEditItems(BuildContext context) => [
        _item(PCGenActionMap.addKitCommand),
        const PopupMenuDivider(),
        _item(PCGenActionMap.tempBonusCommand),
      ];

  List<PopupMenuEntry<String>> _buildSourcesItems(BuildContext context) => [
        _item(PCGenActionMap.sourcesLoadSelectCommand),
        const PopupMenuDivider(),
        _item(PCGenActionMap.sourcesReloadCommand),
        _item(PCGenActionMap.sourcesUnloadCommand),
        const PopupMenuDivider(),
        _item(PCGenActionMap.installDataCommand),
      ];

  List<PopupMenuEntry<String>> _buildToolsItems(BuildContext context) => [
        _item(PCGenActionMap.preferencesCommand),
        const PopupMenuDivider(),
        _item(PCGenActionMap.characterArchiveCommand),
        const PopupMenuDivider(),
        _item(PCGenActionMap.logCommand),
        _item(PCGenActionMap.calculatorCommand),
        _item(PCGenActionMap.coreviewCommand),
        _item(PCGenActionMap.solverviewCommand),
      ];

  List<PopupMenuEntry<String>> _buildHelpItems(BuildContext context) => [
        _item(PCGenActionMap.helpDocsCommand),
        const PopupMenuDivider(),
        _item(PCGenActionMap.helpOglCommand),
        _item(PCGenActionMap.helpTipOfTheDayCommand),
        const PopupMenuDivider(),
        _item(PCGenActionMap.helpAboutCommand),
      ];

  /// An item showing the action's name, and its tooltip, from the bundle.
  PopupMenuItem<String> _item(String command) {
    final action = _actionMap.get(command)!;
    final tip = action.tooltip;
    final label = Text(action.label);
    return PopupMenuItem<String>(
      key: Key('menuitem_$command'),
      value: command,
      enabled: action.isEnabled,
      child: tip == null ? label : Tooltip(message: tip, child: label),
    );
  }
}
