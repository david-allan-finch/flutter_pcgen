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

// FP-159 phase 2b: the spell an equipment modifier with
// CHOOSE:EQBUILDER.SPELL asks for (a potion, scroll or wand), as Java's
// SpellBuilderFacadeImpl (the custom spell dialog the customiser opens,
// EquipmentBuilderFacadeImpl.getSpellChoiceForEqMod) and
// EqModSpellInfo.setSpellInfo (the association). Not done: metamagic feats,
// variants, the CLASS=/LEVEL= form (no data uses it) and the spell
// subtypes (none in the data).
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/domain.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/spell/spell.dart';

/// One caster the dialog offers: a class, or a domain.
class SpellCaster {
  final String key;
  final String name;
  final bool isDomain;

  /// The class's SPELLTYPE, "Divine" for a domain (getSpellTypeList).
  final String spellType;
  const SpellCaster(this.key, this.name, this.isDomain, this.spellType);

  // FP-159 2b app check S2: the casters are made again each time the
  // dialog asks for them, so a picked one must equal its new copy (the
  // Class box looked empty: its value was not among the items).
  @override
  bool operator ==(Object other) => other is SpellCaster && other.key == key && other.isDomain == isDomain;

  @override
  int get hashCode => Object.hash(key, isDomain);
}

class EqModSpellChoice {
  /// "Arcane", "Arcane,Divine", "" for any (parseTypeSyntax).
  final String spellType;
  final int minLevel, maxLevel;

  /// POTION, SCROLL, WAND or RING: the first the item is (Java ~134), or
  /// null.
  final String? itemType;

  final List<PCClass> _classes;
  final List<Domain> _domains;
  final List<Spell> _spells;

  EqModSpellChoice._(this.spellType, this.minLevel, this.maxLevel, this.itemType, this._classes, this._domains,
      this._spells);

  /// [choiceString] is the modifier's CHOOSE ("EQBUILDER.SPELL|Arcane|1|3");
  /// [itemTypes] the item's types; [maxPotionLevel] and [maxWandLevel] the
  /// settings that cap a potion's and a wand's spell level.
  factory EqModSpellChoice.parse(String choiceString, List<String> itemTypes,
      {required List<PCClass> classes,
      required List<Domain> domains,
      required List<Spell> spells,
      int maxPotionLevel = 3,
      int maxWandLevel = 4}) {
    // Java cuts the 15 letters of EQBUILDER.SPELL; the tokenizer skips
    // empty parts.
    final rest = choiceString.length > 15 ? choiceString.substring(15) : '';
    final parts = [for (final s in rest.split('|')) if (s.isNotEmpty) s];
    var type = '';
    var min = 0, max = 9;
    if (parts.isNotEmpty) {
      type = const {'ANY', 'ALL'}.contains(parts.first.toUpperCase()) ? '' : parts.first;
      var i = 1;
      for (; i < parts.length; i++) {
        final n = int.tryParse(parts[i]);
        if (n != null) {
          min = n;
          i++;
          break;
        }
      }
      if (i < parts.length) max = int.tryParse(parts[i]) ?? max;
    }
    final up = [for (final t in itemTypes) t.toUpperCase()];
    final itemType = ['POTION', 'SCROLL', 'WAND', 'RING'].where(up.contains).firstOrNull;
    if (itemType == 'POTION' && max > maxPotionLevel) max = maxPotionLevel;
    if (itemType == 'WAND' && max > maxWandLevel) max = maxWandLevel;
    return EqModSpellChoice._(type, min, max, itemType, classes, domains, spells);
  }

  bool _typeOk(String t) => spellType.isEmpty || spellType.contains(t);

  /// The classes with spells whose SPELLTYPE fits, by name, then the
  /// domains with spells when the type is any or Divine (buildLists ~377).
  List<SpellCaster> casters() {
    final classKeys = {for (final s in _spells) for (final cl in s.getClassLevels()) cl.classKey.toUpperCase()};
    final domainKeys = {for (final s in _spells) for (final dl in s.getDomainLevels()) dl.classKey.toUpperCase()};
    final cls = [
      for (final c in _classes)
        if (classKeys.contains(c.getKeyName().toUpperCase()) && _typeOk(c.getSpellType()))
          SpellCaster(c.getKeyName(), c.getDisplayName(), false, c.getSpellType()),
    ]..sort((a, b) => a.name.compareTo(b.name));
    final doms = spellType.isEmpty || spellType.contains('Divine')
        ? ([
            for (final d in _domains)
              if (domainKeys.contains(d.getKeyName().toUpperCase()))
                SpellCaster(d.getKeyName(), d.getDisplayName(), true, 'Divine'),
          ]..sort((a, b) => a.name.compareTo(b.name)))
        : const <SpellCaster>[];
    return [...cls, ...doms];
  }

