// Copyright (c) 2010 Tom Parker <thpr@users.sourceforge.net>
// Copyright 2006 (C) Aaron Divinsky <boomer70@yahoo.com>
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
// Translation of pcgen.core.AbilityCategory

import 'package:flutter_pcgen/src/cdom/base/category.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/system/language_bundle.dart';

// Stores and manages information about Ability categories (e.g., FEAT, SPECIAL_ABILITY).
class AbilityCategory implements Category<Ability> {
  static final AbilityCategory feat = AbilityCategory._('FEAT', 'Feat', 'Feats');
  static final AbilityCategory specialAbility = AbilityCategory._('SPECIAL_ABILITY', 'Special Ability', 'Special Abilities');
  static final AbilityCategory trait = AbilityCategory._('TRAIT', 'Trait', 'Traits');
  static final AbilityCategory internalVirtualCategory = AbilityCategory._('INTERNAL_VIRTUAL', 'Internal Virtual', 'Internal Virtual');

  static final Map<String, AbilityCategory> _registry = {};

  /// FP-158: the built-in categories, made before any other (Dart statics
  /// are lazy). Before, a game mode's ABILITYCATEGORY:FEAT line could make
  /// FEAT first, named "FEAT" where Java's AbilityCategory.FEAT is "Feat".
  static final List<AbilityCategory> _builtIns = [feat, specialAbility, trait, internalVirtualCategory];

  /// The registry, the built-ins made first (reading [_builtIns] makes them).
  static Map<String, AbilityCategory> get _all => _builtIns.isEmpty ? _registry : _registry;

  static AbilityCategory? get(String key) => _all[key.toUpperCase()];

  /// Every category made so far (the game mode's and the data's).
  static Iterable<AbilityCategory> all() => _all.values;

  /// Alias for [get] — used by loaders that call AbilityCategory.getCategory().
  static AbilityCategory? getCategory(String key) => get(key);

  static AbilityCategory getConstant(String key) {
    return _all[key.toUpperCase()] ??
        (throw ArgumentError('Unknown ability category: $key'));
  }

  final String _keyName;
  String _displayName;
  String _pluralName;
  String? _sourceURI;

  bool _editable = false;
  bool _editPool = false;
  bool _fractionalPool = false;
  bool _visible = true;

  // Types that restrict what abilities belong to this category
  final Set<String> _types = {};

  // The abilities that belong to this category
  final List<Ability> _abilities = [];

  AbilityCategory._(this._keyName, this._displayName, this._pluralName) {
    _registry[_keyName.toUpperCase()] = this;
  }

  factory AbilityCategory(String keyName, {String? displayName, String? pluralName}) {
    final existing = _all[keyName.toUpperCase()];
    if (existing != null) return existing;
    return AbilityCategory._(keyName, displayName ?? keyName, pluralName ?? '$keyName s');
  }

  String getKeyName() => _keyName;
  /// Java getDisplayName: an `in_` name is read from LanguageBundle (FP-175a).
  String getDisplayName() => LanguageBundle.resolve(_displayName);
  void setDisplayName(String name) { _displayName = name; }

  /// Java getPluralName: an `in_` name is read from LanguageBundle (FP-175a).
  String getPluralName() => LanguageBundle.resolve(_pluralName);
  void setPluralName(String name) { _pluralName = name; }

  String? getSourceURI() => _sourceURI;
  void setSourceURI(String? uri) { _sourceURI = uri; }

  bool isEditable() => _editable;
  void setEditable(bool editable) { _editable = editable; }

  bool isEditPool() => _editPool;
  void setEditPool(bool editPool) { _editPool = editPool; }

  bool isFractionalPool() => _fractionalPool;
  void setFractionalPool(bool fractional) { _fractionalPool = fractional; }

  bool isVisible() => _visible;
  void setVisible(bool visible) { _visible = visible; }

