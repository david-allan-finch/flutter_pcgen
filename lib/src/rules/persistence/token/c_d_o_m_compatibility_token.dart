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
// Translation of pcgen.rules.persistence.token.CDOMCompatibilityToken

import 'package:flutter_pcgen/src/rules/persistence/token/cdom_token.dart';
import 'package:flutter_pcgen/src/rules/persistence/token/compatibility_token.dart';

/// A [CDOMCompatibilityToken] implements a tag syntax from a previous version
/// of PCGen.
///
/// Once a [CDOMToken] becomes deprecated it is reclassified as a
/// [CDOMCompatibilityToken] so the loader can still handle old data files
/// while new tokens take over the canonical form.
///
/// This is a unifying interface – it simply extends both [CDOMToken] and
/// [CompatibilityToken].
///
/// [T] is the type of object on which this token operates.
///
/// Mirrors Java: CDOMCompatibilityToken<T> extends CDOMToken<T>, CompatibilityToken
abstract interface class CDOMCompatibilityToken<T>
    implements CDOMToken<T>, CompatibilityToken {}
