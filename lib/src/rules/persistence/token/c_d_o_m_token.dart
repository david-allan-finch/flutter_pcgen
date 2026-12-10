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
// Translation of pcgen.rules.persistence.token.CDOMToken

import 'package:flutter_pcgen/src/persistence/lst/lst_token.dart';
import 'package:flutter_pcgen/src/rules/context/load_context.dart';

/// A token that can parse a single line of LST data into a CDOMObject.
abstract interface class CDOMToken<T> implements LstToken {
  /// Returns the Type of object this token can process.
  Type getTokenClass();

  /// Parse the given [value] into [obj] using [context].
  dynamic parseToken(LoadContext context, T obj, String value);
}
