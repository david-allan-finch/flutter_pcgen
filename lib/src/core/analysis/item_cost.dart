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
// Based on PCGen (pcgen.org)

// FP-96 part 2: an item's price as Java's Equipment.getCost (Equipment.java
// 642-870), with EqModCost (addItemCosts, getCostDouble, getCost and its
// %-replacements) and the equipment terms the cost formulas use
// (BASECOST, PLUSTOTAL, HEADPLUSTOTAL, ALTPLUSTOTAL, WT, SIZE, BASEQTY).
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/eq_mod_equipment.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/core/size_adjustment.dart';
import 'package:flutter_pcgen/src/rules/formula_evaluator.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';

/// An equipment modifier on one head of an item, with its choices (Java's
/// associations: each argument of `KEY|arg|arg`, "=" read as "|").
class _HeadMod {
  final Equipment mod;
  final List<String> choices;
  _HeadMod(this.mod, this.choices);
}

/// Java's sizes in SIZEORDER (Fine 0 ... Colossal 8), by their letter.
const _sizeLetters = 'FDTSMLHGC';

/// The price of an item as Java works it out: its COST, the EQMOD costs
/// before and after sizing (ITEMCOST bonuses, COST formulas with their
/// choices), the cost of its pluses from the game mode, double cost for
/// an item with no fixed place, and never below 0 because of the EQMODs.
class ItemCost {
  /// The data's equipment modifiers, by key in upper case.
  final Map<String, Equipment> eqMods;

  /// The game mode's PLUSCOST formulas, by item type in upper case.
  final Map<String, String> plusCosts;

  /// For %SPELLCOST and %SPELLXPCOST (a spell by name, case ignored), and
  /// %CASTERLEVEL's ITEMCREATE (a class by key, case ignored).
  final DataSet? dataSet;

  ItemCost(this.eqMods, {Map<String, String> plusCosts = const {}, this.dataSet})
      : plusCosts = {for (final e in plusCosts.entries) e.key.toUpperCase(): e.value};

  /// The modifiers of [ds] (EqModEquipment entries) and [plusCosts].
  factory ItemCost.of(DataSet ds, {Map<String, String> plusCosts = const {}}) => ItemCost({
        for (final e in ds.equipment)
          if (e is EqModEquipment && e.getKeyName().isNotEmpty) e.getKeyName().toUpperCase(): e,
      }, plusCosts: plusCosts, dataSet: ds);

  /// Java Equipment.getCost for [item] with its data EQMODs (EQMOD_INFO,
  /// ALT_EQMOD_INFO), or [eqModInfo] / [altEqModInfo] ("KEY|arg|arg"
  /// each) for a customised one.
  double getCost(Equipment item, {List<String>? eqModInfo, List<String>? altEqModInfo}) =>
      _Calc(this, item, _head(eqModInfo ?? _info(item, 'EQMOD_INFO')),
              _head(altEqModInfo ?? _info(item, 'ALT_EQMOD_INFO')))
          .cost();

  /// Java CharacterFacadeImpl.hasBeenAdjusted: a modifier other than a
  /// base material on either head (MODS:REQUIRED items need one).
  bool hasBeenAdjusted(Equipment item, {List<String>? eqModInfo, List<String>? altEqModInfo}) => [
        ..._head(eqModInfo ?? _info(item, 'EQMOD_INFO')),
        ..._head(altEqModInfo ?? _info(item, 'ALT_EQMOD_INFO')),
      ].any((m) => !_isType(m.mod, 'BaseMaterial'));

  /// The item's types as Java's Equipment.typeList(true): its TYPEs and
  /// its modifiers' ITYPEs (upper case, MAGIC first).
  List<String> typeList(Equipment item, {List<String>? eqModInfo}) =>
      _Calc(this, item, _head(eqModInfo ?? _info(item, 'EQMOD_INFO')), const []).types;

  /// FP-159 phase 2: Java EquipmentBuilderFacadeImpl.refreshAvailList, the
  /// modifiers the customiser offers for [item] (with [eqModInfo] on it):
  /// each data modifier that is visible on the item (Equipment.isVisible:
  /// VISIBLE:QUALIFY when its PREs pass with the item, else unless VISIBLE
  /// is NO or EXPORT) and is of TYPE ALL or of one of the item's types
  /// ([typeList]). In the data's order.
  List<Equipment> availableMods(Equipment item, {List<String>? eqModInfo}) {
    final calc = _Calc(this, item, _head(eqModInfo ?? _info(item, 'EQMOD_INFO')), const []);
    final ctx = _ItemPrereqCtx(calc, true);
    final types = calc.types;
    return [
      for (final mod in eqMods.values)
        if (_visibleOn(mod, ctx) && (_isType(mod, 'ALL') || types.any((t) => _isType(mod, t)))) mod,
    ];
  }

