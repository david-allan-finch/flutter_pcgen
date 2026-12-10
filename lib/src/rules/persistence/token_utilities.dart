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
// Translation of pcgen.rules.persistence.TokenUtilities

import 'package:flutter_pcgen/src/rules/context/load_context.dart';
import 'package:flutter_pcgen/src/rules/persistence/token/c_d_o_m_token.dart';
import 'package:flutter_pcgen/src/rules/persistence/token_library.dart';

/// Utility methods for token lookup and reference construction.
///
/// Translation of pcgen.rules.persistence.TokenUtilities (utility statics).
final class TokenUtilities {
  TokenUtilities._(); // prevent instantiation

  // ---------------------------------------------------------------------------
  // Token lookup
  // ---------------------------------------------------------------------------

  /// Returns the first [CDOMToken] registered for [cl] and [tokenName], or
  /// null if none is found.
  static CDOMToken<dynamic>? getToken(Type cl, String tokenName) =>
      TokenLibrary.getToken(cl, tokenName);

  // ---------------------------------------------------------------------------
  // Reference construction helpers
  // ---------------------------------------------------------------------------

  /// Returns a reference (TYPE or primitive) for the given [s] string within
  /// [context] for objects of type [cl].
  ///
  /// If [s] begins with TYPE= or TYPE. the result is a type reference; if it
  /// begins with !TYPE= or !TYPE. the caller should negate the result.
  /// Otherwise a direct reference by name is returned.
  ///
  /// Returns null on error.
  static dynamic getTypeOrPrimitive(
      LoadContext context, Type cl, String s) {
    if (s.startsWith('TYPE.') || s.startsWith('TYPE=')) {
      return getTypeReference(context, cl, s.substring(5));
    }
    if (s.startsWith('!TYPE.') || s.startsWith('!TYPE=')) {
      print('ERROR: !TYPE not supported in token, found: $s');
      return null;
    }
    // Fallback: direct key reference.
    return context.getReferenceContext()?.getReference(cl, s);
  }

  /// Returns a group (type-filtered) reference for [subStr] within [context].
  ///
  /// [subStr] may be dot-delimited (e.g. "Martial.Melee") and must not start
  /// or end with a dot, nor contain consecutive dots.
  static dynamic getTypeReference(
      LoadContext context, Type cl, String subStr) {
    if (subStr.isEmpty) {
      print('ERROR: Type may not be empty');
      return null;
    }
    if (subStr.startsWith('.') || subStr.endsWith('.')) {
      print('ERROR: Type may not start or end with . in: $subStr');
      return null;
    }
    final types = subStr.split('.');
    for (final type in types) {
      if (type.isEmpty) {
        print('ERROR: Empty type segment in: $subStr');
        return null;
      }
    }
    // TODO: delegate to context.getReferenceContext().getTypeReference(types)
    //       once ReferenceManufacturer/SelectionCreator is ported.
    return null;
  }

  /// Returns a reference to [tokText] in [context] for [cl].
  ///
  /// If [tokText] is "ALL" the all-reference is returned; otherwise
  /// [getTypeOrPrimitive] is used.
  static dynamic getReference(
      LoadContext context, Type cl, String tokText) {
    if (tokText == 'ALL') {
      return context.getReferenceContext()?.getCDOMAllReference(cl);
    }
    return getTypeOrPrimitive(context, cl, tokText);
  }
}
