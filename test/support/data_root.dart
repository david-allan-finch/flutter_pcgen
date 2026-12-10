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

// FP-215: where tests read PCGen's own data (system/, data/): the PCGen
// checkout named by FP_PCGEN_ROOT when it is set and is a data root (as the
// app's development lookup, FP-195), else the working folder, the repo,
// while it keeps its data/ and system/ (until David's D6).
//
// Read from the process environment, not ConfigurationSettings.pcgenRoot,
// so tests that pin the lookup's environment (environmentForTest) still
// copy their fixtures from the real data.

import 'dart:io';

import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:path/path.dart' as p;

/// The folder holding the PCGen system/ and data/ tests read. [environment]
/// stands in for the process's (for this helper's own test).
String testDataRoot({Map<String, String>? environment}) {
  final v = (environment ?? Platform.environment)[ConfigurationSettings.pcgenRootVariable]?.trim();
  if (v != null && v.isNotEmpty && ConfigurationSettings.isDataRoot(v)) return v;
  return Directory.current.path;
}

/// [relative] (a path with '/' separators, e.g. 'data/35e/x.pcc') under
/// [testDataRoot].
String testDataPath(String relative) => p.joinAll([testDataRoot(), ...relative.split('/')]);
