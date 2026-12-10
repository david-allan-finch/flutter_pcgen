// Copyright 2015 (C) Thomas Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.rules.persistence.token.AbstractToFactToken

import 'package:flutter_pcgen/src/rules/context/load_context.dart';
import 'package:flutter_pcgen/src/rules/persistence/token/abstract_non_empty_token.dart';
import 'package:flutter_pcgen/src/rules/persistence/token/cdom_compatibility_token.dart';
import 'package:flutter_pcgen/src/rules/persistence/token/parse_result.dart';

/// Converts a simple String (formerly a StringKey-based token) into a FACT.
///
/// This is a compatibility token: it emits a deprecation warning and delegates
/// to the "FACT" token handler so old data files still load correctly.
///
/// [T] is the type of object on which this token operates.
///
/// Mirrors Java: AbstractToFactToken<T extends Loadable>
abstract class AbstractToFactToken<T> extends AbstractNonEmptyToken<T>
    implements CDOMCompatibilityToken<T> {
  @override
  ParseResult parseNonEmptyToken(LoadContext context, T obj, String value) {
    // TODO: emit deprecation log equivalent to Java's Logging.deprecationPrint.
    // Java: Logging.deprecationPrint(getTokenClass().getSimpleName() + " token "
    //   + getTokenName() + " has been deprecated and replaced by FACT. "
    //   + "Token was " + getTokenName() + ':' + value, context);

    // TODO: context.processToken requires CDOMToken dispatch infrastructure
    // (FactKey / FACT token handler). Wire up when that is ported.
    // Java: if (!context.processToken(obj, "FACT", getTokenName() + '|' + value))
    //         return new ParseResult.Fail("Delegation Error to FACT");
    throw UnimplementedError(
        'AbstractToFactToken.parseNonEmptyToken: '
        'requires context.processToken + FactKey infrastructure');
  }

  @override
  int compatibilityLevel() => 6;

  @override
  int compatibilitySubLevel() => 4;

  @override
  int compatibilityPriority() => 0;
}
