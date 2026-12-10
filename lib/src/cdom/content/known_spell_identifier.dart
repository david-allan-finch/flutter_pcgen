// Copyright (c) 2007 Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.cdom.content.KnownSpellIdentifier

import 'package:flutter_pcgen/src/core/player_character.dart';
import 'package:flutter_pcgen/src/core/spell/spell.dart';
import 'package:flutter_pcgen/src/cdom/base/cdom_reference.dart';
import 'package:flutter_pcgen/src/cdom/base/concrete_prereq_object.dart';
import 'package:flutter_pcgen/src/cdom/list/class_spell_list.dart';

// Identifies Spell objects that are known at a specific spell level.
class KnownSpellIdentifier extends ConcretePrereqObject {
  final CDOMReference<Spell> ref;
  final int? spellLevel; // null = no level limit

  KnownSpellIdentifier(this.ref, this.spellLevel) {
    if (spellLevel != null && spellLevel! < 0) {
      throw ArgumentError('Known Spell Identifier level limit cannot be negative');
    }
  }

  bool matchesFilter(Spell spell, int testSpellLevel) {
    return ref.contains(spell) && (spellLevel == null || testSpellLevel == spellLevel);
  }

  CDOMReference<Spell> getSpellReference() => ref;
  int? getSpellLevel() => spellLevel;

  List<Spell> getContainedSpells(PlayerCharacter pc, List<ClassSpellList> classSpellLists) {
    final spellList = <Spell>[];
    for (final sp in ref.getContainedObjects()) {
      final hml = pc.getSpellLevelInfo(sp);
      for (final cdomList in hml.keys) {
        if (classSpellLists.contains(cdomList)) {
          final levels = hml[cdomList];
          if (spellLevel == null || (levels != null && levels.contains(spellLevel))) {
            spellList.add(sp);
          }
        }
      }
    }
    return spellList;
  }

  String getLSTformat([bool useAny = false]) => ref.getLSTformat(false);

  @override
  int get hashCode => spellLevel == null ? ref.hashCode : spellLevel! * ref.hashCode;

  @override
  bool operator ==(Object obj) {
    if (identical(this, obj)) return true;
    if (obj is! KnownSpellIdentifier) return false;
    if (spellLevel == null) return obj.spellLevel == null && ref == obj.ref;
    if (ref == obj.ref) return false; // check ref equality if refs exist
    return spellLevel == obj.spellLevel && ref == obj.ref;
  }
}
