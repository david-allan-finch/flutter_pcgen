// Copyright 2008 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.rules.persistence.token.ClassWrappedToken

import 'package:flutter_pcgen/src/rules/context/load_context.dart';
import 'package:flutter_pcgen/src/rules/persistence/token/cdom_compatibility_token.dart';
import 'package:flutter_pcgen/src/rules/persistence/token/cdom_token.dart';
import 'package:flutter_pcgen/src/rules/persistence/token/parse_result.dart';

/// Provides compatibility for CLASS tokens used on CLASSLEVEL lines.
///
/// In PCGen data files up to 5.14 many CLASS tokens inadvertently appeared on
/// CLASSLEVEL lines. This wrapper allows them to be processed on level-1 lines
/// (where they are semantically equivalent to a CLASS line), while rejecting
/// them on any other level.  SubClass / SubstitutionClass parents are also
/// rejected because the delegation semantics are too ambiguous there.
///
/// Each instance gets a unique, monotonically increasing [compatibilityPriority]
/// so the loader can order competing wrappers deterministically.
///
/// TODO: The [parseToken] body references PCClassLevel, PCClass, SubClass, and
/// SubstitutionClass (and their IntegerKey / CDOMObjectKey lookups) which have not
/// yet been ported to Dart.  Replace the [UnimplementedError] stubs once those
/// classes are available.
///
/// Mirrors Java: ClassWrappedToken implements CDOMCompatibilityToken<PCClassLevel>
class ClassWrappedToken implements CDOMCompatibilityToken<dynamic> {
  // Monotonically-increasing index shared across all instances (mirrors Java's
  // static wrapIndex field initialised to Integer.MIN_VALUE).
  static int _wrapIndex = -2147483648; // Integer.MIN_VALUE

  /// The CDOMToken<PCClass> that this wrapper delegates to.
  // TODO: type to CDOMToken<PCClass> once PCClass is ported.
  final CDOMToken<dynamic> wrappedToken;

  final int _priority;

  ClassWrappedToken(this.wrappedToken) : _priority = _wrapIndex++;

  // ---------------------------------------------------------------------------
  // CDOMToken<PCClassLevel>
  // ---------------------------------------------------------------------------

  @override
  Type getTokenClass() {
    // TODO: return PCClassLevel once ported.
    return dynamic;
  }

  @override
  ParseResult parseToken(LoadContext context, dynamic obj, String value) {
    // TODO: implement using PCClassLevel.getInt(IntegerKey.LEVEL),
    // CDOMObjectKey.TOKEN_PARENT, SubClass, SubstitutionClass once ported.
    //
    // Java logic:
    //   if (ONE.equals(obj.getInt(IntegerKey.LEVEL))) {
    //     PCClass parent = (PCClass) obj.getObject(CDOMObjectKey.TOKEN_PARENT);
    //     if (parent instanceof SubClass || parent instanceof SubstitutionClass)
    //       return ParseResult.Fail("Data used token: " + value + " …");
    //     return wrappedToken.parseToken(context, parent, value);
    //   }
    //   return ParseResult.Fail("Data used token: " + value
    //       + " … but it was used in a class level line other than level 1");
    throw UnimplementedError(
        'ClassWrappedToken.parseToken: '
        'requires PCClassLevel / PCClass / SubClass infrastructure');
  }

  @override
  String getTokenName() => wrappedToken.getTokenName();

  // ---------------------------------------------------------------------------
  // CompatibilityToken
  // ---------------------------------------------------------------------------

  @override
  int compatibilityLevel() => 5;

  @override
  int compatibilitySubLevel() => 14;

  @override
  int compatibilityPriority() => _priority;
}
