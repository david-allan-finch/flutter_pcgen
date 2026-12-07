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
// Translation of pcgen.gui2.PCGenActionMap

import 'package:flutter_pcgen/src/gui2/tools/common_menu_text.dart';
import 'package:flutter_pcgen/src/gui2/ui_context.dart';

typedef ActionCallback = void Function();

/// Holds all actions for PCGen's main menu, toolbar, and popup menus.
/// Actions can be enabled/disabled to update all referencing buttons.
class PCGenAction {
  final String command;

  /// The LanguageBundle name of the action's texts (Java's `prop`).
  final String prop;

  /// The action's name (Java Action.NAME, CommonMenuText.getName).
  String get label => CommonMenuText.getName(prop);

  /// The action's tooltip (Java Action.SHORT_DESCRIPTION), or null.
  String? get tooltip => CommonMenuText.getShortDesc(prop);

  String? accelerator;
  String? iconKey;
  bool _enabled = true;
  ActionCallback? _handler;

  PCGenAction({
    required this.command,
    required this.prop,
    this.accelerator,
    this.iconKey,
    ActionCallback? handler,
  }) : _handler = handler;

  bool get isEnabled => _enabled;
  set isEnabled(bool v) => _enabled = v;

  void perform() {
    if (_enabled) _handler?.call();
  }

  void setHandler(ActionCallback handler) {
    _handler = handler;
  }
}

class PCGenActionMap {
  // File menu commands
  static const String fileCommand = 'file';
  static const String newCommand = 'file.new';
  static const String openCommand = 'file.open';
  static const String openRecentCommand = 'file.openrecent';
  static const String closeCommand = 'file.close';
  static const String closeAllCommand = 'file.closeall';
  static const String saveCommand = 'file.save';
  static const String saveAsCommand = 'file.saveas';
  static const String saveNewVersionCommand = 'file.savenewversion';
  static const String saveAllCommand = 'file.saveall';
  static const String revertCommand = 'file.reverttosaved';
  static const String partyCommand = 'file.party';
  static const String openPartyCommand = 'file.party.open';
  static const String openRecentPartyCommand = 'file.party.openrecent';
  static const String closePartyCommand = 'file.party.close';
  static const String savePartyCommand = 'file.party.save';
  static const String saveAsPartyCommand = 'file.party.saveas';
  static const String printCommand = 'file.print';
  static const String exportCommand = 'file.export';
  static const String exitCommand = 'file.exit';
  // Edit menu commands
  static const String editCommand = 'edit';
  static const String addKitCommand = 'edit.addkit';
  static const String tempBonusCommand = 'edit.tempbonus';
  static const String equipmentSetCommand = 'edit.equipmentset';
  // Source menu commands
  static const String sourcesCommand = 'sources';
  static const String sourcesLoadCommand = 'sources.load';
  static const String sourcesLoadSelectCommand = 'sources.select';
  static const String sourcesReloadCommand = 'sources.reload';
  static const String sourcesUnloadCommand = 'sources.unload';
  static const String installDataCommand = 'sources.installData';
  // Tools menu commands
  static const String toolsCommand = 'tools';
  static const String preferencesCommand = 'tools.preferences';
  static const String characterArchiveCommand = 'tools.characterArchive';
  static const String logCommand = 'tools.log';
  static const String loggingLevelCommand = 'tools.loggingLevel';
  static const String calculatorCommand = 'tools.calculator';
  static const String coreviewCommand = 'tools.coreview';
  static const String solverviewCommand = 'tools.solverview';
  // Help menu commands
  static const String helpCommand = 'help';
  static const String helpDocsCommand = 'help.docs';
  static const String helpOglCommand = 'help.ogl';
  static const String helpTipOfTheDayCommand = 'help.tod';
  static const String helpAboutCommand = 'help.about';

  static const String mnuTools = 'mnuTools';
  static const String mnuToolsPreferences = 'mnuToolsPreferences';
  static const String mnuEdit = 'mnuEdit';
  static const String mnuFile = 'mnuFile';

  final Map<String, PCGenAction> _actions = {};
  final dynamic frame; // PCGenFrame — avoid circular import
  final UIContext uiContext;

  PCGenActionMap(this.frame, this.uiContext) {
    _initActions();
  }

