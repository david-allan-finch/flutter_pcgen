// Copyright 2007 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.rules.context.RuntimeReferenceContext

import 'package:flutter_pcgen/src/base/util/case_insensitive_map.dart';
import 'package:flutter_pcgen/src/cdom/base/category.dart' show Category;
import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/base/class_identity.dart';
import 'package:flutter_pcgen/src/cdom/base/loadable.dart';
import 'package:flutter_pcgen/src/cdom/reference/cdom_factory.dart';
import 'package:flutter_pcgen/src/cdom/reference/manufacturable_factory.dart';
import 'package:flutter_pcgen/src/cdom/reference/reference_manufacturer.dart';
import 'package:flutter_pcgen/src/cdom/reference/unconstructed_validator.dart';
import 'package:flutter_pcgen/src/core/ability.dart';

// stub: BasicClassIdentity not yet translated
class BasicClassIdentity {
  static ClassIdentity<T> getIdentity<T>(Type cl) {
    throw UnimplementedError('BasicClassIdentity.getIdentity stub'); // stub
  }
}

// stub: SimpleReferenceManufacturer not yet translated
class SimpleReferenceManufacturer<T extends Loadable>
    implements ReferenceManufacturer<T> {
  final dynamic _factory;
  SimpleReferenceManufacturer(this._factory);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString()); // stub
}

/// Minimal abstract base that mirrors Java's AbstractReferenceContext API
/// as needed by RuntimeReferenceContext and its subclasses.
///
/// The pre-existing abstract_reference_context.dart is a simpler stub;
/// this class extends the new full API.
/// The registry key of an ability: its category and key, case ignored.
/// Java keeps one reference manufacturer per ability category, keyed by a
/// CaseInsensitiveString, so "Fighter" in CATEGORY:Class and "Fighter" in
/// CATEGORY:Special Ability are two abilities (FP-46).
String abilityRegistryKey(Category<dynamic>? category, String key) =>
    '${category?.getKeyName().toUpperCase() ?? ''}\u0000${key.toUpperCase()}';

/// The key [obj] is registered under: [abilityRegistryKey] for an Ability,
/// else its key name.
String registryKeyOf(Loadable obj) => obj is Ability
    ? abilityRegistryKey(obj.getCDOMCategory(), obj.getKeyName())
    : obj.getKeyName();

abstract class AbstractReferenceContext {
  // Called once after construction to register base class types.
  void initialize() {
    // stub: base implementation registers StringPClassUtil.getBaseClasses()
  }

  // Returns a manufacturer for objects of the given non-categorised type.
  ReferenceManufacturer<T> getManufacturer<T extends Loadable>(Type cl);

  // Returns a manufacturer keyed by ClassIdentity.
  ReferenceManufacturer<T> getManufacturerId<T extends Loadable>(
      ClassIdentity<T> identity);

  // Returns a manufacturer keyed by a ManufacturableFactory.
  ReferenceManufacturer<T> getManufacturerFac<T extends Loadable>(
      ManufacturableFactory<T> factory);

  // Returns a manufacturer for the given persistent-format name and class.
  ReferenceManufacturer<T>? getManufacturerByFormatName<T extends Loadable>(
      String formatName, Type refClass);

  // Returns all manufacturers in this context.
  List<ReferenceManufacturer<dynamic>> getAllManufacturers();

  // Returns true if a manufacturer already exists for the given identity.
  bool hasManufacturer<T extends Loadable>(ClassIdentity<T> cl);

  // Constructs (or returns) a ReferenceManufacturer for the given identity.
  ReferenceManufacturer<T> constructReferenceManufacturer<T extends Loadable>(
      ClassIdentity<T> identity);

  // Validate all references after loading.
  bool validate(UnconstructedValidator validator) {
    bool valid = true;
    for (final rm in getAllManufacturers()) {
      if (!rm.validate(validator)) valid = false;
    }
    return valid;
  }

  // Copy an object under a new name and import it.
  T? performCopy<T extends CDOMObject>(T object, String copyName);

