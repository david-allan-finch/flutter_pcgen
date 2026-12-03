//
// Copyright 2001 (C) Bryan McRoberts <merton_monk@yahoo.com>
//
// This library is free software; you can redistribute it and/or
// modify it under the terms of the GNU Lesser General Public
// License as published by the Free Software Foundation; either
// version 2.1 of the License, or (at your option) any later version.
//
// This library is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
// Lesser General Public License for more details.
//
// You should have received a copy of the GNU Lesser General Public
// License along with this library; if not, write to the Free Software
// Foundation, Inc., 59 Temple Place, Suite 330, Boston, MA 02111-1307 USA
//
// Translation of pcgen.persistence.lst.AbilityLoader
import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/rules/context/load_context.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_reference_context.dart' show abilityRegistryKey;
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/load_drop_report.dart';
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

    // CATEGORY: first: it decides which category the ability is made in.
    String? categoryToken;
    final remaining = <String>[];
    for (int i = 1; i < fields.length; i++) {
      final token = fields[i].trim();
      if (token.startsWith('CATEGORY:')) {
        categoryToken = token.substring(9).trim();
      } else if (token.isNotEmpty) {
        remaining.add(token);
      }
    }
    final AbilityCategory? category = categoryToken == null
        ? null
        : (AbilityCategory.getCategory(categoryToken) ??
            AbilityCategory(categoryToken));

    // As Java's AbilityLoader.parseLine: a line makes a new Ability (only a
    // .MOD passes [ability] in). It is kept by category + key, as Java's
    // per-category manufacturers keep it (FP-46): "Fighter" CATEGORY:Class
    // and "Fighter" CATEGORY:Special Ability are two abilities. Before FP-46
    // a line merged into any ability registered under its display name, so
    // e.g. every "Poison" special ability became one object.
    if (ability != null) {
      ability.setName(name);
      ability.setSourceURI(source.getURI());
      for (final token in remaining) {
        processToken(context, ability, source, token);
      }
      completeObject(context, source, ability);
      return null;
    }

    final anAbility = Ability();
    anAbility.setName(name);
    anAbility.setSourceURI(source.getURI());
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
    if (ref.getConstructedAbility(category, anAbility.getKeyName()) != null) {
      LoadDropReport.drop('Ability duplicate (first kept)', abilityRegistryKey(category, anAbility.getKeyName()));
      return null;
    }
    ref.register(anAbility);

    completeObject(context, source, anAbility);
    return null;
  }

  /// Java AbilityLoader.getMatchingObject: the ability with the same key in
  /// the same category.
  @override
  Ability? getMatchingObject(LoadContext context, CDOMObject key) =>
      context.getReferenceContext().getConstructedAbility(
          (key as Ability).getCDOMCategory(), key.getKeyName());

  @override
  Ability? getObjectKeyed(LoadContext context, String key) {
    return context.getReferenceContext()
        .getAllConstructed<Ability>(Ability)
        .cast<Ability?>()
        .firstWhere((a) => a?.getKeyName() == key, orElse: () => null);
  }
}