  static bool _visibleOn(Equipment mod, PrereqContext ctx) {
    final vis = mod.getSafeObject(CDOMObjectKey.getConstant<String>('VISIBLE'));
    if (vis == 'QUALIFY') {
      return mod
          .getSafeListFor<ParsedPrereq>(ListKey.getConstant<ParsedPrereq>('PARSED_PREREQ'))
          .every((p) => p.evaluate(ctx));
    }
    return vis != 'NO' && vis != 'EXPORT';
  }

  // ---- Sizes: ITEMCOST, ITEMWEIGHT and ITEMCAPACITY on the size lines ------

  /// The data set's size called [name] (its key, name or display name, case
  /// ignored), or the one whose name starts with the letter [name] ("M").
  SizeAdjustment? sizeNamed(String name) {
    final sizes = dataSet?.sizeAdjustments ?? const <SizeAdjustment>[];
    final n = name.trim().toLowerCase();
    if (n.isEmpty) return null;
    for (final z in sizes) {
      if (z.getKeyName().toLowerCase() == n || z.getDisplayName().toLowerCase() == n) return z;
    }
    if (n.length == 1) {
      for (final z in sizes) {
        if (z.getKeyName().toLowerCase().startsWith(n)) return z;
      }
    }
    return null;
  }

  /// Java PlayerCharacter.getSizeBonusTo(size, bonusType, typeList,
  /// default): the size line's [bonusType] bonus to `TYPE.<type>` for the
  /// first of [types] that has one other than 0; else [defaultValue].
  static double sizeBonusTo(SizeAdjustment? size, String bonusType, List<String> types, double defaultValue) {
    if (size == null) return defaultValue;
    final bonuses = [
      ...size.getSafeListFor<ParsedBonus>(ListKey.getConstant<ParsedBonus>('PARSED_BONUS')),
      // A game mode's size lines keep their BONUS tokens as text.
      for (final t in size.rawTokens)
        if (t.toUpperCase().startsWith('BONUS:')) ?ParsedBonus.parse(t.substring(6)),
    ];
    for (final type in types) {
      final target = 'TYPE.$type'.toUpperCase();
      var a = 0.0;
      for (final b in bonuses) {
        if (b.category.toUpperCase() != bonusType) continue;
        if (!b.targets.any((t) => _Calc._target(t).toUpperCase() == target)) continue;
        a += FormulaEvaluator.evaluate(b.formula, const FormulaContext());
      }
      if (a != 0) return a;
    }
    return defaultValue;
  }

  /// Java Equipment.getCostAdjustedForSize: the COST times ITEMCOST of the
  /// new size over ITEMCOST of the base size.
  double costSizeMultiplier(Equipment item, SizeAdjustment? newSize, SizeAdjustment? baseSize) {
    final types = typeList(item);
    return sizeBonusTo(newSize, 'ITEMCOST', types, 1) / sizeBonusTo(baseSize, 'ITEMCOST', types, 1);
  }

  /// Java Equipment.getWeightMultiplier: ITEMWEIGHT of the new size over
  /// ITEMWEIGHT of the item's size.
  double weightSizeMultiplier(Equipment item, SizeAdjustment? newSize, SizeAdjustment? currentSize) {
    final types = typeList(item);
    return sizeBonusTo(newSize, 'ITEMWEIGHT', types, 1) / sizeBonusTo(currentSize, 'ITEMWEIGHT', types, 1);
  }

  /// Java Equipment.resizeItem: a container's capacity times ITEMCAPACITY
  /// of the new size.
  double capacitySizeMultiplier(Equipment item, SizeAdjustment? newSize) =>
      sizeBonusTo(newSize, 'ITEMCAPACITY', typeList(item), 1);

  static List<String> _info(Equipment item, String key) =>
      [for (final s in item.getSafeListFor<String>(ListKey.getConstant<String>(key))) s];

  List<_HeadMod> _head(List<String> info) => [
        for (final s in info)
          if (eqMods[s.split('|').first.trim().toUpperCase()] case final mod?)
            _HeadMod(mod, [
              for (final a in s.split('|').skip(1))
                if (a.isNotEmpty) a.replaceAll('=', '|'),
            ]),
      ];
}

