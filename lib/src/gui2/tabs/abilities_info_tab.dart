// Translation of pcgen.gui2.tabs.AbilitiesInfoTab

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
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

  void setCharacter(dynamic character) => setState(() => _character = character);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Returns visible categories that have at least one ability loaded.
  /// FEAT is always listed first; others sorted alphabetically.
  /// Falls back to a minimal set when no dataset is loaded.
  List<AbilityCategory> _visibleCategories(DataSet? dataset) {
    if (dataset == null || dataset.abilities.isEmpty) return const [];
    const kPriority = {'FEAT': 0};
    final cats = dataset.abilities.entries
        .where((e) => e.key.isVisible() && e.value.isNotEmpty)
        .map((e) => e.key)
        .toList()
      ..sort((a, b) {
        final pa = kPriority[a.getKeyName().toUpperCase()] ?? 99;
        final pb = kPriority[b.getKeyName().toUpperCase()] ?? 99;
        if (pa != pb) return pa.compareTo(pb);
        return a.getDisplayName().compareTo(b.getDisplayName());
      });
    return cats;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<DataSet?>(
      valueListenable: loadedDataSet,
      builder: (context, dataset, _) {
        return ValueListenableBuilder(
          valueListenable: currentCharacter,
          builder: (context, character, _) {
            final cats = _visibleCategories(dataset);

            if (cats.isEmpty) {
              return const Center(
                child: Text('Load a dataset to see abilities.',
                    style: TextStyle(color: Colors.grey)),
              );
            }

            final featBudget = _computeFeatBudget(character, dataset);
            final featUsed   = character != null
                ? (_getSelectedKeys(character, 'FEAT')).length
                : 0;

            // ValueKey causes DefaultTabController to reset whenever the
            // category set changes (e.g. when a dataset is first loaded).
            return DefaultTabController(
              key: ValueKey(cats.map((c) => c.getKeyName()).join('|')),
              length: cats.length,
              child: Builder(
                builder: (tabContext) {
                  final ctrl = DefaultTabController.of(tabContext);
                  return Column(
                    children: [
                      TabBar(
                        isScrollable: true,
                        tabs: cats.map((c) => Tab(text: c.getDisplayName())).toList(),
                      ),
                      // Feat budget bar — only show when FEAT tab is active
                      AnimatedBuilder(
                        animation: ctrl,
                        builder: (context, _) {
                          final idx = ctrl.index.clamp(0, cats.length - 1);
                          final isFeat = cats[idx].getKeyName().toUpperCase() == 'FEAT';
                          if (!isFeat) return const SizedBox.shrink();
                          final remaining = featBudget - featUsed;
                          final over = remaining < 0;
                          return Container(
                            color: over
                                ? Colors.red.shade50
                                : remaining == 0
                                    ? Colors.green.shade50
                                    : null,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 4),
                            child: Row(children: [
                              Text(
                                'Feats: $featUsed / $featBudget used',
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: over
                                        ? Colors.red.shade700
                                        : remaining == 0
                                            ? Colors.green.shade700
                                            : Colors.grey.shade700),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: LinearProgressIndicator(
                                  value: featBudget > 0
                                      ? (featUsed / featBudget).clamp(0.0, 1.0)
                                      : 0,
                                  backgroundColor: Colors.grey.shade200,
                                  color: over
                                      ? Colors.red
                                      : remaining == 0
                                          ? Colors.green
                                          : Theme.of(context).colorScheme.primary,
                                ),
                              ),
                              if (over)
                                Padding(
                                  padding: const EdgeInsets.only(left: 8),
                                  child: Text(
                                    '${-remaining} over budget',
                                    style: TextStyle(
                                        fontSize: 11, color: Colors.red.shade700),
                                  ),
                                )
                              else if (remaining > 0)
                                Padding(
                                  padding: const EdgeInsets.only(left: 8),
                                  child: Text(
                                    '$remaining remaining',
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey.shade600),
                                  ),
                                ),
                            ]),
                          );
                        },
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: Row(children: [
                          Expanded(
                            child: TextField(
                              controller: _search,
                              decoration: const InputDecoration(
                                prefixIcon: Icon(Icons.search),
                                hintText: 'Filter…',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilterChip(
                            label: const Text('Qualifies', style: TextStyle(fontSize: 12)),
                            selected: _qualifiesOnly,
                            onSelected: (v) => setState(() => _qualifiesOnly = v),
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Show only abilities this character qualifies for',
                          ),
                        ]),
                      ),
                      Expanded(
                        child: TabBarView(
                          children: cats.map((cat) {
                            final available =
                                dataset?.getAbilitiesByCategoryName(cat.getKeyName())
                                ?? const <Ability>[];
                            return _buildCategoryView(
                                character, available, cat.getKeyName());
                          }).toList(),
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
        for (final a in character.getShownGrantedByCategory(forOutput: false)[category] ?? const <Ability>[])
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
          child: Text('No ${category.toLowerCase()} entries loaded.',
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
                child: Text('Available (${filtered.length})',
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
                                    tooltip: qualifies ? 'Add' : prereqMsg,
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
                child: Text('Selected (${selectedKeys.length + granted.length})',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              ),
              Expanded(
                child: selectedKeys.isEmpty && granted.isEmpty
                    ? const Center(
                        child: Text('None selected.',
                            style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic)),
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
                              subtitle: const Text('Granted', style: TextStyle(fontSize: 10)),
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
      return const Center(
        child: Text('Tap an entry to see details.',
            style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic, fontSize: 12)),
      );
    }

    String? desc;
    try { desc = ability.getString(StringKey.description); } catch (_) {}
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
    try { source = ability.getSourceURI()?.toString(); } catch (_) {}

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
                        label: const Text('Remove', style: TextStyle(fontSize: 12)),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                          side: const BorderSide(color: Colors.red),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        ),
                        onPressed: () => _removeAbility(character, category, ability.getKeyName()),
                      )
                    : ElevatedButton.icon(
                        icon: const Icon(Icons.add, size: 14),
                        label: const Text('Add', style: TextStyle(fontSize: 12)),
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
            Text('Description',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey.shade700)),
            const SizedBox(height: 3),
            Text(desc, style: const TextStyle(fontSize: 12)),
          ],
          if (benefit != null && benefit.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Benefit',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey.shade700)),
            const SizedBox(height: 3),
            Text(benefit, style: const TextStyle(fontSize: 12)),
          ],
          if (saList.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Special',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey.shade700)),
            const SizedBox(height: 3),
            ...saList.map((s) => Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text('• $s', style: const TextStyle(fontSize: 12)),
                )),
          ],
          if (prereqs.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Prerequisites',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey.shade700)),
            const SizedBox(height: 3),
            Text(prereqs.map((p) => p is ParsedPrereq ? p.raw : p.toString()).join(', '),
                style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic)),
          ],
          if (source != null && source.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(source, style: const TextStyle(fontSize: 10, color: Colors.grey)),
          ],
        ],
      ),
    );
  }

  List<String> _getSelectedKeys(dynamic character, String category) {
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
      ability = dataset?.findAbility(category, key);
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
        (character as dynamic).addSelectedAbility(category, key);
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
      (character as dynamic).addSelectedAbility(category, storedKey);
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

  void _removeAbility(dynamic character, String category, String key) {
    try {
      (character as dynamic).removeSelectedAbility(category, key);
      currentCharacter.notifyListeners();
      setState(() {});
    } catch (_) {}
  }

  /// Returns (qualifies, failureMessage). Empty message means no prereqs or passes.
  (bool, String) _checkPrereqs(dynamic character, Ability ability) {
    try {
      final prereqList = ability
          .getSafeListFor(ListKey.getConstant<ParsedPrereq>('PARSED_PREREQ')) as List?;
      if (prereqList == null || prereqList.isEmpty) return (true, '');

      // QUALIFY: check if any selected ability grants bypass for this ability
      final abilityName = ability.getDisplayName().toLowerCase();
      final abilityKey  = ability.getKeyName().toLowerCase();
      if (_characterQualifies(character, abilityName, abilityKey)) return (true, '');

      final ctx = buildPrereqContext(character);
      final failures = <String>[];
      for (final p in prereqList) {
        if (p is ParsedPrereq && !p.evaluate(ctx)) {
          failures.add('${p.type}:${p.raw}');
        }
      }
      if (failures.isEmpty) return (true, '');
      return (false, 'Requires: ${failures.join(", ")}');
    } catch (_) {
      return (true, '');
    }
  }

  /// Returns true if any selected ability has a QUALIFY entry matching this ability.
  bool _characterQualifies(dynamic character, String name, String key) {
    try {
      final dataset = loadedDataSet.value;
      if (dataset == null) return false;
      final data = (character as dynamic).toJson() as Map;
      final selectedAbilities = data['selectedAbilities'] as Map? ?? {};
      final allSelected = <(String, String)>[];
      for (final e in selectedAbilities.entries) {
        if (e.value is List) {
          for (final k in (e.value as List).cast<String>()) {
            allSelected.add((e.key as String, k));
          }
        }
      }
      for (final (category, storedKey) in allSelected) {
        final ab = dataset.findSelectedAbility(category, storedKey);
        if (ab == null) continue;
        final qualifies = ab.getSafeListFor(ListKey.getConstant<String>('QUALIFY_LIST')) as List?;
        if (qualifies == null) continue;
        for (final q in qualifies) {
          if (q is! String) continue;
          // QUALIFY:FEAT|FeatName or QUALIFY:ABILITY|Cat|Name
          final parts = q.split('|');
          final qName = parts.last.toLowerCase();
          if (qName == name || qName == key) return true;
        }
      }
    } catch (_) {}
    return false;
  }

  /// The Abilities tab's rule context (public for tests, FP-140).
  static PrereqContext buildPrereqContext(dynamic character) {
    Map<String, dynamic> data = {};
    try { data = (character as dynamic).toJson() as Map<String, dynamic>; } catch (_) {}

    final statScores = <String, int>{};
    (data['statScores'] as Map? ?? {}).forEach((k, v) {
      statScores[k.toString().toUpperCase()] = (v as num?)?.toInt() ?? 10;
    });
    final statMods = statScores.map((k, v) => MapEntry(k, ((v - 10) / 2).floor()));

    final classLevels = data['classLevels'] as List? ?? [];
    final totalLevel = classLevels.length;
    // Build class level counts for PRECLASS evaluation
    final counts = <String, int>{};
    for (final l in classLevels) {
      if (l is Map) {
        final k = l['classKey'] as String? ?? '';
        counts[k] = (counts[k] ?? 0) + 1;
      }
    }
    // Also expose as CL.<key> in char variables
    final charVars = Map<String, double>.from(
        (data['charVariables'] as Map? ?? {}).map((k, v) =>
            MapEntry(k.toString(), (v as num?)?.toDouble() ?? 0.0)));
    for (final e in counts.entries) {
      charVars['CL.${e.key}'] = e.value.toDouble();
    }

    final selectedAbilities = data['selectedAbilities'] as Map? ?? {};
    final skillRanks = <String, double>{};
    (data['skillRanks'] as Map? ?? {}).forEach((k, v) {
      skillRanks[k.toString().toLowerCase()] = (v as num?)?.toDouble() ?? 0;
    });

    return _SimplePrereqCtx(
      alignmentKey: data['alignmentKey'] as String? ?? '',
      raceKey: data['raceKey'] as String? ?? '',
      totalLevel: totalLevel,
      statMods: statMods,
      statScores: statScores,
      charVars: charVars,
      selectedAbilities: {
        for (final e in selectedAbilities.entries)
          e.key.toString(): (e.value as List?)?.cast<String>() ?? []
      },
      skillRanks: skillRanks,
      hooks: _tryHooks(character),
    );
  }

  /// FP-140: the facade's hooks (weapon proficiencies, PREVAR export).
  static PrereqCharacterHooks? _tryHooks(dynamic character) {
    try {
      return (character as dynamic).prereqHooks as PrereqCharacterHooks?;
    } catch (_) {
      return null;
    }
  }

  // 3.5e feat budget:
  //   • 1 feat at level 1, then every 3 character levels (3, 6, 9, 12…)
  //   • Humans get 1 bonus feat
  //   • Fighters get 1 bonus feat at level 1 and every 2 fighter levels (2, 4, 6…)
  //   • Wizards get 1 bonus metamagic/item-creation feat at level 5, 10, 15, 20
  int _computeFeatBudget(dynamic character, DataSet? dataset) {
    if (character == null) return 0;

    List classLevels = [];
    String raceKey = '';
    try {
      final data = (character as dynamic).toJson() as Map<String, dynamic>;
      classLevels = data['classLevels'] as List? ?? [];
      raceKey = data['raceKey'] as String? ?? '';
    } catch (_) {}

    final totalLevel = classLevels.length;
    if (totalLevel == 0) return 1; // even a level-0 character gets 1 feat eventually

    // Base feats: 1 at level 1, then +1 every 3 levels
    int feats = 1 + (totalLevel / 3).floor();

    // Racial bonus feat (Human, Half-Human races in 3.5e)
    final raceKeyLower = raceKey.toLowerCase();
    if (raceKeyLower.contains('human') && !raceKeyLower.contains('halfhuman') == false ||
        raceKeyLower == 'human' ||
        raceKeyLower.startsWith('human_')) {
      feats += 1;
    }

    // Class bonus feats
    final classes = dataset?.classes ?? const <PCClass>[];
    final counts = <String, int>{};
    for (final l in classLevels) {
      if (l is Map) {
        final k = l['classKey'] as String? ?? '';
        counts[k] = (counts[k] ?? 0) + 1;
      }
    }
    for (final entry in counts.entries) {
      final cls = classes.where((c) => c.getKeyName() == entry.key).firstOrNull;
      if (cls == null) continue;
      final clsName = cls.getDisplayName().toLowerCase();
      final lvl = entry.value;
      if (clsName.contains('fighter')) {
        // Fighter: 1 bonus feat at lvl 1, then every 2 levels
        feats += 1 + ((lvl - 1) / 2).floor();
      } else if (clsName.contains('wizard')) {
        // Wizard: bonus feat at 5, 10, 15, 20
        feats += (lvl / 5).floor();
      }
    }

    // Add BONUS:ABILITYPOOL|FEAT|N from accumulator
    try {
      final poolBonus = (character as dynamic).getFeatPoolBonus() as int? ?? 0;
      feats += poolBonus;
    } catch (_) {}

    return feats;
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
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Filter…',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => _filter = v),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: filtered.isEmpty
                  ? const Center(child: Text('No options found.'))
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
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Minimal PrereqContext for the abilities tab prerequisite checker
// ---------------------------------------------------------------------------

class _SimplePrereqCtx implements PrereqContext {
  @override
  List<EquippedWeapon>? weaponsAt(String location) => null; // FP-87: not known here
  @override
  int? moveOf(String kind) => null; // FP-84: speeds not known here

  // FP-21: no data set here, so PREABILITY TYPE.x finds no types.
  @override
  List<String> abilityTypes(String key, [String? category]) => const [];
  @override
  int countAbilitiesWithFact(String field, String value) => 0;

  @override final String alignmentKey;
  @override final String raceKey;
  @override final int totalLevel;
  @override final List<String> objectTypes = const [];
  @override final List<String> classSkillNames = const [];
  final Map<String, int> statMods;
  final Map<String, int> statScores;
  final Map<String, List<String>> _selectedAbilities;
  final Map<String, double> skillRanks;
  final Map<String, double> _charVars;

  _SimplePrereqCtx({
    required this.alignmentKey,
    required this.raceKey,
    required this.totalLevel,
    required this.statMods,
    required this.statScores,
    required Map<String, List<String>> selectedAbilities,
    required this.skillRanks,
    Map<String, double> charVars = const {},
    this.hooks,
  }) : _selectedAbilities = selectedAbilities,
       _charVars = charVars;

  @override
  List<String> selectedAbilityKeys([String? category]) {
    if (category == null) return _selectedAbilities.values.expand((l) => l).toList();
    return _selectedAbilities[category] ?? [];
  }

  @override
  double getVariable(String name) {
    final upper = name.toUpperCase();
    if (statMods.containsKey(upper)) return statMods[upper]!.toDouble();
    if (upper.endsWith('SCORE')) {
      final abb = upper.substring(0, upper.length - 5);
      if (statScores.containsKey(abb)) return statScores[abb]!.toDouble();
    }
    if (upper == 'TL' || upper == 'CL') return totalLevel.toDouble();
    return _charVars[name] ?? _charVars[upper] ?? 0.0;
  }

  @override
  double getSkillRanks(String skillName) =>
      skillRanks[skillName.toLowerCase()] ?? 0.0;

  @override
  int getStatScore(String statAbb) =>
      statScores[statAbb.toUpperCase()] ?? 10;

  @override String get deityKey => '';
  @override List<String> get domainKeys => const [];
  @override List<String> get languageNames => const [];
  @override List<String> get visionTypes => const [];
  @override List<String> get templateKeys => const [];
  final PrereqCharacterHooks? hooks;
  @override List<String> get weaponProficiencies => hooks?.weaponProfs() ?? const [];
  @override bool weaponProfIsType(String prof, String type) =>
      hooks?.weaponProfIsType(prof, type) ?? false;
  @override double? exportVariable(String term) => hooks?.exportVariable(term);
  @override int? baseAttackTotal() => hooks?.baseAttackTotal?.call();
  @override String get sizeKey => 'M';
  @override String get baseSizeKey => sizeKey;
  @override List<String> get raceTypes => const [];
  @override int get ageSetIndex => 0;
  @override int ageSetNamed(String name) => -1;
  @override Set<String> get knownSpellNamesLower => const {};
  @override String spellSchoolFor(String spellName) => '';
  @override String spellSubSchoolFor(String spellName) => '';
  @override String spellDescriptorFor(String spellName) => '';
  @override String get characterType => 'PC';
  @override String? getFact(String objectType, String fieldName) => null;
}
