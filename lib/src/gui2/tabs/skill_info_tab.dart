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
// Translation of pcgen.gui2.tabs.SkillInfoTab

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/gui2/ui_text.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/pc_stat.dart';
import 'package:flutter_pcgen/src/core/skill.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';

class SkillInfoTab extends StatefulWidget {
  const SkillInfoTab({super.key});

  /// FP-91 (FP-84 app check S3): the skills the tab lists, as Java's UI
  /// DataSet: those visible to the display (VISIBLE YES or DISPLAY, Java
  /// isVisibleTo(View.VISIBLE_DISPLAY)). VISIBLE:EXPORT skills, such as the
  /// RSRD's `Craft ~ Armorsmithing` lines named "Craft (Armorsmithing)", are
  /// for the sheet only; the tab listed each Craft sub-skill twice.
  /// FP-112: the names (key and display) of [skills] the character's
  /// facade calls class skills: CSKILL of every object it has (Pathfinder's
  /// come from abilities), TYPE=, ALL, LIST. The tab's C / CC marks and
  /// its class-skills filter use them as well as the classes' CSKILL.
  static Set<String> facadeClassSkills(dynamic character, Iterable<Skill> skills) {
    final out = <String>{};
    for (final s in skills) {
      try {
        if ((character as dynamic).isClassSkill(s.getKeyName()) == true) {
          out
            ..add(s.getKeyName())
            ..add(s.getDisplayName());
        }
      } catch (_) {}
    }
    return out;
  }

  static List<Skill> displaySkills(Iterable<Skill> skills) => [
        for (final s in skills)
          if (!const {'EXPORT', 'NO'}.contains(_visible(s))) s,
      ];

  static String _visible(Skill s) {
    try {
      return s.getSafeObject(CDOMObjectKey.getConstant<String>('VISIBLE')) ?? 'YES';
    } catch (_) {
      return 'YES';
    }
  }

  @override
  State<SkillInfoTab> createState() => SkillInfoTabState();
}

class SkillInfoTabState extends State<SkillInfoTab> {
  dynamic _character;
  final TextEditingController _search = TextEditingController();
  bool _classSkillsOnly = false;
  // Groups collapsed by default; user taps header to expand
  final Set<String> _expandedGroups = {};