  // Mod an object (returns the same object in the runtime context).
  T performMod<T extends CDOMObject>(T obj);

  // Register an already-constructed object.
  void importObject<T extends Loadable>(T obj) {
    // stub
  }

  // Java AbstractReferenceManufacturer, one per type: `active` (one object
  // per key, letter case ignored, as Java's KeyMap) and `duplicates` (later
  // objects registered under a key that is taken, oldest first). Keys here
  // are upper-cased registry keys (registryKeyOf).
  final Map<Type, Map<String, Loadable>> _objectRegistry = {};
  final Map<Type, Map<String, List<Loadable>>> _duplicates = {};

  static String _norm(String key) => key.toUpperCase();

  /// Java addObject: the first object under a key stays active; a later one
  /// is kept as a duplicate (FP-54). The loaders then forget the duplicate
  /// when the line is complete (Java storeObject), unless it is excluded.
  void register<T extends Loadable>(T obj) => _add(obj, _norm(registryKeyOf(obj)));

  void _add(Loadable obj, String key) {
    final byKey = _objectRegistry.putIfAbsent(obj.runtimeType, () => {});
    final current = byKey[key];
    if (current == null) {
      byKey[key] = obj;
    } else if (!identical(current, obj)) {
      final dups = _duplicates.putIfAbsent(obj.runtimeType, () => {}).putIfAbsent(key, () => []);
      if (!dups.any((d) => identical(d, obj))) dups.add(obj);
    }
  }

  /// Java renameObject (KeyLst): the loaders register an object by name
  /// before its tokens are read; once they are, this moves it to its KEY
  /// (forgetObject, then addObject). Where it was active, the oldest
  /// duplicate there becomes active.
  void reassociateKey(Loadable obj) {
    final key = _norm(registryKeyOf(obj));
    if (identical(_objectRegistry[obj.runtimeType]?[key], obj)) {
      // Already active under its key: only drop stale entries elsewhere.
      _remove(obj, keep: key);
      return;
    }
    _remove(obj);
    _add(obj, key);
  }

  /// Java forgetObject, for every entry that is [obj] except [keep]: an
  /// active entry is replaced by the oldest duplicate under that key (or
  /// removed); a duplicate entry is removed. True if anything was removed.
  bool _remove(Loadable obj, {String? keep}) {
    var removed = false;
    final dupsByKey = _duplicates[obj.runtimeType];
    if (dupsByKey != null) {
      for (final l in dupsByKey.values) {
        final before = l.length;
        l.removeWhere((d) => identical(d, obj));
        if (l.length != before) removed = true;
      }
    }
    final byKey = _objectRegistry[obj.runtimeType];
    if (byKey == null) return removed;
    final keys = [for (final e in byKey.entries) if (identical(e.value, obj) && e.key != keep) e.key];
    for (final k in keys) {
      final dups = dupsByKey?[k];
      if (dups != null && dups.isNotEmpty) {
        byKey[k] = dups.removeAt(0);
      } else {
        byKey.remove(k);
      }
      removed = true;
    }
    return removed;
  }

  // Returns all active objects of type T (Java getAllObjects: duplicates
  // are not listed).
  List<T> getAllConstructed<T extends Loadable>(Type type) {
    final byKey = _objectRegistry[type];
    if (byKey == null) return [];
    return byKey.values.whereType<T>().toList();
  }

  /// The active object of [type] under [key], letter case ignored (Java
  /// getActiveObject / silentlyGetConstructedCDOMObject), or null.
  T? getConstructed<T extends Loadable>(Type type, String key) {
    return _objectRegistry[type]?[_norm(key)] as T?;
  }

  /// Java's duplicates under [key] (oldest first): objects registered
  /// under a key that was taken and not yet forgotten. For tests.
  List<Loadable> getDuplicates(Type type, String key) =>
      List.unmodifiable(_duplicates[type]?[_norm(key)] ?? const []);