bool _isType(Equipment o, String type) =>
    o.getSafeListFor<String>(ListKey.getConstant<String>('TYPE')).any((t) => t.toUpperCase() == type.toUpperCase());

/// One getCost run (Java keeps calculatingCost and weightAlreadyUsed on
/// the item for it).
class _Calc {
  final ItemCost ic;
  final Equipment item;
  final List<_HeadMod> primary, alt;
  late final List<String> types = _typeList();
  late final int baseQty = _baseQty();
  late final double baseCost = double.tryParse(item.getString(StringKey.cost)?.trim() ?? '') ?? 0;
  bool calculatingCost = false, weightAlreadyUsed = false;

  _Calc(this.ic, this.item, this.primary, this.alt);

  int _baseQty() {
    final q = item.getSafeObject(CDOMObjectKey.getConstant<int>('BASE_QTY'));
    return q is int && q > 0 ? q : 1;
  }

  bool isType(String t) => types.contains(t.toUpperCase());

  /// Java Equipment.typeList(true): the item's TYPEs, ADDTYPE's choices,
  /// each modifier's ARMORTYPE change and ITYPEs; MAGIC first.
  List<String> _typeList() {
    var calc = <String>{
      for (final t in item.getSafeListFor<String>(ListKey.getConstant<String>('TYPE'))) t.toUpperCase(),
    };
    final mod = <String>[];
    for (final m in primary) {
      if (m.mod.getKeyName().toUpperCase() == 'ADDTYPE') {
        for (final c in m.choices) {
          if (!calc.contains(c.toUpperCase())) mod.add(c.toUpperCase());
        }
      }
    }
    for (final m in primary) {
      for (final ch in m.mod.getSafeListFor<String>(ListKey.getConstant<String>('ARMORTYPE_CHANGES'))) {
        final p = ch.split('|');
        final from = p[0].trim().toUpperCase(), to = p.length > 1 ? p[1].trim().toUpperCase() : '';
        if (!calc.contains(from)) continue;
        calc = {for (final t in calc) if (t == from) ...[if (to.isNotEmpty) to] else t};
        mod.remove(from);
        break;
      }
      for (final t in m.mod.getSafeListFor<String>(ListKey.getConstant<String>('ITYPE_LIST'))) {
        final u = t.toUpperCase();
        if (calc.contains('BOTH') && calc.contains('MELEE') && (u == 'RANGED' || u == 'THROWN')) continue;
        if (!calc.contains(u) && !mod.contains(u)) mod.add(u);
      }
    }
    final out = [...calc, ...mod];
    if (out.remove('MAGIC')) out.insert(0, 'MAGIC');
    return out;
  }

  int plusForHead(bool primaryHead) {
    var plus = 0;
    for (final m in primaryHead ? primary : alt) {
      plus += (m.choices.isEmpty ? 1 : m.choices.length) * _plus(m.mod);
    }
    return plus;
  }

  static int _plus(Equipment mod) {
    final p = mod.getSafeObject(CDOMObjectKey.getConstant<int>('PLUS'));
    return p is int ? p : 0;
  }

  /// The equipment terms (Java TermEvaluatorBuilderEQVar).
  Map<String, double> vars(bool primaryHead) {
    final size = item.getSafeObject(CDOMObjectKey.getConstant<String>('RACE_SIZE'));
    final sizeIdx = size is String && size.isNotEmpty ? _sizeLetters.indexOf(size[0].toUpperCase()) : -1;
    final wt = item.getSafeObject(CDOMObjectKey.getConstant<double>('WEIGHT'));
    return {
      'BASECOST': baseCost,
      'PLUSTOTAL': plusForHead(true).toDouble(),
      'HEADPLUSTOTAL': plusForHead(primaryHead).toDouble(),
      'ALTPLUSTOTAL': plusForHead(false).toDouble(),
      'BASEQTY': baseQty.toDouble(),
      'SIZE': (sizeIdx < 0 ? 4 : sizeIdx).toDouble(),
      // Java EQWeightTermEvaluator: once per cost, then 0.
      'WT': calculatingCost && weightAlreadyUsed ? 0 : ((wt as num?)?.toDouble() ?? 0),
    };
  }

