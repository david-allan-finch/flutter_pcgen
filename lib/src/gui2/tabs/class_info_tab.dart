// Translation of pcgen.gui2.tabs.ClassInfoTab

import 'package:flutter_pcgen/src/core/description.dart';
import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/core/sub_class.dart';

/// Tab for browsing available classes and managing character class levels.
class ClassInfoTab extends StatefulWidget {
  const ClassInfoTab({super.key});

  @override
  State<ClassInfoTab> createState() => ClassInfoTabState();
}

class ClassInfoTabState extends State<ClassInfoTab> {
  PCClass? _selected;
  // FP-153: Java ClassInfoTab's "Qualified" filter button (off at the
  // start). Before, a "PC Classes" filter on a Monster type in the widget.
  bool _qualifiedOnly = false;
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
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
            // FP-153: the classes and their qualification come from the facade
            // (Java DataSet.initLists and isQualifiedFor).
            final c = character is CharacterFacadeImpl ? character : null;
            return Row(
              children: [
                // Left: class browser
                SizedBox(
                  width: 220,
                  child: _buildList(c),
                ),
                const VerticalDivider(width: 1),
                // Right: detail + level management
                Expanded(child: _buildDetail(character, dataset)),
              ],
            );
          },
        );
      },
    );
  }

  // ---- Class browser --------------------------------------------------------

  String _classCategory(PCClass cls) {
    try {
      final tl = cls.getSafeListFor(ListKey.getConstant<String>('TYPE'));
      // Skip meta entries (RACETYPE:, RACESUBTYPE:, etc.) and split dot-separated types
      for (final entry in tl.cast<String>()) {
        if (entry.contains(':')) continue;
        final dot = entry.indexOf('.');
        final part = dot > 0 ? entry.substring(0, dot) : entry;
        if (part.isNotEmpty) return part;
      }
    } catch (_) {}
    return 'Other';
  }

  Widget _buildList(CharacterFacadeImpl? c) {
    final classes = c?.availableClasses() ?? const <PCClass>[];
    final query = _search.text.trim().toLowerCase();
    var filtered = classes;
    if (c != null && _qualifiedOnly) filtered = filtered.where(c.isQualifiedForClass).toList();
    if (query.isNotEmpty) {
      filtered = filtered.where((c) => c.getDisplayName().toLowerCase().contains(query)).toList();
    }

    // Group by TYPE category
    final grouped = <String, List<PCClass>>{};
    for (final cls in filtered) {
      grouped.putIfAbsent(_classCategory(cls), () => []).add(cls);
    }
    final categories = grouped.keys.toList()..sort();
    for (final cat in categories) {
      grouped[cat]!.sort((a, b) =>
          a.getDisplayName().toLowerCase().compareTo(b.getDisplayName().toLowerCase()));
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _search,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Filter classes…',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 6),
            FilterChip(
              label: const Text('Qualified', style: TextStyle(fontSize: 11)),
              selected: _qualifiedOnly,
              onSelected: (v) => setState(() => _qualifiedOnly = v),
              visualDensity: VisualDensity.compact,
              tooltip: 'Show only classes the character qualifies for',
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text('${filtered.length} classes in ${categories.length} types',
                style: Theme.of(context).textTheme.bodySmall),
          ),
        ),
        Expanded(
          child: classes.isEmpty
              ? const Center(child: Text('No classes loaded.'))
              : ListView.builder(
                  itemCount: categories.length,
                  itemBuilder: (context, ci) {
                    final cat = categories[ci];
                    final items = grouped[cat]!;
                    return ExpansionTile(
                      key: PageStorageKey('cls_$cat'),
                      initiallyExpanded: query.isNotEmpty || categories.length <= 4,
                      tilePadding: const EdgeInsets.symmetric(horizontal: 8),
                      title: Text(cat,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 13)),
                      trailing: Text('${items.length}',
                          style: const TextStyle(fontSize: 11, color: Colors.grey)),
                      children: items.map((cls) => ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.only(left: 28, right: 8),
                        selected: _selected == cls,
                        selectedTileColor: Theme.of(context)
                            .colorScheme.primaryContainer.withAlpha(80),
                        // FP-153: not qualified in red, as Java's QualifiedTreeCellRenderer.
                        title: Text(cls.getDisplayName(),
                            style: TextStyle(
                                fontSize: 12,
                                color: c == null || c.isQualifiedForClass(cls) ? null : Colors.red)),
                        onTap: () => setState(() => _selected = cls),
                      )).toList(),
                    );
                  },
                ),
        ),
      ],
    );
  }

  // ---- Class detail + level list --------------------------------------------

  Widget _buildDetail(dynamic character, DataSet? dataset) {
    final cls = _selected;

    // Always show current character levels on the right even without selection
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Class info card (top half)
        if (cls != null)
          _buildClassInfo(cls, character)
        else
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Select a class on the left to see details.',
                style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic)),
          ),
        const Divider(height: 1),
        // Level history (bottom half)
        Expanded(child: _buildLevelHistory(character, dataset)),
      ],
    );
  }

  Widget _buildClassInfo(PCClass cls, dynamic character) {
    String hd = '';
    String desc = '';
    String sourceShort = '';
    String abbrev = '';
    String classType = '';
    List<String> types = [];
    try {
      hd = cls.getHD();
      // FP-180: the DESC entries whose PREs pass, filled (Java getDescription);
      // FP-143: with no character, every entry (Description.plainText).
      desc = character is CharacterFacadeImpl
          ? character.descriptionOf(cls)
          : Description.plainText(Description.of(cls), cls.getDisplayName());
      sourceShort = cls.getString(StringKey.sourceShort) ??
          cls.getString(StringKey.sourceLong) ?? '';
      abbrev = cls.getString(StringKey.abbKr) ?? '';
      classType = cls.getString(StringKey.classType) ?? '';
      final typeList = cls.getSafeListFor(ListKey.getConstant<String>('TYPE'));
      types = typeList.cast<String>();
    } catch (_) {}

    int currentLevel = 0;
    if (character != null) {
      try {
        currentLevel = (character as dynamic).getClassLevel(cls) as int? ?? 0;
      } catch (_) {}
    }

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(cls.getDisplayName(),
                    style: Theme.of(context).textTheme.titleMedium),
              ),
              if (character != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ElevatedButton.icon(
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Add Level'),
                      onPressed: () => _addLevel(character, cls),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.remove, size: 16),
                      label: const Text('Remove'),
                      style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red),
                      onPressed: currentLevel == 0
                          ? null
                          : () => _removeLastLevel(character, cls),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 16,
            children: [
              if (abbrev.isNotEmpty) _chip('Abbr', abbrev),
              if (hd.isNotEmpty) _chip('HD', 'd$hd'),
              if (classType.isNotEmpty) _chip('Type', classType),
              _chip('Skill pts/lvl', '${cls.getSkillPtsPerLevel()}'),
              _chip('BAB', cls.getBabProgression().isEmpty ? '?' : cls.getBabProgression()),
              _chip('Fort', cls.isSaveGood('Fortitude') ? 'Good' : 'Poor'),
              _chip('Ref', cls.isSaveGood('Reflex') ? 'Good' : 'Poor'),
              _chip('Will', cls.isSaveGood('Will') ? 'Good' : 'Poor'),
              if (sourceShort.isNotEmpty) _chip('Source', sourceShort),
            ],
          ),
          if (desc.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(desc,
                  style: Theme.of(context).textTheme.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
            ),
        ],
      ),
    );
  }

  Widget _chip(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: RichText(
          text: TextSpan(
            style: DefaultTextStyle.of(context).style.copyWith(fontSize: 12),
            children: [
              TextSpan(
                  text: '$label: ',
                  style: const TextStyle(fontWeight: FontWeight.bold,
                      color: Colors.grey)),
              TextSpan(text: value),
            ],
          ),
        ),
      );

  // ---- Level history --------------------------------------------------------

  Widget _buildLevelHistory(dynamic character, DataSet? dataset) {
    if (character == null) {
      return const Center(
        child: Text('No character selected.',
            style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic)),
      );
    }

    List classLevels = [];
    try {
      classLevels =
          ((character as dynamic).toJson()['classLevels'] as List?) ?? [];
    } catch (_) {}

    if (classLevels.isEmpty) {
      return const Center(
        child: Text('No class levels yet.\nSelect a class and press Add Level.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic)),
      );
    }

    int maxHp = 0;
    try { maxHp = (character as dynamic).getMaxHP() as int? ?? 0; } catch (_) {}

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Row(
            children: [
              Text(
                'Class Levels  (${classLevels.length} total'
                '  •  Max HP: $maxHp)',
                style: const TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        // Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            children: const [
              SizedBox(width: 28, child: Text('#', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.grey))),
              Expanded(child: Text('Class', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.grey))),
              SizedBox(width: 60, child: Text('HP gained', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.grey), textAlign: TextAlign.center)),
              SizedBox(width: 48),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView.builder(
            itemCount: classLevels.length,
            itemBuilder: (context, i) {
              final level = classLevels[i];
              if (level is! Map) return const SizedBox.shrink();
              final className = level['className'] as String? ?? '?';
              final hp = level['hp'] as int? ?? 0;

              // Find class to get HD size for roll/max buttons
              final cls = dataset?.classes
                  .where((c) => c.getKeyName() == level['classKey'])
                  .firstOrNull;
              final hd = int.tryParse(cls?.getHD() ?? '') ?? 8;

              return Container(
                color: i.isEven ? Colors.black.withOpacity(0.02) : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 28,
                        child: Text('${i + 1}',
                            style: const TextStyle(
                                fontSize: 11, color: Colors.grey)),
                      ),
                      Expanded(
                        child: Text(className,
                            style: const TextStyle(fontSize: 12)),
                      ),
                      // Editable HP field
                      SizedBox(
                        width: 48,
                        child: _HPField(
                          // FP-44: one field per character, so uncommitted text never carries over.
                          key: ValueKey('hp_${identityHashCode(character)}_$i'),
                          value: hp,
                          min: 1,
                          max: hd,
                          onChanged: (v) {
                            try {
                              (character as dynamic).setLevelHP(i, v);
                              currentCharacter.notifyListeners();
                              setState(() {});
                            } catch (_) {}
                          },
                        ),
                      ),
                      // Roll and Max buttons
                      SizedBox(
                        width: 48,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Tooltip(
                              message: 'Max (d$hd = $hd)',
                              child: InkWell(
                                onTap: () {
                                  try {
                                    (character as dynamic).setLevelHP(i, hd);
                                    currentCharacter.notifyListeners();
                                    setState(() {});
                                  } catch (_) {}
                                },
                                child: const Padding(
                                  padding: EdgeInsets.all(4),
                                  child: Icon(Icons.arrow_upward, size: 14,
                                      color: Colors.green),
                                ),
                              ),
                            ),
                            Tooltip(
                              message: 'Roll d$hd',
                              child: InkWell(
                                onTap: () {
                                  try {
                                    final rolled = (character as dynamic)
                                        .rollLevelHP(i, hd) as int;
                                    currentCharacter.notifyListeners();
                                    setState(() {});
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Rolled d$hd: $rolled'),
                                        duration: const Duration(seconds: 1),
                                      ),
                                    );
                                  } catch (_) {}
                                },
                                child: const Padding(
                                  padding: EdgeInsets.all(4),
                                  child: Icon(Icons.casino, size: 14,
                                      color: Colors.blue),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // ---- Actions --------------------------------------------------------------

  /// The level button's action, for widget tests.
  @visibleForTesting
  void addLevelForTest(dynamic character, PCClass cls) => _addLevel(character, cls);

  void _addLevel(dynamic character, PCClass cls) {
    try {
      // FP-153: the facade checks the level as Java's validateAddLevel
      // (qualified, MAXLEVEL) and gives Java's message.
      String? refused;
      if (character is CharacterFacadeImpl) {
        refused = character.addClassLevel(cls);
      } else {
        (character as dynamic).addCharacterLevels([cls]);
      }
      if (refused != null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(refused)));
        }
        return;
      }
      currentCharacter.notifyListeners();
      setState(() {});
      if (character is CharacterFacadeImpl) _checkForSubClass(character, cls);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error adding level: $e')),
        );
      }
    }
  }

  /// FP-153 point 6: Java PCClass.setLevel runs
  /// SubClassApplication.checkForSubClass when level 1 is taken: one choice
  /// is taken as it is, several are asked (again while none is chosen and
  /// the class itself is not allowed), then a subclass with a COST asks for
  /// that many prohibited schools. The lists and checks are the facade's.
  Future<void> _checkForSubClass(CharacterFacadeImpl c, PCClass cls) async {
    final levels = [for (final l in (c.toJson()['classLevels'] as List?) ?? const []) if (l is Map && l['classKey'] == cls.getKeyName()) l];
    if (levels.length != 1) return;
    final choices = c.subClassChoices(cls);
    if (choices.isEmpty) return;
    PCClass? pick = choices.length == 1 ? choices.single : null;
    while (pick == null && mounted) {
      pick = await showDialog<PCClass>(
        context: context,
        barrierDismissible: c.baseClassAllowed(cls),
        builder: (d) => SimpleDialog(
          title: const Text('School of Specialization'),
          children: [
            for (final o in choices)
              SimpleDialogOption(onPressed: () => Navigator.pop(d, o), child: Text(o.getDisplayName())),
          ],
        ),
      );
      if (pick == null && c.baseClassAllowed(cls)) return;
    }
    if (pick == null) return;
    c.chooseSubClass(cls, pick);
    final n = c.prohibitCount(cls);
    final options = c.prohibitChoices(cls);
    while (n > 0 && options.length >= n && mounted) {
      final picked = <SubClass>[];
      if (!mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (d) => StatefulBuilder(
          builder: (d, setD) => AlertDialog(
            title: Text('Prohibited School(s): choose $n'),
            content: SizedBox(
              width: 320,
              child: ListView(shrinkWrap: true, children: [
                for (final o in options)
                  CheckboxListTile(
                    dense: true,
                    title: Text(o.getDisplayName()),
                    value: picked.contains(o),
                    onChanged: (v) => setD(() => v == true ? picked.add(o) : picked.remove(o)),
                  ),
              ]),
            ),
            actions: [
              TextButton(onPressed: picked.length == n ? () => Navigator.pop(d, true) : null, child: const Text('OK')),
            ],
          ),
        ),
      );
      if (ok == true && c.setProhibitedSchools(cls, picked) == null) break;
    }
    if (mounted) setState(() {});
  }

  void _removeLastLevel(dynamic character, PCClass cls) {
    try {
      // Remove the last level of this specific class
      final levels =
          ((character as dynamic).toJson()['classLevels'] as List?) ?? [];
      for (int i = levels.length - 1; i >= 0; i--) {
        final l = levels[i];
        if (l is Map && l['classKey'] == cls.getKeyName()) {
          levels.removeAt(i);
          break;
        }
      }
      currentCharacter.notifyListeners();
      setState(() {});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error removing level: $e')),
        );
      }
    }
  }
}

// ---------------------------------------------------------------------------
// Small editable HP field
// ---------------------------------------------------------------------------

class _HPField extends StatefulWidget {
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;
  const _HPField(
      {super.key,
      required this.value,
      required this.min,
      required this.max,
      required this.onChanged});

  @override
  State<_HPField> createState() => _HPFieldState();
}

class _HPFieldState extends State<_HPField> {
  late TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: '${widget.value}');
  }

  @override
  void didUpdateWidget(_HPField old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _ctrl.text = '${widget.value}';
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _commit() {
    final v = int.tryParse(_ctrl.text);
    if (v != null) widget.onChanged(v.clamp(widget.min, widget.max));
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _ctrl,
      keyboardType: TextInputType.number,
      textAlign: TextAlign.center,
      decoration: const InputDecoration(
        border: OutlineInputBorder(),
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      ),
      style: const TextStyle(fontSize: 12),
      onSubmitted: (_) => _commit(),
      onEditingComplete: _commit,
    );
  }
}
