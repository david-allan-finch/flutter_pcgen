// Translation of pcgen.gui2.csheet.CharacterSheetPanel

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/facade/core/character_facade.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/character_text_export.dart';
import 'package:flutter_pcgen/src/io/freemarker/character_export_action.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';

/// Rendered character sheet panel.
/// Shows a formatted, printable-style character sheet using live character data.
class CharacterSheetPanel extends StatelessWidget {
  final dynamic character;
  const CharacterSheetPanel({super.key, required this.character});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: currentCharacter,
      builder: (context, char, _) {
        final target = char ?? character;
        if (target == null) {
          return const Center(child: Text('No character selected.'));
        }
        return _CharacterSheetView(character: target);
      },
    );
  }
}

class _CharacterSheetView extends StatelessWidget {
  final dynamic character;
  const _CharacterSheetView({required this.character});

  /// The shown character's own data set (FP-47).
  DataSet? get _ds => dataSetFor(character is CharacterFacade ? character as CharacterFacade : null);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = _data();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          _sheetHeader(context, theme, data),
          const SizedBox(height: 16),
          // Two-column layout: stats + saves on left, combat on right
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _statsCard(context, theme, data)),
              const SizedBox(width: 12),
              Expanded(child: _combatCard(context, theme, data)),
            ],
          ),
          const SizedBox(height: 12),
          // Class levels
          _classLevelsCard(context, theme, data),
          const SizedBox(height: 12),
          // Weapons
          _weaponsCard(context, theme, data),
          const SizedBox(height: 12),
          // Armor
          _armorCard(context, theme, data),
          const SizedBox(height: 12),
          // Skills (top 20 by rank)
          _skillsCard(context, theme, data),
          const SizedBox(height: 12),
          // Feats
          _featsCard(context, theme, data),
          const SizedBox(height: 12),
          // Companions
          _companionsCard(context, theme, data),
          const SizedBox(height: 16),
          // Export buttons
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.html),
                label: const Text('View HTML Sheet'),
                onPressed: character is CharacterFacadeImpl
                    ? () => _exportAndOpen(context, character as CharacterFacadeImpl)
                    : null,
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.copy),
                label: const Text('Copy Text Sheet'),
                onPressed: character is CharacterFacadeImpl
                    ? () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Use File > Export for full clipboard export'),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      }
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _exportAndOpen(BuildContext ctx, CharacterFacadeImpl pc) async {
    try {
      final dataset = dataSetFor(pc);
      final action = CharacterExportAction(pc, dataset: dataset);
      final path = await action.exportToTempFile();
      if (!ctx.mounted) return;
      ScaffoldMessenger.of(ctx).showSnackBar(
        SnackBar(
          content: Text('HTML sheet saved to $path'),
          action: SnackBarAction(
            label: 'Open',
            onPressed: () async {
              // Open in default browser using platform shell command
              final uri = Uri.file(path);
              if (Platform.isWindows) {
                await Process.run('explorer', [uri.toFilePath(windows: true)]);
              } else if (Platform.isMacOS) {
                await Process.run('open', [path]);
              } else {
                await Process.run('xdg-open', [path]);
              }
            },
          ),
          duration: const Duration(seconds: 8),
        ),
      );
    } catch (e) {
      if (!ctx.mounted) return;
      ScaffoldMessenger.of(ctx).showSnackBar(
        SnackBar(content: Text('Export failed: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Map<String, dynamic> _data() {
    try { return (character as dynamic).toJson() as Map<String, dynamic>; }
    catch (_) { return {}; }
  }

  String _name() {
    try { return (character as dynamic).getName() as String? ?? '(unnamed)'; } catch (_) { return '(unnamed)'; }
  }

  Widget _sheetHeader(BuildContext context, ThemeData theme, Map data) {
    final raceRef = _tryGet(() => (character as dynamic).getRaceRef());
    final raceName = _tryGet(() => raceRef?.get()?.getDisplayName()) as String? ?? '—';
    final classes = _tryGet(() => (character as dynamic).getClassLevelSummary()) as String? ?? '—';
    final level = _tryGet(() => (character as dynamic).getTotalCharacterLevel()) as int? ?? 0;
    final hp = _tryGet(() => (character as dynamic).getHP()) as int? ?? 0;
    final align = _tryGet(() => (character as dynamic).getAlignmentKey()) as String? ?? '—';

    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_name(),
                style: theme.textTheme.headlineSmall?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text('$classes  •  Level $level  •  $raceName  •  $align',
                style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer)),
            Text('HP: $hp',
                style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer,
                    fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _statsCard(BuildContext context, ThemeData theme, Map data) {
    final baseScores = data['statScores'] as Map? ?? {};
    const statOrder = ['STR', 'DEX', 'CON', 'INT', 'WIS', 'CHA'];

    // Use the facade's getModTotal / getEffectiveScore which reads from the
    // bonus accumulator — correct for all game systems.
    final dataset = _ds;
    final statObjects = dataset?.stats ?? [];

    int _effectiveTotal(String abbr) {
      try {
        final stat = statObjects.firstWhere((s) => s.getKeyName() == abbr);
        return (character as dynamic).getEffectiveScore(stat) as int? ?? 10;
      } catch (_) {
        return (baseScores[abbr] as num?)?.toInt() ?? 10;
      }
    }

    // Compute saves using class progressions.
    final classLevels = data['classLevels'] as List? ?? [];
    final counts = <String, int>{};
    for (final l in classLevels) {
      if (l is Map) {
        final k = l['classKey'] as String? ?? '';
        counts[k] = (counts[k] ?? 0) + 1;
      }
    }

    int _computeSave(String saveName, String statAbb) {
      final total = _effectiveTotal(statAbb);
      final statMod = ((total - 10) / 2).floor();
      if (dataset == null) return statMod;
      double base = 0;
      bool hasGood = false;
      for (final entry in counts.entries) {
        final cls = dataset.classes
            .where((c) => c.getKeyName() == entry.key)
            .firstOrNull;
        final isGood = cls?.isSaveGood(saveName) ?? false;
        if (isGood) {
          base += entry.value / 2;
          if (!hasGood) { base += 2; hasGood = true; }
        } else {
          base += entry.value / 3;
        }
      }
      return base.floor() + statMod;
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('ABILITY SCORES', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Table(
              columnWidths: const {
                0: FlexColumnWidth(2),
                1: FlexColumnWidth(1),
                2: FlexColumnWidth(1),
                3: FlexColumnWidth(1),
              },
              children: [
                TableRow(children: [
                  const Text('', style: TextStyle(fontSize: 10)),
                  const Text('Base', style: TextStyle(fontSize: 10, color: Colors.grey)),
                  const Text('Total', style: TextStyle(fontSize: 10, color: Colors.grey)),
                  const Text('Mod', style: TextStyle(fontSize: 10, color: Colors.grey)),
                ]),
                ...statOrder.map((s) {
                  final base = (baseScores[s] as num?)?.toInt() ?? 10;
                  final total = _effectiveTotal(s);
                  final bonus = total - base;
                  final mod = ((total - 10) / 2).floor();
                  return TableRow(children: [
                    Padding(padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(s, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                    Padding(padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text('$base', style: const TextStyle(fontSize: 12))),
                    Padding(padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text('$total',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: bonus > 0 ? Colors.blue.shade700
                                  : bonus < 0 ? Colors.orange.shade700 : null,
                            ))),
                    Padding(padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(mod >= 0 ? '+$mod' : '$mod',
                            style: TextStyle(
                              fontSize: 12,
                              color: mod >= 0 ? Colors.green.shade700 : Colors.red,
                              fontWeight: FontWeight.bold,
                            ))),
                  ]);
                }),
              ],
            ),
            const Divider(),
            Text('SAVING THROWS', style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            _saveRow('Fort', _computeSave('Fortitude', 'CON')),
            _saveRow('Ref',  _computeSave('Reflex',    'DEX')),
            _saveRow('Will', _computeSave('Will',      'WIS')),
          ],
        ),
      ),
    );
  }

  Widget _saveRow(String label, int val) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 1),
    child: Row(children: [
      SizedBox(width: 36, child: Text(label, style: const TextStyle(fontSize: 12))),
      Text(val >= 0 ? '+$val' : '$val',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
    ]),
  );

  Widget _combatCard(BuildContext context, ThemeData theme, Map data) {
    // Read from the facade (accumulator-backed) where possible
    final babRaw = _tryGet(() => (character as dynamic).getBAB());
    final bab    = babRaw is int ? babRaw : int.tryParse(babRaw?.toString().split('/').first ?? '0') ?? 0;
    final babStr = _babSequence(bab);
    final ac     = _tryGet(() => (character as dynamic).getAC())          as int? ?? 10;
    final init   = _tryGet(() => (character as dynamic).getInitiative())  as int? ?? 0;
    final hp     = _tryGet(() => (character as dynamic).getHP())          as int? ?? 0;
    final fort   = _tryGet(() => (character as dynamic).getFortSave())    as int? ?? 0;
    final ref    = _tryGet(() => (character as dynamic).getRefSave())     as int? ?? 0;
    final will   = _tryGet(() => (character as dynamic).getWillSave())    as int? ?? 0;

    // Movement speeds from race
    final raceSpeeds = Map<String, dynamic>.from(data['raceSpeeds'] as Map? ?? {});
    // Add BONUS:MOVEADD bonuses to base speeds
    final moveBonuses = _tryGet(() => (character as dynamic).getMovementBonuses())
        as Map<String, int>? ?? {};
    for (final entry in moveBonuses.entries) {
      final cur = (raceSpeeds[entry.key] as num?)?.toInt() ?? 0;
      if (cur > 0 || entry.value != 0) raceSpeeds[entry.key] = cur + entry.value;
    }
    final speedStr = raceSpeeds.isEmpty ? '' : raceSpeeds.entries
        .map((e) => '${e.key} ${e.value} ft.')
        .join(', ');

    // DR / SR from accumulator
    final drList = _tryGet(() => (character as dynamic).getDRList()) as List<String>? ?? const [];
    final srVal  = _tryGet(() => (character as dynamic).getSR())     as int? ?? 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('COMBAT', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            _combatRow('AC',         '$ac'),
            _combatRow('BAB',        babStr),
            _combatRow('Initiative', init >= 0 ? '+$init' : '$init'),
            _combatRow('HP',         '$hp'),
            _combatRow('Fort / Ref / Will',
                '${fort >= 0 ? '+' : ''}$fort  /  ${ref >= 0 ? '+' : ''}$ref  /  ${will >= 0 ? '+' : ''}$will'),
            if (speedStr.isNotEmpty) _combatRow('Speed', speedStr),
            if (drList.isNotEmpty)   _combatRow('DR', drList.join(', ')),
            if (srVal > 0)           _combatRow('SR', '$srVal'),
            const Divider(),
            Text('GEAR', style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            ...((data['gear'] as List?)?.take(5) ?? []).map((g) =>
                Text('• ${g["name"]} ×${g["qty"] ?? 1}',
                    style: const TextStyle(fontSize: 11))),
            if ((data['gear'] as List? ?? []).length > 5)
              Text('...and ${(data['gear'] as List).length - 5} more',
                  style: const TextStyle(fontSize: 11, color: Colors.grey)),
          ],
        ),
      ),
    );
  }

  Widget _combatRow(String label, String val) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 1),
    child: Row(children: [
      SizedBox(width: 90, child: Text(label, style: const TextStyle(fontSize: 12))),
      Text(val, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
    ]),
  );

  Widget _classLevelsCard(BuildContext context, ThemeData theme, Map data) {
    final levels = data['classLevels'] as List? ?? [];
    if (levels.isEmpty) return const SizedBox.shrink();

    // Counts per class + total HP from levels
    final counts = <String, int>{};
    int hpFromLevels = 0;
    for (final l in levels) {
      if (l is Map) {
        final name = l['className'] as String? ?? '?';
        counts[name] = (counts[name] ?? 0) + 1;
        hpFromLevels += (l['hp'] as num?)?.toInt() ?? 0;
      }
    }

    // Add CON modifier per level (from character)
    int conMod = 0;
    try {
      conMod = _tryGet(() => (character as dynamic).getModTotal(
        _ds?.stats.firstWhere(
          (s) => s.getKeyName().toUpperCase() == 'CON',
          orElse: () => throw Exception(),
        ),
      )) as int? ?? 0;
    } catch (_) {}
    final maxHp = (hpFromLevels + conMod * levels.length).clamp(levels.length, 9999);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('CLASS LEVELS', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                ...counts.entries.map((e) => Chip(
                  label: Text('${e.key} ${e.value}',
                      style: const TextStyle(fontSize: 12)),
                )),
                if (maxHp > 0)
                  Chip(
                    avatar: const Icon(Icons.favorite, size: 14, color: Colors.red),
                    label: Text('Max HP: $maxHp',
                        style: const TextStyle(fontSize: 12,
                            fontWeight: FontWeight.bold)),
                    backgroundColor: Colors.red.shade50,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Compute class skill names from class levels + dataset.
  Set<String> _classSkillNames(Map data, dynamic dataset) {
    final names = <String>{};
    if (dataset == null) return names;
    final classLevels = data['classLevels'] as List? ?? [];
    final counts = <String>{};
    for (final l in classLevels) {
      if (l is Map) { final k = l['classKey'] as String?; if (k != null) counts.add(k); }
    }
    try {
      for (final cls in (dataset as dynamic).classes as List) {
        if (!counts.contains((cls as dynamic).getKeyName())) continue;
        final cskills = (cls as dynamic)
            .getSafeListFor(ListKey.getConstant<String>('CLASS_SKILLS')) as List?;
        if (cskills != null) {
          for (final s in cskills) { if (s is String) names.add(s.toLowerCase()); }
        }
      }
    } catch (_) {}
    return names;
  }

  Widget _skillsCard(BuildContext context, ThemeData theme, Map data) {
    final dataset = _ds;
    final skills = (dataset?.skills ?? []);
    if (skills.isEmpty) return const SizedBox.shrink();

    final ranks = data['skillRanks'] as Map? ?? {};
    final statScores = data['statScores'] as Map? ?? {};
    final classSkills = _classSkillNames(data, dataset);

    final rows = <_SkillRow>[];
    for (final skill in skills) {
      final name  = skill.getDisplayName() as String;
      final key   = name.toLowerCase();
      final rank  = ((ranks[name] ?? ranks[key]) as num?)?.toInt() ?? 0;

      String statAbb = 'INT';
      try {
        final ks = (skill as dynamic).getString(StringKey.keystatFormula) as String?;
        if (ks != null && ks.length >= 3) statAbb = ks.substring(0, 3).toUpperCase();
      } catch (_) {}

      final statTotal  = (statScores[statAbb] as num?)?.toInt() ?? 10;
      final statMod    = ((statTotal - 10) / 2).floor();
      final isClass    = classSkills.contains(key) || classSkills.contains(name);
      final csBonus    = (isClass && rank > 0) ? 3 : 0;
      int miscBonus    = 0;
      int rankBonus    = 0;
      try { miscBonus  = _tryGet(() => (character as dynamic).getSkillMiscBonus(name)) as int? ?? 0; } catch (_) {}
      try { rankBonus  = _tryGet(() => (character as dynamic).getSkillRankBonus(name)) as int? ?? 0; } catch (_) {}
      // FP-22: the armour check penalty, as the skills tab adds it.
      int acp = 0;
      try { acp = _tryGet(() => (character as dynamic).getSkillArmorCheck(skill)) as int? ?? 0; } catch (_) {}
      final effectiveRank = rank + rankBonus;
      final total      = effectiveRank + statMod + csBonus + miscBonus + acp;

      rows.add(_SkillRow(name: name, total: total, stat: statAbb,
          statMod: statMod, ranks: rank, rankBonus: rankBonus, isClass: isClass));
    }

    // Only show skills where the character has actually spent ranks (or has a rank bonus).
    final displayRows = rows.where((r) => r.ranks > 0 || r.rankBonus > 0).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    if (displayRows.isEmpty) return const SizedBox.shrink();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('SKILLS', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Table(
              columnWidths: const {
                0: FlexColumnWidth(3),
                1: FixedColumnWidth(20),
                2: FixedColumnWidth(42),
                3: FixedColumnWidth(40),
                4: FixedColumnWidth(30),
                5: FixedColumnWidth(36),
              },
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              children: [
                TableRow(
                  decoration: BoxDecoration(color: theme.highlightColor),
                  children: [
                    _th('Skill'), _th('CS'), _th('Total'), _th('Ranks'),
                    _th('Stat'), _th('Mod'),
                  ],
                ),
                for (final r in displayRows)
                  TableRow(
                    decoration: r.ranks > 0
                        ? BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme.primary
                                .withValues(alpha: 0.04))
                        : null,
                    children: [
                      _td(r.name),
                      _tdC(r.isClass ? '✓' : '', color: Colors.green.shade700),
                      _tdC(r.total >= 0 ? '+${r.total}' : '${r.total}',
                          bold: r.ranks > 0),
                      _tdC('${r.ranks}${r.rankBonus > 0 ? "+${r.rankBonus}" : ""}',
                          color: r.ranks > 0 || r.rankBonus > 0 ? Colors.blue.shade700 : Colors.grey),
                      _td(r.stat),
                      _td(r.statMod >= 0 ? '+${r.statMod}' : '${r.statMod}'),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // Slots that are inherently weapon positions — show regardless of TYPE.
  static const _weaponSlots = {'Primary Hand', 'Off Hand', 'Both Hands', 'Natural-Primary', 'Natural-Secondary'};
  static const _naturalAttackSlots = {'Natural-Primary', 'Natural-Secondary'};

  Widget _weaponsCard(BuildContext context, ThemeData theme, Map data) {
    final dataset = _ds;
    final equippedSlots = data['equippedSlots'] as Map? ?? {};
    final weapons = <_WeaponEntry>[];

    int bab = 0, strMod = 0, dexMod = 0;
    int tohitMelee = 0, tohitRanged = 0, damageMelee = 0, damageRanged = 0;
    try { bab          = (character as dynamic).getBABAsInt()                              as int? ?? 0; } catch (_) {}
    try { strMod       = _tryGet(() => (character as dynamic).getStatModByAbb('STR'))      as int? ?? 0; } catch (_) {}
    try { dexMod       = _tryGet(() => (character as dynamic).getStatModByAbb('DEX'))      as int? ?? 0; } catch (_) {}
    try { tohitMelee   = _tryGet(() => (character as dynamic).getTohitBonusMelee())        as int? ?? 0; } catch (_) {}
    try { tohitRanged  = _tryGet(() => (character as dynamic).getTohitBonusRanged())       as int? ?? 0; } catch (_) {}
    try { damageMelee  = _tryGet(() => (character as dynamic).getDamageBonusMelee())       as int? ?? 0; } catch (_) {}
    try { damageRanged = _tryGet(() => (character as dynamic).getDamageBonusRanged())      as int? ?? 0; } catch (_) {}
    final gearRaw = data['gear'] as List? ?? [];

    // Build gear lookup maps (keyed by the original name-derived gear key,
    // which is unique per item even when two items share the same base type).
    final keyToName     = <String, String>{};         // gearKey → display name
    final keyToDsKey    = <String, String>{};         // gearKey → dataset key
    final keyToBaseItem = <String, String>{};         // gearKey → base item key
    final keyToEqmods   = <String, List<String>>{};   // gearKey → EQMOD key list
    final keyToEqmodArgs = <String, Map<String, String>>{}; // gearKey → EQMOD args
    for (final g in gearRaw) {
      if (g is! Map) continue;
      final k  = g['key']      as String? ?? '';
      final n  = g['name']     as String? ?? '';
      final b  = g['baseItem'] as String? ?? '';
      final ds = g['dsKey']    as String? ?? '';
      if (k.isNotEmpty) {
        if (n.isNotEmpty)  keyToName[k]    = n;
        if (ds.isNotEmpty) keyToDsKey[k]   = ds;
        if (b.isNotEmpty)  keyToBaseItem[k] = b;
        final em = g['eqmods'];
        if (em is List) keyToEqmods[k] = em.cast<String>();
        final ea = g['eqmodArgs'];
        if (ea is Map) keyToEqmodArgs[k] = Map<String, String>.from(ea.map(
            (k2, v2) => MapEntry(k2.toString().toUpperCase(), v2.toString())));
      }
    }
    final gear = gearRaw.whereType<Map>().cast<Map<String, dynamic>>().toList();

    // Collect weapon candidates: hand/natural slots + carried items + containers.
    // Maps gearKey → slot label.
    final weaponCandidates = <String, String>{};
    for (final entry in equippedSlots.entries) {
      final slot = entry.key as String;
      final key  = entry.value as String?;
      if (key == null || key.isEmpty) continue;
      weaponCandidates[key] = slot;
    }
    // Carried items — show if they are weapon type.
    for (final carriedKey in (data['carriedItems'] as List? ?? [])) {
      if (carriedKey is String && carriedKey.isNotEmpty &&
          !weaponCandidates.containsKey(carriedKey)) {
        weaponCandidates[carriedKey] = 'Carried';
      }
    }
    // Weapons inside hand-slot containers (e.g. Glove of Storing).
    try {
      final containers = (data['containerContents'] as Map? ?? {})
          .cast<String, List<dynamic>>();
      for (final cEntry in containers.entries) {
        final containerName = cEntry.key;
        final containerSlot = equippedSlots.entries
            .where((e) => (_gearNameForKey(gear, e.value as String? ?? '')) == containerName)
            .map((e) => e.key as String)
            .firstOrNull;
        if (containerSlot == null) continue;
        for (final itemName in cEntry.value) {
          final key = gear
              .where((g) => g['name'] == itemName)
              .map((g) => g['key'] as String? ?? '')
              .firstOrNull ?? '';
          if (key.isNotEmpty) weaponCandidates[key] = 'in $containerName';
        }
      }
    } catch (_) {}

    for (final entry in weaponCandidates.entries) {
      final key  = entry.key;
      final slot = entry.value;

      // Look up the dataset item. Use dsKey (resolved base type) first, then
      // fall back to the raw gear key, then the baseItem name.
      dynamic item;
      if (dataset != null) {
        final dsKey = keyToDsKey[key] ?? key;
        for (final e in dataset.equipment as List) {
          if ((e as dynamic).getKeyName() == dsKey) { item = e; break; }
        }
        if (item == null && dsKey != key) {
          for (final e in dataset.equipment as List) {
            if ((e as dynamic).getKeyName() == key) { item = e; break; }
          }
        }
        if (item == null) {
          final base = keyToBaseItem[key] ?? '';
          if (base.isNotEmpty) {
            for (final e in dataset.equipment as List) {
              if ((e as dynamic).getKeyName() == base) { item = e; break; }
            }
          }
        }
      }

      // Determine whether this is a weapon via TYPE list.
      final typeList = <String>[];
      if (item != null) {
        try {
          final tl = (item as dynamic).getSafeListFor(ListKey.getConstant<String>('TYPE')) as List?;
          if (tl != null) for (final t in tl) { if (t is String) typeList.add(t.toUpperCase()); }
        } catch (_) {}
      }
      final isWeaponByType  = typeList.any((t) => t == 'WEAPON' || t.endsWith('WEAPON'));
      final isWeaponBySlot  = _weaponSlots.contains(slot);
      if (!isWeaponByType && !isWeaponBySlot) continue;

      // Use actual gear entry name (not base-item name) for display.
      final displayName = keyToName[key] ?? (item != null ? (item as dynamic).getDisplayName() as String? ?? key : key);

      // Compute EQMOD bonuses to attack and damage (e.g. PLUS3W → +3/+3)
      final eqmodList = keyToEqmods[key] ?? [];
      final eqArgs    = keyToEqmodArgs[key] ?? {};
      final bowstrRating = int.tryParse(eqArgs['BOWSTR'] ?? '') ?? 0;
      final (eqTohit, eqDamage) = _eqmodBonuses(eqmodList, dataset,
          strMod: strMod, bowstrRating: bowstrRating);

      String dmg = '—', critStr = '20', wield = 'Melee';
      bool isRanged = false;
      if (item != null) {
        try { dmg = (item as dynamic).getDamageString() as String? ?? '—'; } catch (_) {}
        try {
          final critR = (item as dynamic).getCritRange() as int? ?? 1;
          final critM = (item as dynamic).getCritMult()  as String? ?? '';
          final thrRange = critR <= 1 ? '20' : '${21 - critR}–20';
          critStr = critM.isNotEmpty ? '$thrRange / $critM' : thrRange;
        } catch (_) {}
        isRanged = typeList.contains('RANGED');
      }

      // Natural attacks are always proficient — no prof check needed.
      bool proficient = _naturalAttackSlots.contains(slot);
      if (!proficient) {
        try {
          final weaponName = keyToName[key] ?? key;
          proficient = (character as dynamic)
              .isWeaponProficientByName(typeList, weaponName) as bool? ?? true;
        } catch (_) { proficient = true; }
      }

      final atkMod  = isRanged ? dexMod : strMod;
      final nonprof = proficient ? 0 : -4;
      // Use melee or ranged specific tohit/damage bonuses (splits TOHIT.MELEE from ranged).
      final tohitBonus  = isRanged ? tohitRanged  : tohitMelee;
      final damageBonus = isRanged ? damageRanged : damageMelee;

      // BONUS:WEAPONPROF=<Type>|TOHIT and DAMAGE (e.g. Bracers of Archery)
      int weaponProfTohit = 0, weaponProfDamage = 0;
      try {
        for (final t in typeList) {
          weaponProfTohit  += (character as dynamic).getWeaponTypeTohitBonus(t)  as int? ?? 0;
          weaponProfDamage += (character as dynamic).getWeaponTypeDamageBonus(t) as int? ?? 0;
        }
      } catch (_) {}

      // PBS short-range bonus (BONUS:COMBAT|TOHIT-SHORTRANGE / DAMAGE-SHORTRANGE)
      // Always include for ranged weapons since sheet shows close-range attack.
      int shortRangeTohit = 0, shortRangeDamage = 0;
      if (isRanged) {
        try {
          shortRangeTohit  = (character as dynamic).getShortRangeTohitBonus()  as int? ?? 0;
          shortRangeDamage = (character as dynamic).getShortRangeDamageBonus() as int? ?? 0;
        } catch (_) {}
      }

      final atkBonus = bab + atkMod + tohitBonus + nonprof + eqTohit + weaponProfTohit + shortRangeTohit;
      final atkParts = <String>[];
      if (bab >= 6) {
        int b = bab;
        while (b > 0) {
          final a = b + (atkBonus - bab);
          atkParts.add('${a >= 0 ? '+' : ''}$a');
          b -= 5;
        }
      } else {
        atkParts.add('${atkBonus >= 0 ? '+' : ''}$atkBonus');
      }
      final atkStr   = '${atkParts.join('/')}${proficient ? '' : '*'}';
      // Ranged: no STR to damage unless composite bow (BOWSTR handled in eqDamage).
      final totalDmg = (isRanged ? 0 : strMod + damageBonus) +
                       eqDamage + weaponProfDamage + shortRangeDamage;
      final dmgSuffix = totalDmg > 0 ? '+$totalDmg' : (totalDmg < 0 ? '$totalDmg' : '');
      final dmgStr   = dmg.isNotEmpty && dmg != '—' ? '$dmg$dmgSuffix' : '—';

      wield = isRanged ? 'Ranged' : 'Melee';

      weapons.add(_WeaponEntry(
        slot: slot,
        name: displayName,
        attack: atkStr,
        damage: dmgStr,
        crit: critStr,
        wield: wield,
      ));
    }

    // Natural attacks from race chain
    try {
      final natAttacks = (character as dynamic).getNaturalAttacks() as List<String>? ?? [];
      for (final entry in natAttacks) {
        final parts = entry.split(':');
        if (parts.length >= 3) {
          final natAtk = bab + strMod;
          weapons.add(_WeaponEntry(
            slot: 'Natural',
            name: '${parts[0]} (×${parts[1]})',
            attack: '${natAtk >= 0 ? '+' : ''}$natAtk',
            damage: parts[2],
            crit: '20 / ×2',
            wield: 'Natural',
          ));
        }
      }
    } catch (_) {}

    if (weapons.isEmpty) return const SizedBox.shrink();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('WEAPONS', style: theme.textTheme.titleSmall),
            if (!weapons.every((w) => w.slot == 'Natural'))
              const Text('* non-proficient (−4 penalty)',
                  style: TextStyle(fontSize: 10, color: Colors.grey)),
            const SizedBox(height: 6),
            Table(
              columnWidths: const {
                0: FlexColumnWidth(2.5),
                1: FlexColumnWidth(1.8),
                2: FlexColumnWidth(1.8),
                3: FlexColumnWidth(1.5),
                4: FlexColumnWidth(1.2),
              },
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              children: [
                TableRow(
                  decoration: BoxDecoration(color: theme.highlightColor),
                  children: [
                    _th('Name'), _th('Attack'), _th('Damage'),
                    _th('Crit'), _th('Type'),
                  ],
                ),
                for (final w in weapons)
                  TableRow(children: [
                    _td(w.name),
                    _tdC(w.attack, bold: true),
                    _td(w.damage),
                    _td(w.crit),
                    _td(w.wield),
                  ]),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _armorCard(BuildContext context, ThemeData theme, Map data) {
    final dataset = _ds;
    if (dataset == null) return const SizedBox.shrink();

    final equippedSlots = data['equippedSlots'] as Map? ?? {};
    const armorSlots = ['Armor', 'Off Hand']; // shield in off hand
    final armors = <_ArmorEntry>[];

    final armorKeyToBase = <String, String>{};
    for (final g in (data['gear'] as List? ?? [])) {
      if (g is Map) {
        final k = g['key'] as String? ?? '';
        final b = g['baseItem'] as String? ?? '';
        if (k.isNotEmpty && b.isNotEmpty) armorKeyToBase[k] = b;
      }
    }

    for (final slot in armorSlots) {
      final key = equippedSlots[slot] as String?;
      if (key == null) continue;
      var item = dataset.equipment.where((e) => e.getKeyName() == key).firstOrNull;
      if (item == null) {
        final base = armorKeyToBase[key] ?? '';
        if (base.isNotEmpty) item = dataset.equipment.where((e) => e.getKeyName() == base).firstOrNull;
      }
      if (item == null) continue;
      if (!item.isArmor() && !item.isShield()) continue;

      int acBonus = 0;
      try {
        final bonuses = item.getSafeListFor(
            ListKey.getConstant<ParsedBonus>('PARSED_BONUS')) as List?;
        if (bonuses != null) {
          for (final b in bonuses) {
            if (b is ParsedBonus && b.category == 'COMBAT' &&
                b.targets.any((t) => t.toUpperCase() == 'AC')) {
              acBonus += int.tryParse(b.formula) ?? 0;
            }
          }
        }
      } catch (_) {}

      armors.add(_ArmorEntry(
        slot: slot,
        name: item.getDisplayName(),
        acBonus: acBonus,
        maxDex: item.getMaxDex(),
        acp: item.getAcCheck(),
        spellFail: item.getSpellFailure(),
      ));
    }

    if (armors.isEmpty) return const SizedBox.shrink();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('ARMOR & SHIELDS', style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
            Table(
              columnWidths: const {
                0: FlexColumnWidth(2),
                1: FixedColumnWidth(55),
                2: FixedColumnWidth(55),
                3: FixedColumnWidth(50),
                4: FixedColumnWidth(55),
              },
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              children: [
                TableRow(
                  decoration: BoxDecoration(color: theme.highlightColor),
                  children: [
                    _th('Name'), _th('AC Bonus'), _th('Max DEX'),
                    _th('ACP'), _th('Spell Fail'),
                  ],
                ),
                for (final a in armors)
                  TableRow(children: [
                    _td(a.name),
                    _td('+${a.acBonus}'),
                    _td(a.maxDex != null ? '${a.maxDex}' : '—'),
                    _td(a.acp < 0 ? '${a.acp}' : '—'),
                    _td(a.spellFail > 0 ? '${a.spellFail}%' : '—'),
                  ]),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _gearNameForKey(List<Map<String, dynamic>> gear, String key) {
    try { return gear.firstWhere((g) => g['key'] == key)['name'] as String; }
    catch (_) { return key; }
  }

  /// Returns (tohit bonus, damage bonus) from EQMOD entries on a gear item.
  /// Handles PLUS1W–PLUS5W, masterwork, BOWSTR (composite bow STR damage),
  /// and falls back to reading BONUS:WEAPON tokens from the dataset EqMod object.
  static (int, int) _eqmodBonuses(List<String> eqmods, dynamic dataset,
      {int strMod = 0, int bowstrRating = 0}) {
    int tohit = 0, damage = 0;
    // First pass: find BOWSTR rating from eqmods list (it strips the |arg).
    // The arg was lost at parse time; we use the passed-in bowstrRating instead.
    for (final key in eqmods) {
      // Enhancement bonus from key name: PLUS1W, PLUS2W, etc.
      final plusMatch = RegExp(r'^PLUS(\d+)W$', caseSensitive: false).firstMatch(key);
      if (plusMatch != null) {
        final n = int.tryParse(plusMatch.group(1)!) ?? 0;
        tohit  += n;
        damage += n;
        continue;
      }
      // Masterwork: +1 attack only
      if (key.toUpperCase() == 'MWORKW') { tohit += 1; continue; }
      // BOWSTR: composite bow adds min(strMod, bowstrRating) to damage.
      // bowstrRating is passed in (extracted from the EQMOD arg).
      if (key.toUpperCase() == 'BOWSTR') {
        final bowDmg = bowstrRating > 0
            ? (strMod < bowstrRating ? strMod : bowstrRating)
            : strMod;
        damage += bowDmg > 0 ? bowDmg : 0;
        continue;
      }

      // For other EQMODs, look them up in the dataset and read BONUS:WEAPON tokens.
      if (dataset == null) continue;
      try {
        // Use a loop instead of .firstOrNull: extensions aren't visible at runtime
        // on dynamic iterable results.
        final equipment = ((dataset as dynamic).equipment as List<dynamic>?) ?? <dynamic>[];
        dynamic eqmod;
        for (final e in equipment) {
          if ((e as dynamic).getKeyName() == key) { eqmod = e; break; }
        }
        if (eqmod == null) continue;
        final bonuses = (eqmod as dynamic)
            .getSafeListFor(ListKey.getConstant<ParsedBonus>('PARSED_BONUS')) as List?;
        if (bonuses == null) continue;
        for (final b in bonuses) {
          if (b is! ParsedBonus || b.category != 'WEAPON') continue;
          final val = int.tryParse(b.formula) ?? 0;
          if (val == 0) continue;
          for (final t in b.targets) {
            final tu = t.toUpperCase();
            if (tu == 'TOHIT')  tohit  += val;
            if (tu == 'DAMAGE') damage += val;
          }
        }
      } catch (_) {}
    }
    return (tohit, damage);
  }

  static Widget _th(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 4),
        child: Text(text,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11,
                color: Colors.grey)),
      );

  static Widget _td(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
        child: Text(text, style: const TextStyle(fontSize: 11)),
      );

  static Widget _tdC(String text, {Color? color, bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
        child: Text(text,
            style: TextStyle(
                fontSize: 11,
                color: color,
                fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
      );

  Widget _featsCard(BuildContext context, ThemeData theme, Map data) {
    final dataset = _ds;
    final selected = data['selectedAbilities'] as Map? ?? {};
    final featKeys = (selected['FEAT'] as List?)?.cast<String>() ?? [];
    final others = <String, List<String>>{};
    for (final entry in selected.entries) {
      if (entry.key != 'FEAT' && entry.value is List) {
        final list = (entry.value as List).cast<String>();
        if (list.isNotEmpty) others[entry.key as String] = list;
      }
    }
    if (featKeys.isEmpty && others.isEmpty) return const SizedBox.shrink();

    // Look up ability object by key for description/benefit
    dynamic lookupAbility(String category, String storedKey) {
      if (dataset == null) return null;
      try {
        return dataset.findSelectedAbility(category, storedKey);
      } catch (_) { return null; }
    }

    Widget featRow(String category, String storedKey) {
      final pipe = storedKey.indexOf('|');
      final base = pipe > 0 ? storedKey.substring(0, pipe) : storedKey;
      final choice = pipe > 0 ? storedKey.substring(pipe + 1) : '';
      final ab = lookupAbility(category, base);
      String displayName = base;
      String? desc, benefit;
      try {
        displayName = (ab as dynamic).getDisplayName() as String? ?? base;
        desc    = (ab as dynamic).getString(StringKey.description) as String?;
        benefit = (ab as dynamic).getString(StringKey.benefit) as String?;
      } catch (_) {}
      final title = choice.isNotEmpty ? '$displayName ($choice)' : displayName;

      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            if (benefit != null && benefit.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2, left: 8),
                child: Text(benefit, style: const TextStyle(fontSize: 11)),
              )
            else if (desc != null && desc.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2, left: 8),
                child: Text(desc, style: const TextStyle(fontSize: 11)),
              ),
          ],
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (featKeys.isNotEmpty) ...[
              Text('FEATS (${featKeys.length})', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              ...featKeys.map((k) => featRow('FEAT', k)),
            ],
            for (final entry in others.entries) ...[
              if (featKeys.isNotEmpty || entry.key != others.keys.first)
                const Divider(),
              Text('${entry.key.toUpperCase()} (${entry.value.length})',
                  style: theme.textTheme.titleSmall),
              const SizedBox(height: 6),
              ...entry.value.map((k) => featRow(entry.key, k)),
            ],
          ],
        ),
      ),
    );
  }

  /// Convert stored ability key (possibly "Key|AppliedTo") to display string.
  String _displayAbility(String stored) {
    final sep = stored.indexOf('|');
    if (sep < 0) return stored;
    return '${stored.substring(0, sep)} (${stored.substring(sep + 1)})';
  }

  Widget _companionsCard(BuildContext context, ThemeData theme, Map data) {
    final companions = data['companions'] as List? ?? [];
    if (companions.isEmpty) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('COMPANIONS', style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
            for (final c in companions)
              if (c is Map)
                Text('${c["name"] ?? "?"} — ${c["type"] ?? ""}',
                    style: const TextStyle(fontSize: 11)),
          ],
        ),
      ),
    );
  }

  String _babSequence(int bab) {
    if (bab <= 0) return '+0';
    if (bab < 6) return '+$bab';
    final attacks = <String>[];
    int cur = bab;
    while (cur > 0) { attacks.add('+$cur'); cur -= 5; }
    return attacks.join('/');
  }

  dynamic _tryGet(dynamic Function() fn) {
    try { return fn(); } catch (_) { return null; }
  }
}

// ---------------------------------------------------------------------------
// Simple data classes for weapon/armor rows
// ---------------------------------------------------------------------------

class _SkillRow {
  final String name, stat;
  final int total, statMod, ranks, rankBonus;
  final bool isClass;
  const _SkillRow({
    required this.name, required this.total, required this.stat,
    required this.statMod, required this.ranks, required this.isClass,
    this.rankBonus = 0,
  });
}

class _WeaponEntry {
  final String slot, name, attack, damage, crit, wield;
  const _WeaponEntry({
    required this.slot, required this.name, required this.attack,
    required this.damage, required this.crit, required this.wield,
  });
}

class _ArmorEntry {
  final String slot, name;
  final int acBonus, acp, spellFail;
  final int? maxDex;
  const _ArmorEntry({
    required this.slot, required this.name,
    required this.acBonus, required this.acp,
    required this.spellFail, this.maxDex,
  });
}