  double eval(String formula, bool primaryHead, [Map<String, double> extra = const {}]) {
    final v = vars(primaryHead)..addAll(extra);
    if (calculatingCost && RegExp(r'\bWT\b').hasMatch(formula)) weightAlreadyUsed = true;
    return FormulaEvaluator.evaluate(formula, FormulaContext(variables: v));
  }

  // ---- getCost -----------------------------------------------------------

  double cost() {
    // Pre-sizing: each modifier's ITEMCOST bonuses (Java also adds BASECOST
    // from COSTPRE, which no data uses).
    var c = 0.0;
    for (final primaryHead in [true, false]) {
      for (final m in primaryHead ? primary : alt) {
        final count = m.choices.isEmpty ? 1 : m.choices.length;
        c += addItemCosts(m, primaryHead, baseQty * count);
      }
    }
    final itemCost = baseCost + c;

    calculatingCost = true;
    weightAlreadyUsed = false;
    final modifierCosts = <double>[];
    final p = postSizing(true, modifierCosts);
    modifierCosts.sort();
    final a = postSizing(false, <double>[]);
    calculatingCost = false;
    var nonDouble = p.nonDouble + a.nonDouble;
    var c1 = p.cost + a.cost + costFromPluses(p.plus, a.plus);

    if (!isType('AMMUNITION') && !isType('ARMOR') && !isType('SHIELD') && !isType('WEAPON')) {
      if (!_magicLimited()) {
        if (!_ignoresCostDouble()) c1 = (c1 - nonDouble) * 2 + nonDouble;
      } else {
        for (var i = modifierCosts.length - 2; i >= 0; --i) {
          c1 += modifierCosts[i];
        }
      }
    }
    // Don't allow the modifiers to push the value further into the negatives.
    if (c1 >= 0 && c1 + itemCost < 0) return 0;
    return c1 + itemCost;
  }

  bool _magicLimited() => const [
        'HEADGEAR', 'EYEGEAR', 'CAPE', 'AMULET', 'SUIT', 'ROBE', 'SHIRT', 'BRACER', 'GLOVE', 'RING', 'BELT', 'BOOT',
      ].any(isType);

  bool _ignoresCostDouble() => const ['MANTLE', 'POTION', 'SCROLL', 'STAFF', 'WAND'].any(isType);

  ({double cost, double nonDouble, int plus}) postSizing(bool primaryHead, List<double> modifierCosts) {
    var cost = 0.0, nonDouble = 0.0;
    var plus = 0;
    for (final m in primaryHead ? primary : alt) {
      var count = m.choices.isEmpty ? 1 : m.choices.length;
      final formula = m.mod.getString(StringKey.cost)?.trim() ?? '';
      final f = formula.isEmpty ? '0' : formula;
      final double modCost;
      final dbl = costDouble(m.mod);
      if (m.choices.isNotEmpty && f != _costFor(f, m.choices.first)) {
        var sum = 0.0;
        for (final choice in m.choices) {
          final v = _calcEqModCost(_costFor(f, choice), primaryHead);
          sum += v;
          if (!dbl) {
            nonDouble += v;
          } else {
            modifierCosts.add(v);
          }
        }
        modCost = sum;
        count = 1;
      } else {
        modCost = _calcEqModCost(f, primaryHead);
        if (dbl) {
          modifierCosts.add(modCost);
        } else {
          nonDouble += modCost;
        }
      }
      // Per D20 FAQ adjustments for special materials are per piece.
      cost += _isType(m.mod, 'BaseMaterial') ? modCost * baseQty : modCost;
      plus += _plus(m.mod) * count;
    }
    return (cost: cost, nonDouble: nonDouble, plus: plus);
  }

  /// Java calcEqModCost: BASECOST is the cost of one of a batch.
  double _calcEqModCost(String formula, bool primaryHead) =>
      eval(formula.replaceAll('BASECOST', '(BASECOST/$baseQty)'), primaryHead);

  /// Java EqModCost.getCostDouble (COSTDOUBLE is set by no data).
  static bool costDouble(Equipment mod) {
    if (_isType(mod, 'MagicalEnhancement') || _isType(mod, 'BaseMaterial')) return false;
    if (mod.getSafeListFor<String>(ListKey.getConstant<String>('ITYPE_LIST')).any((t) => t.toUpperCase() == 'MAGIC')) {
      return true;
    }
    for (final p in mod.getSafeListFor<ParsedPrereq>(ListKey.getConstant<ParsedPrereq>('PARSED_PREREQ'))) {
      final parts = p.raw.split(',');
      if (p.type == 'PRETYPE' && parts.length == 2) {
        final k = parts[1].trim().toUpperCase();
        if (k == 'EQMODTYPE=MAGICALENHANCEMENT' || k == 'EQMODTYPE.MAGICALENHANCEMENT') return true;
      }
    }
    return false;
  }

