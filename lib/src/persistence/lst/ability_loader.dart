// Copyright 2001 (C) Bryan McRoberts <merton_monk@yahoo.com>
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
// Translation of pcgen.persistence.lst.AbilityLoader

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/base/logging/pcgen_logging.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/rules/context/load_context.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/load_drop_report.dart';
import 'package:flutter_pcgen/src/persistence/lst/lst_object_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/source_entry.dart';

/// Loads Ability objects from LST files.
///
/// Extends GenericLoader so BONUS, PRExxx, CHOOSE, AUTO, TYPE, DESC, MULT,
/// STACK, DEFINE, etc. are all handled by the shared token processor.
/// The only extra work here is extracting CATEGORY: before delegating.
class AbilityLoader extends GenericLoader<Ability> {
  AbilityLoader() : super(() => Ability());

  @override
  Ability? parseLine(LoadContext context, Ability? ability, String lstLine, SourceEntry source) {
    final fields = lstLine.split('\t');
    if (fields.isEmpty) return null;

    final name = fields[0];

    // Java AbilityLoader.parseLine: CATEGORY: decides which category the
    // ability is made in. A second CATEGORY: is ignored; on a .MOD line it
    // is ignored; a category that was not loaded is an error, and the rest
    // of the line is not read (Java's `break`). Before FP-50 the last
    // CATEGORY: won and an unknown one was made on the spot.
    var foundCategory = false;
    AbilityCategory? category;
    final remaining = <String>[];
    for (int i = 1; i < fields.length; i++) {
      final token = fields[i].trim();
      if (token.isEmpty) continue;
      if (!token.startsWith('CATEGORY:')) {
        remaining.add(token);
        continue;
      }
      if (foundCategory) {
        PCGenLogging.errorPrint(
            'Ignoring CATEGORY which appeared twice on original line of an Ability ($name)');
        continue;
      }
      foundCategory = true;
      if (ability != null) {
        PCGenLogging.errorPrint(
            'Ignoring CATEGORY which is not on original line of an Ability (${ability.getDisplayName()})');
        continue;
      }
      final catName = token.substring(9);
      category = AbilityCategory.getCategory(catName);
      if (category == null) {
        PCGenLogging.errorPrint(
            'Ignoring Ability $name, due to: Cannot find Ability Category: $catName');
        LoadDropReport.drop('Ability category not found', catName);
        break;
      }
    }

    // As Java's AbilityLoader.parseLine: a line makes a new Ability (only a
    // .MOD passes [ability] in). It is kept by category + key, as Java's
    // per-category manufacturers keep it (FP-46): "Fighter" CATEGORY:Class
    // and "Fighter" CATEGORY:Special Ability are two abilities. Before FP-46
    // a line merged into any ability registered under its display name, so
    // e.g. every "Poison" special ability became one object.
    if (ability != null) {
      ability.setName(name);
      // FP-206: Java AbilityLoader 57 sets the campaign on every line, a
      // .MOD too (the source and publisher come from it).
      ability.putObject(CDOMObjectKey.sourceCampaign, source.getCampaign());
      ability.setSourceURI(source.getURI());
      for (final token in remaining) {
        processToken(context, ability, source, token);
      }
      completeObject(context, source, ability);
      return null;
    }

    final anAbility = Ability();
    anAbility.setName(name);
    anAbility.putObject(CDOMObjectKey.sourceCampaign, source.getCampaign()); // FP-206: Java AbilityLoader 57
    anAbility.setSourceURI(source.getURI());
    addStatefulInformation(anAbility); // Java: the file's SOURCE information
    if (category != null) anAbility.setCDOMCategory(category);
    for (final token in remaining) {
      processToken(context, anAbility, source, token);
    }

    // Registered under its final key (Java registers first and the KEY token
    // re-keys it, reassociateKey). With the same category + key already
    // there, the first one stays and this one is dropped, as Java's
    // storeObject does for an object with no later SOURCEDATE (the port does
    // not read SOURCEDATE).
    final ref = context.getReferenceContext();
    final existing = ref.getConstructedAbility(category, anAbility.getKeyName());
    if (existing != null) {
      if (LstObjectFileLoader.isNewerSource(anAbility, existing)) {
        // Java storeObject: a later SOURCEDATE replaces the first (FP-50).
        ref.forgetLoadable(existing);
        LoadDropReport.made('Duplicate key forgotten (later SOURCEDATE kept)', 'Ability');
      } else {
        // Java forgets it too, so it is counted apart from the drops (FP-54).
        LoadDropReport.made('Duplicate key forgotten', 'Ability');
        return null;
      }
    }
    ref.register(anAbility);
    checkCategory(anAbility);

    completeObject(context, source, anAbility);
    return null;
  }

