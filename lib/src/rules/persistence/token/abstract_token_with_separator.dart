// Copyright (c) 2009 Mark Jeffries <motorviper@users.sourceforge.net>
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
// Translation of pcgen.rules.persistence.token.AbstractTokenWithSeparator

import 'package:flutter_pcgen/src/rules/context/load_context.dart';
import 'package:flutter_pcgen/src/rules/persistence/token/abstract_non_empty_token.dart';
import 'package:flutter_pcgen/src/rules/persistence/token/parse_result.dart';

/// Abstract base for tokens that expect a specific separator character in
/// their value string.
///
/// Performs initial validation (rejects empty values via [AbstractNonEmptyToken],
/// then checks that the separator is used correctly), then delegates to
/// [parseTokenWithSeparator] which concrete subclasses must implement.
///
/// [T] is the type of object on which this token operates.
///
/// Mirrors Java: AbstractTokenWithSeparator<T>
abstract class AbstractTokenWithSeparator<T> extends AbstractNonEmptyToken<T> {
  /// The separator character expected in values handled by this token.
  ///
  /// Subclasses return the appropriate character (e.g. '|', ',').
  String separator();

  @override
  ParseResult parseNonEmptyToken(LoadContext context, T obj, String value) {
    final ParseResult pr = checkForIllegalSeparator(separator(), value);
    if (pr.passed()) {
      return parseTokenWithSeparator(context, obj, value);
    }
    return pr;
  }

  /// Parses the (already separator-validated) [value] for [obj].
  ///
  /// Called only when [value] passes the separator check.
  ParseResult parseTokenWithSeparator(LoadContext context, T obj, String value);
}
