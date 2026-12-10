// Copyright 2008 Connor Petty <cpmeister@users.sourceforge.net>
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
// Translation of pcgen.gui2.tabs.AbilitiesInfoTab

import 'package:flutter_pcgen/src/core/description.dart';
import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/gui2/ui_text.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/source_format.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_pcgen/src/rules/parsed_choose.dart';

class AbilitiesInfoTab extends StatefulWidget {
  const AbilitiesInfoTab({super.key});

  @override
  State<AbilitiesInfoTab> createState() => AbilitiesInfoTabState();
}

class AbilitiesInfoTabState extends State<AbilitiesInfoTab> {
  dynamic _character;
  final TextEditingController _search = TextEditingController();
  bool _qualifiesOnly = false;
  Ability? _focusedAbility;

  /// FP-158: the category chosen in each tab's pool table, by display
  /// location (Java AbilitiesInfoTab's TabInfo selection).
  final Map<String, String> _selectedCat = {};

  void setCharacter(dynamic character) => setState(() => _character = character);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// FP-158: with no character, the data set's categories that need no
  /// pool (Java DataSet's ability map, VISIBLE:YES). With one, the facade's
  /// active categories (CharacterAbilities.getActiveAbilityCategories).
  /// Before, the categories that had abilities made in them, FEAT first.
  List<AbilityCategory> _visibleCategories(DataSet? dataset, CharacterFacadeImpl? c) {
    if (c != null) return c.activeAbilityCategories();
    if (dataset == null) return const [];
    return [for (final cat in dataset.displayAbilityCategories()) if (!cat.isQualifyVisible()) cat];
  }