  /// Java Equipment.getCostFromPluses: the game mode's PLUSCOST for the
  /// first of the item's types that has one (Java means the costliest,
  /// but its test `compareTo(...) > 1` is never true), else ANY's.
  double costFromPluses(int plus, int altPlus) {
    if (plus == 0 && altPlus == 0) return 0;
    final extra = {
      'PLUS': plus.toDouble(),
      'ALTPLUS': altPlus.toDouble(),
      if (isType('AMMUNITION')) 'BASEQTY': baseQty.toDouble(),
    };
    for (final t in types) {
      final f = ic.plusCosts[t];
      if (f != null) return eval(f, true, extra);
    }
    final any = ic.plusCosts['ANY'];
    return any == null ? 0 : eval(any, true, extra);
  }

  // ---- EqModCost.addItemCosts --------------------------------------------

  /// The modifier's bonuses for this item (Java EquipmentModifier
  /// getBonusList(parent)): those with no %CHOICE once, those with one
  /// once per choice.
  List<ParsedBonus> _bonuses(_HeadMod m) => [
        for (final b in m.mod.getSafeListFor<ParsedBonus>(ListKey.getConstant<ParsedBonus>('PARSED_BONUS')))
          if (!b.formula.contains('%CHOICE') && !b.targets.any((t) => t.contains('%CHOICE')) &&
              !b.prereqs.any((p) => p.raw.contains('%CHOICE')))
            b,
        for (final t in m.mod.getSafeListFor<String>(ListKey.getConstant<String>('CHOICE_BONUS_TEXT')))
          for (final choice in m.choices) ?ParsedBonus.parse(t.replaceAll('%CHOICE', choice)),
      ];

  /// Java EqModCost.addItemCosts(eqMod, pc, "ITEMCOST", qty, item): each
  /// `TYPE.a.b` target all of whose types the item has, then the
  /// modifier's bonus to it, times [qty].
  double addItemCosts(_HeadMod m, bool primaryHead, int qty) {
    final bonuses = _bonuses(m);
    final targets = <String>{};
    for (final b in bonuses) {
      if (b.category.toUpperCase() != 'ITEMCOST' || b.targets.isEmpty) continue;
      final t = _target(b.targets.first);
      if (t.length < 5) continue;
      final subs = t.substring(5).split('.').where((s) => s.isNotEmpty).toList();
      if (subs.every(isType)) targets.add(['TYPE', ...subs].join('.').toUpperCase());
    }
    var val = 0.0;
    for (final target in targets) {
      val += bonusTo(bonuses, 'ITEMCOST', target, primaryHead);
    }
    return val * qty;
  }

  /// The bonuses of [category] to [target] whose prerequisites the item
  /// meets (Java EquipmentModifier.bonusTo with the item as the parent).
  double bonusTo(List<ParsedBonus> bonuses, String category, String target, bool primaryHead) {
    final ctx = _ItemPrereqCtx(this, primaryHead);
    var total = 0.0;
    for (final b in bonuses) {
      if (b.category.toUpperCase() != category) continue;
      if (!b.targets.any((t) => _target(t).toUpperCase() == target)) continue;
      if (!b.prereqs.every((p) => p.evaluate(ctx))) continue;
      total += eval(b.formula, primaryHead);
    }
    return total;
  }

  /// Java's ItemCost bonus token stores `TYPE=x` as `TYPE.x` (case-sensitive
  /// startsWith, as FP-157's ParsedBonus.parse; here for targets read before).
  static String _target(String t) => t.startsWith('TYPE=') ? t.replaceAll('=', '.') : t;

  // ---- EqModCost.getCost: the %-replacements ------------------------------

