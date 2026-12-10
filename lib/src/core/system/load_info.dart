// Copyright (c) Thomas Parker, 2010.
// Copyright 2002 (C) James Dempsey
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
// Translation of pcgen.core.system.LoadInfo

import 'dart:typed_data' show Float32List;


/// Stores load-related information for a game mode: strength-to-load mapping,
/// size multipliers, and load type multipliers.
///
/// FP-105: no longer `implements Loadable`: it never compiled (the file was
/// not used), and nothing looks a LoadInfo up as a Loadable.
class LoadInfo {
  Uri? _sourceUri;
  String? _loadInfoName;

  final Map<dynamic, double> rawSizeMultiplierMap = {};
  final Map<dynamic, double> _sizeMultiplierMap = {};
  final Map<int, double> _strengthLoadMap = {};

  int minStrengthScoreWithLoad = 0;
  int maxStrengthScoreWithLoad = 0;
  double loadScoreMultiplier = 0.0;
  int loadMultStep = 10;

  final Map<String, _LoadMapEntry> _loadMultiplierMap = {};

  String? modifyFormula;

  Uri? getSourceURI() => _sourceUri;

  void setSourceURI(Uri source) => _sourceUri = source;

  String getKeyName() => _loadInfoName ?? '';

  void setKeyName(String key) => _loadInfoName = key;

  String getDisplayName() => _loadInfoName ?? '';

  void setLoadInfoName(String name) => _loadInfoName = name;
  String? getLoadInfoName() => _loadInfoName;

  void setLoadScoreMultiplier(double multiplier) =>
      loadScoreMultiplier = multiplier;
  double getLoadScoreMultiplier() => loadScoreMultiplier;

  void setLoadMultStep(int step) => loadMultStep = step;
  int getLoadMultStep() => loadMultStep;

  void addLoadScoreValue(int score, double load) {
    _strengthLoadMap[score] = load;
    if (score > maxStrengthScoreWithLoad) {
      maxStrengthScoreWithLoad = score;
    }
    if (_strengthLoadMap.length == 1) {
      minStrengthScoreWithLoad = score;
    } else if (score < minStrengthScoreWithLoad) {
      minStrengthScoreWithLoad = score;
    }
  }

  /// The load for a load score, as Java's LoadInfo.getLoadScoreValue: 0
  /// below the table; above it, LOADMULT times the value LOADMULTSTEP lower
  /// (so 3.5e's STR 39 is 4 x STR 29; before, base x (LOADMULT x steps));
  /// else the table's value, or the one of the nearest lower score.
  double getLoadScoreValue(int score) {
    if (score < minStrengthScoreWithLoad) return 0.0;
    if (score > maxStrengthScoreWithLoad) {
      if (getLoadMultiplierCount() == 1) {
        // Java: "TODO Isn't this a bug??", kept as Java.
        return getLoadScoreValue(minStrengthScoreWithLoad);
      }
      return loadScoreMultiplier * getLoadScoreValue(score - loadMultStep);
    }
    final v = _strengthLoadMap[score];
    if (v != null) return v;
    int best = minStrengthScoreWithLoad;
    for (final k in _strengthLoadMap.keys) {
      if (k < score && k > best) best = k;
    }
    return _strengthLoadMap[best] ?? 0.0;
  }

  /// SIZEMULT by size abbreviation (FP-105): Java keys them by the size
  /// line, the port by its letter.
  final Map<String, double> sizeMultByAbb = {};

  /// Java getSizeAdjustment: the SIZEMULT of a size, 1 if none.
  double sizeMultFor(String sizeAbb) => sizeMultByAbb[sizeAbb.toUpperCase()] ?? 1.0;

  int getLoadMultiplierCount() => _loadMultiplierMap.length;

  void addSizeAdjustment(dynamic sizeRef, double multiplier) =>
      rawSizeMultiplierMap[sizeRef] = multiplier;

  void resolveSizeAdjustmentMap() {
    for (final entry in rawSizeMultiplierMap.entries) {
      _sizeMultiplierMap[entry.key.get()] = entry.value;
    }
  }

  double getSizeAdjustment(dynamic size) =>
      _sizeMultiplierMap[size] ?? 1.0;

  void addLoadMultiplier(
      String encumbranceType, double? value, String? formula, int? checkPenalty) {
    // Java EncumbranceToken upper-cases the name; LoadFacet asks "LIGHT".
    // Java keeps the multiplier as a Float (1/3 is 0.33333334).
    final f = value == null ? null : (Float32List(1)..[0] = value)[0];
    _loadMultiplierMap[encumbranceType.toUpperCase()] =
        _LoadMapEntry(f, formula, checkPenalty);
  }

  double? getLoadMultiplier(String encumbranceType) =>
      _loadMultiplierMap[encumbranceType.toUpperCase()]?.value;

  String? getLoadFormula(String encumbranceType) =>
      _loadMultiplierMap[encumbranceType.toUpperCase()]?.formula;

  /// Java getLoadCheckPenalty: 0 for a load the game mode does not name.
  int getCheckPenalty(String encumbranceType) =>
      _loadMultiplierMap[encumbranceType.toUpperCase()]?.checkPenalty ?? 0;

  void setModifyFormula(String formula) => modifyFormula = formula;
  String? getModifyFormula() => modifyFormula;
}

class _LoadMapEntry {
  final double? value;
  final String? formula;
  final int? checkPenalty;
  const _LoadMapEntry(this.value, this.formula, this.checkPenalty);
}
