// Copyright 2010 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.persistence.lst.AbilityCategoryLoader

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/persistence/lst/lst_line_file_loader.dart';
import 'package:flutter_pcgen/src/system/language_bundle.dart';

/// Parses ABILITYCATEGORY lines from game-mode miscinfo.lst or campaign LST files.
///
/// Format:
///   ABILITYCATEGORY:<key>  [TOKEN:value ...]
///
/// Uses AbilityCategory's factory constructor which does get-or-create, so
/// duplicate definitions extend rather than replace existing categories.
class AbilityCategoryLoader extends LstLineFileLoader {
  /// FP-158: the categories this loader has read, in file order (the game
  /// mode's, or the data's: Java's per-game-mode category list).
  final List<AbilityCategory> loaded = [];

  @override
  void parseLine(dynamic context, String lstLine, Uri sourceUri) {
    final colonLoc = lstLine.indexOf(':');
    if (colonLoc <= 0 || colonLoc == lstLine.length - 1) return;

    final key = lstLine.substring(0, colonLoc);
    if (key != 'ABILITYCATEGORY') return;

    final rest = lstLine.substring(colonLoc + 1);
    final tokens = rest.split('\t');
    if (tokens.isEmpty || tokens[0].trim().isEmpty) return;

    final name = tokens[0].trim();
    final cat = AbilityCategory(name);
    if (!loaded.contains(cat)) loaded.add(cat);

    for (int i = 1; i < tokens.length; i++) {
      _applyToken(cat, tokens[i].trim());
    }
  }

  void _applyToken(AbilityCategory cat, String token) {
    if (token.isEmpty) return;
    final sep = token.indexOf(':');
    if (sep <= 0) return;
    final key = token.substring(0, sep);
    final value = token.substring(sep + 1);

    switch (key) {
      case 'PLURAL':
        cat.setPluralName(value);
        break;
      case 'EDITABLE':
        cat.setEditable(value == 'YES');
        break;
      case 'EDITPOOL':
        cat.setEditPool(value == 'YES');
        break;
      case 'FRACTIONALPOOL':
        cat.setFractionalPool(value == 'YES');
        break;
      case 'VISIBLE':
        cat.setVisibility(value); // FP-158: YES, QUALIFY, NO
        break;
      case 'TYPE':
        // Java abilitycategory TypeToken: TYPE:* is every type.
        if (value == '*') {
          cat.setAllAbilityTypes(true);
          break;
        }
        for (final t in value.split('.')) {
          if (t.isNotEmpty) cat.addAbilityType(t);
        }
        break;
      case 'CATEGORY':
        // The parent category (Java abilitycategory CategoryToken), not a
        // display name: "Combat Feat ... CATEGORY:FEAT" draws from FEAT.
        cat.setParentCategory(AbilityCategory(value));
        break;
      case 'DISPLAYNAME':
        cat.setDisplayName(value);
        break;
      case 'POOL':
        cat.setPoolVarName(value);
        break;
      case 'DISPLAYLOCATION':
        // FP-175a: Java DisplayLocationToken reads an `in_` value from
        // LanguageBundle as it loads.
        cat.setDisplayLocation(LanguageBundle.resolve(value));
        break;
      case 'ABILITYLIST':
        for (final entry in value.split('|')) {
          final e = entry.trim();
          if (e.isNotEmpty) cat.addToAbilityList(e);
        }
        break;
      default:
        if (kDebugMode) {
          // ignore: avoid_print
          print('PCGen STUB: ABILITYCATEGORY sub-token $key=$value (not yet stored on AbilityCategory)');
        }
    }
  }
}