  /// Java plugin.lsttokens.ability.CategoryToken.process (a deferred
  /// token): an ability needs a category, and a parent one. Java logs an
  /// LST error and keeps the ability; so does the port. Run when the line is
  /// stored: the category cannot change after its first line.
  static bool checkCategory(Ability ability) {
    final cat = ability.getCDOMCategory();
    if (cat == null) {
      PCGenLogging.lstError('Ability ${ability.getKeyName()} did not have a Category specified.  '
          'A Category is required for an Ability. File was ${ability.getSourceURI()}');
      return false;
    }
    if (cat is AbilityCategory && cat.getParentCategory() != cat) {
      PCGenLogging.lstError("Ability ${ability.getKeyName()} did not refer to a 'parent' Category, "
          'used: $cat. A Parent Category is required for an Ability. File was ${ability.getSourceURI()}');
      return false;
    }
    return true;
  }

  /// Java AbilityLoader.includeObject: INCLUDE/EXCLUDE items for abilities
  /// are `<category>,<key>` (from `CATEGORY=cat,key`); a bare key still
  /// matches (Java prints a deprecation note for it).
  @override
  bool includeObject(SourceEntry source, CDOMObject cdo) {
    final display = cdo.getDisplayName();
    final key = cdo.getKeyName();
    if (display.trim().isEmpty || key.trim().isEmpty) return false;
    final catKey = '${(cdo as Ability).getCDOMCategory()?.getKeyName()},$key';
    final inc = source.getIncludeItems();
    if (inc.isNotEmpty) return inc.contains(catKey) || inc.contains(key);
    final exc = source.getExcludeItems();
    if (exc.isNotEmpty) return !(exc.contains(catKey) || exc.contains(key));
    return true;
  }

  /// The copy keeps the base's category (Java's clone copies it).
  @override
  Ability? copyObject(Ability base, String copyName) {
    final copy = super.copyObject(base, copyName);
    final cat = base.getCDOMCategory();
    if (copy != null && cat != null) copy.setCDOMCategory(cat);
    return copy;
  }

  /// Java AbilityLoader.getMatchingObject: the ability with the same key in
  /// the same category.
  @override
  Ability? getMatchingObject(LoadContext context, CDOMObject key) =>
      context.getReferenceContext().getConstructedAbility(
          (key as Ability).getCDOMCategory(), key.getKeyName());

  /// The ability a `.MOD`, `.COPY` or `.FORGET` line names, as Java's
  /// AbilityLoader.getObjectKeyed: the key must be `CATEGORY=<cat>|<key>`,
  /// and the ability is looked up in that category only. A key without a
  /// category is an LST error and finds nothing.
  @override
  Ability? getObjectKeyed(LoadContext context, String key) {
    if (key.isEmpty) return null;
    final parts = key.split('|');
    if (parts.length != 2 || !parts[0].startsWith('CATEGORY=')) {
      PCGenLogging.lstError('Attempt to Modify/Copy/Forget an Ability ($key) '
          'without a CATEGORY=\n  Proper format is CATEGORY=cat|abilityKey');
      return null;
    }
    final category = AbilityCategory.get(parts[0].substring(9));
    if (category == null) {
      // Java: GameMode.getAbilityCategory logs and returns null.
      PCGenLogging.errorPrint('Attempt to fetch AbilityCategory: '
          '${parts[0].substring(9)}... but it does not exist');
      return null;
    }
    // Java: getManufacturerId(category).getActiveObject(key); keys ignore
    // case. A child category's manufacturer is filled (populate) only in
    // finishLoad, after every .MOD, .COPY and .FORGET, so at this point Java
    // finds nothing in it (review N1; the data has no such lines).
    if (category.getParentCategory() != category) return null;
    return context.getReferenceContext().getConstructedAbility(category, parts[1]);
  }
}
