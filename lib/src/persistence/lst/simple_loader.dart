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
// Translation of pcgen.persistence.lst.SimpleLoader

import 'package:flutter_pcgen/src/persistence/lst/lst_line_file_loader.dart';

/// A loader that parses simple tab-delimited LST lines into Loadable objects.
///
/// The first tab-column is the object name/key; subsequent columns are tokens
/// passed to [LstUtils.processToken].
class SimpleLoader<T> extends LstLineFileLoader {
  final Type _loadClass;

  SimpleLoader(this._loadClass);

  Type getLoadClass() => _loadClass;

  @override
  void parseLine(dynamic context, String lstLine, Uri sourceUri) {
    final tokens = lstLine.split('\t');
    if (tokens.isEmpty) return;
    final firstToken = tokens[0].trim();
    final loadable = getLoadable(context, firstToken, sourceUri);
    if (loadable == null) return;
    for (int i = 1; i < tokens.length; i++) {
      processNonFirstToken(context, sourceUri, tokens[i], loadable);
    }
  }

  void processNonFirstToken(
      dynamic context, Uri sourceUri, String token, dynamic loadable) {
    // Token dispatch via registry — not yet implemented.
  }

  T? getLoadable(dynamic context, String firstToken, Uri sourceUri) {
    final name = processFirstToken(context, firstToken);
    if (name == null) return null;
    final loadable =
        context.getReferenceContext().constructCDOMObject(_loadClass, name);
    loadable?.setSourceUri(sourceUri);
    return loadable as T?;
  }

  String? processFirstToken(dynamic context, String token) => token;
}
