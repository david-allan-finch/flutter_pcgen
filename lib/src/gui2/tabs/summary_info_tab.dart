// Copyright 2010 (C) Connor Petty <cpmeister@users.sourceforge.net>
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
// Translation of pcgen.gui2.tabs.SummaryInfoTab

// LGPL 2.1 — Translation of pcgen.gui2.tabs.SummaryInfoTab

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/gui2/ui_text.dart';
import 'package:flutter/services.dart';

import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart' show GameMode, UnitSet;
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/core/language.dart';
import 'package:flutter_pcgen/src/core/pc_stat.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/tabs/character_info_tab.dart';
import 'package:flutter_pcgen/src/gui2/tabs/tab_title.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/gender.dart';
import 'package:flutter_pcgen/src/gui2/tabs/todo_handler.dart';

const _kDefaultStatKeys = ['STR', 'DEX', 'CON', 'INT', 'WIS', 'CHA'];

/// The stat generation button's text for the character's action code
/// ([CharacterFacadeImpl.statGenerationAction]): Java's "Set" for 'SET'
/// (all the same), else Java's "Roll" (SummaryInfoTab 1283-1287).
/// FP-194 review N4: the code is compared as a code, not with a text.
String rollButtonText(String action) => action == 'SET' ? tr('in_sumGenerate_Set') : tr('in_sumGenerate_Rolls');

class SummaryInfoTabWidget extends StatefulWidget implements TodoHandler {
  const SummaryInfoTabWidget({super.key});

  @override
  void adviseTodo(String fieldName) {}

  @override
  State<SummaryInfoTabWidget> createState() => _SummaryInfoTabState();
}

