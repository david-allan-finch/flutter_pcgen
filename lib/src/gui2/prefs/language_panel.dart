//
// Copyright 2008 (C) James Dempsey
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
// Translation of pcgen.gui2.prefs.LanguagePanel

import 'package:flutter/material.dart';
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

  LanguagePrefs() : originalLanguage = ConfigurationSettings.getLanguage() ?? '' {
    // Java applyOptionValuesToControls: an empty language selects "system".
    final orig = originalLanguage.isEmpty ? 'system' : originalLanguage;
    selected = LanguageChoice.values.where((c) => c.shortName == orig).firstOrNull;
  }

  /// Stores the selected choice (language = its short name, country = the
  /// same in upper case, as Java) and says whether a restart is needed (the
  /// language changed).
  bool apply() {
    final s = selected;
    if (s == null) return false;
    ConfigurationSettings.setLanguage(s.shortName);
    ConfigurationSettings.setCountry(s.shortName.toUpperCase());
    return s.shortName != originalLanguage;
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
        Text(LanguageBundle.getString('in_Prefs_restartInfo')),
      ],
    );
  }
}
