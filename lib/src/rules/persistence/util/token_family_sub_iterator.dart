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
// Translation of pcgen.rules.persistence.util.TokenFamilySubIterator

import 'package:flutter_pcgen/src/rules/persistence/token/c_d_o_m_secondary_token.dart';
import 'package:flutter_pcgen/src/rules/persistence/util/token_family.dart';

/// Iterates [CDOMSecondaryToken]s for a given parent-token name across the
/// type hierarchy within [TokenFamily.current].
///
/// As with [TokenFamilyIterator], Dart requires an explicit [typeHierarchy]
/// list because runtime supertype reflection is not available.  Token names
/// that already appeared in a more-specific type are skipped.
class TokenFamilySubIterator<C> implements Iterator<CDOMSecondaryToken<C>> {
  final List<Type> _typeHierarchy;
  final String _parentToken;
  int _typeIndex = 0;
  Iterator<CDOMSecondaryToken<dynamic>>? _subIterator;
  CDOMSecondaryToken<C>? _current;
  final Set<String> _used = {};
  bool _done = false;

  TokenFamilySubIterator(Type rootType, String parentToken,
      [List<Type>? typeHierarchy])
      : _typeHierarchy = typeHierarchy ?? [rootType],
        _parentToken = parentToken {
    _subIterator = TokenFamily.current
        .getSubTokens(_typeHierarchy[0], _parentToken)
        .iterator as Iterator<CDOMSecondaryToken<dynamic>>;
  }

  @override
  CDOMSecondaryToken<C> get current => _current!;

  @override
  bool moveNext() {
    while (!_done) {
      if (_subIterator != null && _subIterator!.moveNext()) {
        final tok = _subIterator!.current;
        if (tok is CDOMSecondaryToken<C>) {
          if (_used.contains(tok.getTokenName())) continue;
          _used.add(tok.getTokenName());
          _current = tok;
          return true;
        }
      } else {
        _typeIndex++;
        if (_typeIndex >= _typeHierarchy.length) {
          _done = true;
          return false;
        }
        _subIterator = TokenFamily.current
            .getSubTokens(_typeHierarchy[_typeIndex], _parentToken)
            .iterator as Iterator<CDOMSecondaryToken<dynamic>>;
      }
    }
    return false;
  }
}
