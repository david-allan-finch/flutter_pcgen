// Missing License Header, Copyright 2016 (C) Andrew Maitland <amaitland@users.sourceforge.net>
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
// Translation of pcgen.persistence.lst.TokenStore

import 'package:flutter_pcgen/src/persistence/lst/lst_token.dart';

/// A singleton store of LST tokens, organised by token-interface type.
class TokenStore {
  static TokenStore? _inst;

  /// Map from token-interface type tag → (tokenName → LstToken)
  final Map<String, Map<String, LstToken>> _tokenTypeMap = {};

  TokenStore._();

  static TokenStore inst() => _inst ??= TokenStore._();

  static void reset() {
    _inst?._tokenTypeMap.clear();
  }

  /// Registers [newToken] into all matching token maps.
  void addToTokenMap(String typeTag, LstToken newToken) {
    final tokenMap = getTokenMap(typeTag);
    final existing = tokenMap[newToken.getTokenName()];
    if (existing != null) {
      // TODO: log error — duplicate token name for type
    }
    tokenMap[newToken.getTokenName()] = newToken;
  }

  /// Returns the token map for the given [typeTag] (e.g. 'GameModeLstToken').
  Map<String, LstToken> getTokenMap(String typeTag) =>
      _tokenTypeMap.putIfAbsent(typeTag, () => {});
}