class _SummaryInfoTabState extends State<SummaryInfoTabWidget>
    implements CharacterInfoTab {
  final TabTitle _tabTitle = TabTitle.withTitle(tr('in_summary'), null);

  /// The character the boxes were last filled from (FP-44). The tab state
  /// lives on when another character is opened, so everything below that
  /// belongs to one character is reset when this changes.
  Object? _shownCharacter;

  late TextEditingController _nameController;
  bool _nameEditPending = false;
  late TextEditingController _hpController;
  bool _hpEditPending = false;
  late TextEditingController _playerNameController;
  late TextEditingController _ageController;
  late TextEditingController _heightController;
  late TextEditingController _weightController;
  late TextEditingController _eyeColorController;
  late TextEditingController _hairColorController;
  late TextEditingController _skinColorController;

  /// FP-153: bumped when the facade refuses a score, so the boxes are
  /// filled again from the character.
  int _statFieldGen = 0;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _hpController = TextEditingController();
    _playerNameController = TextEditingController();
    _ageController = TextEditingController();
    _heightController = TextEditingController();
    _weightController = TextEditingController();
    _eyeColorController = TextEditingController();
    _hairColorController = TextEditingController();
    _skinColorController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _hpController.dispose();
    _playerNameController.dispose();
    _ageController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    _eyeColorController.dispose();
    _hairColorController.dispose();
    _skinColorController.dispose();
    super.dispose();
  }

  /// FP-44: when another character is shown, drop the edit state of the
  /// previous one. Without this, a name or HP typed without Enter kept its
  /// "pending" mark, the box was not refilled, and the next keystroke wrote
  /// the previous character's name into the new one.
  void _onCharacterShown(Object character) {
    if (identical(character, _shownCharacter)) return;
    _shownCharacter = character;
    _nameEditPending = false;
    _hpEditPending = false;
  }

  @override
  TabTitle getTabTitle() => _tabTitle;
  @override
  ModelMap createModels(dynamic character) => ModelMap();
  @override
  void restoreModels(ModelMap models) {}
  @override
  void storeModels(ModelMap models) {}

  // ---- Build ----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: currentCharacter,
      builder: (context, character, _) {
        if (character == null) {
          return Center(child: Text(tr('fp_sum_noCharacterSelected')));
        }
        _onCharacterShown(character);
        return ValueListenableBuilder(
          valueListenable: loadedDataSet,
          builder: (context, dataset, _) {
            final statKeys = (dataset != null && dataset.stats.isNotEmpty)
                ? dataset.stats.map((s) => s.getKeyName()).toList()
                : _kDefaultStatKeys;
            final statObjects = (dataset != null && dataset.stats.isNotEmpty)
                ? dataset.stats
                : <PCStat>[];

            return SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildProgressCard(character),
                  const SizedBox(height: 12),
                  _buildIdentitySection(character),
                  const SizedBox(height: 12),
                  _buildLanguagesSection(character, dataset),
                  const SizedBox(height: 12),
                  _buildStatsSection(character, statKeys, statObjects),
                  const SizedBox(height: 12),
                  _buildCombatSection(character, statKeys, statObjects),
                  const SizedBox(height: 12),
                  _buildSavesSection(character, statKeys, statObjects, dataset),
                  const SizedBox(height: 12),
                  _buildClassLevelSection(character),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ---- Character Progress card ---------------------------------------------

  /// FP-153 point 7: Java's "Things to be Done" (SummaryInfoTab
  /// refreshTodoList): the facade's pending choices, numbered, in Java's
  /// order. Before, the card had its own checks (stats not 10, a feat
  /// chosen, a skill rank spent).
  Widget _buildProgressCard(dynamic character) {
    final todo = character is CharacterFacadeImpl ? character.pendingChoices() : const <({String tab, String field, String message})>[];
    return Card(
      child: ExpansionTile(
        initiallyExpanded: todo.isNotEmpty,
        title: Row(children: [
          Text(tr('in_tipsString'), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(width: 8),
          Text('${todo.length}',
              style: TextStyle(
                  fontSize: 12,
                  color: todo.isEmpty ? Colors.green.shade700 : Colors.orange.shade700,
                  fontWeight: FontWeight.bold)),
        ]),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var n = 0; n < todo.length; n++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text('${n + 1}. ${todo[n].message}', style: const TextStyle(fontSize: 12)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---- Identity section -----------------------------------------------------

  Widget _buildIdentitySection(dynamic character) {
    final charName = (character as dynamic).getName() as String? ?? '';
    if (!_nameEditPending && _nameController.text != charName) {
      _nameController.text = charName;
    }

    String playerName = '';
    try { playerName = (character as dynamic).getPlayersName() as String? ?? ''; } catch (_) {}
    if (_playerNameController.text != playerName) _playerNameController.text = playerName;

    String gender = '';
    try { gender = (character as dynamic).getGender() as String? ?? ''; } catch (_) {}

    int age = 0;
    try { age = (character as dynamic).getAge() as int? ?? 0; } catch (_) {}
    final ageStr = age > 0 ? '$age' : '';
    if (_ageController.text != ageStr) _ageController.text = ageStr;

    int height = 0;
    try { height = (character as dynamic).getHeight() as int? ?? 0; } catch (_) {}
    final heightStr = height > 0 ? _units(character).displayHeightInUnitSet(height) : '';
    if (_heightController.text != heightStr) _heightController.text = heightStr;

    int weight = 0;
    try { weight = (character as dynamic).getWeight() as int? ?? 0; } catch (_) {}
    final weightStr = weight > 0 ? _units(character).displayWeightInUnitSet(weight) : '';
    if (_weightController.text != weightStr) _weightController.text = weightStr;

    String eyeColor = '';
    try { eyeColor = (character as dynamic).getEyeColor() as String? ?? ''; } catch (_) {}
    if (_eyeColorController.text != eyeColor) _eyeColorController.text = eyeColor;

    String hairColor = '';
    try { hairColor = (character as dynamic).getHairColor() as String? ?? ''; } catch (_) {}
    if (_hairColorController.text != hairColor) _hairColorController.text = hairColor;

    String skinColor = '';
    try { skinColor = (character as dynamic).getSkinColor() as String? ?? ''; } catch (_) {}
    if (_skinColorController.text != skinColor) _skinColorController.text = skinColor;

    final raceRef = character.getRaceRef();
    final raceObj = raceRef?.get();
    final raceName = raceObj != null
        ? (raceObj as dynamic).getDisplayName() as String? ?? tr('fp_sum_none')
        : tr('fp_sum_none');

    return ValueListenableBuilder(
      valueListenable: loadedDataSet,
      builder: (context, dataset, _) {
        final alignments = dataset?.alignments ?? const [];
        String alignKey = '';
        try { alignKey = (character as dynamic).getAlignmentKey() as String? ?? ''; } catch (_) {}

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('fp_sum_identity'), style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                _editRow(tr('in_sumName'), _nameController,
                  onChanged: (v) { _nameEditPending = true; character.setName(v); },
                  onDone: (v) { _nameEditPending = false; }),
                const SizedBox(height: 4),
                _editRow(tr('in_sumPlayer'), _playerNameController,
                  onDone: (v) {
                    try { (character as dynamic).setPlayersName(v); } catch (_) {}
                  }),
                const SizedBox(height: 4),
                Row(children: [
                  // FP-164: Java's gender combo box: every Gender
                  // (GenderCompat.getAvailableGenders), not free text.
                  Expanded(child: Row(children: [
                    SizedBox(width: 80,
                        child: Text(tr('in_sumGender').trim(), style: const TextStyle(fontWeight: FontWeight.bold))),
                    DropdownButton<String>(
                      key: const ValueKey('summary_gender'),
                      value: Gender.byJavaName(gender)?.javaName,
                      isDense: true,
                      items: [for (final g in Gender.values) DropdownMenuItem(value: g.javaName, child: Text(tr('in_gender${g.javaName}')))],
                      onChanged: (v) {
                        if (v == null) return;
                        try { (character as dynamic).setGender(v); } catch (_) {}
                        setState(() {});
                      },
                    ),
                  ])),
                  const SizedBox(width: 8),
                  Expanded(child: _editRow(tr('in_sumAge'), _ageController,
                    keyboardType: TextInputType.number,
                    onDone: (v) {
                      final n = int.tryParse(v);
                      if (n != null) try { (character as dynamic).setAge(n); } catch (_) {}
                    })),
                ]),
                const SizedBox(height: 4),
                Row(children: [
                  Expanded(child: _editRow(tr('fp_sum_height0', [_heightUnit(character)]), _heightController,
                    labelWidth: 95, keyboardType: TextInputType.number,
                    onDone: (v) {
                      // FP-198b: entered in the unit set, kept in inches
                      // (Java UnitSetWrappedReference, convertHeightFromUnitSet).
                      final n = double.tryParse(v.trim());
                      if (n != null) try { (character as dynamic).setHeight((n / _units(character).heightFactor).round()); } catch (_) {}
                    })),
                  const SizedBox(width: 8),
                  Expanded(child: _editRow(tr('fp_sum_weight0', [_weightUnit(character)]), _weightController,
                    labelWidth: 95, keyboardType: TextInputType.number,
                    onDone: (v) {
                      // FP-198b: entered in the unit set, kept in pounds
                      // (Java CharacterFacadeImpl.setWeight 1806-1811).
                      final n = double.tryParse(v.trim());
                      if (n != null) try { (character as dynamic).setWeight((n / _units(character).weightFactor).round()); } catch (_) {}
                    })),
                ]),
                const SizedBox(height: 4),
                Row(children: [
                  Expanded(child: _editRow(tr('fp_sum_eyes'), _eyeColorController,
                    onDone: (v) { try { (character as dynamic).setEyeColor(v); } catch (_) {} })),
                  const SizedBox(width: 8),
                  Expanded(child: _editRow(tr('fp_sum_hair'), _hairColorController,
                    onDone: (v) { try { (character as dynamic).setHairColor(v); } catch (_) {} })),
                  const SizedBox(width: 8),
                  Expanded(child: _editRow(tr('fp_sum_skin'), _skinColorController,
                    onDone: (v) { try { (character as dynamic).setSkinColor(v); } catch (_) {} })),
                ]),
                const SizedBox(height: 6),
                _labelledValue(tr('in_sumRace'), raceName),
                _labelledValue(tr('in_sumClass'), _classLevelSummary(character)),
                const SizedBox(height: 4),
                // Size and speed from race
                Row(children: [
                  Expanded(child: _buildSizeSpeed(character)),
                ]),
                const SizedBox(height: 4),
                _buildVisionRow(character),
                const SizedBox(height: 6),
                if (alignments.isNotEmpty)
                  Row(children: [
                    SizedBox(width: 80,
                        child: Text(tr('in_sumAlignment'), style: const TextStyle(fontWeight: FontWeight.bold))),
                    Expanded(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: alignKey.isEmpty ? null : alignKey,
                        hint: Text(tr('fp_sum_select')),
                        items: alignments.map((a) {
                          final key  = (a as dynamic).getKeyName()    as String;
                          final name = (a as dynamic).getDisplayName() as String;
                          return DropdownMenuItem(value: key, child: Text(name));
                        }).toList(),
                        onChanged: (v) async {
                          if (v == null) return;
                          if (character is CharacterFacadeImpl) {
                            // FP-153 point 5: Java validateAlignmentChange:
                            // classes that would become ex-classes are named
                            // first, and nothing changes on No.
                            final ex = character.alignmentExClasses(v);
                            var yes = ex.isEmpty;
                            if (!yes) {
                              yes = await showDialog<bool>(
                                    context: context,
                                    builder: (d) => AlertDialog(
                                      title: const Text(applicationName), // FP-207: the app's name, no text key
                                      content: Text(tr('fp_sum_exClassWarning', [ex.join(', ')])),
                                      actions: [
                                        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('in_no'))),
                                        TextButton(onPressed: () => Navigator.pop(d, true), child: Text(tr('in_yes'))),
                                      ],
                                    ),
                                  ) ??
                                  false;
                            }
                            if (yes) character.chooseAlignment(v, confirm: (_) => true);
                          } else {
                            try { (character as dynamic).setAlignmentKey(v); } catch (_) {}
                          }
                          currentCharacter.notifyListeners();
                          if (mounted) setState(() {});
                        },
                      ),
                    ),
                  ]),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSizeSpeed(dynamic character) {
    String size = 'M';
    try { size   = (character as dynamic).getRaceSize() as String? ?? 'M'; } catch (_) {}
    // FP-92 (A2): the export's MOVEMENT, with load and armour; the tab
    // showed the race's base speed.
    final speedStr = (character as dynamic).getMovementSummary() as String;

    final sizeName = _sizeLabel(size);

    return Row(
      children: [
        SizedBox(width: 80,
            child: Text(tr('fp_sum_sizeSpeed'), style: const TextStyle(fontWeight: FontWeight.bold))),
        Text('$sizeName  •  $speedStr',
            style: const TextStyle(fontSize: 12)),
      ],
    );
  }

  Widget _buildVisionRow(dynamic character) {
    List<String> visions = const [];
    try { visions = (character as dynamic).getVisionTypes() as List<String>? ?? []; } catch (_) {}
    if (visions.isEmpty) return const SizedBox.shrink();
    return Row(children: [
      SizedBox(width: 80,
          child: Text(tr('fp_sum_vision'), style: const TextStyle(fontWeight: FontWeight.bold))),
      Expanded(child: Text(visions.join(', '), style: const TextStyle(fontSize: 12))),
    ]);
  }

  /// The size's name from the data (DataSet.sizeName), as Java shows it.
  String _sizeLabel(String abbr) => loadedDataSet.value?.sizeName(abbr) ?? abbr;

  /// FP-198b: the character's unit set (the game mode's), Imperial when none.
  static UnitSet _units(Object? character) {
    try {
      return (character as dynamic).unitSet() as UnitSet? ?? GameMode.standardUnitSet;
    } catch (_) {
      return GameMode.standardUnitSet;
    }
  }

  /// FP-198b: Java's Biography height and weight units (BiographyInfoPane
  /// 453-472, GameMode.getHeightUnit / getWeightUnit 2277-2285): "inches"
  /// for 'ftin', else the unit set's unit ("cm", "kg"). Before, "in" and
  /// "lb" whatever the set.
  static String _heightUnit(Object? character) {
    final u = _units(character).heightUnit;
    return u == 'ftin' ? 'inches' : UnitSet.shownUnit(u).trim();
  }

  static String _weightUnit(Object? character) => UnitSet.shownUnit(_units(character).weightUnit).trim();

  Widget _editRow(String label, TextEditingController ctrl, {
    FocusNode? focusNode,
    String? hint,
    TextInputType? keyboardType,
    double labelWidth = 80,
    void Function(String)? onChanged,
    void Function(String)? onDone,
  }) {
    return Row(children: [
      SizedBox(width: labelWidth,
          child: Text(label.trim(), style: const TextStyle(fontWeight: FontWeight.bold))),
      Expanded(
        child: TextField(
          controller: ctrl,
          focusNode: focusNode,
          keyboardType: keyboardType,
          decoration: InputDecoration(
            border: const OutlineInputBorder(), isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            hintText: hint,
          ),
          onChanged: onChanged,
          onSubmitted: onDone,
          onEditingComplete: () { if (onDone != null) onDone(ctrl.text); },
        ),
      ),
    ]);
  }

  String _classLevelSummary(dynamic character) {
    try { return (character as dynamic).getClassLevelSummary() as String? ?? ''; }
    catch (_) { return ''; }
  }

  // ---- Languages section ----------------------------------------------------
  // FP-153 point 4: as Java's Summary tab: the languages, Java's two
  // choosers (the bonus languages and the Speak Language skill) with what
  // each has left, and removal only of a language that is not automatic.
  // Every count and check is the facade's.

  Widget _buildLanguagesSection(dynamic character, DataSet? dataset) {
    final c = character is CharacterFacadeImpl ? character : null;
    final available = dataset?.languages ?? const <Language>[];
    final known = [for (final l in (c?.toJson()['languageKeys'] as List?) ?? const []) '$l'];
    final bonusLeft = c?.bonusLanguagesRemaining() ?? 0;
    final skill = c?.speakLanguageSkill();
    final skillLeft = c?.skillLanguagesRemaining() ?? 0;
    final choices = c?.bonusLanguageChoices() ?? const <String>[];
    String nameOf(String key) => available.where((l) => l.getKeyName() == key).firstOrNull?.getDisplayName() ?? key;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('in_sumLanguages'), style: Theme.of(context).textTheme.titleMedium),
            if (known.isEmpty)
              Text(tr('fp_sum_noLanguagesSelected'), style: const TextStyle(color: Colors.grey, fontSize: 12))
            else
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final key in known)
                    InputChip(
                      label: Text(nameOf(key), style: const TextStyle(fontSize: 12)),
                      onDeleted: c == null || !c.isLanguageRemovable(key)
                          ? null
                          : () {
                              c.removeLanguageKey(key);
                              currentCharacter.notifyListeners();
                              setState(() {});
                            },
                    ),
                ],
              ),
            if (c != null) ...[
              const SizedBox(height: 6),
              Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(tr('fp_sum_bonusLanguagesRemaining0', [bonusLeft]), style: const TextStyle(fontSize: 12)),
                TextButton(
                  onPressed: bonusLeft > 0 && choices.isNotEmpty
                      ? () => _chooseLanguage(context, tr('in_sumLangBonus'), choices, nameOf, c.addBonusLanguage)
                      : null,
                  child: Text(tr('in_sumLangBonus')),
                ),
              ]),
              if (skill != null)
                Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(tr('fp_sum_0Remaining1', [skill.getDisplayName(), skillLeft]),
                      style: TextStyle(fontSize: 12, color: skillLeft < 0 ? Colors.red : null)),
                  TextButton(
                    onPressed: skillLeft > 0
                        ? () => _chooseLanguage(
                            context,
                            skill.getDisplayName(),
                            [for (final l in available) if (!known.contains(l.getKeyName())) l.getKeyName()],
                            nameOf,
                            c.addSkillLanguage)
                        : null,
                    child: Text(tr('fp_sum_addWith0', [skill.getDisplayName()])),
                  ),
                ]),
            ],
          ],
        ),
      ),
    );
  }

  /// One of Java's language choosers: pick from [keys]; [add] is the
  /// facade's, and its refusal shows.
  void _chooseLanguage(BuildContext context, String title, List<String> keys, String Function(String) nameOf,
      String? Function(String) add) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 280,
          height: 360,
          child: ListView(children: [
            for (final k in keys)
              ListTile(
                dense: true,
                title: Text(nameOf(k)),
                onTap: () {
                  final refused = add(k);
                  Navigator.pop(dialogContext);
                  if (refused != null) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(refused)));
                  }
                  currentCharacter.notifyListeners();
                  setState(() {});
                },
              ),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(buttonText('in_close')))],
      ),
    );
  }

  // ---- Stats section --------------------------------------------------------

  Widget _buildStatsSection(dynamic character, List<String> statKeys, List<PCStat> statObjects) {
    // FP-153 point 2: as Java's Summary tab: one table whatever the method;
    // the method, the Roll / Set action, the checks on a new score and the
    // totals line all come from the facade (the game mode's methods).
    final c = character is CharacterFacadeImpl ? character : null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('in_sumAbilityScores'), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (c != null) _buildStatMethod(c),
            const SizedBox(height: 8),
            _buildManualTable(character, statKeys, statObjects),
            if (c != null) _buildStatTotals(c),
          ],
        ),
      ),
    );
  }

  /// The game mode's ways to make the scores (Java Preferences > Character >
  /// Stats): user-entered, all the same, each roll method, each purchase
  /// method; and Java's Roll / Set button (getStatGenerationAction).
  Widget _buildStatMethod(CharacterFacadeImpl c) {
    final items = <(String, String)>[
      ('user', tr('in_Prefs_abilitiesUserRolled')),
      ('same', tr('in_Prefs_abilitiesAllSame')),
      for (final r in c.rollMethodNames()) ('roll:$r', tr('fp_sum_methodNamed', [tr('in_Prefs_rolled'), r])),
      for (final m in c.purchaseMethods())
        ('buy:${m.name}', tr('fp_sum_purchaseMethod', [tr('in_purchase'), m.name, m.points])),
    ];
    final current = switch (c.statMethod()) {
      GameMode.statMethodAllTheSame => 'same',
      GameMode.statMethodRolled => 'roll:${c.currentRollMethodName()}',
      GameMode.statMethodPurchase => 'buy:${c.currentPurchaseMethodName()}',
      _ => 'user',
    };
    final action = c.statGenerationAction();
    final range = c.statRange(); // FP-202 review N2: once
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        DropdownButton<String>(
          value: items.any((i) => i.$1 == current) ? current : 'user',
          isDense: true,
          items: [for (final i in items) DropdownMenuItem(value: i.$1, child: Text(i.$2, style: const TextStyle(fontSize: 12)))],
          onChanged: (v) {
            if (v == null) return;
            if (v == 'user') {
              c.chooseStatMethod(GameMode.statMethodUser);
            } else if (v == 'same') {
              c.chooseStatMethod(GameMode.statMethodAllTheSame);
            } else if (v.startsWith('roll:')) {
              c.chooseStatMethod(GameMode.statMethodRolled, name: v.substring(5));
            } else if (v.startsWith('buy:')) {
              c.chooseStatMethod(GameMode.statMethodPurchase, name: v.substring(4));
              // A new character starts at the table's base scores, as Java's
              // rollStats when a character is made in purchase mode.
              if (c.getTotalCharacterLevel() == 0) c.rollStats();
            }
            currentCharacter.notifyListeners();
            setState(() {});
          },
        ),
        if (c.statMethod() == GameMode.statMethodAllTheSame)
          DropdownButton<int>(
            // Java clamps the value into the range (CharacterStatsController 242-245).
            value: c.allStatsValue().clamp(range.min, range.max),
            isDense: true,
            items: [for (var v = range.min; v <= range.max; v++) DropdownMenuItem(value: v, child: Text('$v', style: const TextStyle(fontSize: 12)))],
            onChanged: (v) {
              if (v == null) return;
              c.chooseStatMethod(GameMode.statMethodAllTheSame, value: v);
              setState(() {});
            },
          ),
        FilledButton.tonal(
          onPressed: action == 'DISABLED'
              ? null
              : () {
                  c.rollStats();
                  currentCharacter.notifyListeners();
                  setState(() => _statFieldGen++);
                },
          child: Text(rollButtonText(action), style: const TextStyle(fontSize: 12)),
        ),
      ],
    );
  }

  /// Java updateScorePurchasePool's line: points spent of the pool in
  /// purchase mode (red when over), else the base total and the modifiers.
  Widget _buildStatTotals(CharacterFacadeImpl c) {
    final t = c.statTotals();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text('${t.label}${t.text}${t.modLabel}${t.modText}',
          style: TextStyle(fontSize: 12, color: t.over ? Colors.red : null)),
    );
  }

  // ---- Manual mode (existing table) ----------------------------------------

  Widget _buildManualTable(dynamic character, List<String> statKeys, List<PCStat> statObjects) {
    return Table(
      columnWidths: const {
        0: FixedColumnWidth(52),
        1: FixedColumnWidth(60),
        2: FixedColumnWidth(44),
        3: FixedColumnWidth(44),
        4: FixedColumnWidth(50),
        5: FixedColumnWidth(40),
      },
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          decoration: BoxDecoration(color: Theme.of(context).highlightColor),
          children: [
            Padding(padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                child: Text(tr('fp_sum_stat'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
            Padding(padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                child: Text(tr('fp_sum_base'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
            Padding(padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                child: Text(tr('fp_sum_race'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
            // FP-75: Java's Misc column (getScoreOtherBonus).
            Padding(padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                child: Text(tr('fp_sum_other'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
            Padding(padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                child: Text(tr('fp_sum_total'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
            Padding(padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                child: Text(tr('fp_sum_mod'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
          ],
        ),
        for (int i = 0; i < statKeys.length; i++)
          _buildStatRow(character, statKeys[i], i < statObjects.length ? statObjects[i] : null),
      ],
    );
  }

  TableRow _buildStatRow(dynamic character, String statKey, PCStat? statObj) {
    int base = 10;
    int racial = 0;
    int other = 0;
    int levelGains = 0;
    int total = 10;
    int mod = 0;
    bool nonAbility = false;
    if (statObj != null) {
      // FP-94 D1: every number from the facade, as Java's StatTableModel
      // (base = getBaseStatFor, total and modifier from the facade).
      try { base       = (character as dynamic).getBaseStatFor(statObj)    as int? ?? 10; } catch (_) {}
      try { total      = (character as dynamic).getEffectiveScore(statObj) as int? ?? base; } catch (_) {}
      try { mod        = (character as dynamic).getModTotal(statObj)       as int? ?? 0; } catch (_) {}
      try { nonAbility = (character as dynamic).isNonAbilityStat(statObj)  as bool? ?? false; } catch (_) {}
      try { racial     = (character as dynamic).getScoreRaceBonus(statObj) as int? ?? 0;  } catch (_) {}
      try { other      = (character as dynamic).getScoreOtherBonus(statObj) as int? ?? 0; } catch (_) {}
      try { levelGains = (character as dynamic).getLevelStatGains(statObj) as int? ?? 0;  } catch (_) {}
    }
    // FP-75: as Java's Summary: Race = the race's own and RACIAL bonuses,
    // Other = the rest (items, templates, abilities); level gains are
    // already in the base score.
    // A non-ability shows "*" (Java getScoreTotalString).
    final effective = total;
    final effStr = nonAbility ? '*' : '$effective';
    final otherStr = other == 0 ? '—' : (other > 0 ? '+$other' : '$other');
    final modStr = mod >= 0 ? '+$mod' : '$mod';

    final racialStr = racial == 0 ? '—' : (racial > 0 ? '+$racial' : '$racial');
    final racialColor = racial > 0
        ? Colors.blue.shade700
        : racial < 0 ? Colors.orange.shade700 : Colors.grey.shade400;

    return TableRow(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
          child: Tooltip(
            message: statObj?.getDisplayName() ?? statKey,
            child: Text(statKey, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
          child: _StatScoreField(
            // FP-44: one field per character, so text typed (not yet
            // committed) for one character never shows for another.
            key: ValueKey('stat_${identityHashCode(character)}_${statKey}_$_statFieldGen'),
            initialValue: base,
            onChanged: (newBase) {
              if (statObj == null) return;
              if (character is CharacterFacadeImpl) {
                // FP-153: Java's validateNewStatBaseScore, with its message.
                final refused = character.trySetScoreBase(statObj, newBase);
                if (refused != null) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(refused)));
                  setState(() => _statFieldGen++);
                  return;
                }
              } else {
                try {
                  (character as dynamic).setScoreBase(statObj, newBase);
                } catch (_) {}
              }
              currentCharacter.notifyListeners();
              setState(() {});
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
          child: Text(racialStr,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: racial != 0 ? FontWeight.bold : FontWeight.normal,
                  color: racialColor)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
          child: Text(otherStr,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: other != 0 ? FontWeight.bold : FontWeight.normal,
                  color: other > 0
                      ? Colors.blue.shade700
                      : other < 0 ? Colors.orange.shade700 : Colors.grey.shade400)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
          child: (racial == 0 && other == 0 && levelGains == 0)
              ? Text(effStr, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12))
              : Tooltip(
                  message: [
                    tr('fp_sum_statBase', ['$base']),
                    if (racial != 0) tr('fp_sum_statRace', [racial > 0 ? '+$racial' : '$racial']),
                    if (other != 0) tr('fp_sum_statOther', [other > 0 ? '+$other' : '$other']),
                    if (levelGains != 0) tr('fp_sum_statLevelUp', [levelGains > 0 ? '+$levelGains' : '$levelGains']),
                    tr('fp_sum_statTotal', [effStr]),
                  ].join('\n'),
                  child: Text(effStr,
                      style: TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 12,
                          color: effective > base ? Colors.blue.shade700 : Colors.orange.shade700)),
                ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
          child: Text(modStr,
              style: TextStyle(
                  fontSize: 12,
                  color: mod >= 0 ? Colors.green.shade700 : Colors.red.shade700,
                  fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }

  Widget _buildCombatSection(dynamic character, List<String> statKeys, List<PCStat> statObjects) {
    // FP-92: every number here is the facade's, as the export prints it
    // (A3: the attacks were counted from the total, one too many; the
    // initiative was the DEX modifier alone).
    final pc = character as dynamic;
    final babStr = pc.getBAB() as String;
    final meleeSeq = pc.getAttackString('MELEE', total: true) as String;
    final rangedSeq = pc.getAttackString('RANGED', total: true) as String;
    final initiative = pc.getInitiative() as int;
    final ac = pc.getAC() as int;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('fp_sum_combat'), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(spacing: 12, runSpacing: 8, children: [
              _combatChip(tr('fp_sum_initiative'), _fmtMod(initiative)),
              _combatChip(tr('fp_sum_bab'), babStr),
              _combatChip(tr('fp_sum_meleeAtk'), meleeSeq),
              _combatChip(tr('fp_sum_rangedAtk'), rangedSeq),
              // FP-22: the character's AC, as the sheet shows it (armour,
              // shield and every other AC bonus), not 10 + DEX.
              _combatChip(tr('fp_sum_ac'), '$ac'),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _combatChip(String label, String value) {
    return Column(children: [
      Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
      const SizedBox(height: 2),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
            border: Border.all(color: Colors.grey),
            borderRadius: BorderRadius.circular(6)),
        child: Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
    ]);
  }

  // ---- Saves section --------------------------------------------------------

  String _fmtMod(int v) => v >= 0 ? '+$v' : '$v';

  Widget _buildSavesSection(dynamic character, List<String> statKeys,
      List<PCStat> statObjects, DataSet? dataset) {
    // Use the checks loaded from the game mode's SAVE: LST files — same as Java's
    // <#list pc.checks as check> iteration.  Falls back gracefully if none loaded.
    final checks = dataset?.checks ?? const [];
    if (checks.isEmpty) return const SizedBox.shrink();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('fp_sum_savingThrows'), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: checks.map((check) {
                final name  = check.getDisplayName();
                final key   = check.getKeyName();
                // FP-92 (A1): the export's save total; the tab had a rule
                // of its own (a raw bonus sum: Lomeril +1/+1/+3).
                final total = (character as dynamic).getCheckTotal(key.isNotEmpty ? key : name) as int;
                // Abbreviate: first 4 chars, except Reflex → Ref
                final abbr = name.length <= 4 ? name
                    : name.toLowerCase() == 'reflex' ? tr('fp_sum_reflexShort')
                    : name.substring(0, 4);
                return _saveChip(abbr, _fmtMod(total));
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _saveChip(String label, String value) {
    return Column(children: [
      Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
      const SizedBox(height: 2),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
            border: Border.all(color: Colors.grey),
            borderRadius: BorderRadius.circular(6)),
        child: Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
    ]);
  }

  // ---- Class level section --------------------------------------------------

  Widget _buildClassLevelSection(dynamic character) {
    final summary = _classLevelSummary(character);
    int totalLevel = 0;
    try { totalLevel = (character as dynamic).getTotalCharacterLevel() as int? ?? 0; } catch (_) {}
    int currentHp = 0, maxHp = 0;
    try { currentHp = (character as dynamic).getHP()    as int? ?? 0; } catch (_) {}
    try { maxHp     = (character as dynamic).getMaxHP() as int? ?? 0; } catch (_) {}

    if (!_hpEditPending && _hpController.text != '$currentHp') {
      _hpController.text = '$currentHp';
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('fp_sum_levelHP'), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            _labelledValue(tr('fp_sum_totalLevel'), '$totalLevel'),
            if (summary.isNotEmpty) _labelledValue(tr('fp_sum_classes'), summary),
            const SizedBox(height: 4),
            _buildXPRow(character, totalLevel),
            const SizedBox(height: 8),
            Row(children: [
              SizedBox(width: 80,
                  child: Text(tr('fp_sum_hp'), style: const TextStyle(fontWeight: FontWeight.bold))),
              SizedBox(
                width: 52,
                child: TextField(
                  controller: _hpController,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  decoration: InputDecoration(
                    border: const OutlineInputBorder(), isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                    hintText: tr('fp_sum_cur'),
                  ),
                  onChanged: (_) => _hpEditPending = true,
                  onSubmitted: (v) {
                    _hpEditPending = false;
                    final n = int.tryParse(v);
                    if (n != null) {
                      try { (character as dynamic).setHP(n); } catch (_) {}
                      currentCharacter.notifyListeners();
                    }
                  },
                  onEditingComplete: () {
                    _hpEditPending = false;
                    final n = int.tryParse(_hpController.text);
                    if (n != null) {
                      try { (character as dynamic).setHP(n); } catch (_) {}
                      currentCharacter.notifyListeners();
                    }
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(tr('fp_sum_0Max', [maxHp]),
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
              ),
              if (maxHp > 0)
                Tooltip(
                  message: tr('fp_sum_restoreToFull0HP', [maxHp]),
                  child: TextButton.icon(
                    icon: const Icon(Icons.favorite, size: 14, color: Colors.green),
                    label: Text(tr('fp_sum_full'), style: const TextStyle(fontSize: 12)),
                    style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4)),
                    onPressed: () {
                      _hpEditPending = false;
                      try { (character as dynamic).setHP(maxHp); } catch (_) {}
                      currentCharacter.notifyListeners();
                      setState(() {});
                    },
                  ),
                ),
              if (maxHp == 0 && totalLevel > 0)
                Text(tr('fp_sum_setHPInClassTab'),
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade500,
                        fontStyle: FontStyle.italic)),
            ]),
          ],
        ),
      ),
    );
  }

  // ---- XP row ---------------------------------------------------------------

  Widget _buildXPRow(dynamic character, int totalLevel) {
    int xp = 0;
    try { xp = (character as dynamic).getXP() as int? ?? 0; } catch (_) {}
    // FP-92 (A9): the game mode's level table, through the facade, as the
    // export's EXP.NEXT (the tab had a fixed 3.5e table of its own).
    final currentThreshold = (character as dynamic).minXPForLevel(totalLevel) as int;
    final nextThreshold    = (character as dynamic).getXPForNextLevel() as int;
    final xpInLevel        = xp - currentThreshold;
    final xpNeeded         = nextThreshold - currentThreshold;
    final readyToLevel     = xp >= nextThreshold;

    return Row(children: [
      SizedBox(width: 80, child: Text(tr('fp_sum_xp2'), style: const TextStyle(fontWeight: FontWeight.bold))),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Text('$xp', style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(' / $nextThreshold',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
            if (readyToLevel)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(tr('fp_sum_readyToLevelUp'),
                    style: const TextStyle(color: Colors.amber,
                        fontWeight: FontWeight.bold, fontSize: 12)),
              ),
          ]),
          SizedBox(
            width: 160, height: 5,
            child: LinearProgressIndicator(
              value: xpNeeded > 0 ? (xpInLevel / xpNeeded).clamp(0.0, 1.0) : 1.0,
              backgroundColor: Colors.grey.shade300,
              color: readyToLevel ? Colors.amber : null,
            ),
          ),
        ],
      ),
      const SizedBox(width: 8),
      SizedBox(
        width: 72,
        child: TextField(
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            hintText: tr('fp_sum_xp'), border: const OutlineInputBorder(), isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          ),
          onSubmitted: (v) {
            final gain = int.tryParse(v);
            if (gain != null && gain != 0) {
              try {
                (character as dynamic).adjustXP(gain);
                currentCharacter.notifyListeners();
                setState(() {});
              } catch (_) {}
            }
          },
        ),
      ),
    ]);
  }

  // ---- Helpers --------------------------------------------------------------

  Widget _labelledValue(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        SizedBox(width: 80,
            child: Text(label.trim(), style: const TextStyle(fontWeight: FontWeight.bold))),
        Expanded(child: Text(value)),
      ]),
    );
  }
}

// ---- Editable integer field for ability score input ----------------------

class _StatScoreField extends StatefulWidget {
  final int initialValue;
  final ValueChanged<int> onChanged;

  const _StatScoreField({super.key, required this.initialValue, required this.onChanged});

  @override
  State<_StatScoreField> createState() => _StatScoreFieldState();
}

class _StatScoreFieldState extends State<_StatScoreField> {
  late TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.initialValue}');
  }

  @override
  void didUpdateWidget(_StatScoreField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialValue != widget.initialValue) {
      _controller.text = '${widget.initialValue}';
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _commit() {
    final parsed = int.tryParse(_controller.text);
    if (parsed != null) widget.onChanged(parsed); // FP-153: the facade checks the range
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 55,
      child: TextField(
        controller: _controller,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: const InputDecoration(
          border: OutlineInputBorder(), isDense: true,
          contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        ),
        onSubmitted: (_) => _commit(),
        onEditingComplete: _commit,
      ),
    );
  }
}