  /// Java EqModCost.getCost(eqMod, listEntry).
  String _costFor(String formula, String entry) {
    var f = formula;
    if (f.contains('%SPELLLEVEL')) {
      final level = _spellInfo(entry, 'SPELLLEVEL');
      f = f.replaceAll('%SPELLLEVEL', level == 0 ? '0.5' : '$level');
    }
    if (f.contains('%SPELLCOST')) {
      final spell = _spell(_spellInfoString(entry, 'SPELLNAME'));
      f = f.replaceAll('%SPELLCOST', spell?.getString(StringKey.cost)?.trim() ?? '0');
    }
    if (f.contains('%SPELLXPCOST')) {
      final spell = _spell(_spellInfoString(entry, 'SPELLNAME'));
      final xp = spell?.getSafeObject(CDOMObjectKey.getConstant<int>('XP_COST'));
      f = f.replaceAll('%SPELLXPCOST', '${xp is int ? xp : 0}');
    }
    if (f.contains('%CASTERLEVEL')) f = f.replaceAll('%CASTERLEVEL', '(${_casterLevel(entry)})');
    if (f.contains('%CHARGES')) f = f.replaceAll('%CHARGES', '${_spellInfo(entry, 'CHARGES')}');
    if (f.contains('%CHOICE')) {
      final v = int.tryParse(entry.substring(entry.lastIndexOf('|') + 1).replaceFirst('+', '').trim()) ?? 0;
      f = f.replaceAll('%CHOICE', '$v');
    }
    return f;
  }

  /// %CASTERLEVEL: the CASTERLEVEL, times the CASTER class's ITEMCREATE.
  String _casterLevel(String entry) {
    final cl = _spellInfo(entry, 'CASTERLEVEL');
    final key = _spellInfoString(entry, 'CASTER');
    if (key.isEmpty) return '$cl';
    final cls = ic.dataSet?.classes.where((c) => c.getKeyName().toLowerCase() == key.toLowerCase()).firstOrNull;
    final create = cls?.getString(StringKey.itemcreate) ?? '';
    if (create.isEmpty) return '$cl';
    final parts = RegExp(r'[+\-*/()]|[^+\-*/()]+').allMatches(create).map((m) => m.group(0)!).toList();
    if (parts.length == 1) return '$cl*$create';
    return [for (final p in parts) p == 'CL' ? '$cl' : p].join();
  }

  dynamic _spell(String name) => name.isEmpty
      ? null
      : ic.dataSet?.spells.where((s) => s.getKeyName().toLowerCase() == name.toLowerCase()).firstOrNull;

  /// Java EqModSpellInfo.getSpellInfoString: the text in `TAG[...]`.
  static String _spellInfoString(String entry, String tag) {
    final i = entry.indexOf('$tag[');
    if (i < 0) return '';
    final end = entry.indexOf(']', i);
    return end < 0 ? '' : entry.substring(i + tag.length + 1, end);
  }

  static int _spellInfo(String entry, String tag) =>
      int.tryParse(_spellInfoString(entry, tag).replaceFirst('+', '').trim()) ?? 0;
}

/// The item as a bonus's prerequisites see it (Java PrereqHandler with the
/// item as the source): its types and its modifiers' types (EQMODTYPE=),
/// its WIELD, and the equipment terms as variables.
class _ItemPrereqCtx extends PrereqContext implements WieldSource {
  final _Calc calc;
  final bool primaryHead;
  _ItemPrereqCtx(this.calc, this.primaryHead);

  @override
  late final List<String> objectTypes = [
    ...calc.types,
    for (final m in primaryHead ? calc.primary : calc.alt)
      for (final t in m.mod.getSafeListFor<String>(ListKey.getConstant<String>('TYPE'))) 'EQMODTYPE=$t',
  ];

  @override
  String get wieldName => calc.item.getWieldName();

  @override
  double getVariable(String name) => calc.vars(primaryHead)[name.toUpperCase()] ?? 0;

  @override String get alignmentKey => '';
  @override String get raceKey => '';
  @override int get totalLevel => 0;
  @override List<String> get classSkillNames => const [];
  @override List<String> selectedAbilityKeys([String? category]) => const [];
  @override double getSkillRanks(String skillName) => 0;
  @override int getStatScore(String statAbb) => 0;
  @override String get deityKey => '';
  @override List<String> get domainKeys => const [];
  @override List<String> get languageNames => const [];
  @override List<String> get visionTypes => const [];
  @override List<String> get templateKeys => const [];
  @override List<String> get weaponProficiencies => const [];
  @override String get sizeKey => 'M';
  @override String get baseSizeKey => 'M';
  @override List<String> get raceTypes => const [];
  @override int get ageSetIndex => 0;
  @override int ageSetNamed(String name) => -1;
  @override Set<String> get knownSpellNamesLower => const {};
  @override String spellSchoolFor(String spellName) => '';
  @override String spellSubSchoolFor(String spellName) => '';
  @override String spellDescriptorFor(String spellName) => '';
}