  /// The ability with [key] made in [category] (Java
  /// getManufacturerId(category).getActiveObject(key) for a parent category).
  Ability? getConstructedAbility(Category<dynamic>? category, String key) =>
      getConstructed<Ability>(Ability, abilityRegistryKey(category, key));

  /// Java forget: the object is no longer constructed. If it was active,
  /// the oldest duplicate under its key becomes active (Java forgetObject).
  bool forgetLoadable<T extends Loadable>(T obj) => _remove(obj);

  // Returns the current source URI.
  String? getSourceURI() => null; // stub
}

class RuntimeReferenceContext extends AbstractReferenceContext {
  final Map<ClassIdentity<dynamic>, ReferenceManufacturer<dynamic>> _map = {};

  // Case-insensitive lookup of ClassIdentity by persistent format string
  final CaseInsensitiveMap<ClassIdentity<dynamic>> _nameMap =
      CaseInsensitiveMap();

  RuntimeReferenceContext();

  @override
  void initialize() {
    super.initialize();
    // stub: StringPClassUtil.getBaseClasses().forEach(importCDOMToFormat)
  }

  @override
  ReferenceManufacturer<T> getManufacturer<T extends Loadable>(Type cl) {
    // stub: Categorized check omitted (type system differs in Dart)
    final identity = BasicClassIdentity.getIdentity<T>(cl);
    return getManufacturerId<T>(identity);
  }

  @override
  ReferenceManufacturer<T> getManufacturerId<T extends Loadable>(
      ClassIdentity<T> identity) {
    var mfg = _map[identity] as ReferenceManufacturer<T>?;
    if (mfg == null) {
      mfg = constructReferenceManufacturer<T>(identity);
      _map[identity] = mfg;
      _nameMap[identity.getPersistentFormat()] = identity;
    }
    return mfg;
  }

  @override
  ReferenceManufacturer<T> constructReferenceManufacturer<T extends Loadable>(
      ClassIdentity<T> identity) {
    if (identity is ManufacturableFactory<T>) {
      return SimpleReferenceManufacturer<T>(identity);
    }
    return SimpleReferenceManufacturer<T>(CDOMFactory<T>(identity));
  }

  @override
  List<ReferenceManufacturer<dynamic>> getAllManufacturers() {
    final list = List<ReferenceManufacturer<dynamic>>.from(_map.values);
    // Sort: non-categorized items first (stub: full Categorized sort omitted)
    return list;
  }

  @override
  ReferenceManufacturer<T> getManufacturerFac<T extends Loadable>(
      ManufacturableFactory<T> factory) {
    final identity = factory.getReferenceIdentity();
    var rm = _map[identity] as ReferenceManufacturer<T>?;
    if (rm == null) {
      rm = SimpleReferenceManufacturer<T>(factory);
      _map[identity] = rm;
      _nameMap[identity.getPersistentFormat()] = identity;
    }
    return rm;
  }

  /// Perform a .COPY operation: clone the object, rename it, and import it.
  @override
  T? performCopy<T extends CDOMObject>(T object, String copyName) {
    // stub: deep clone not available in Dart; requires object.clone() equivalent
    throw UnimplementedError(
        'performCopy requires a clone() method on CDOMObject'); // stub
  }

  @override
  T performMod<T extends CDOMObject>(T obj) => obj;

  @override
  bool hasManufacturer<T extends Loadable>(ClassIdentity<T> cl) =>
      _map.containsKey(cl);

  /// Return a new RuntimeReferenceContext initialised as per AbstractReferenceContext.
  static RuntimeReferenceContext createRuntimeReferenceContext() {
    final context = RuntimeReferenceContext();
    context.initialize();
    return context;
  }

  @override
  ReferenceManufacturer<T>? getManufacturerByFormatName<T extends Loadable>(
      String formatName, Type refClass) {
    final identity = _nameMap[formatName];
    if (identity == null) {
      // Post-hoc lookup: cannot resolve before manufacturer has been created
      return null;
    }
    return _map[identity] as ReferenceManufacturer<T>?;
  }
}
