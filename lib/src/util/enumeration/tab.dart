// Copyright 2014 (C) Stefan Radermacher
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
// Translation of pcgen.util.enumeration.Tab

enum Tab {
  summary('Summary', 'in_summary'),
  race('Race', 'in_race'),
  templates('Templates', 'in_Templates'),
  classes('Class', 'in_clClass'),
  skills('Skills', 'in_skills'),
  abilities('Feats', 'in_featsAbilities'),
  domains('Domains', 'in_domains'),
  spells('Spells', 'in_spells'),
  knownSpells('Known', 'in_InfoKnown', tabIndex: 0),
  preparedSpells('Prepared', 'in_InfoPrepared', tabIndex: 1),
  spellbooks('Spellbooks', 'in_InfoSpellbooks', tabIndex: 2),
  inventory('Inventory', 'in_inventory'),
  purchase('Purchase', 'in_purchase', tabIndex: 0),
  equipping('Equipping', 'in_equipping', tabIndex: 1),
  description('Description', 'in_descrip'),
  tempBonus('TempMod', 'in_InfoTempMod'),
  companions('Companions', 'in_companions'),
  characterSheet('Character Sheet', 'in_character_sheet');

  final String text;
  final String label;
  /// Java's Tab.getIndex(): the place of a sub-tab in its tabbed pane.
  final int tabIndex;

  const Tab(this.text, String label, {this.tabIndex = 0})
      : label = label == '' ? text : label;

  @override
  String toString() => text;

  /// The name of Java's constant for this tab (`KNOWN_SPELLS`, `TEMPBONUS`).
  String get javaName => switch (this) {
        tempBonus => 'TEMPBONUS',
        characterSheet => 'CHARACTERSHEET',
        _ => name.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]}').toUpperCase(),
      };

  static bool exists(String name) => getTab(name) != null;

  static Tab? getTab(String name) {
    for (final tab in Tab.values) {
      if (tab.text.toLowerCase() == name.toLowerCase()) return tab;
    }
    return null;
  }
}
