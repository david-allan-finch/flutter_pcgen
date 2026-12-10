// Copyright 2014 (C) James Dempsey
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
// Translation of pcgen.persistence.lst.InstallLstToken

import 'package:flutter_pcgen/src/persistence/lst/lst_token.dart';

/// Interface for tokens in install.lst files.
abstract interface class InstallLstToken implements LstToken {
  /// Parses [value] into [campaign] from the file at [sourceURI].
  bool parse(dynamic campaign, String value, Uri sourceURI);
}
