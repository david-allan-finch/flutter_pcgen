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
