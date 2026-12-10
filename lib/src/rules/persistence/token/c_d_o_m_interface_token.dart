// Copyright 2018 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.rules.persistence.token.CDOMInterfaceToken

import 'package:flutter_pcgen/src/rules/persistence/token/cdom_token.dart';
import 'package:flutter_pcgen/src/rules/persistence/token/cdom_write_token.dart';

/// A token that operates on an *interface* of an object rather than its direct
/// class hierarchy.
///
/// Unlike [CDOMToken]-based tokens (which match exact class ancestry),
/// a [CDOMInterfaceToken] separates the read interface [R] from the write
/// interface [W].  The write interface [W] is returned by [getTokenClass],
/// while the read interface [R] is returned by [getReadInterface].
///
/// Note: objects processed by this token are also expected to implement
/// `Loadable` (not enforced at the Dart type level here).
///
/// [R] – the read interface used for unparsing.
/// [W] – the write interface used for parsing.
///
/// Mirrors Java: CDOMInterfaceToken<R, W> extends CDOMToken<W>, CDOMWriteToken<R>
abstract interface class CDOMInterfaceToken<R, W>
    implements CDOMToken<W>, CDOMWriteToken<R> {
  /// Returns the read interface [Type] for this token.
  ///
  /// The write interface is returned by [getTokenClass] (from [CDOMToken]).
  Type getReadInterface();
}