  /// The spell levels offered: [minLevel] to [maxLevel].
  List<int> levels() => [for (var l = minLevel; l <= maxLevel; l++) l];

  /// Java Spell.isAllowed for [itemType] (canCreateItem): the spell's ITEM
  /// names it, or does not forbid it ("[Scroll]"); a potion must be named.
  bool canCreate(Spell spell) {
    final t = itemType;
    if (t == null) return true;
    final items = [
      for (final s in spell.getSafeListFor<String>(ListKey.getConstant<String>('ITEM_TYPES')))
        for (final x in s.split(',')) x.trim().toUpperCase(),
    ];
    final allowed = items.contains(t);
    final prohibited = t == 'POTION' || items.contains('[$t]');
    return allowed || !prohibited;
  }

  /// The spells of [caster] at [level] the item can hold, by name
  /// (processLevelChange).
  List<Spell> spellsFor(SpellCaster caster, int level) => [
        for (final s in _spells)
          if ((caster.isDomain ? s.getDomainLevels() : s.getClassLevels()).any(
                  (cl) => cl.classKey.toUpperCase() == caster.key.toUpperCase() && cl.level == level) &&
              canCreate(s))
            s,
      ]..sort((a, b) => a.getDisplayName().compareTo(b.getDisplayName()));

  PCClass? _casterClass(SpellCaster caster) {
    final key = (caster.isDomain ? 'Cleric' : caster.key).toUpperCase();
    return _classes.where((c) => c.getKeyName().toUpperCase() == key).firstOrNull;
  }

  /// The caster levels for a spell of [level] (recalcCasterLevelDetails):
  /// from the first class level whose CAST row (KNOWN when the class has
  /// no CAST) reaches that spell level (at least 1), to the class's level
  /// limit or 20. A domain casts as the Cleric.
  List<int> casterLevels(SpellCaster caster, int level) {
    final cls = _casterClass(caster);
    final top = cls != null && cls.hasMaxLevel() ? cls.getLevelLimit() : 20;
    var min = 1;
    if (cls != null) {
      final cast = cls.definedCastLevels.isNotEmpty;
      for (var l = 1; l <= top; l++) {
        final row = cast ? cls.getCastSlotsAt(l) : cls.getKnownSlotsAt(l);
        if (row.length > level) {
          min = l < 1 ? 1 : l;
          break;
        }
      }
    }
    return [for (var l = min; l <= top; l++) l];
  }

  /// Java EqModSpellInfo.setSpellInfo's association, each tag followed by
  /// a space; CHARGES only when given (above 0).
  static String association(
      {required String spell,
      required String caster,
      required String spellType,
      required int level,
      required int casterLevel,
      int charges = -1}) {
    final b = StringBuffer('SPELLNAME[$spell] CASTER[$caster] SPELLTYPE[$spellType] SPELLLEVEL[$level] '
        'CASTERLEVEL[$casterLevel] ');
    if (charges > 0) b.write('CHARGES[$charges] ');
    return b.toString();
  }

  /// Java CoreUtility.ordinal: 1st, 2nd, 3rd, 4th ... 11th ... 21st.
  static String ordinal(int n) {
    final last = n % 10;
    final suffix = (n < 4 || n > 20) && last >= 1 && last <= 3 ? const ['st', 'nd', 'rd'][last - 1] : 'th';
    return '$n$suffix';
  }

  /// EqModNameOpt.SPELL's part for one association: "Magic Missile/Wizard/1st".
  static String namePart(String association) {
    String tag(String t) {
      final i = association.indexOf('$t[');
      if (i < 0) return '';
      final j = association.indexOf(']', i);
      return j < 0 ? '' : association.substring(i + t.length + 1, j);
    }

    final cl = int.tryParse(tag('CASTERLEVEL')) ?? 0;
    return '${tag('SPELLNAME')}/${tag('CASTER')}/${ordinal(cl)}';
  }
}
