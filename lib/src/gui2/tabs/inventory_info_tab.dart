// InventoryInfoTab.java Copyright James Dempsey, 2010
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
// Translation of pcgen.gui2.tabs.InventoryInfoTab

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/gui2/ui_text.dart';
import 'package:flutter/services.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart' as cdom;
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/analysis/eq_mod_spell_choice.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/eq_mod_equipment.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';

class InventoryInfoTab extends StatefulWidget {
  const InventoryInfoTab({super.key});

  @override
  State<InventoryInfoTab> createState() => InventoryInfoTabState();
}

class InventoryInfoTabState extends State<InventoryInfoTab>
    with SingleTickerProviderStateMixin {
  dynamic _character;
  late final TabController _tabController;
  Equipment? _selected;
  final TextEditingController _search = TextEditingController();

  void setCharacter(dynamic character) => setState(() => _character = character);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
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
            // FP-196: items only, as Java's purchase list (no EQMODs).
            final equipment = dataset == null ? const <Equipment>[] : CharacterFacadeImpl.purchasableEquipment(dataset);
            return Column(
              children: [
                TabBar(
                  controller: _tabController,
                  tabs: [
                    Tab(text: tr('in_purchase')),
                    Tab(text: tr('fp_inv_carriedGear')),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildPurchaseTab(character, equipment),
                      _buildCarriedTab(character),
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

  IconData _categoryIcon(String cat) {
    switch (cat.toLowerCase()) {
      case 'weapon':   return Icons.sports_martial_arts;
      case 'armor':    return Icons.shield;
      case 'shield':   return Icons.shield_outlined;
      case 'ammunition': return Icons.arrow_forward;
      case 'goods':    return Icons.shopping_bag;
      case 'magic':    return Icons.auto_fix_high;
      case 'potion':   return Icons.local_drink;
      case 'scroll':   return Icons.description;
      case 'ring':     return Icons.circle_outlined;
      case 'wand':     return Icons.architecture;
      case 'rod':      return Icons.linear_scale;
      case 'staff':    return Icons.linear_scale;
      default:         return Icons.inventory_2_outlined;
    }
  }

  /// Extract the primary TYPE category from an equipment item.
  String _primaryType(Equipment item) {
    try {
      final tl = item.getSafeListFor(ListKey.getConstant<String>('TYPE'));
      if (tl.isNotEmpty) {
        final first = tl.cast<String>().first;
        // Strip RACETYPE:/RACESUBTYPE: prefixes stored by generic_loader
        if (first.startsWith('RACETYPE:') || first.startsWith('RACESUBTYPE:')) {
          return tl.cast<String>().skip(1).firstWhere(
            (t) => !t.startsWith('RACETYPE:') && !t.startsWith('RACESUBTYPE:'),
            orElse: () => tr('in_other'),
          );
        }
        return first;
      }
    } catch (_) {}
    return tr('in_other');
  }

  Widget _buildPurchaseTab(dynamic character, List<Equipment> equipment) {
    final query = _search.text.trim().toLowerCase();
    final filtered = query.isEmpty
        ? equipment
        : equipment
            .where((e) => e.getListName().toLowerCase().contains(query))
            .toList();

    // Group by primary type, sorted alphabetically within each group
    final grouped = <String, List<Equipment>>{};
    for (final item in filtered) {
      final cat = _primaryType(item);
      grouped.putIfAbsent(cat, () => []).add(item);
    }
    // Sort categories; sort items within each category
    final categories = grouped.keys.toList()..sort();
    for (final cat in categories) {
      grouped[cat]!.sort((a, b) =>
          a.getListName().toLowerCase().compareTo(b.getListName().toLowerCase()));
    }

    return Row(
      children: [
        // Available equipment tree
        Expanded(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(8),
                child: TextField(
                  controller: _search,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: tr('fp_inv_filterEquipment'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    tr('fp_inv_0ItemsIn1Categories', [filtered.length, categories.length]),
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                ),
              ),
              Expanded(
                child: equipment.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            tr('fp_inv_noEquipment'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.grey),
                          ),
                        ))
                    : ListView.builder(
                        itemCount: categories.length,
                        itemBuilder: (context, ci) {
                          final cat = categories[ci];
                          final items = grouped[cat]!;
                          // Auto-expand when searching
                          return ExpansionTile(
                            key: PageStorageKey('eq_cat_$cat'),
                            initiallyExpanded: query.isNotEmpty || categories.length <= 5,
                            tilePadding: const EdgeInsets.symmetric(horizontal: 8),
                            leading: Icon(_categoryIcon(cat), size: 18),
                            title: Text(cat,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 13)),
                            trailing: Text('${items.length}',
                                style: const TextStyle(
                                    fontSize: 11, color: Colors.grey)),
                            children: items.map((item) {
                              final cost = _price(item, character);
                              return ListTile(
                                dense: true,
                                contentPadding: const EdgeInsets.only(
                                    left: 32, right: 8),
                                selected: _selected == item,
                                selectedTileColor: Theme.of(context)
                                    .colorScheme
                                    .primaryContainer
                                    .withAlpha(80),
                                title: Text(item.getListName(),
                                    style: const TextStyle(fontSize: 12)),
                                trailing: cost.isNotEmpty
                                    ? Text(tr('fp_inv_0Gp', [cost]),
                                        style: const TextStyle(
                                            fontSize: 11, color: Colors.grey))
                                    : null,
                                onTap: () => setState(() => _selected = item),
                              );
                            }).toList(),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
        const VerticalDivider(width: 1),
        // Item detail + buy
        Expanded(
          child: _selected == null
              ? Center(child: Text(tr('fp_inv_selectAnItemToSee')))
              : _buildItemDetail(_selected!, character),
        ),
      ],
    );
  }

  /// FP-96 part 2: the price Java shows (Equipment.getCost, with the
  /// EQMOD costs), from the facade; the COST as written without one.
  String _price(Equipment item, dynamic character) {
    if (character is CharacterFacadeImpl) {
      final c = (character.itemCost(item) * 100).round() / 100;
      return c == c.roundToDouble() ? '${c.toInt()}' : '$c';
    }
    try {
      return item.getString(StringKey.cost) ?? '';
    } catch (_) {
      return '';
    }
  }

  Widget _buildItemDetail(Equipment item, dynamic character) {
    // Pull parsed LST data
    final cost = _price(item, character);
    String wt = '';
    String damage = '';
    String wield = '';
    List<String> types = [];
    try {
      final w = item.getSafeObject(cdom.CDOMObjectKey.getConstant<double>('WEIGHT'));
      if (w != null) wt = tr('fp_equip_0Lb', ['$w']);
    } catch (_) {}
    try { damage = item.getString(StringKey.damage) ?? ''; } catch (_) {}
    try { wield = item.getString(StringKey.nameText) ?? ''; } catch (_) {}
    try {
      final typeList = item.getSafeListFor(ListKey.getConstant<String>('TYPE'));
      types = typeList.cast<String>().take(6).toList();
    } catch (_) {}

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(item.getListName(),
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          _row(tr('fp_inv_key'), item.getKeyName()),
          if (cost.isNotEmpty) _row(tr('in_igEqModelColCost'), tr('fp_inv_0Gp', [cost])),
          if (wt.isNotEmpty) _row(tr('in_igEqModelColWeight'), wt),
          if (damage.isNotEmpty) _row(tr('in_igInfoLabelTextDamage'), damage),
          if (wield.isNotEmpty) _row(tr('in_igInfoLabelTextWield'), wield),
          if (types.isNotEmpty) _row(tr('in_igInfoLabelTextType'), types.join(', ')),
          if (item.getSourceURI() != null)
            _row(tr('in_igInfoLabelTextSource'),
                Uri.parse(item.getSourceURI()!).pathSegments.last),
          const SizedBox(height: 16),
          if (character != null)
            ElevatedButton.icon(
              icon: const Icon(Icons.add_shopping_cart),
              label: Text(tr('fp_inv_addToGear')),
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                // FP-96 part 2 review N1: a composite bow asks for its
                // strength rating first, as Java's customiser.
                final ratings = character is CharacterFacadeImpl
                    ? character.strengthRatingChoices(item)
                    : const <String>[];
                String? rating;
                List<(EqModEquipment, String)>? custom;
                if (ratings.isNotEmpty) {
                  rating = await _askStrengthRating(item, ratings);
                  if (rating == null) return;
                } else if (character is CharacterFacadeImpl) {
                  // FP-159 phase 2: any other MODS:REQUIRED item asks for
                  // the modifiers (and their choices) Java's customiser
                  // needs before it can be bought, one step at a time
                  // (2b app check S1: a scroll's three).
                  if (character.customChoiceMods(item).isNotEmpty) {
                    custom = await _askCustomChoice(character, item);
                    if (custom == null) return;
                  }
                }
                final refused = _addToGear(character, item, rating: rating, custom: custom);
                final added = custom != null
                    ? (character as CharacterFacadeImpl).customisedNameAll(item, custom)
                    : rating == null
                        ? item.getListName()
                        : CharacterFacadeImpl.strengthRatedName(item.getName(), rating);
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(refused ?? tr('fp_inv_added0ToCarriedGear', [added])),
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  // FP-96: Java's PurchaseInfoTab funds panel (Total Value, Funds, Add or
  // Subtract Funds, Buy / Sell Rate, Allow Debt); the rules are the
  // facade's (getWealth, adjustFunds, the buy/sell scheme, isAllowDebt).
  final _fundsModController = TextEditingController();

  Widget _buildFundsPanel(CharacterFacadeImpl character) {
    void changed() {
      currentCharacter.notifyListeners();
      setState(() {});
    }

    void adjust(double sign) {
      final v = double.tryParse(_fundsModController.text);
      if (v == null) return;
      character.adjustFunds(v * sign);
      changed();
    }

    final scheme = character.getGearBuySellScheme();
    final schemes = [
      ...CharacterFacadeImpl.gearBuySellSchemes,
      if (!CharacterFacadeImpl.gearBuySellSchemes.any((g) => g.name == scheme.name)) scheme,
    ];
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Wrap(
        spacing: 12,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(tr('fp_inv_totalValue0Gp', [character.getWealth().toStringAsFixed(2)]), style: const TextStyle(fontSize: 12)),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text('${tr('in_igFundsLabel')} ', style: const TextStyle(fontSize: 12)),
            SizedBox(
              width: 80,
              child: TextFormField(
                key: ValueKey('funds-${character.getFunds()}'),
                initialValue: character.getFunds().toStringAsFixed(2),
                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                style: const TextStyle(fontSize: 12),
                decoration: InputDecoration(
                  isDense: true,
                  border: const OutlineInputBorder(),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  suffixText: tr('fp_inv_gp'),
                ),
                onFieldSubmitted: (v) {
                  final amount = double.tryParse(v);
                  if (amount == null) return;
                  character.setFunds(amount);
                  changed();
                },
              ),
            ),
          ]),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text('${tr('in_igAddSubFundsLabel')} ', style: const TextStyle(fontSize: 12)),
            IconButton(
                tooltip: tr('in_add'), icon: const Icon(Icons.add, size: 16), onPressed: () => adjust(1)),
            IconButton(
                tooltip: tr('fp_inv_subtract'), icon: const Icon(Icons.remove, size: 16), onPressed: () => adjust(-1)),
            SizedBox(
              width: 70,
              child: TextField(
                controller: _fundsModController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: const TextStyle(fontSize: 12),
                decoration: InputDecoration(
                  isDense: true,
                  border: const OutlineInputBorder(),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  suffixText: tr('fp_inv_gp'),
                ),
              ),
            ),
          ]),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text('${tr('in_igBuySellRateLabel')} ', style: const TextStyle(fontSize: 12)),
            DropdownButton<String>(
              value: scheme.name,
              isDense: true,
              style: const TextStyle(fontSize: 12, color: Colors.black),
              items: [for (final g in schemes) DropdownMenuItem(value: g.name, child: Text(g.toString()))],
              onChanged: (name) {
                final g = schemes.where((g) => g.name == name).firstOrNull;
                if (g == null) return;
                character.setGearBuySellScheme(g);
                changed();
              },
            ),
          ]),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Checkbox(
              value: character.isAllowDebt(),
              onChanged: (v) {
                character.setAllowDebt(v ?? false);
                changed();
              },
            ),
            Text(tr('in_igAllowDebt'), style: const TextStyle(fontSize: 12)),
          ]),
        ],
      ),
    );
  }

  Widget _buildCarriedTab(dynamic character) {
    if (character == null) {
      return Center(child: Text(tr('fp_inv_noCharacterSelected')));
    }
    final gear = _getGear(character);
    return Column(
      children: [
        if (character is CharacterFacadeImpl) _buildFundsPanel(character),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(tr('fp_inv_carriedGear0Items', [gear.length]),
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: gear.isEmpty
              ? Center(
                  child: Text(tr('fp_inv_noItemsInGear'),
                      style: const TextStyle(color: Colors.grey, fontStyle: FontStyle.italic)))
              : ListView.builder(
                  itemCount: gear.length,
                  itemBuilder: (context, i) {
                    final entry = gear[i];
                    // 2b app check S3: Java's list name, with the charges left.
                    final name = character is CharacterFacadeImpl
                        ? character.gearListName(entry)
                        : entry['name'] as String? ?? tr('fp_inv_unknown');
                    final qty = entry['qty'] as int? ?? 1;
                    return ListTile(
                      dense: true,
                      title: Text(name),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('×$qty'),
                          // Java: Sell Equipment (for currency at the sell
                          // rate) and Remove Equipment (for free).
                          IconButton(
                            tooltip: tr('in_ieSellEq'),
                            icon: const Icon(Icons.sell_outlined, size: 16),
                            onPressed: () => _removeFromGear(character, i, free: false),
                          ),
                          IconButton(
                            tooltip: tr('in_ieRemEq'),
                            icon: const Icon(Icons.remove_circle_outline,
                                size: 16, color: Colors.red),
                            onPressed: () => _removeFromGear(character, i, free: true),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  List<Map<String, dynamic>> _getGear(dynamic character) {
    try {
      final data = (character as dynamic).toJson() as Map<String, dynamic>;
      final gear = data['gear'];
      if (gear is List) return gear.cast<Map<String, dynamic>>();
    } catch (_) {}
    return [];
  }

  /// FP-96: Java addPurchasedEquipment, in the facade: null when bought,
  /// else the message why not ("Insufficient funds for purchase of ...").
  /// With [rating], a composite bow bought with that strength rating;
  /// with [custom] (FP-159 phase 2), the item with those modifiers and choices.
  String? _addToGear(dynamic character, Equipment item, {String? rating, List<(EqModEquipment, String)>? custom}) {
    if (character is! CharacterFacadeImpl) return null;
    final refused = custom != null
        ? character.buyCustomisedAll(item, custom, 1)
        : rating == null
            ? character.buyEquipment(item, 1)
            : character.buyWithStrengthRating(item, rating, 1);
    currentCharacter.notifyListeners();
    setState(() {});
    return refused;
  }

  /// FP-159 phase 2: the choices a MODS:REQUIRED item needs, as Java's
  /// customiser asks them: a modifier from the step's list, then its choice
  /// (the facade's [CharacterFacadeImpl.customChoiceFor]: a list, and for a
  /// stat or skill bonus a number). 2b app check S1: while the pick makes
  /// more modifiers available ([CharacterFacadeImpl.customStepMods]: a
  /// scroll's Arcane, then Minor, then its spell), Next takes it and asks
  /// the next step; S5: OK once the item can be bought as it is
  /// ([CharacterFacadeImpl.customCanFinish]: after a scroll's spell, with
  /// Next still there for its optional Intelligent Item). The name and cost
  /// come from the facade. Null when cancelled.
  Future<List<(EqModEquipment, String)>?> _askCustomChoice(CharacterFacadeImpl character, Equipment item) {
    final picks = <(EqModEquipment, String)>[];
    var mods = character.customStepMods(item, picks);
    var mod = mods.first;
    String? option;
    String? number;
    // Phase 2b: a spell modifier's caster, level, spell, caster level and
    // charges (Java's custom spell dialog; the first of each, the lowest
    // caster level, the most charges).
    SpellCaster? caster;
    int? level;
    String? spell;
    int? casterLevel;
    int? charges;
    void resetSpells() {
      final sc = character.spellChoiceFor(item, mod);
      if (sc == null || caster == null || level == null) return;
      spell = sc.spellsFor(caster!, level!).map((s) => s.getKeyName()).firstOrNull;
      casterLevel = sc.casterLevels(caster!, level!).firstOrNull;
    }

    void reset() {
      final c = character.customChoiceFor(mod);
      option = c == null || c.options.isEmpty ? null : c.options.first;
      number = c == null || c.numbers.isEmpty ? null : c.numbers.first;
      final sc = character.spellChoiceFor(item, mod);
      caster = sc?.casters().firstOrNull;
      level = sc?.levels().firstOrNull;
      charges = character.chargesRange(mod)?.$2;
      resetSpells();
    }

    reset();
    return showDialog<List<(EqModEquipment, String)>>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setLocal) {
        final choice = character.customChoiceFor(mod);
        final sc = character.spellChoiceFor(item, mod);
        final range = character.chargesRange(mod);
        final assoc = sc != null
            ? (caster == null || level == null || spell == null || casterLevel == null
                ? ''
                : EqModSpellChoice.association(
                    spell: spell!,
                    caster: caster!.key,
                    spellType: caster!.spellType,
                    level: level!,
                    casterLevel: casterLevel!,
                    charges: charges ?? -1))
            : choice == null || option == null
                ? ''
                : choice.association(option!, number);
        final ok = character.customChoiceAccepts(item, mod, assoc);
        final withThis = [...picks, (mod, assoc)];
        // S1: more to add after this pick (Next); S5: OK once the item can
        // be bought as it is (both can be offered: a scroll's Intelligent
        // Item after the spell is optional).
        final more = ok && character.customStepMods(item, withThis).isNotEmpty;
        final canFinish = ok && character.customCanFinish(item, withThis);
        Widget pick<T>(String key, String label, T? value, List<T> values, String Function(T) text, void Function(T) set) =>
            Row(children: [
              SizedBox(width: 90, child: Text(label)),
              Expanded(
                child: DropdownButton<T>(
                  key: ValueKey(key),
                  isExpanded: true,
                  value: values.contains(value) ? value : null,
                  items: [for (final v in values) DropdownMenuItem(value: v, child: Text(text(v)))],
                  onChanged: (v) => setLocal(() {
                    if (v != null) set(v);
                  }),
                ),
              ),
            ]);
        return AlertDialog(
          title: Text(tr('fp_inv_customize0', [item.getName()])),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final (m, _) in picks) Text(m.getDisplayName(), key: ValueKey('customPicked${m.getKeyName()}')),
            DropdownButton<EqModEquipment>(
              key: const ValueKey('customMod'),
              isExpanded: true,
              value: mod,
              items: [for (final m in mods) DropdownMenuItem(value: m, child: Text(m.getDisplayName()))],
              onChanged: (v) => setLocal(() {
                mod = v ?? mod;
                reset();
              }),
            ),
            if (choice != null && choice.options.isNotEmpty)
              DropdownButton<String>(
                key: const ValueKey('customOption'),
                isExpanded: true,
                hint: Text(choice.title),
                value: option,
                items: [for (final o in choice.options) DropdownMenuItem(value: o, child: Text(o))],
                onChanged: (v) => setLocal(() => option = v ?? option),
              ),
            if (sc != null) ...[
              pick<SpellCaster>('spellCaster', 'Class', caster, sc.casters(), (c) => c.name, (c) {
                caster = c;
                resetSpells();
              }),
              pick<int>('spellLevel', 'Level', level, sc.levels(), (l) => '$l', (l) {
                level = l;
                resetSpells();
              }),
              if (caster != null && level != null) ...[
                pick<String>('spellName', 'Spell', spell,
                    [for (final s in sc.spellsFor(caster!, level!)) s.getKeyName()], (s) => s, (s) => spell = s),
                pick<int>('casterLevel', 'Caster level', casterLevel, sc.casterLevels(caster!, level!), (l) => '$l',
                    (l) => casterLevel = l),
              ],
              if (range != null)
                pick<int>('charges', 'Charges', charges, [for (var n = range.$1; n <= range.$2; n++) n], (n) => '$n',
                    (n) => charges = n),
            ],
            if (choice != null && choice.numbers.isNotEmpty)
              DropdownButton<String>(
                key: const ValueKey('customNumber'),
                value: number,
                items: [for (final n in choice.numbers) DropdownMenuItem(value: n, child: Text(n))],
                onChanged: (v) => setLocal(() => number = v ?? number),
              ),
            const SizedBox(height: 8),
            if (ok)
              Text(tr('fp_inv_customisedCost', [
                character.customisedNameAll(item, withThis),
                character.customisedCostAll(item, withThis).toStringAsFixed(2),
              ]))
            else
              Text(sc != null ? tr('fp_inv_noSpellToChoose') : tr('fp_inv_nothingToChoose0', [choice?.title ?? ''])),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(buttonText('in_cancel'))),
            if (more)
              TextButton(
                key: const ValueKey('customNext'),
                onPressed: () => setLocal(() {
                  picks.add((mod, assoc));
                  mods = character.customStepMods(item, picks);
                  mod = mods.first;
                  reset();
                }),
                child: Text(tr('fp_inv_next')),
              ),
            if (canFinish || !more)
              TextButton(
                  key: const ValueKey('customOk'),
                  onPressed: canFinish ? () => Navigator.of(ctx).pop(withThis) : null,
                  child: Text(buttonText('in_ok'))),
          ],
        );
      }),
    );
  }

  /// FP-96 part 2 review N1: Java's customiser asks a composite bow's
  /// strength rating (BOWSTR, "STR mod"); null when cancelled.
  Future<String?> _askStrengthRating(Equipment item, List<String> ratings) {
    var chosen = ratings.contains('0') ? '0' : ratings.first;
    return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(tr('fp_inv_0STRMod', [item.getName()])),
          content: DropdownButton<String>(
            value: chosen,
            items: [for (final r in ratings) DropdownMenuItem(value: r, child: Text(r))],
            onChanged: (v) => setLocal(() => chosen = v ?? chosen),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(buttonText('in_cancel'))),
            TextButton(onPressed: () => Navigator.of(ctx).pop(chosen), child: Text(buttonText('in_ok'))),
          ],
        ),
      ),
    );
  }

  /// FP-22: the item also leaves its slots, and the bonuses are rebuilt.
  /// FP-96: one of it, sold at the sell rate, or removed for nothing ([free]).
  void _removeFromGear(dynamic character, int index, {required bool free}) {
    if (character is! CharacterFacadeImpl) return;
    character.sellGearAt(index, 1, free: free);
    currentCharacter.notifyListeners();
    setState(() {});
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          SizedBox(width: 70, child: Text('$label:', style: const TextStyle(fontWeight: FontWeight.bold))),
          Expanded(child: Text(value)),
        ]),
      );
}