  /// A category's tab: its DISPLAYLOCATION (Java AbilityCategory.getType).
  static String _location(AbilityCategory c) => c.getDisplayLocation();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<DataSet?>(
      valueListenable: loadedDataSet,
      builder: (context, dataset, _) {
        return ValueListenableBuilder(
          valueListenable: currentCharacter,
          builder: (context, character, _) {
            final c = character is CharacterFacadeImpl ? character : null;
            final cats = _visibleCategories(dataset, c);

            if (cats.isEmpty) {
              return Center(
                child: Text(tr('fp_abil_loadADatasetToSee'),
                    style: const TextStyle(color: Colors.grey)),
              );
            }

            // FP-158: one tab per display location, in the categories'
            // order (Java AbilityTabsModel), each with its categories.
            final locs = <String, List<AbilityCategory>>{};
            for (final cat in cats) {
              (locs[_location(cat)] ??= []).add(cat);
            }

            // ValueKey causes DefaultTabController to reset whenever the
            // tab set changes (e.g. when a dataset is first loaded).
            return DefaultTabController(
              key: ValueKey(locs.keys.join('|')),
              length: locs.length,
              child: Builder(
                builder: (tabContext) {
                  return Column(
                    children: [
                      TabBar(
                        isScrollable: true,
                        tabs: [for (final l in locs.keys) Tab(text: l)],
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: Row(children: [
                          Expanded(
                            child: TextField(
                              controller: _search,
                              decoration: InputDecoration(
                                prefixIcon: const Icon(Icons.search),
                                hintText: tr('fp_abil_filter'),
                                border: const OutlineInputBorder(),
                                isDense: true,
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilterChip(
                            label: Text(tr('fp_abil_qualifies'), style: const TextStyle(fontSize: 12)),
                            selected: _qualifiesOnly,
                            onSelected: (v) => setState(() => _qualifiesOnly = v),
                            visualDensity: VisualDensity.compact,
                            tooltip: tr('fp_abil_showOnlyAbilitiesThisCharacter'),
                          ),
                        ]),
                      ),
                      Expanded(
                        child: TabBarView(
                          children: [
                            for (final e in locs.entries) _buildLocationView(character, c, dataset, e.key, e.value),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            );
          },
        );
      },
    );
  }

  /// FP-158: a tab: the pool table (Java CategoryTableModel: Category,
  /// Total, Remaining) and the chosen category's abilities.
  Widget _buildLocationView(dynamic character, CharacterFacadeImpl? c, DataSet? dataset, String loc,
      List<AbilityCategory> cats) {
    final chosen = cats.firstWhere((x) => x.getKeyName() == _selectedCat[loc], orElse: () => cats.first);
    final available = c != null
        ? c.abilitiesForCategory(chosen)
        : (List.of(dataset?.abilitiesInCategory(chosen) ?? const <Ability>[])..sort(CDOMObject.pObjectNameComp));
    return Column(children: [
      if (c != null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          child: Table(
            key: ValueKey('pools:$loc'),
            columnWidths: const {0: FlexColumnWidth(4), 1: FlexColumnWidth(1), 2: FlexColumnWidth(1)},
            children: [
              TableRow(children: [
                Text(tr('fp_abil_category'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                Text(tr('fp_abil_total'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                Text(tr('fp_abil_remaining'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              ]),
              for (final cat in cats)
                TableRow(
                  decoration: identical(cat, chosen)
                      ? BoxDecoration(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12))
                      : null,
                  children: [
                    for (final t in [
                      cat.getDisplayName(),
                      '${c.totalAbilitySelections(cat)}',
                      '${c.remainingAbilitySelections(cat)}',
                    ])
                      InkWell(
                        onTap: () => setState(() => _selectedCat[loc] = cat.getKeyName()),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(t, style: const TextStyle(fontSize: 12)),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      Expanded(child: _buildCategoryView(character, available, chosen.getKeyName())),
    ]);
  }

  Widget _buildCategoryView(
      dynamic character, List<Ability> available, String category) {
    final query = _search.text.trim().toLowerCase();
    final selectedKeys =
        character != null ? _getSelectedKeys(character, category) : const <String>[];
    // FP-64: what the character has from its race and stats (Java lists these
    // with the chosen ones; they cannot be removed here).
    final chosenBase = {for (final k in selectedKeys) k.split('|').first};
    // ac-check 5: no catch-all here; an error shows, not an empty list.
    var granted = const <Ability>[];
    if (character is CharacterFacadeImpl) {
      granted = [
        for (final a in _grantedFor(character, category))
          if (!chosenBase.contains(a.getKeyName())) a
      ];
    }

    var filtered = query.isEmpty
        ? available
        : available
            .where((a) => a.getDisplayName().toLowerCase().contains(query))
            .toList();

    // "Qualifies only" — hide entries the character doesn't meet prereqs for,
    // but always show already-selected ones so they can be removed.
    if (_qualifiesOnly && character != null) {
      filtered = filtered.where((a) {
        if (selectedKeys.contains(a.getKeyName())) return true;
        return _checkPrereqs(character, a).$1;
      }).toList();
    }

    if (available.isEmpty) {
      return Center(
          child: Text(tr('fp_abil_no0EntriesLoaded', [category.toLowerCase()]),
              style: const TextStyle(color: Colors.grey)));
    }

    return Row(
      children: [
        // ── Available panel ───────────────────────────────────────────────
        Expanded(
          flex: 5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(tr('fp_abil_available0', [filtered.length]),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: filtered.length,
                  itemBuilder: (context, i) {
                    final ability = filtered[i];
                    final isSelected = selectedKeys.contains(ability.getKeyName());
                    final isFocused = _focusedAbility?.getKeyName() == ability.getKeyName();
                    final prereqResult = character != null
                        ? _checkPrereqs(character, ability)
                        : (true, '');
                    final qualifies = prereqResult.$1;
                    final prereqMsg = prereqResult.$2;

                    return ListTile(
                      dense: true,
                      selected: isFocused,
                      selectedTileColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
                      title: Text(ability.getDisplayName(),
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: isFocused ? FontWeight.bold : FontWeight.normal,
                              color: (!qualifies && !isSelected) ? Colors.grey.shade500 : null)),
                      tileColor: isSelected
                          ? Colors.green.withValues(alpha: 0.07)
                          : (!qualifies && !isSelected)
                              ? Colors.grey.withValues(alpha: 0.04)
                              : null,
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (isSelected)
                          const Icon(Icons.check_circle, color: Colors.green, size: 16)
                        else if (!qualifies && prereqMsg.isNotEmpty)
                          Tooltip(
                            message: prereqMsg,
                            child: const Icon(Icons.lock_outline, size: 14, color: Colors.grey),
                          ),
                        if (character != null)
                          SizedBox(
                            width: 28,
                            height: 28,
                            child: isSelected
                                ? IconButton(
                                    padding: EdgeInsets.zero,
                                    icon: const Icon(Icons.remove, size: 14, color: Colors.red),
                                    onPressed: () => _removeAbility(character, category, ability.getKeyName()),
                                  )
                                : IconButton(
                                    padding: EdgeInsets.zero,
                                    icon: const Icon(Icons.add, size: 14),
                                    onPressed: qualifies
                                        ? () => _addAbility(character, category, ability.getKeyName())
                                        : null,
                                    tooltip: qualifies ? tr('in_add') : prereqMsg,
                                  ),
                          ),
                      ]),
                      onTap: () => setState(() => _focusedAbility = ability),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        const VerticalDivider(width: 1),
        // ── Detail panel ──────────────────────────────────────────────────
        Expanded(
          flex: 6,
          child: _buildDetailPanel(_focusedAbility, character, category, selectedKeys),
        ),
        const VerticalDivider(width: 1),
        // ── Selected panel ────────────────────────────────────────────────
        Expanded(
          flex: 4,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(tr('fp_abil_selected0', [selectedKeys.length + granted.length]),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              ),
              Expanded(
                child: selectedKeys.isEmpty && granted.isEmpty
                    ? Center(
                        child: Text(tr('fp_abil_noneSelected'),
                            style: const TextStyle(color: Colors.grey, fontStyle: FontStyle.italic)),
                      )
                    : ListView.builder(
                        itemCount: selectedKeys.length + granted.length,
                        itemBuilder: (context, i) {
                          if (i >= selectedKeys.length) {
                            final ab = granted[i - selectedKeys.length];
                            return ListTile(
                              key: Key('granted_${ab.getKeyName()}'),
                              dense: true,
                              title: Text(ab.getDisplayName(),
                                  style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic)),
                              subtitle: Text(tr('fp_abil_granted'), style: const TextStyle(fontSize: 10)),
                              onTap: () => setState(() => _focusedAbility = ab),
                            );
                          }
                          final key = selectedKeys[i];
                          final pipeIdx = key.indexOf('|');
                          final baseKey = pipeIdx > 0 ? key.substring(0, pipeIdx) : key;
                          final choice = pipeIdx > 0 ? key.substring(pipeIdx + 1) : '';
                          final ab = available
                              .where((a) => a.getKeyName() == baseKey)
                              .firstOrNull;
                          final displayName = ab?.getDisplayName() ?? baseKey;
                          return ListTile(
                            dense: true,
                            title: Text(
                              choice.isNotEmpty ? '$displayName ($choice)' : displayName,
                              style: const TextStyle(fontSize: 12)),
                            onTap: ab != null
                                ? () => setState(() => _focusedAbility = ab)
                                : null,
                            trailing: IconButton(
                              icon: const Icon(Icons.remove_circle_outline,
                                  size: 16, color: Colors.red),
                              onPressed: character == null
                                  ? null
                                  : () => _removeAbility(character, category, key),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDetailPanel(Ability? ability, dynamic character, String category, List<String> selectedKeys) {
    if (ability == null) {
      return Center(
        child: Text(tr('fp_abil_tapAnEntryToSee'),
            style: const TextStyle(color: Colors.grey, fontStyle: FontStyle.italic, fontSize: 12)),
      );
    }

    String? desc;
    // FP-180: the DESC entries whose PREs pass, filled (Java getDescription);
    // FP-143: with no character, every entry (Description.plainText).
    try {
      // FP-180 R1 (review N1): the choices of every selection of this
      // ability, as Java Gui2InfoFactory.getDescription(AbilityFacade)
      // passes the character's CNAbilities.
      final key = ability.getKeyName();
      final choices = [
        for (final k in selectedKeys)
          if (k.split('|').first == key && k.contains('|'))
            for (final c in k.substring(k.indexOf('|') + 1).split(',')) if (c.isNotEmpty) c,
      ];
      desc = character is CharacterFacadeImpl
          ? character.descriptionOf(ability, assocs: choices)
          : Description.plainText(Description.of(ability), ability.getDisplayName());
    } catch (_) {}
    String? benefit;
    try { benefit = ability.getString(StringKey.benefit); } catch (_) {}
    List<String> saList = [];
    try {
      saList = (ability.getSafeListFor(ListKey.getConstant<String>('SAB_LIST')) as List?)
          ?.whereType<String>().toList() ?? [];
    } catch (_) {}
    List<dynamic> prereqs = [];
    try {
      prereqs = (ability.getSafeListFor(ListKey.getConstant<ParsedPrereq>('PARSED_PREREQ')) as List?) ?? [];
    } catch (_) {}
    String? source;
    // FP-158 (app check): Java's "Source:" line, PObject.getSource
    // (SourceFormat LONG with the page), not the data file's path.
    try { source = SourceFormat.getFormattedString(ability, SourceFormat.long_, true); } catch (_) {}

    final isSelected = selectedKeys.contains(ability.getKeyName());
    final prereqResult = character != null ? _checkPrereqs(character, ability) : (true, '');
    final qualifies = prereqResult.$1;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Name + action button
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(ability.getDisplayName(),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              ),
              if (character != null) ...[
                const SizedBox(width: 8),
                isSelected
                    ? OutlinedButton.icon(
                        icon: const Icon(Icons.remove, size: 14),
                        label: Text(tr('in_remove'), style: const TextStyle(fontSize: 12)),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                          side: const BorderSide(color: Colors.red),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        ),
                        onPressed: () => _removeAbility(character, category, ability.getKeyName()),
                      )
                    : ElevatedButton.icon(
                        icon: const Icon(Icons.add, size: 14),
                        label: Text(tr('in_add'), style: const TextStyle(fontSize: 12)),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        ),
                        onPressed: qualifies
                            ? () => _addAbility(character, category, ability.getKeyName())
                            : null,
                      ),
              ],
            ],
          ),
          if (!qualifies && prereqResult.$2.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(prereqResult.$2,
                style: TextStyle(fontSize: 11, color: Colors.red.shade700, fontStyle: FontStyle.italic)),
          ],
          if (desc != null && desc.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(tr('in_descrip'),
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey.shade700)),
            const SizedBox(height: 3),
            Text(desc, style: const TextStyle(fontSize: 12)),
          ],
          if (benefit != null && benefit.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(tr('fp_abil_benefit'),
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey.shade700)),
            const SizedBox(height: 3),
            Text(benefit, style: const TextStyle(fontSize: 12)),
          ],
          if (saList.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(tr('fp_abil_special'),
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey.shade700)),
            const SizedBox(height: 3),
            ...saList.map((s) => Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text('• $s', style: const TextStyle(fontSize: 12)),
                )),
          ],
          if (prereqs.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(tr('fp_abil_prerequisites'),
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey.shade700)),
            const SizedBox(height: 3),
            Text(prereqs.map((p) => p is ParsedPrereq ? p.displayText() : p.toString()).join(', '),
                style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic)),
          ],
          if (source != null && source.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(tr('fp_abil_source0', [source]), style: const TextStyle(fontSize: 10, color: Colors.grey)),
          ],
        ],
      ),
    );
  }

  /// FP-158: the abilities granted into the pool (the ABILITY token's
  /// category); by the ability's own category when the pool is not known.
  List<Ability> _grantedFor(CharacterFacadeImpl character, String category) {
    final pool = _poolNamed(category);
    if (pool != null) return character.grantedInPool(pool);
    return character.getShownGrantedByCategory(forOutput: false)[category] ?? const <Ability>[];
  }

  /// FP-158: the category a tab's pool table names ([category] is its key).
  AbilityCategory? _poolNamed(String category) => AbilityCategory.get(category);

  List<String> _getSelectedKeys(dynamic character, String category) {
    // FP-158: the abilities taken in this pool, whatever their own
    // category (a Fighter Feat is a FEAT).
    final pool = _poolNamed(category);
    if (character is CharacterFacadeImpl && pool != null) {
      return [for (final (_, s) in character.selectedInPool(pool)) s];
    }
    try {
      final result =
          (character as dynamic).getSelectedAbilityKeys(category);
      return result is List ? result.cast<String>() : [];
    } catch (_) {
      return [];
    }
  }

  void _addAbility(dynamic character, String category, String key) {
    // Check if this ability has a CHOOSE token requiring selection
    final dataset = loadedDataSet.value;
    Ability? ability;
    try {
      ability = dataset?.findAbility(_poolNamed(category)?.getParentCategory().getKeyName() ?? category, key);
    } catch (_) {}

    ParsedChoose? choose;
    bool multOk = false;
    if (ability != null) {
      try {
        choose = ability.getSafeObject(
            CDOMObjectKey.getConstant<ParsedChoose>('PARSED_CHOOSE')) as ParsedChoose?;
        multOk = ability.getSafeObject(
            CDOMObjectKey.getConstant<bool>('MULT_OK')) as bool? ?? false;
      } catch (_) {}
    }

    if (choose != null && choose.requiresSelection) {
      _showChoiceDialog(character, category, key, choose, multOk, dataset);
    } else {
      try {
        _addInPool(character, category, key);
        currentCharacter.notifyListeners();
        setState(() {});
      } catch (_) {}
    }
  }

  Future<void> _showChoiceDialog(
    dynamic character,
    String category,
    String abilityKey,
    ParsedChoose choose,
    bool multOk,
    DataSet? dataset,
  ) async {
    final selection = await showDialog<String>(
      context: context,
      builder: (_) => _ChoiceDialog(
        choose: choose,
        dataset: dataset,
        character: character,
      ),
    );
    if (selection == null || selection.isEmpty) return;

    // Store as "AbilityKey|Selection" so the same ability can be taken
    // multiple times with different choices (MULT:YES).
    final storedKey = multOk ? '$abilityKey|$selection' : abilityKey;
    try {
      _addInPool(character, category, storedKey);
      // Store the choice mapping for BONUS:%LIST resolution
      try {
        final data = (character as dynamic).toJson() as Map<String, dynamic>;
        final choices = (data['abilityChoices'] ??= <String, String>{}) as Map;
        choices[storedKey] = selection;
      } catch (_) {}
      currentCharacter.notifyListeners();
      setState(() {});
    } catch (_) {}
  }

  /// FP-158: an ability taken in [category]'s pool, kept in its own
  /// category (Java's CNAbility); the old call without a known pool.
  void _addInPool(dynamic character, String category, String key) {
    final pool = _poolNamed(category);
    if (character is CharacterFacadeImpl && pool != null) {
      character.addAbilityInPool(pool, key);
    } else {
      (character as dynamic).addSelectedAbility(category, key);
    }
  }

  void _removeAbility(dynamic character, String category, String key) {
    final pool = _poolNamed(category);
    if (character is CharacterFacadeImpl && pool != null) {
      for (final (own, s) in character.selectedInPool(pool)) {
        if (s == key) {
          character.removeSelectedAbility(own, key);
          break;
        }
      }
      setState(() {});
      return;
    }
    try {
      (character as dynamic).removeSelectedAbility(category, key);
      currentCharacter.notifyListeners();
      setState(() {});
    } catch (_) {}
  }

  /// Returns (qualifies, failureMessage). Empty message means no prereqs or passes.
  ///
  /// FP-138: the facade judges them ([CharacterFacadeImpl.abilityPrereqFailures]:
  /// its full prerequisite context, the one the grant walk and the export
  /// use, and QUALIFY). Before, this tab built its own context: age set 0, no
  /// deity, domains, templates, proficiencies or variables, size M.
  (bool, String) _checkPrereqs(dynamic character, Ability ability) {
    try {
      final failures = (character as dynamic).abilityPrereqFailures(ability) as List<String>;
      if (failures.isEmpty) return (true, '');
      return (false, tr('fp_ab_requires0', [failures.join(', ')]));
    } catch (_) {
      return (true, '');
    }
  }
}

// ---------------------------------------------------------------------------
// Choice picker dialog
// ---------------------------------------------------------------------------

class _ChoiceDialog extends StatefulWidget {
  final ParsedChoose choose;
  final DataSet? dataset;
  final dynamic character;

  const _ChoiceDialog({
    required this.choose,
    required this.dataset,
    required this.character,
  });

  @override
  State<_ChoiceDialog> createState() => _ChoiceDialogState();
}

class _ChoiceDialogState extends State<_ChoiceDialog> {
  String _filter = '';
  final TextEditingController _filterCtrl = TextEditingController();

  @override
  void dispose() {
    _filterCtrl.dispose();
    super.dispose();
  }

  List<String> _buildOptions() {
    final choose = widget.choose;
    switch (choose.type) {
      case ChooseType.skill:
        final skills = widget.dataset?.skills ?? [];
        return skills
            .where((s) {
              if (choose.skillTypeFilters.isEmpty) return true;
              try {
                final types =
                    s.getSafeListFor(ListKey.getConstant<String>('TYPE')) as List?;
                if (types == null) return false;
                return choose.skillTypeFilters.any(
                    (f) => types.any((t) => t.toString().toLowerCase() == f.toLowerCase()));
              } catch (_) { return true; }
            })
            .map((s) => s.getDisplayName())
            .toList();

      case ChooseType.weaponProficiency:
        final equipment = widget.dataset?.equipment ?? [];
        final weapons = <String>{};
        for (final eq in equipment) {
          try {
            final types =
                eq.getSafeListFor(ListKey.getConstant<String>('TYPE')) as List?;
            if (types != null &&
                types.any((t) => t.toString().toLowerCase().contains('weapon'))) {
              weapons.add(eq.getDisplayName());
            }
          } catch (_) {}
        }
        return weapons.toList()..sort();

      case ChooseType.string:
        return List.of(choose.options);

      default:
        return [];
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = _buildOptions();
    final filtered = _filter.isEmpty
        ? all
        : all
            .where((o) => o.toLowerCase().contains(_filter.toLowerCase()))
            .toList();

    return AlertDialog(
      title: Text(widget.choose.title,
          style: const TextStyle(fontSize: 15)),
      content: SizedBox(
        width: 300,
        height: 360,
        child: Column(
          children: [
            TextField(
              controller: _filterCtrl,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: tr('fp_abil_filter'),
                isDense: true,
                border: const OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => _filter = v),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: filtered.isEmpty
                  ? Center(child: Text(tr('fp_abil_noOptionsFound')))
                  : ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, i) => ListTile(
                        dense: true,
                        title: Text(filtered[i],
                            style: const TextStyle(fontSize: 13)),
                        onTap: () => Navigator.pop(context, filtered[i]),
                      ),
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(buttonText('in_cancel')),
        ),
      ],
    );
  }
}
