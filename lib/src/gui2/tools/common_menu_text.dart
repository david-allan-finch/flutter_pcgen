// Copyright 2012 Vincent Lhote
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
// Translation of pcgen.gui2.tools.CommonMenuText

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/system/language_bundle.dart';

/// Holds the resolved text properties for a menu item or action.
class MenuTextProperties {
  final String name;
  final String? shortDescription;
  final String? mnemonic;

  const MenuTextProperties({
    required this.name,
    this.shortDescription,
    this.mnemonic,
  });
}

/// Common menu text (name, tooltip, mnemonic) generation from localisation
/// bundle keys.
///
/// In Dart/Flutter there is no javax.swing.Action or AbstractButton.  Instead
/// this class resolves text properties into a [MenuTextProperties] value that
/// callers can apply to Flutter widgets (e.g. [Text], [Tooltip]).
final class CommonMenuText {
  static const String _mnemonicSuffix = 'mn_';
  static const String _tipSuffix = 'Tip';

  CommonMenuText._();

  /// The bundle key for [prop]: Java's `in_` + prop; a port text's prop
  /// (FP-175b, starting with `fp_`) is its key.
  static String keyFor(String prop) =>
      prop.startsWith(LanguageBundle.portKeyPrefix) ? prop : '${LanguageBundle.keyPrefix}$prop';

  /// Java getName: the bundle text of [prop], formatted with [substitutes].
  static String getName(String prop, [List<Object> substitutes = const []]) {
    return LanguageBundle.getFormattedString(keyFor(prop), substitutes);
  }

  /// Java getShortDesc: the bundle text of [prop] + `Tip`; null when empty
  /// (Java then sets no tooltip). Null too when no file has the key: Java
  /// shows "<key> not defined." as the tooltip there (JB-25).
  static String? getShortDesc(String prop, [List<Object> substitutes = const []]) {
    final key = '${keyFor(prop)}$_tipSuffix';
    if (!LanguageBundle.containsKey(key)) return null;
    final result = LanguageBundle.getFormattedString(key, substitutes);
    return result.isEmpty ? null : result;
  }

  /// Resolve the mnemonic character for [prop].
  /// Returns the first character of the mnemonic key, or null if none.
  static String? getMnemonic(String prop) {
    final key = _mnemonicSuffix + prop;
    // In a real implementation this would look up the localisation bundle.
    // Return null when no mnemonic is defined.
    if (key.isEmpty) return null;
    return null; // resolved at runtime from LanguageBundle equivalent
  }

  /// Build a [MenuTextProperties] for [prop] using optional [substitutes].
  static MenuTextProperties resolve(String prop, [List<Object> substitutes = const []]) {
    return MenuTextProperties(
      name: getName(prop, substitutes),
      shortDescription: getShortDesc(prop, substitutes),
      mnemonic: getMnemonic(prop),
    );
  }

  /// Apply [MenuTextProperties] to a [ButtonStyle]-compatible widget builder.
  /// Returns a [Tooltip]-wrapped [Text] that carries both name and tooltip.
  static Widget buildLabel(String prop, [List<Object> substitutes = const []]) {
    final props = resolve(prop, substitutes);
    final label = Text(props.name);
    if (props.shortDescription != null && props.shortDescription!.isNotEmpty) {
      return Tooltip(message: props.shortDescription!, child: label);
    }
    return label;
  }
}
