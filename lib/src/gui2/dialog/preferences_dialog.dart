// Copyright 2001 (C) B. K. Oxley (binkley) <binkley@alumni.rice.edu>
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
// Translation of pcgen.gui2.dialog.PreferencesDialog

import 'package:flutter_pcgen/src/system/p_c_gen_settings.dart';
import 'package:flutter_pcgen/src/gui2/prefs/location_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/gui2/prefs/language_panel.dart';
import 'package:flutter_pcgen/src/gui2/ui_text.dart';

export 'package:flutter_pcgen/src/gui2/ui_text.dart' show buttonText;
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/system/language_bundle.dart';
import 'package:flutter_pcgen/src/system/legacy_settings.dart';

/// One node of the preferences tree (Java PCGenPreferencesModel.buildRoot):
/// a group with its leaves, or a leaf panel.
class PrefsNode {
  const PrefsNode(this.titleKey, {this.children = const [], this.isLanguage = false, this.isLocation = false, this.literalTitle});

  final String titleKey;
  final List<PrefsNode> children;
  final bool isLanguage;

  /// FP-192a: the Location panel.
  final bool isLocation;
  final String? literalTitle;

  String get title => literalTitle ?? LanguageBundle.getString(titleKey);
}

/// Java's preferences tree, in Java's order. Only the Language panel is
/// ported; the others show that they are not done yet.
const List<PrefsNode> preferencesTree = [
  PrefsNode('in_Prefs_character', children: [
    PrefsNode('in_Prefs_abilities'),
    PrefsNode('in_Prefs_hp'),
    PrefsNode('in_Prefs_houseRules'),
    PrefsNode('in_Prefs_monsters'),
    PrefsNode('in_Prefs_defaults'),
  ]),
  PrefsNode('in_Prefs_appearance', children: [
    PrefsNode('in_Prefs_color'),
    PrefsNode('in_Prefs_displayOpts'),
    PrefsNode('in_Prefs_levelUp'),
  ]),
  PrefsNode('', literalTitle: applicationName, children: [
    PrefsNode('in_Prefs_equipment'),
    PrefsNode('in_Prefs_language', isLanguage: true),
    PrefsNode('in_Prefs_location', isLocation: true),
    PrefsNode('in_Prefs_input'),
    PrefsNode('in_Prefs_output'),
    PrefsNode('in_Prefs_sources'),
  ]),
  PrefsNode('in_mnuSettingsCampaign', children: [
    PrefsNode('in_Prefs_copy'),
  ]),
];


/// The PCGen preferences dialog (Java PreferencesDialog): the tree on the
/// left, the selected panel on the right; OK and Apply store the panels'
/// choices (setOptionsBasedOnControls) and save the settings; a change that
/// needs a restart shows Java's message.
class PreferencesDialog extends StatefulWidget {
  const PreferencesDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog(context: context, builder: (_) => const PreferencesDialog());
  }

  @override
  State<PreferencesDialog> createState() => _PreferencesDialogState();
}

class _PreferencesDialogState extends State<PreferencesDialog> {
  final _languagePrefs = LanguagePrefs();
  final _locationPrefs = LocationPrefs(); // FP-192a

  @override
  void dispose() {
    _locationPrefs.dispose();
    super.dispose();
  }
  late PrefsNode _selected = preferencesTree.first.children.first;

  /// Stores the choices and saves the settings. If the file cannot be
  /// written the user is told so (not only the console), and the restart
  /// message is not shown, since the change will not survive a restart.
  /// Returns false when nothing was stored (a folder the app writes was put
  /// in a Java install's read-only folder; FP-192a).
  Future<bool> _apply() async {
    final refused = _locationPrefs.refusedFields();
    if (refused.isNotEmpty) {
      await _tell(tr('fp_locationRefused', [refused.join(', ')]));
      return false;
    }
    final restart = _languagePrefs.apply() | _locationPrefs.apply();
    String? failed;
    try {
      await ConfigurationSettings.save();
    } catch (e) {
      // ignore: avoid_print
      print('PCGen: the settings could not be saved ($e)');
      failed = (await ConfigurationSettings.configFile()).path;
    }
    try {
      await LegacySettings.save(); // FP-186: the unit set per game mode
    } catch (e) {
      // ignore: avoid_print
      print('PCGen: the settings could not be saved ($e)');
      failed ??= (await LegacySettings.file()).path;
    }
    try {
      await PCGenSettings.save(); // FP-192a: Java's pcgen.files.* folders
    } catch (e) {
      // ignore: avoid_print
      print('PCGen: the settings could not be saved ($e)');
      failed ??= (await PCGenSettings.file()).path;
    }
    final message = failed != null
        ? LanguageBundle.getFormattedString('in_saveFailMsg', [failed])
        : restart
            ? LanguageBundle.getString('in_Prefs_restartRequired')
            : null;
    if (message != null) await _tell(message);
    return true;
  }

  Future<void> _tell(String message) async {
    if (mounted) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text(applicationName),
          content: Text(message),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(buttonText('in_ok'))),
          ],
        ),
      );
    }
  }

  Widget _panel() {
    if (_selected.isLanguage) return LanguagePanel(_languagePrefs);
    if (_selected.isLocation) return LocationPanel(_locationPrefs);
    return Center(child: Text(_selected.title));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(LanguageBundle.getFormattedString('in_Prefs_title', [applicationName])),
      content: SizedBox(
        width: 780,
        height: 420,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 200,
              child: ListView(
                children: [
                  for (final group in preferencesTree) ...[
                    ListTile(dense: true, title: Text(group.title, style: const TextStyle(fontWeight: FontWeight.bold))),
                    for (final leaf in group.children)
                      ListTile(
                        key: ValueKey('prefs_${leaf.titleKey}'),
                        dense: true,
                        contentPadding: const EdgeInsets.only(left: 32),
                        title: Text(leaf.title),
                        selected: identical(_selected, leaf),
                        onTap: () => setState(() => _selected = leaf),
                      ),
                  ],
                ],
              ),
            ),
            const VerticalDivider(),
            Expanded(child: _panel()),
          ],
        ),
      ),
      // Java's button bar (AbstractDialog, JavaFX ButtonBar): OK, Cancel, Apply.
      actions: [
        ElevatedButton(
          onPressed: () async {
            if (await _apply() && context.mounted) Navigator.pop(context);
          },
          child: Text(buttonText('in_ok')),
        ),
        TextButton(onPressed: () => Navigator.pop(context), child: Text(buttonText('in_cancel'))),
        TextButton(onPressed: () => _apply(), child: Text(buttonText('in_apply'))),
      ],
    );
  }
}
