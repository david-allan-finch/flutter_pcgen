// Copyright James Dempsey, 2012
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
// Translation of pcgen.gui2.tabs.TempBonusInfoTab

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/gui2/ui_text.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';

/// Tab for applying temporary bonuses (spells, conditions, etc.).
class TempBonusInfoTab extends StatefulWidget {
  const TempBonusInfoTab({super.key});

  @override
  State<TempBonusInfoTab> createState() => TempBonusInfoTabState();
}

class TempBonusInfoTabState extends State<TempBonusInfoTab> {
  dynamic _character;
  void setCharacter(dynamic character) => setState(() => _character = character);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: currentCharacter,
      builder: (context, character, _) {
        final bonuses = _getBonuses(character);
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Text(tr('in_InfoTempMod'),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const Spacer(),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.add, size: 16),
                    label: Text(tr('in_add')),
                    onPressed: character == null
                        ? null
                        : () => _showAddBonusDialog(context, character),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            // Ability-sourced temp bonuses
            ValueListenableBuilder<DataSet?>(
              valueListenable: loadedDataSet,
              builder: (ctx, dataset, _) {
                final availableTb = _getAbilityTempBonuses(character, dataset);
                if (availableTb.isEmpty) return const SizedBox.shrink();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 6, 8, 2),
                      child: Text(tr('fp_temp_fromAbilities'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    ),
                    ...availableTb.map((tb) {
                      final name = tb['name'] as String;
                      final desc = tb['desc'] as String? ?? '';
                      final isActive = _isTempBonusActive(character, name);
                      return CheckboxListTile(
                        dense: true,
                        title: Text(name, style: const TextStyle(fontSize: 12)),
                        subtitle: desc.isNotEmpty ? Text(desc, style: const TextStyle(fontSize: 10)) : null,
                        value: isActive,
                        onChanged: character == null ? null : (v) => _toggleAbilityTempBonus(character, tb, v ?? false),
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                      );
                    }),
                    const Divider(height: 1),
                  ],
                );
              },
            ),
            Expanded(
              child: bonuses.isEmpty
                  ? Center(
                      child: Text(tr('fp_temp_noTemporaryBonusesActive'),
                          style: const TextStyle(color: Colors.grey, fontStyle: FontStyle.italic)))
                  : ListView.builder(
                      itemCount: bonuses.length,
                      itemBuilder: (context, i) {
                        final bonus  = bonuses[i];
                        final name   = bonus['name']   as String? ?? bonus['rawSource'] as String? ?? tr('fp_tb_bonus');
                        final active = bonus['active'] as bool?   ?? true;
                        final summary = _bonusSummary(bonus);
                        return Card(
                          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          child: ListTile(
                            dense: true,
                            leading: Checkbox(
                              value: active,
                              onChanged: character == null
                                  ? null
                                  : (v) => _toggleBonus(character, i, v ?? false),
                            ),
                            title: Text(name,
                                style: TextStyle(
                                    decoration: active ? null : TextDecoration.lineThrough,
                                    color: active ? null : Colors.grey)),
                            subtitle: summary.isNotEmpty
                                ? Text(summary,
                                    style: TextStyle(
                                        fontSize: 10,
                                        color: active ? Colors.grey.shade600 : Colors.grey.shade400))
                                : null,
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline,
                                  size: 16, color: Colors.red),
                              onPressed: character == null
                                  ? null
                                  : () => _removeBonus(character, i),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  List<Map<String, dynamic>> _getBonuses(dynamic character) {
    if (character == null) return [];
    try {
      final data = (character as dynamic).toJson() as Map<String, dynamic>;
      final list = data['tempBonuses'];
      if (list is List) return list.cast<Map<String, dynamic>>();
    } catch (_) {}
    return [];
  }

  /// One-line summary of what a bonus entry does.
  String _bonusSummary(Map<String, dynamic> entry) {
    final bonuses = entry['bonuses'] as List? ?? [];
    if (bonuses.isEmpty) {
      // Legacy flat structure
      final cat = entry['category'] as String? ?? '';
      final tgt = entry['target']   as String? ?? '';
      final val = entry['value']    as String? ?? '';
      return '$cat $tgt $val';
    }
    return bonuses.map((b) {
      if (b is! Map) return '';
      final cat     = b['category']  as String? ?? '';
      final targets = (b['targets']  as List?)?.join('/') ?? b['target'] as String? ?? '';
      final formula = b['formula']   as String? ?? '';
      final type    = b['bonusType'] as String? ?? '';
      final typePart = type.isNotEmpty ? ' [$type]' : '';
      return '$cat $targets $formula$typePart';
    }).where((s) => s.isNotEmpty).join('  ·  ');
  }

  void _toggleBonus(dynamic character, int index, bool active) {
    try {
      final data = (character as dynamic).toJson() as Map<String, dynamic>;
      final list = data['tempBonuses'] as List?;
      if (list != null && index < list.length) {
        list[index]['active'] = active;
        (character as dynamic).notifyListeners();
        setState(() {});
      }
    } catch (_) {}
  }

  void _removeBonus(dynamic character, int index) {
    try {
      final data = (character as dynamic).toJson() as Map<String, dynamic>;
      final list = data['tempBonuses'] as List?;
      if (list != null && index < list.length) {
        list.removeAt(index);
        (character as dynamic).notifyListeners();
        setState(() {});
      }
    } catch (_) {}
  }

  // Category → available targets
  static const _kBonusTypes = {
    'COMBAT':  ['AC', 'BASEAB', 'TOHIT', 'DAMAGE', 'INITIATIVE'],
    'SAVE':    ['ALL', 'Fortitude', 'Reflex', 'Will'],
    'STAT':    ['STR', 'DEX', 'CON', 'INT', 'WIS', 'CHA'],
    'SKILL':   ['ALL'],
    'HP':      ['CURRENTMAX'],
  };
  static const _kBonusSubtypes = [
    'Morale', 'Luck', 'Competence', 'Circumstance', 'Insight',
    'Resistance', 'Sacred', 'Profane', 'Enhancement', 'Dodge',
    '', // untyped (stacks)
  ];

  void _showAddBonusDialog(BuildContext context, dynamic character) {
    final nameCtrl  = TextEditingController();
    final valueCtrl = TextEditingController(text: '2');
    String category  = 'COMBAT';
    String target    = 'AC';
    String bonusType = 'Morale';

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setS) {
          final targets = _kBonusTypes[category] ?? ['AC'];
          if (!targets.contains(target)) target = targets.first;
          return AlertDialog(
            title: Text(tr('fp_temp_addTemporaryBonus')),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: tr('fp_temp_sourceEGBlessBull'),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: category,
                        decoration: InputDecoration(labelText: tr('fp_temp_category'), border: const OutlineInputBorder(), isDense: true),
                        items: _kBonusTypes.keys.map((c) =>
                            DropdownMenuItem(value: c, child: Text(c))).toList(),
                        onChanged: (v) => setS(() { category = v!; target = _kBonusTypes[v]!.first; }),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: targets.contains(target) ? target : targets.first,
                        decoration: InputDecoration(labelText: tr('in_itmTarget'), border: const OutlineInputBorder(), isDense: true),
                        items: targets.map((t) =>
                            DropdownMenuItem(value: t, child: Text(t))).toList(),
                        onChanged: (v) => setS(() => target = v!),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: bonusType,
                        decoration: InputDecoration(labelText: tr('fp_temp_bonusType'), border: const OutlineInputBorder(), isDense: true),
                        items: _kBonusSubtypes.map((t) =>
                            DropdownMenuItem(value: t, child: Text(t.isEmpty ? tr('fp_temp_untypedStacks') : t))).toList(),
                        onChanged: (v) => setS(() => bonusType = v!),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 80,
                      child: TextField(
                        controller: valueCtrl,
                        keyboardType: const TextInputType.numberWithOptions(signed: true),
                        decoration: InputDecoration(labelText: tr('fp_temp_value'), border: const OutlineInputBorder(), isDense: true),
                      ),
                    ),
                  ]),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: Text(buttonText('in_cancel'))),
              ElevatedButton(
                onPressed: () {
                  if (nameCtrl.text.isNotEmpty) {
                    _addBonus(character, nameCtrl.text, category, target,
                        valueCtrl.text.replaceAll('+', ''), bonusType);
                    Navigator.pop(ctx);
                  }
                },
                child: Text(tr('in_add')),
              ),
            ],
          );
        },
      ),
    );
  }

  void _addBonus(dynamic character, String name, String category,
      String target, String value, String bonusType) {
    try {
      final data = (character as dynamic).toJson() as Map<String, dynamic>;
      final list = (data['tempBonuses'] ??= <Map<String, dynamic>>[]) as List;
      list.add({
        'name':      name,
        'rawSource': 'SPELL=$name',
        'active':    true,
        'bonuses': [
          {
            'category':  category,
            'targets':   [target],
            'formula':   value,
            'bonusType': bonusType,
          }
        ],
      });
      (character as dynamic).notifyListeners();
      setState(() {});
    } catch (_) {}
  }

  /// Collect TEMPBONUS entries from selected abilities.
  List<Map<String, dynamic>> _getAbilityTempBonuses(dynamic character, DataSet? dataset) {
    final result = <Map<String, dynamic>>[];
    if (character == null || dataset == null) return result;
    try {
      final data = (character as dynamic).toJson() as Map;
      final selected = data['selectedAbilities'] as Map? ?? {};
      final selectedObjects = <Ability>{};
      for (final e in selected.entries) {
        if (e.value is! List) continue;
        for (final k in e.value as List) {
          final ab = dataset.findSelectedAbility(e.key as String, k.toString());
          if (ab != null) selectedObjects.add(ab);
        }
      }
      for (final ab in selectedObjects) {
        final tbList = (ab as dynamic)
            .getSafeListFor(ListKey.getConstant<String>('TEMP_BONUS')) as List?;
        if (tbList == null || tbList.isEmpty) continue;
        final name = (ab as dynamic).getDisplayName() as String? ?? '';
        String desc = '';
        try { desc = (ab as dynamic).getString(StringKey.tempDescription) as String? ?? ''; } catch (_) {}
        result.add({'name': name, 'desc': desc, 'bonuses': tbList});
      }
    } catch (_) {}
    return result;
  }

  bool _isTempBonusActive(dynamic character, String name) {
    try {
      final data = (character as dynamic).toJson() as Map;
      final list = data['tempBonuses'] as List? ?? [];
      return list.any((b) => b is Map && b['name'] == name && (b['active'] as bool? ?? true));
    } catch (_) { return false; }
  }

  void _toggleAbilityTempBonus(dynamic character, Map<String, dynamic> tb, bool active) {
    try {
      final name = tb['name'] as String;
      final data = (character as dynamic).toJson() as Map<String, dynamic>;
      final list = (data['tempBonuses'] ??= <Map<String, dynamic>>[]) as List;
      list.removeWhere((b) => b is Map && b['name'] == name && (b['fromAbility'] == true));
      if (active) {
        final rawBonuses = tb['bonuses'] as List? ?? [];
        final subBonuses = <Map<String, dynamic>>[];
        for (final raw in rawBonuses) {
          if (raw is! String) continue;
          // Format: TBTARGET|CATEGORY|TARGET|VALUE[|TYPE=...]
          final parts = raw.split('|');
          if (parts.length < 4) continue;
          final category = parts[1];
          final targets  = parts[2].split(',').map((t) => t.trim()).toList();
          final formula  = parts[3];
          String bonusType = '';
          for (final p in parts.skip(4)) {
            if (p.toUpperCase().startsWith('TYPE=')) bonusType = p.substring(5);
          }
          subBonuses.add({
            'category':  category,
            'targets':   targets,
            'formula':   formula,
            'bonusType': bonusType,
          });
        }
        if (subBonuses.isNotEmpty) {
          list.add({
            'name':        name,
            'rawSource':   'FEAT=$name',
            'active':      true,
            'fromAbility': true,
            'bonuses':     subBonuses,
          });
        }
      }
      (character as dynamic).notifyListeners();
      setState(() {});
    } catch (_) {}
  }
}
