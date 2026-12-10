// Copyright James Dempsey, 2010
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
// Translation of pcgen.gui2.tabs.SpellsInfoTab

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/description.dart';
import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/gui2/ui_text.dart';
import 'package:flutter_pcgen/src/core/analysis/output_name_formatting.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/spell/spell.dart';
import 'package:flutter_pcgen/src/core/spell/spell_lists.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/core/spell/prepared_spells.dart';

// ---------------------------------------------------------------------------
// Colours used to distinguish spell classes in the tree
// ---------------------------------------------------------------------------
const _kClassColors = [
  Colors.blue, Colors.purple, Colors.teal, Colors.orange,
  Colors.indigo, Colors.green, Colors.red, Colors.brown,
];

Color _classColor(int index) => _kClassColors[index % _kClassColors.length];

class SpellsInfoTab extends StatefulWidget {
  const SpellsInfoTab({super.key});

  @override
  State<SpellsInfoTab> createState() => SpellsInfoTabState();
}

class SpellsInfoTabState extends State<SpellsInfoTab>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _search = TextEditingController();
  bool _showOtherClasses = false;

  void setCharacter(dynamic character) => setState(() {});

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<DataSet?>(
      valueListenable: loadedDataSet,
      builder: (context, dataset, _) {
        return ValueListenableBuilder(
          valueListenable: currentCharacter,
          builder: (context, character, _) {
            return Column(
              children: [
                TabBar(
                  controller: _tabController,
                  tabs: [
                    Tab(text: tr('fp_spell_known')),
                    Tab(text: tr('fp_spell_prepared')),
                    Tab(text: tr('fp_spell_available')),
                    Tab(text: tr('fp_spell_innate')),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildKnownTab(character, dataset),
                      _buildPreparedTab(character, dataset),
                      _buildAvailableTab(character, dataset),
                      _buildInnateTab(character),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ==========================================================================
  // Known tab — character's spells grouped by class then level
  // ==========================================================================

  Widget _buildKnownTab(dynamic character, DataSet? dataset) {
    if (character == null) {
      return Center(child: Text(tr('fp_spell_noCharacterSelected')));
    }

    final charClasses = _charSpellclasses(character, dataset);
    final known = _getSpellList(character, 'knownSpells');

    // Build per-class spell map: className → level → spells
    // Use the 'class' field stored when the spell was added; fall back to
    // matching against the dataset spell class list.
    final byClass = <String, Map<int, List<Map<String, dynamic>>>>{};

    for (final sp in known) {
      final name  = sp['name'] as String? ?? '';
      final level = (sp['level'] as num?)?.toInt() ?? 0;
      String cls  = sp['class'] as String? ?? '';

      if (cls.isEmpty) {
        // Legacy entry without class field — match to first character class
        if (dataset != null) {
          final dsSpell = _findSpellInDataset(dataset, name);
          if (dsSpell != null) {
            for (final cc in charClasses) {
              if (spellLevelForClass(dsSpell, cc.key, cc.name) != null) { cls = cc.name; break; }
            }
          }
        }
        if (cls.isEmpty && charClasses.isNotEmpty) cls = charClasses.first.name;
        if (cls.isEmpty) cls = tr('in_other');
      }

      ((byClass[cls] ??= {})[level] ??= []).add(sp);
    }

    // Order: character's classes first (in class order), then others
    final ordered = <String>[
      ...charClasses.map((c) => c.name).where(byClass.containsKey),
      ...byClass.keys.where((k) => !charClasses.any((c) => c.name == k)).toList()..sort(),
    ];

    return Column(
      children: [
        _buildSlotSummary(character, dataset, charClasses),
        const Divider(height: 1),
        if (known.isEmpty)
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.auto_stories, size: 48, color: Colors.grey.shade300),
                  const SizedBox(height: 8),
                  Text(tr('fp_spell_noKnownSpells'),
                      style: const TextStyle(color: Colors.grey, fontStyle: FontStyle.italic)),
                  const SizedBox(height: 4),
                  Text(tr('fp_spell_useTheAvailableTabTo'),
                      style: const TextStyle(color: Colors.grey, fontSize: 12)),
                ],
              ),
            ),
          )
        else
          Expanded(
            child: ListView(
              children: [
                for (int ci = 0; ci < ordered.length; ci++)
                  _knownClassNode(
                    character, dataset, ordered[ci],
                    byClass[ordered[ci]]!,
                    _classColorFor(charClasses, ordered[ci], ci),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Color _classColorFor(List<_SpellClass> charClasses, String name, int fallbackIndex) {
    final idx = charClasses.indexWhere((c) => c.name == name);
    return idx >= 0 ? _classColor(idx) : Colors.grey;
  }

  Widget _knownClassNode(
    dynamic character,
    DataSet? dataset,
    String className,
    Map<int, List<Map<String, dynamic>>> byLevel,
    Color color,
  ) {
    final total = byLevel.values.fold(0, (s, l) => s + l.length);
    final levels = byLevel.keys.toList()..sort();

    return ExpansionTile(
      initiallyExpanded: true,
      tilePadding: const EdgeInsets.symmetric(horizontal: 12),
      title: Row(children: [
        Icon(Icons.auto_stories, size: 14, color: color),
        const SizedBox(width: 6),
        Text(className,
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: color)),
        const SizedBox(width: 8),
        Text(tr(total == 1 ? 'fp_spell_countOne' : 'fp_spell_count', [total]),
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
      ]),
      children: [
        for (final lvl in levels)
          _knownLevelNode(character, dataset, className, lvl, byLevel[lvl]!, color),
      ],
    );
  }

  Widget _knownLevelNode(
    dynamic character,
    DataSet? dataset,
    String className,
    int level,
    List<Map<String, dynamic>> spells,
    Color color,
  ) {
    final label = level == 0 ? tr('fp_spell_cantrips') : tr('fp_spell_levelN', [level]);
    return ExpansionTile(
      initiallyExpanded: true,
      tilePadding: const EdgeInsets.only(left: 32, right: 12),
      title: Text('$label  (${spells.length})',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500,
              color: color.withValues(alpha: 0.85))),
      children: spells.map((sp) {
        final name = sp['name'] as String? ?? '';
        int dc = 0;
        // FP-86: the class's DC (was INT's: Fria 13 + level, Java 19 + level).
        try { dc = (character as dynamic).getSpellSaveDC(level, className) as int? ?? 0; } catch (_) {}
        final dsSpell = _findSpellInDataset(dataset, name);
        return ListTile(
          dense: true,
          contentPadding: const EdgeInsets.only(left: 52, right: 8),
          leading: CircleAvatar(
            radius: 10,
            backgroundColor: color.withValues(alpha: 0.15),
            child: Text('$level',
                style: TextStyle(fontSize: 9,
                    color: color, fontWeight: FontWeight.bold)),
          ),
          title: Text(_shownName(dsSpell, name), style: const TextStyle(fontSize: 12)),
          subtitle: dc > 0
              ? Text(tr('fp_spell_dc0', [dc]),
                  style: TextStyle(fontSize: 10, color: Colors.grey.shade600))
              : null,
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (dsSpell != null)
              IconButton(
                icon: Icon(Icons.info_outline, size: 16, color: color.withValues(alpha: 0.7)),
                tooltip: tr('fp_spell_spellDetails'),
                onPressed: () => _showSpellDetail(context, dsSpell, character: character, classKey: className),
              ),
            IconButton(
              icon: Icon(Icons.playlist_add, size: 16, color: color),
              tooltip: tr('fp_spell_prepare'),
              onPressed: () => _prepare(character, name, sp['key'] as String?, className, level),
            ),
            // FP-89: a spell known from the class's whole list (or its
            // domain) is not the character's own entry: no Remove.
            if (sp['auto'] != true)
              IconButton(
                icon: const Icon(Icons.remove_circle_outline, size: 16, color: Colors.red),
                tooltip: tr('in_remove'),
                onPressed: () => _removeFromList(character, 'knownSpells', name),
              ),
          ]),
          onTap: dsSpell != null
              ? () => _showSpellDetail(context, dsSpell, character: character, classKey: className)
              : null,
        );
      }).toList(),
    );
  }

  // ==========================================================================
  // Prepared tab (FP-68 point 3; Java's Prepared Spells tab): the prepared
  // lists, each by class and spell level, prepared count against the spells
  // per day; a spell is prepared from the Known or Available tab.
  // ==========================================================================

  void _prepare(dynamic character, String name, String? key, String cls, int level) {
    try {
      (character as dynamic).prepareSpell(name: name, key: key, cls: cls, level: level);
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(tr('fp_spell_prepared01', [name, cls])),
        duration: const Duration(seconds: 1),
      ));
    } catch (_) {}
  }

  void _unprepare(dynamic character, Map<String, dynamic> sp) {
    try {
      (character as dynamic).unprepareSpell(
          name: sp['name'] as String? ?? '',
          cls: sp['class'] as String? ?? '',
          level: (sp['level'] as num?)?.toInt() ?? 0,
          book: sp['book'] as String? ?? defaultPreparedBook);
      setState(() {});
    } catch (_) {}
  }

  Widget _buildPreparedTab(dynamic character, DataSet? dataset) {
    if (character == null) {
      return Center(child: Text(tr('fp_spell_noCharacterSelected')));
    }
    final c = character as dynamic;
    final Map<String, Map<String, Map<int, List<Map<String, dynamic>>>>> tree = c.getPreparedTree();
    final charClasses = _charSpellclasses(character, dataset);
    List<int> slotsOf(String cls) => (c.getSpellsPerDay(cls) as List).cast<int>();

    if (tree.isEmpty) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.menu_book, size: 48, color: Colors.grey),
          const SizedBox(height: 8),
          Text(tr('fp_spell_noPreparedSpells'),
              style: const TextStyle(color: Colors.grey, fontStyle: FontStyle.italic)),
          const SizedBox(height: 4),
          Text(tr('fp_spell_usePrepareOnTheKnown'),
              style: const TextStyle(color: Colors.grey, fontSize: 12)),
        ]),
      );
    }
    return ListView(children: [
      for (final book in tree.entries)
        ExpansionTile(
          initiallyExpanded: true,
          tilePadding: const EdgeInsets.symmetric(horizontal: 12),
          title: Row(children: [
            const Icon(Icons.menu_book, size: 14),
            const SizedBox(width: 6),
            Text(book.key, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          ]),
          children: [
            for (final (ci, cls) in book.value.entries.indexed)
              ExpansionTile(
                initiallyExpanded: true,
                tilePadding: const EdgeInsets.only(left: 24, right: 12),
                title: Text(cls.key.isEmpty ? tr('fp_spell_other') : cls.key,
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12,
                        color: _classColorFor(charClasses, cls.key, ci))),
                children: [
                  for (final lvl in (cls.value.keys.toList()..sort()))
                    _preparedLevelNode(
                      character, dataset, book.key, cls.key, lvl, cls.value[lvl]!,
                      c.getPreparedCount(cls: cls.key, level: lvl, book: book.key) as int,
                      () {
                        final s = slotsOf(cls.key);
                        return lvl < s.length ? s[lvl] : null;
                      }(),
                      _classColorFor(charClasses, cls.key, ci),
                    ),
                ],
              ),
          ],
        ),
    ]);
  }

  Widget _preparedLevelNode(dynamic character, DataSet? dataset, String book, String cls, int level,
      List<Map<String, dynamic>> spells, int used, int? perDay, Color color) {
    final label = level == 0 ? tr('fp_spell_cantrips') : tr('fp_spell_levelN', [level]);
    final over = perDay != null && used > perDay;
    return ExpansionTile(
      initiallyExpanded: true,
      tilePadding: const EdgeInsets.only(left: 40, right: 12),
      title: Text(perDay != null ? tr('fp_spell_levelUsedPerDay', [label, used, perDay]) : '$label  ($used)',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500,
              color: over ? Colors.red : color.withValues(alpha: 0.85))),
      children: [
        for (final sp in spells)
          ListTile(
            dense: true,
            contentPadding: const EdgeInsets.only(left: 60, right: 8),
            title: Text(_shownName(_findSpellInDataset(dataset, sp['name'] as String? ?? ''),
                    sp['name'] as String? ?? ''),
                style: const TextStyle(fontSize: 12)),
            subtitle: ((sp['times'] as num?)?.toInt() ?? 1) > 1
                ? Text(tr('fp_spell_times', [sp['times']]),
                    style: TextStyle(fontSize: 10, color: Colors.grey.shade600))
                : null,
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                icon: Icon(Icons.add_circle_outline, size: 16, color: color),
                tooltip: tr('fp_spell_prepareOnceMore'),
                onPressed: () => _prepareMore(character, sp),
              ),
              IconButton(
                icon: const Icon(Icons.remove_circle_outline, size: 16, color: Colors.red),
                tooltip: tr('fp_spell_removeOne'),
                onPressed: () => _unprepare(character, sp),
              ),
            ]),
          ),
      ],
    );
  }

  void _prepareMore(dynamic character, Map<String, dynamic> sp) {
    try {
      (character as dynamic).prepareSpell(
          name: sp['name'] as String? ?? '',
          key: sp['key'] as String?,
          cls: sp['class'] as String? ?? '',
          level: (sp['level'] as num?)?.toInt() ?? 0,
          book: sp['book'] as String? ?? defaultPreparedBook);
      setState(() {});
    } catch (_) {}
  }

  // ==========================================================================
  // Available tab — spells organised by the character's spellcasting classes
  // ==========================================================================

  Widget _buildAvailableTab(dynamic character, DataSet? dataset) {
    final allSpells = dataset?.spells ?? const [];
    final charClasses = _charSpellclasses(character, dataset);
    final query = _search.text.trim().toLowerCase();

    // Build per-class spell trees for the character's classes
    // Map<className, Map<level, List<Spell>>>
    final myTrees = <String, Map<int, List<Spell>>>{};
    // Remaining spells for other classes (only when _showOtherClasses)
    final otherTrees = <String, Map<int, List<Spell>>>{};

    final myClassNames = charClasses.map((c) => c.name).toSet();

    // Track which spells have already been placed into a char-class tree
    // so duplicates don't appear in 'other' classes
    final placedSpellKeys = <String>{};

    // FP-89: an entry with a PRE counts when the character meets it.
    final qualifies = character is CharacterFacadeImpl ? character.spellEntryQualifies : null;
    for (final spell in allSpells) {
      final spellName = spell.getDisplayName();
      if (query.isNotEmpty && !spellName.toLowerCase().contains(query)) continue;

      // FP-26: each CLASSES entry is one class at one level (Java's
      // ClassesToken); a class gets only the levels it can cast.
      bool placedInMine = false;
      for (final sc in charClasses) {
        final lvl = spellLevelForClass(spell, sc.key, sc.name, qualifies);
        if (lvl == null || lvl > sc.maxLevel) continue;
        ((myTrees[sc.name] ??= {})[lvl] ??= []).add(spell);
        placedInMine = true;
        placedSpellKeys.add(spell.getKeyName());
      }

      if (!placedInMine && _showOtherClasses) {
        for (final e in spell.getClassLevels()) {
          if (e.prereq != null || myClassNames.contains(e.classKey)) continue;
          ((otherTrees[e.classKey] ??= {})[e.level] ??= []).add(spell);
        }
      }
    }

    // Known spell names for checkmark display
    final knownNames = character != null
        ? <String, String>{}  // spellName → class it was added to
        : const <String, String>{};
    if (character != null) {
      for (final sp in _getSpellList(character, 'knownSpells')) {
        final n = (sp['name'] as String? ?? '').toLowerCase();
        final c = sp['class'] as String? ?? '';
        knownNames[n] = c;
      }
    }

    final otherClasses = otherTrees.keys.toList()..sort();

    if (allSpells.isEmpty) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.auto_stories, size: 48, color: Colors.grey.shade300),
          const SizedBox(height: 8),
          Text(tr('fp_spell_noSpellsLoaded'), style: const TextStyle(color: Colors.grey)),
          if (character != null) ...[
            const SizedBox(height: 16),
            ElevatedButton.icon(
              icon: const Icon(Icons.add),
              label: Text(tr('fp_spell_addSpellManually')),
              onPressed: () => _showAddSpellDialog(character, charClasses),
            ),
          ],
        ]),
      );
    }

    return Column(
      children: [
        // Toolbar
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: tr('fp_spell_searchSpells'),
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 8),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Checkbox(
                value: _showOtherClasses,
                onChanged: (v) => setState(() => _showOtherClasses = v ?? false),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
              Text(tr('fp_spell_showAllClasses'), style: const TextStyle(fontSize: 11)),
            ]),
            if (character != null) ...[
              const SizedBox(width: 4),
              TextButton.icon(
                icon: const Icon(Icons.add, size: 14),
                label: Text(tr('fp_spell_manual')),
                onPressed: () => _showAddSpellDialog(character, charClasses),
              ),
            ],
          ]),
        ),
        if (charClasses.isEmpty && character != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Text(
              tr('fp_spell_noSpellcastingClassesFoundFor'),
              style: TextStyle(color: Colors.orange.shade700, fontSize: 12),
            ),
          ),
        // Tree
        Expanded(
          child: ListView(
            children: [
              // Character's classes — prominently shown
              for (int ci = 0; ci < charClasses.length; ci++)
                if (myTrees.containsKey(charClasses[ci].name))
                  _availableClassNode(
                    character, charClasses[ci].name, myTrees[charClasses[ci].name]!,
                    knownNames, _classColor(ci), isCharClass: true,
                  ),
              // Other classes — optional secondary section
              if (_showOtherClasses && otherTrees.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 16, 12, 4),
                  child: Text(tr('fp_spell_otherClasses'),
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade600)),
                ),
                for (final cls in otherClasses)
                  _availableClassNode(
                    character, cls, otherTrees[cls]!,
                    knownNames, Colors.grey, isCharClass: false,
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _availableClassNode(
    dynamic character,
    String className,
    Map<int, List<Spell>> byLevel,
    Map<String, String> knownNames,
    Color color, {
    required bool isCharClass,
  }) {
    final total = byLevel.values.fold(0, (s, l) => s + l.length);
    final knownCount = byLevel.values.expand((l) => l)
        .where((s) => knownNames.containsKey(s.getDisplayName().toLowerCase()))
        .length;
    final levels = byLevel.keys.toList()..sort();

    return ExpansionTile(
      initiallyExpanded: isCharClass,
      tilePadding: const EdgeInsets.symmetric(horizontal: 12),
      title: Row(children: [
        Icon(isCharClass ? Icons.school : Icons.menu_book,
            size: 14, color: isCharClass ? color : Colors.grey.shade500),
        const SizedBox(width: 6),
        Text(className,
            style: TextStyle(
                fontWeight: isCharClass ? FontWeight.bold : FontWeight.normal,
                fontSize: 13,
                color: isCharClass ? color : Colors.grey.shade700)),
        const SizedBox(width: 8),
        Text(tr(knownCount > 0 ? 'fp_spell_countKnown' : 'fp_spell_count', [total, knownCount]),
            style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
      ]),
      children: [
        for (final lvl in levels)
          _availableLevelNode(character, className, lvl, byLevel[lvl]!,
              knownNames, color, isCharClass: isCharClass),
      ],
    );
  }

  Widget _availableLevelNode(
    dynamic character,
    String className,
    int level,
    List<Spell> spells,
    Map<String, String> knownNames,
    Color color, {
    required bool isCharClass,
  }) {
    final label = level == 0 ? tr('fp_spell_cantrips') : tr('fp_spell_levelN', [level]);
    final known = spells.where((s) =>
        knownNames.containsKey(s.getDisplayName().toLowerCase())).length;
    final sorted = List<Spell>.from(spells)
      ..sort((a, b) => a.getDisplayName().compareTo(b.getDisplayName()));

    return ExpansionTile(
      initiallyExpanded: isCharClass && level <= 1,
      tilePadding: const EdgeInsets.only(left: 32, right: 12),
      title: Text(
        known > 0 ? tr('fp_spell_labelCountKnown', [label, spells.length, known]) : '$label  (${spells.length})',
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500,
            color: isCharClass ? color.withValues(alpha: 0.85) : Colors.grey.shade600),
      ),
      children: sorted.map((spell) {
        final name       = spell.getDisplayName();
        final school     = spell.getString(StringKey.genre) ?? '';
        final lowerName  = name.toLowerCase();
        final isKnown    = knownNames.containsKey(lowerName);
        final knownClass = isKnown ? knownNames[lowerName] : null;
        final knownHere  = knownClass == className;

        return ListTile(
          dense: true,
          contentPadding: const EdgeInsets.only(left: 52, right: 8),
          leading: CircleAvatar(
            radius: 10,
            backgroundColor: isKnown
                ? (knownHere ? color.withValues(alpha: 0.2) : Colors.grey.shade200)
                : color.withValues(alpha: 0.08),
            child: Text('$level',
                style: TextStyle(
                    fontSize: 9,
                    color: isKnown ? (knownHere ? color : Colors.grey) : color,
                    fontWeight: FontWeight.bold)),
          ),
          title: Text(name,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: isKnown ? FontWeight.w600 : FontWeight.normal,
                  color: isKnown && !knownHere ? Colors.grey.shade500 : null)),
          subtitle: school.isNotEmpty
              ? Text(school,
                  style: const TextStyle(fontSize: 10, color: Colors.grey),
                  maxLines: 1, overflow: TextOverflow.ellipsis)
              : null,
          trailing: character == null
              ? null
              : isKnown
                  ? Tooltip(
                      message: knownHere
                          ? tr('fp_spell_knownAs0Spell', [className])
                          : tr('fp_spell_knownAs0Spell', [knownClass]),
                      child: Icon(Icons.check_circle,
                          size: 16,
                          color: knownHere ? color : Colors.grey.shade400),
                    )
                  : isCharClass
                      ? Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(
                            icon: Icon(Icons.playlist_add, size: 16, color: color),
                            tooltip: tr('fp_spell_prepare'),
                            visualDensity: VisualDensity.compact,
                            onPressed: () => _prepare(character, name,
                                spell.getKeyName(), className, level),
                          ),
                          _addButton(character, className, spell, level, color),
                        ])
                      : null,
          onTap: () => _showSpellDetail(context, spell,
              character: character, classKey: isCharClass ? className : null),
        );
      }).toList(),
    );
  }

  Widget _addButton(
    dynamic character,
    String className,
    Spell spell,
    int level,
    Color color,
  ) {
    return TextButton(
      style: TextButton.styleFrom(
          foregroundColor: color,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap),
      child: Text(tr('fp_spell_add'), style: const TextStyle(fontSize: 11)),
      onPressed: () {
        _addToList(character, 'knownSpells', {
          'name':  spell.getDisplayName(),
          'key':   spell.getKeyName(),
          'level': level,
          'class': className,
        });
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr('fp_spell_added0To1', [spell.getDisplayName(), className])),
          duration: const Duration(seconds: 1),
        ));
      },
    );
  }

  // ==========================================================================
  // Spell slots summary
  // ==========================================================================

  Widget _buildSlotSummary(
    dynamic character,
    DataSet? dataset,
    List<_SpellClass> charClasses,
  ) {
    if (charClasses.isEmpty) return const SizedBox.shrink();
    final slotData = _computeSlotSummary(character, dataset, charClasses);
    if (slotData.isEmpty) return const SizedBox.shrink();

    return ExpansionTile(
      initiallyExpanded: true,
      title: Text(tr('fp_spell_spellSlots'),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
      tilePadding: const EdgeInsets.symmetric(horizontal: 12),
      childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      children: slotData.asMap().entries
          .map((e) => _buildSlotRow(e.value, _classColor(e.key)))
          .toList(),
    );
  }

  Widget _buildSlotRow(_ClassSlotEntry entry, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.auto_stories, size: 12, color: color),
          const SizedBox(width: 4),
          Text(entry.className,
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: color)),
          const SizedBox(width: 8),
          Text(tr('fp_spell_0CL1BaseDC', [entry.spellStat, entry.casterLevel, entry.baseDc]),
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
        ]),
        const SizedBox(height: 2),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (int sl = 0; sl < entry.slots.length; sl++)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Column(children: [
                    Text(tr('fp_spell_sl0', [sl]),
                        style: const TextStyle(fontSize: 10, color: Colors.grey)),
                    Container(
                      // FP-89: room for "3+1".
                      constraints: const BoxConstraints(minWidth: 26),
                      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
                      decoration: BoxDecoration(
                          border: Border.all(
                              color: entry.slots[sl] > 0
                                  ? color.withValues(alpha: 0.4)
                                  : Colors.grey.shade300),
                          borderRadius: BorderRadius.circular(3),
                          color: entry.slots[sl] > 0
                              ? color.withValues(alpha: 0.08)
                              : null),
                      child: Text(entry.labels[sl],
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: entry.slots[sl] > 0
                                  ? color
                                  : Colors.grey.shade400)),
                    ),
                  ]),
                ),
            ],
          ),
        ),
      ]),
    );
  }

  List<_ClassSlotEntry> _computeSlotSummary(
    dynamic character,
    DataSet? dataset,
    List<_SpellClass> charClasses,
  ) {
    if (character == null || dataset == null) return [];

    final result = <_ClassSlotEntry>[];
    for (final sc in charClasses) {
      final cls = dataset.classes.where((c) => c.getKeyName() == sc.key).firstOrNull;
      if (cls == null) continue;
      // FP-68 review N3: worked out in the facade.
      final totalSlots = ((character as dynamic).getSpellsPerDay(sc.key) as List).cast<int>();
      if (totalSlots.isEmpty) continue;

      final spellStat = cls.getSpellStat();
      // FP-86 review N1/N2: the caster level and the DC are the facade's
      // alone (FP-197f: at least 1, as Java's tallyCasterlevelBonuses); the
      // tab showed the class level. No stat rule of the tab's own.
      final cl = (character as dynamic).getCasterLevel(cls.getKeyName()) as int;

      result.add(_ClassSlotEntry(
        className:   cls.getDisplayName(),
        spellStat:   spellStat.isEmpty ? '—' : spellStat,
        slots:       totalSlots,
        labels: [
          for (var sl = 0; sl < totalSlots.length; sl++)
            (character as dynamic).getCastString(cls.getKeyName(), sl) as String,
        ],
        casterLevel: cl,
        // FP-86: the facade's DC, as Java (was the stored score's modifier,
        // clamped to 0..10, with no bonuses).
        baseDc:      (character as dynamic).getSpellSaveDC(0, cls.getKeyName()) as int,
      ));
    }
    return result;
  }

  // ==========================================================================
  // Innate tab — racial / spell-like abilities
  // ==========================================================================

  Widget _buildInnateTab(dynamic character) {
    final entries = <_InnateEntry>[];
    try {
      final raw = (character as dynamic).getInnateSpells() as List<String>? ?? [];
      for (final line in raw) {
        final parts = line.split('|');
        if (parts.isEmpty) continue;
        String times = '—', cl = '—';
        final spells = <String>[];
        for (int i = 1; i < parts.length; i++) {
          final p = parts[i].trim();
          if (p.startsWith('TIMES=')) {
            times = p.substring(6);
          } else if (p.startsWith('CASTERLEVEL=')) {
            cl = p.substring(12);
          } else if (p.isNotEmpty) {
            final spellName = p.split(',').first.trim();
            if (spellName.isNotEmpty) spells.add(spellName);
          }
        }
        for (final spell in spells) {
          entries.add(_InnateEntry(spell: spell, timesPerDay: times, cl: cl));
        }
      }
    } catch (_) {}

    if (character == null) return Center(child: Text(tr('fp_spell_noCharacterSelected')));
    if (entries.isEmpty) {
      return Center(
        child: Text(tr('fp_spell_noInnateSpells'),
            style: const TextStyle(color: Colors.grey, fontStyle: FontStyle.italic)),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: entries.length,
      itemBuilder: (context, i) {
        final e = entries[i];
        return ListTile(
          dense: true,
          leading: CircleAvatar(
            radius: 14,
            backgroundColor: Colors.purple.shade50,
            child: Icon(Icons.auto_fix_high, size: 14, color: Colors.purple.shade600),
          ),
          title: Text(e.spell, style: const TextStyle(fontSize: 13)),
          subtitle: Text(tr('fp_spell_0DayCL1', [e.timesPerDay, e.cl]),
              style: const TextStyle(fontSize: 11)),
        );
      },
    );
  }

  // ==========================================================================
  // Helpers
  // ==========================================================================

  /// Returns the character's spellcasting classes with their levels and keys.
  List<_SpellClass> _charSpellclasses(dynamic character, DataSet? dataset) {
    if (character == null || dataset == null) return [];
    Map<String, dynamic> data = {};
    try { data = (character as dynamic).toJson() as Map<String, dynamic>; } catch (_) {}
    final classLevels = data['classLevels'] as List? ?? [];

    final counts = <String, int>{};
    for (final l in classLevels) {
      if (l is Map) {
        final k = l['classKey'] as String? ?? '';
        counts[k] = (counts[k] ?? 0) + 1;
      }
    }

    final result = <_SpellClass>[];
    for (final cls in dataset.classes) {
      final lvl = counts[cls.getKeyName()] ?? 0;
      if (lvl == 0 || !cls.hasSpells) continue;
      result.add(_SpellClass(
        key:   cls.getKeyName(),
        name:  cls.getDisplayName(),
        level: lvl,
        maxLevel: cls.maxSpellLevelAt(lvl),
      ));
    }
    return result;
  }

  Spell? _findSpellInDataset(DataSet? dataset, String name) {
    if (dataset == null) return null;
    final lower = name.toLowerCase();
    return dataset.spells
        .cast<Spell?>()
        .firstWhere(
            (s) => s?.getDisplayName().toLowerCase() == lower,
            orElse: () => null);
  }

  /// FP-89: a spell's name as the export prints it (its OUTPUTNAME, as
  /// Java's OutputNameFormatting.getOutputName), or [fallback].
  static String _shownName(Spell? spell, String fallback) =>
      spell == null ? fallback : OutputNameFormatting.getOutputName(spell);

  List<Map<String, dynamic>> _getSpellList(dynamic character, String key) {
    // FP-89: the known spells as the export lists them: the character's own
    // and those the class knows from its whole list.
    if (key == 'knownSpells' && character is CharacterFacadeImpl) {
      return character.getKnownSpellEntries();
    }
    try {
      final data = (character as dynamic).toJson() as Map<String, dynamic>;
      final list = data[key];
      if (list is List) return list.cast<Map<String, dynamic>>();
    } catch (_) {}
    return [];
  }

  void _addToList(dynamic character, String key, Map<String, dynamic> spell) {
    try {
      final data = (character as dynamic).toJson() as Map<String, dynamic>;
      final list = (data[key] ??= <Map<String, dynamic>>[]) as List;
      if (!list.any((s) => s['name'] == spell['name'] && s['class'] == spell['class'])) {
        list.add(spell);
        // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
        currentCharacter.notifyListeners();
        setState(() {});
      }
    } catch (_) {}
  }

  void _removeFromList(dynamic character, String key, String name) {
    try {
      final data = (character as dynamic).toJson() as Map<String, dynamic>;
      final list = data[key] as List?;
      if (list != null) {
        list.removeWhere((s) => s['name'] == name);
        // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
        currentCharacter.notifyListeners();
        setState(() {});
      }
    } catch (_) {}
  }

  void _showAddSpellDialog(dynamic character, List<_SpellClass> charClasses) {
    final nameController = TextEditingController();
    int level = 0;
    String cls = charClasses.isNotEmpty ? charClasses.first.name : tr('in_other');
    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setS) => AlertDialog(
          title: Text(tr('fp_spell_addSpellManually')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: tr('fp_spell_spellName'),
                  border: const OutlineInputBorder(),
                ),
                autofocus: true,
              ),
              const SizedBox(height: 12),
              if (charClasses.length > 1)
                DropdownButtonFormField<String>(
                  value: cls, // ignore: deprecated_member_use
                  decoration: InputDecoration(
                      labelText: tr('fp_spell_class'), border: const OutlineInputBorder()),
                  items: charClasses
                      .map((c) => DropdownMenuItem(value: c.name, child: Text(c.name)))
                      .toList(),
                  onChanged: (v) => setS(() => cls = v ?? cls),
                ),
              const SizedBox(height: 12),
              Row(children: [
                Text(tr('fp_spell_level')),
                DropdownButton<int>(
                  value: level,
                  items: List.generate(
                      10, (i) => DropdownMenuItem(value: i, child: Text('$i'))),
                  onChanged: (v) => setS(() => level = v ?? 0),
                ),
              ]),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(buttonText('in_cancel')),
            ),
            ElevatedButton(
              onPressed: () {
                if (nameController.text.isNotEmpty) {
                  _addToList(character, 'knownSpells', {
                    'name':  nameController.text.trim(),
                    'level': level,
                    'class': cls,
                  });
                  Navigator.pop(context);
                }
              },
              child: Text(tr('in_add')),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // Spell detail bottom sheet
  // ==========================================================================

  /// FP-89 part 2: the fields come from the facade's spellFields, as the
  /// export prints them, worked out at the caster level of [classKey] when
  /// the character has that class (else the text as written).
  void _showSpellDetail(BuildContext context, dynamic spell, {dynamic character, String? classKey}) {
    String strFor(StringKey k) {
      try { return (spell as dynamic).getString(k) as String? ?? ''; } catch (_) { return ''; }
    }
    final fields = character is CharacterFacadeImpl && spell is Spell
        ? character.spellFields(spell, classKey: classKey)
        : const <String, String>{};
    String field(String key, StringKey old) => fields[key] ?? strFor(old);

    final name       = (spell as dynamic).getDisplayName() as String? ?? '';
    final school     = strFor(StringKey.genre);
    final subSchool  = strFor(StringKey.setting);
    final descriptor = strFor(StringKey.dataFormat);
    final components = field('COMPONENTS', StringKey.spellComponents);
    final castTime   = field('CASTINGTIME', StringKey.duration);
    final duration   = field('DURATION', StringKey.help);
    final range      = field('RANGE', StringKey.itemcreate);
    final target     = field('TARGET', StringKey.targetArea);
    final saveInfo   = field('SAVEINFO', StringKey.convertName);
    final sr         = fields['SR'] ?? '';
    final effect     = fields['EFFECT'] ?? '';
    // FP-143: the DESC list, for the character when there is one.
    final desc = character is CharacterFacadeImpl && spell is Spell
        ? character.descriptionOf(spell)
        : Description.plainText(
            ((spell as dynamic).getSafeListFor(ListKey.getConstant<Description>('DESCRIPTION')) as List).cast<Description>(),
            name);
    final classEntries = <String>[
      if (spell is Spell)
        for (final e in spell.getClassLevels())
          '${e.classKey} ${e.level}${e.prereq == null ? '' : ' [${e.prereq}]'}',
    ];

    final schoolLine = [
      school,
      if (subSchool.isNotEmpty) '($subSchool)',
      if (descriptor.isNotEmpty) '[$descriptor]',
    ].join(' ');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.55,
        minChildSize: 0.3,
        maxChildSize: 0.9,
        expand: false,
        builder: (_, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            Center(
              child: Container(
                  width: 36, height: 4,
                  decoration: BoxDecoration(
                      color: Colors.grey.shade400,
                      borderRadius: BorderRadius.circular(2))),
            ),
            const SizedBox(height: 12),
            Text(name,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            if (schoolLine.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(schoolLine,
                    style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic,
                        color: Colors.grey.shade700)),
              ),
            const Divider(height: 20),
            _spellRow(tr('in_clClass'),    classEntries.take(8).join(', ')),
            _spellRow(tr('in_spellComponents'), components),
            _spellRow(tr('in_spellCastTime'),  castTime),
            _spellRow(tr('in_spellRange'),      range),
            _spellRow(tr('in_spellTarget'),     target),
            _spellRow(tr('in_spellDuration'),   duration),
            _spellRow(tr('in_spellSavingThrow'), saveInfo),
            _spellRow(tr('in_spellSpellResist'), sr),
            if (effect.isNotEmpty && effect != desc) _spellRow(tr('fp_spell_effect'), effect),
            if (desc.isNotEmpty) ...[
              const Divider(height: 20),
              Text(tr('in_descrip'),
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                      color: Colors.grey.shade700)),
              const SizedBox(height: 6),
              Text(desc, style: const TextStyle(fontSize: 13)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _spellRow(String label, String value) {
    if (value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
            width: 90,
            child: Text('$label:',
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w600))),
        Expanded(child: Text(value, style: const TextStyle(fontSize: 12))),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Data classes
// ---------------------------------------------------------------------------

class _SpellClass {
  final String key;
  final String name;
  final int level;
  /// The highest spell level the class casts at [level] (FP-26).
  final int maxLevel;
  const _SpellClass({required this.key, required this.name, required this.level,
      required this.maxLevel});
}

class _InnateEntry {
  final String spell, timesPerDay, cl;
  const _InnateEntry(
      {required this.spell, required this.timesPerDay, required this.cl});
}

class _ClassSlotEntry {
  final String className;
  final String spellStat;
  final List<int> slots;
  /// FP-89: each level's number as the export prints it (Java's
  /// SPELLLISTCAST, e.g. "3+1" with a domain slot).
  final List<String> labels;
  final int casterLevel;
  final int baseDc;
  const _ClassSlotEntry({
    required this.className,
    required this.spellStat,
    required this.slots,
    required this.labels,
    this.casterLevel = 0,
    this.baseDc = 10,
  });
}