  void setCharacter(dynamic character) => setState(() => _character = character);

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
            final skills = SkillInfoTab.displaySkills(dataset?.skills ?? const []);
            final stats = dataset?.stats ?? const [];
            final classes = dataset?.classes ?? const <PCClass>[];
            return _buildContent(character, skills, stats, classes);
          },
        );
      },
    );
  }

  Widget _buildContent(dynamic character, List<Skill> skills, List<PCStat> stats, List<PCClass> classes) {
    final query = _search.text.trim().toLowerCase();
    final classSkillNames = classSkillNamesFor(character, classes, skills);

    var filtered = query.isEmpty
        ? skills
        : skills.where((s) => s.getDisplayName().toLowerCase().contains(query)).toList();

    if (_classSkillsOnly) {
      filtered = filtered.where((s) =>
          classSkillNames.contains(s.getDisplayName()) ||
          classSkillNames.contains(s.getKeyName())).toList();
    }

    // FP-84: the facade's points, as Java (each level's gain as read or as
    // recalcSkillPointMod, the ranks at their cost). Review N1: the tab's own
    // pool and cost rules are gone.
    var pool = 0;
    var remaining = 0;
    try {
      pool = (character as dynamic).getSkillPointsGained() as int;
      remaining = (character as dynamic).getSkillPointsRemaining() as int;
    } catch (_) {}

    return Column(
      children: [
        // Header bar
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: tr('fp_skill_filterSkills'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              FilterChip(
                label: Text(tr('in_classString'), style: const TextStyle(fontSize: 12)),
                selected: _classSkillsOnly,
                onSelected: (v) => setState(() => _classSkillsOnly = v),
                visualDensity: VisualDensity.compact,
                tooltip: tr('fp_skill_showOnlyClassSkills'),
              ),
              const SizedBox(width: 8),
              if (character != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      tr('fp_skill_01PtsRemaining', [remaining, pool]),
                      style: TextStyle(
                        fontSize: 11,
                        color: remaining < 0
                            ? Colors.red.shade700
                            : Colors.grey.shade700,
                        fontWeight: remaining < 0 ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    Text(tr('fp_skill_cClassSkill1ptCC'),
                        style: TextStyle(fontSize: 10, color: Colors.grey.shade500)),
                  ],
                ),
            ],
          ),
        ),
        // Column headers
        _buildHeader(),
        const Divider(height: 1),
        // Skill rows (with collapsible groups for Craft/Knowledge/Perform/Profession)
        Expanded(
          child: skills.isEmpty
              ? Center(child: Text(tr('fp_skill_noSkillsLoaded')))
              : _buildSkillTree(character, filtered, stats, classSkillNames),
        ),
      ],
    );
  }

  // Returns the group key (e.g. "Craft", "Knowledge") for skills like
  // "Craft (Armorsmithing)", or null for ungrouped skills.
  static String? _groupKey(Skill skill) {
    final name = skill.getDisplayName();
    final paren = name.indexOf(' (');
    if (paren <= 0) return null;
    return name.substring(0, paren);
  }

  Widget _buildSkillTree(dynamic character, List<Skill> skills,
      List<PCStat> stats, Set<String> classSkillNames) {
    // Build ordered list of rows to display: ungrouped skills stay flat;
    // grouped skills are collapsed under a header by default.
    final rows = <Widget>[];
    int rowIndex = 0;

    // Group skills by prefix
    final groups = <String, List<Skill>>{};
    final ungrouped = <Skill>[];
    for (final s in skills) {
      final key = _groupKey(s);
      if (key != null) {
        groups.putIfAbsent(key, () => []).add(s);
      } else {
        ungrouped.add(s);
      }
    }

    // Ungrouped skills interleaved in original order
    for (final s in skills) {
      final key = _groupKey(s);
      if (key != null) {
        // First time we see this group → insert header
        final groupSkills = groups[key]!;
        if (groupSkills.first == s) {
          final isExpanded = _expandedGroups.contains(key);
          final isClassSkill = groupSkills.any((gs) =>
              classSkillNames.contains(gs.getDisplayName()) ||
              classSkillNames.contains(gs.getKeyName()));
          rows.add(_buildGroupHeader(key, groupSkills.length, isExpanded, isClassSkill));
          if (isExpanded) {
            for (final gs in groupSkills) {
              rows.add(Padding(
                padding: const EdgeInsets.only(left: 16),
                child: _buildRow(character, gs, stats, rowIndex.isEven, classSkillNames, indent: true),
              ));
              rowIndex++;
            }
          }
        }
      } else {
        rows.add(_buildRow(character, s, stats, rowIndex.isEven, classSkillNames));
        rowIndex++;
      }
    }

    return ListView(children: rows);
  }

  Widget _buildGroupHeader(String group, int count, bool expanded, bool isClassSkill) {
    return InkWell(
      onTap: () => setState(() {
        if (expanded) _expandedGroups.remove(group); else _expandedGroups.add(group);
      }),
      child: Container(
        color: Colors.grey.shade100,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(children: [
          Icon(expanded ? Icons.expand_less : Icons.expand_more,
              size: 16, color: Colors.grey.shade600),
          const SizedBox(width: 4),
          Text(group,
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: isClassSkill ? Colors.green.shade700 : Colors.orange.shade700)),
          const SizedBox(width: 6),
          Text(tr('fp_skill_0Skills', [count]),
              style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
        ]),
      ),
    );
  }

  Widget _buildHeader() {
    const style = TextStyle(fontWeight: FontWeight.bold, fontSize: 12);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          SizedBox(width: 24, child: Text(tr('fp_skill_type'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 10, color: Colors.grey))),
          SizedBox(width: 148, child: Text(tr('fp_skill_skill'), style: style)),
          SizedBox(width: 36, child: Text(tr('fp_skill_stat'), style: style, textAlign: TextAlign.center)),
          SizedBox(width: 28, child: Text(tr('fp_skill_mod'), style: style, textAlign: TextAlign.center)),
          SizedBox(width: 80, child: Text(tr('in_skillRanks'), style: style, textAlign: TextAlign.center)),
          SizedBox(width: 44, child: Text(tr('in_iskTotal'), style: style, textAlign: TextAlign.center)),
        ],
      ),
    );
  }

  Widget _buildRow(dynamic character, Skill skill, List<PCStat> stats, bool shaded,
      Set<String> classSkills, {bool indent = false}) {
    final isClassSkill = classSkills.contains(skill.getDisplayName()) ||
        classSkills.contains(skill.getKeyName());
    final keyStatAbb = _safeKeyStatAbb(skill);
    final statMod = _statMod(character, keyStatAbb, stats);
    final ranks = _getRanks(character, skill);
    // FP-84 (review N2): the facade's total, the one the export writes.
    final total = _getSkillTotal(character, skill);

    return Container(
      color: shaded ? Colors.black.withOpacity(0.03) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Row(
          children: [
            // Class/cross-class badge
            SizedBox(
              width: 24,
              child: Text(
                isClassSkill ? tr('fp_skill_c') : tr('fp_skill_cc'),
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  color: isClassSkill ? Colors.green.shade700 : Colors.orange.shade700,
                ),
              ),
            ),
            SizedBox(
              width: 148,
              child: Row(
                children: [
                  Expanded(
                    child: Text(skill.getDisplayName(),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: isClassSkill ? FontWeight.bold : FontWeight.normal,
                        ),
                        overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: 36,
              child: Text(keyStatAbb,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11, color: Colors.grey)),
            ),
            SizedBox(
              width: 28,
              child: Text(_fmtMod(statMod),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12)),
            ),
            SizedBox(
              width: 80,
              child: character == null
                  ? Text('$ranks',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12))
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _SmallIconButton(
                          icon: Icons.remove,
                          enabled: ranks > 0,
                          onPressed: () => _adjustRanks(character, skill, ranks - 1),
                        ),
                        SizedBox(
                          width: 24,
                          child: Text('$ranks',
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 12)),
                        ),
                        _SmallIconButton(
                          icon: Icons.add,
                          enabled: true,
                          onPressed: () => _adjustRanks(character, skill, ranks + 1),
                        ),
                      ],
                    ),
            ),
            SizedBox(
              width: 44,
              child: Text(_fmtMod(total),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: total >= 0 ? null : Colors.red,
                  )),
            ),
          ],
        ),
      ),
    );
  }

  void _adjustRanks(dynamic character, Skill skill, int newRanks) {
    // FP-91: a rank Java would refuse (not enough points, an exclusive
    // skill, no class level) is refused by the facade, with Java's
    // message, which the tab shows (ac-check breakage 20).
    String? refusal;
    try {
      refusal = (character as dynamic).changeSkillRanks(skill.getKeyName(), newRanks) as String?;
    } catch (_) {}
    if (refusal != null) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(refusal)));
      return;
    }
    currentCharacter.notifyListeners();
    setState(() {});
  }

  int _getRanks(dynamic character, Skill skill) {
    if (character == null) return 0;
    try {
      return (character as dynamic).getSkillRanks(skill.getKeyName()) as int? ?? 0;
    } catch (_) {
      return 0;
    }
  }

  int _statMod(dynamic character, String statAbb, List<PCStat> stats) {
    if (character == null || statAbb.isEmpty) return 0;
    try {
      PCStat? stat;
      for (final s in stats) {
        if (s.getKeyName().toUpperCase() == statAbb.toUpperCase()) {
          stat = s;
          break;
        }
      }
      if (stat == null) return 0;
      return (character as dynamic).getModTotal(stat) as int? ?? 0;
    } catch (_) {
      return 0;
    }
  }

  String _safeKeyStatAbb(Skill skill) {
    try { return skill.getKeyStatAbb(); } catch (_) { return ''; }
  }

  int _getSkillTotal(dynamic character, Skill skill) {
    if (character == null) return 0;
    try {
      return (character as dynamic).getSkillTotal(skill) as int? ?? 0;
    } catch (_) { return 0; }
  }

  String _fmtMod(int mod) => mod >= 0 ? '+$mod' : '$mod';

  /// The names the tab marks C and its class-skills filter keeps: the
  /// classes' CSKILL and (FP-112) the facade's class skills. Static so a
  /// test holds the tab to it (FP-112 ac-check: removing the facade's set
  /// broke no test).
  static Set<String> classSkillNamesFor(
          dynamic character, List<PCClass> classes, Iterable<Skill> skills) =>
      _buildClassSkillNames(character, classes)
        ..addAll(SkillInfoTab.facadeClassSkills(character, skills)); // FP-112

  static Set<String> _buildClassSkillNames(dynamic character, List<PCClass> classes) {
    final result = <String>{};
    try {
      final levels = (character as dynamic).toJson()['classLevels'];
      if (levels is! List) return result;
      final seenKeys = <String>{};
      for (final l in levels) {
        if (l is Map) {
          final key = l['classKey'] as String? ?? '';
          if (seenKeys.add(key)) {
            final cls = classes.where((c) => c.getKeyName() == key).firstOrNull;
            if (cls == null) continue;

            // Prefer the structured CLASS_SKILLS list (populated from CSKILL token)
            try {
              // FP-40: with the levels' up to the character's level.
              // FP-170a: a swapped level's from its substitution class.
              final n = levels.where((x) => x is Map && x['classKey'] == key).length;
              final skillList = character is CharacterFacadeImpl
                  ? character.classListUpTo(cls, ListKey.getConstant<String>('CLASS_SKILLS'), n)
                  : cls.listUpTo(ListKey.getConstant<String>('CLASS_SKILLS'), n);
              if (skillList != null && skillList.isNotEmpty) {
                for (final s in skillList) {
                  if (s is String && s.isNotEmpty) result.add(s);
                }
                continue; // skip raw fallback if structured list found
              }
            } catch (_) {}

            // Fallback: parse the raw CSKILL string
            final raw = cls.getRawClassSkills();
            if (raw.isNotEmpty) {
              for (final s in raw.split('|')) {
                if (s.isNotEmpty && !s.startsWith('TYPE=')) result.add(s.trim());
              }
            }
          }
        }
      }
    } catch (_) {}
    return result;
  }
}

class _SmallIconButton extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onPressed;
  const _SmallIconButton(
      {required this.icon, required this.enabled, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 20,
      height: 20,
      child: IconButton(
        padding: EdgeInsets.zero,
        iconSize: 14,
        icon: Icon(icon),
        onPressed: enabled ? onPressed : null,
      ),
    );
  }
}
