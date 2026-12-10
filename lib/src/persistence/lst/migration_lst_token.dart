// Copyright 2013 (C) James Dempsey <jdempsey@users.sourceforge.net>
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
// Translation of pcgen.persistence.lst.MigrationLstToken

import 'package:flutter_pcgen/src/core/system/migration_rule.dart';
import 'package:flutter_pcgen/src/persistence/lst/lst_token.dart';

/// Interface for tokens handled by the MigrationLoader.
abstract interface class MigrationLstToken implements LstToken {
  /// Parses [value] into [migrationRule] for the given [gameModeName].
  /// Returns true on success.
  bool parse(MigrationRule migrationRule, String value, String gameModeName);
}
