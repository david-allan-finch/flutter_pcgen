// Copyright 2008 (C) James Dempsey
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
// Translation of pcgen.gui2.prefs.LanguagePanel

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/settings_handler.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/system/language_bundle.dart';

/// FP-175a: Java LanguagePanel.LanguageChoice: the stored short name and the
/// label's bundle key, in Java's order. Java stores French as "fre" and
/// German as "ger" (read as fr and de: [LanguageBundle.fileCodeFor], JB-23).
/// Java offers no Japanese choice, though a Japanese file exists.
enum LanguageChoice {
  system('system', 'in_Prefs_langSystem'),
  english('en', 'in_Prefs_langEnglish'),
  french('fre', 'in_Prefs_langFrench'),
  german('ger', 'in_Prefs_langGerman'),
  italian('it', 'in_Prefs_langItalian'),
  spanish('es', 'in_Prefs_langSpanish'),
  portuguese('pt', 'in_Prefs_langPortuguese');

  const LanguageChoice(this.shortName, this.labelKey);

  final String shortName;
  final String labelKey;

  String get longName => LanguageBundle.getString(labelKey);
}

/// The Language panel's state, kept by the preferences dialog so that its
/// OK and Apply can store it (Java setOptionsBasedOnControls).
class LanguagePrefs {
  /// Java: ConfigurationSettings.getLanguage() when the panel is made.
  final String originalLanguage;

  /// The choice selected; null when none matches the stored language.
  LanguageChoice? selected;

  /// FP-186: the current game mode (Java SettingsHandler.getGame), whose
  /// unit set the panel chooses.
  final GameMode game;

  /// Java originalUnitSet: the name of the mode's selected unit set when the
  /// panel is made, '' when none is selected.
  final String originalUnitSet;

  /// The unit set chosen in the dropdown; null when none is.
  String? unitSet;

  LanguagePrefs()
      : originalLanguage = ConfigurationSettings.getLanguage() ?? '',
        game = SettingsHandler.getGameAsProperty(),
        originalUnitSet = SettingsHandler.getGameAsProperty().getSelectedUnitSet()?.name ?? '' {
    // Java applyOptionValuesToControls: an empty language selects "system".
    final orig = originalLanguage.isEmpty ? 'system' : originalLanguage;
    selected = LanguageChoice.values.where((c) => c.shortName == orig).firstOrNull;
    unitSet = originalUnitSet.isEmpty ? null : originalUnitSet;
  }

  /// The dropdown's items: the names of the mode's unit sets (Java: the
  /// mode's constructed UnitSets, by display name).
  List<String> get unitSetNames => game.getAllUnitSets().keys.toList();

  /// The dropdown's label (Java in_Prefs_unitSetType, "Unit set for {0}").
  /// Java reads it with getString, so it shows "{0}"; the port fills in the
  /// game mode's name (JB-26).
  String get unitSetLabel => LanguageBundle.getFormattedString('in_Prefs_unitSetType', [game.getDisplayName()]);

  /// Stores the selected choice (language = its short name, country = the
  /// same in upper case, as Java) and says whether a restart is needed (the
  /// language changed).
  ///
  /// FP-186: the chosen unit set is selected on the game mode at once (Java
  /// setOptionsBasedOnControls: selectUnitSet), and a change asks for a
  /// restart (Java setNeedsRestart).
  bool apply() {
    var restart = false;
    final s = selected;
    if (s != null) {
      ConfigurationSettings.setLanguage(s.shortName);
      ConfigurationSettings.setCountry(s.shortName.toUpperCase());
      restart = s.shortName != originalLanguage;
    }
    final u = unitSet;
    if (u != null) {
      game.selectUnitSet(u);
      if (u != originalUnitSet) restart = true;
    }
    return restart;
  }
}

class LanguagePanel extends StatefulWidget {
  const LanguagePanel(this.prefs, {super.key});

  final LanguagePrefs prefs;

  /// Java getTitle.
  static String get title => LanguageBundle.getString('in_Prefs_language');

  @override
  State<LanguagePanel> createState() => _LanguagePanelState();
}

class _LanguagePanelState extends State<LanguagePanel> {
  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        RadioGroup<LanguageChoice>(
          groupValue: widget.prefs.selected,
          onChanged: (v) => setState(() => widget.prefs.selected = v),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final c in LanguageChoice.values)
                RadioListTile<LanguageChoice>(
                  key: ValueKey('lang_${c.shortName}'),
                  value: c,
                  title: Text(c.longName),
                  dense: true,
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(widget.prefs.unitSetLabel),
        DropdownButton<String>(
          key: const ValueKey('unitSet'),
          value: widget.prefs.unitSet,
          items: [
            for (final n in widget.prefs.unitSetNames) DropdownMenuItem(value: n, child: Text(n)),
          ],
          onChanged: (v) => setState(() => widget.prefs.unitSet = v),
        ),
        const SizedBox(height: 8),
        Text(LanguageBundle.getString('in_Prefs_restartInfo')),
      ],
    );
  }
}
