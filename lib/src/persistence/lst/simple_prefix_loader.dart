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
// Translation of pcgen.persistence.lst.SimplePrefixLoader

import 'package:flutter_pcgen/src/persistence/lst/simple_loader.dart';
import 'package:flutter_pcgen/src/system/language_bundle.dart';

/// A SimpleLoader that requires the first token to start with a specific
/// prefix key (e.g. "ABILITYCATEGORY:Name").
class SimplePrefixLoader<T> extends SimpleLoader<T> {
  final String _prefixString;

  SimplePrefixLoader(super.loadClass, String prefix)
      : _prefixString = prefix.isNotEmpty
            ? prefix
            : throw ArgumentError('Prefix cannot be empty');

  @override
  String? processFirstToken(dynamic context, String token) {
    final colonLoc = token.indexOf(':');
    if (colonLoc == -1 || colonLoc == 0 || colonLoc == token.length - 1) {
      // TODO: log error
      return null;
    }
    final key = token.substring(0, colonLoc);
    if (key != _prefixString) {
      // TODO: log error
      return null;
    }
    var value = token.substring(colonLoc + 1);
    // FP-175a: as Java, an `in_` value is read from LanguageBundle.
    if (value.trim().isNotEmpty) value = LanguageBundle.resolve(value);
    return super.processFirstToken(context, value);
  }
}