  // FP-158: VISIBLE:QUALIFY (Java Visibility.QUALIFY): shown only to a
  // character with a pool in it or an ability in its pool
  // (AbilityCategory.isVisibleTo(pc, view)). YES and NO as before.
  bool _qualify = false;
  bool isQualifyVisible() => _qualify;
  void setVisibility(String value) {
    final v = value.trim().toUpperCase();
    _qualify = v == 'QUALIFY';
    _visible = v != 'NO';
  }

  void addAbilityType(String type) { _types.add(type.toUpperCase()); }
  Set<String> getTypes() => Set.unmodifiable(_types);

  // POOL: — variable name for the pool size (e.g. POOL_Language)
  String _poolVarName = '';
  String getPoolVarName() => _poolVarName;
  void setPoolVarName(String v) { _poolVarName = v; }

  // DISPLAYLOCATION: — where this category appears in the UI
  String _displayLocation = '';
  /// Java getDisplayLocation: DISPLAYLOCATION, else the plural name (FP-158:
  /// 3.5e's Salient Divine Ability has none, and sorts and shows as
  /// "Salient Divine Abilities").
  String getDisplayLocation() => _displayLocation.trim().isEmpty ? getPluralName() : _displayLocation;
  void setDisplayLocation(String v) { _displayLocation = v; }

  // ABILITYLIST: — pipe-delimited list of specific ability keys in this category
  final List<String> _abilityList = [];
  void addToAbilityList(String key) { _abilityList.add(key); }
  List<String> getAbilityList() => List.unmodifiable(_abilityList);

  // CATEGORY: on an ABILITYCATEGORY line names the parent category, whose
  // abilities this category draws from (Java AbilityCategory.parentCategory).
  // Without one, a category is its own parent.
  AbilityCategory? _parent;
  void setParentCategory(AbilityCategory parent) { _parent = parent; }

  // TYPE:* (Java setAllAbilityTypes): every ability of the parent category.
  bool _allAbilityTypes = false;
  bool isAllAbilityTypes() => _allAbilityTypes;
  void setAllAbilityTypes(bool all) { _allAbilityTypes = all; }

  /// Whether [ability] is in this category's list, as Java's per-category
  /// reference manufacturer holds it: a parent category holds the abilities
  /// made with it (CATEGORY: on the ability line); a child category holds
  /// the parent's abilities that have one of its TYPEs (all of them for
  /// TYPE:*), plus those its ABILITYLIST names (AbilityCategory.populate).
  bool includesAbility(Ability ability) {
    final own = ability.getCDOMCategory();
    final parent = getParentCategory();
    if (identical(parent, this) || parent == this) return own == this;
    if (own != parent) return false;
    if (_allAbilityTypes) return true;
    for (final t in _types) {
      if (ability.isType(t)) return true;
    }
    final key = ability.getKeyName().toUpperCase();
    return _abilityList.any((k) => k.toUpperCase() == key);
  }

  List<Ability> getAbilities() => List.unmodifiable(_abilities);
  void addAbility(Ability ability) { _abilities.add(ability); }
  void removeAbility(Ability ability) { _abilities.remove(ability); }

  // --- Category<Ability> / Loadable / ClassIdentity<Ability> interface ---

  @override
  void setName(String name) { _displayName = name; }

  @override
  bool isInternal() => false;

  @override
  bool isType(String type) => _types.contains(type.toUpperCase());

  @override
  String getName() => _displayName;

  @override
  Type getReferenceClass() => Ability;

  @override
  Ability newInstance() => Ability();

  @override
  String getReferenceDescription() => _keyName;

  @override
  String getPersistentFormat() => _keyName;

  @override
  bool isMember(Ability item) {
    // Java AbilityCategory.isMember
    final cat = item.getCDOMCategory();
    return cat == this || cat == getParentCategory();
  }

  /// The parent category (Java getParentCategory); a category with no
  /// CATEGORY: of its own is its own parent.
  @override
  AbilityCategory getParentCategory() => _parent ?? this;

  @override
  String toString() => _displayName;

  @override
  bool operator ==(Object other) =>
      other is AbilityCategory &&
      _keyName.toLowerCase() == other._keyName.toLowerCase();

  @override
  int get hashCode => _keyName.toLowerCase().hashCode;
}