  void _initActions() {
    _put(fileCommand, 'mnuFile');
    _put(newCommand, 'mnuFileNew', accelerator: 'Ctrl+N', iconKey: 'New16',
        handler: () => frame.createNewCharacter(null));
    _put(openCommand, 'mnuFileOpen', accelerator: 'Ctrl+O', iconKey: 'Open16',
        handler: () => frame.showOpenCharacterChooser());
    _put(openRecentCommand, 'mnuOpenRecent');
    _put(closeCommand, 'mnuFileClose', accelerator: 'Ctrl+W', iconKey: 'Close16',
        handler: () => frame.closeCharacter(frame.getSelectedCharacterRef().get()));
    _put(closeAllCommand, 'mnuFileCloseAll', iconKey: 'CloseAll16',
        handler: () => frame.closeAllCharacters());
    _put(saveCommand, 'mnuFileSave', accelerator: 'Ctrl+S', iconKey: 'Save16',
        handler: () {
          final pc = frame.getSelectedCharacterRef().get();
          if (pc != null) frame.saveCharacter(pc);
        });
    _put(saveAsCommand, 'mnuFileSaveAs', accelerator: 'Shift+Ctrl+S', iconKey: 'SaveAs16',
        handler: () => frame.showSaveCharacterChooser(frame.getSelectedCharacterRef().get()));
    _put(saveNewVersionCommand, 'fp_mnuFileSaveNewVersion', accelerator: 'Ctrl+Shift+N',
        handler: () => frame.showSaveNewVersionDialog(frame.getSelectedCharacterRef().get()));
    _put(saveAllCommand, 'mnuFileSaveAll', iconKey: 'SaveAll16',
        handler: () => frame.saveAllCharacters());
    _put(revertCommand, 'mnuFileRevertToSaved', accelerator: 'Ctrl+R',
        handler: () => frame.revertCharacter(frame.getSelectedCharacterRef().get()));
    _put(partyCommand, 'mnuFileParty');
    _put(openPartyCommand, 'mnuFilePartyOpen', iconKey: 'Open16',
        handler: () => frame.showOpenPartyChooser());
    _put(openRecentPartyCommand, 'mnuOpenRecent');
    _put(closePartyCommand, 'mnuFilePartyClose', iconKey: 'Close16',
        handler: () => frame.closeAllCharacters());
    _put(savePartyCommand, 'mnuFilePartySave', iconKey: 'Save16',
        handler: () async {
          if (await frame.saveAllCharacters()) frame.showSavePartyChooser();
        });
    _put(saveAsPartyCommand, 'mnuFilePartySaveAs', iconKey: 'SaveAs16',
        handler: () => frame.showSavePartyChooser());
    _put(printCommand, 'mnuFilePrint', accelerator: 'Ctrl+P', iconKey: 'Print16',
        handler: () => frame.showPrintPreviewDialog());
    _put(exportCommand, 'mnuFileExport', accelerator: 'Shift+Ctrl+P', iconKey: 'Export16',
        handler: () => frame.showExportDialog());
    _put(exitCommand, 'mnuFileExit', accelerator: 'Ctrl+Q',
        handler: () => frame.closePCGen());
    _put(editCommand, 'mnuEdit');
    _put(addKitCommand, 'mnuEditAddKit',
        handler: () => frame.showKitSelectionDialog());
    _put(equipmentSetCommand, 'mnuEditEquipmentSet');
    _put(tempBonusCommand, 'mnuEditTempBonus');
    _put(preferencesCommand, 'mnuToolsPreferences', iconKey: 'Preferences16',
        handler: () => frame.displayPreferencesDialog());
    _put(logCommand, 'mnuToolsLog', accelerator: 'F10',
        handler: () => frame.showDebugDialog());
    _put(loggingLevelCommand, 'mnuLoggingLevel');
    _put(calculatorCommand, 'mnuToolsCalculator', accelerator: 'F11',
        handler: () => frame.showCalculatorDialog());
    _put(coreviewCommand, 'mnuToolsCoreView', accelerator: 'Shift+F11',
        handler: () => frame.showCoreViewDialog());
    _put(solverviewCommand, 'mnuToolsSolverView', accelerator: 'Ctrl+F11',
        handler: () => frame.showSolverViewDialog());
    _put(installDataCommand, 'mnuSourcesInstallData',
        handler: () => frame.showDataInstallerDialog());
    _put(characterArchiveCommand, 'fp_mnuToolsCharacterArchive',
        handler: () => frame.showCharacterArchiveDialog());
    _put(sourcesLoadSelectCommand, 'mnuSourcesLoadSelect', accelerator: 'Ctrl+L',
        handler: () => frame.showSourceSelectionDialog());
    _put(sourcesReloadCommand, 'mnuSourcesReload', accelerator: 'Shift+Ctrl+R',
        handler: () => frame.reloadSources());
    _put(sourcesUnloadCommand, 'mnuSourcesUnload', accelerator: 'Ctrl+U',
        handler: () => frame.unloadSources());
    _put('migrateCharactersCommand', 'fp_mnuToolsUpdateCharacterFiles',
        handler: () => frame.migrateCharacterFiles());
    _put(helpCommand, 'mnuHelp');
    _put(helpDocsCommand, 'mnuHelpDocumentation', accelerator: 'F1', iconKey: 'Help16',
        handler: () => frame.showHelpDocs());
    _put(helpOglCommand, 'mnuHelpOGL',
        handler: () => frame.showOGLDialog());
    _put(helpTipOfTheDayCommand, 'mnuHelpTipOfTheDay', iconKey: 'TipOfTheDay16',
        handler: () => frame.showTipsOfTheDay());
    _put(helpAboutCommand, 'mnuHelpAbout', iconKey: 'About16',
        handler: () => frame.showAboutDialog());
  }

  /// As Java's PCGenAction: [prop] names the action's texts in the
  /// LanguageBundle (CommonMenuText.name).
  void _put(String key, String prop,
      {String? accelerator, String? iconKey, ActionCallback? handler}) {
    _actions[key] = PCGenAction(
      command: key,
      prop: prop,
      accelerator: accelerator,
      iconKey: iconKey,
      handler: handler,
    );
  }

  PCGenAction? get(String key) => _actions[key];

  void setEnabled(String key, bool enabled) {
    _actions[key]?.isEnabled = enabled;
  }
}
