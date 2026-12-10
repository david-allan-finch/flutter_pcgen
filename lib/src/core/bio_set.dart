// Copyright 2002 (C) Bryan McRoberts <merton_monk@yahoo.com>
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
// Translation of pcgen.core.BioSet

import 'package:flutter_pcgen/src/core/age_set.dart';
import 'package:flutter_pcgen/src/core/pcobject.dart';

// ---------------------------------------------------------------------------
// BioSet — bio data (age/height/weight/hair/eyes/skin) for races by region
// ---------------------------------------------------------------------------

/// Holds bio randomization tables loaded from biosettings .lst files.
///
/// Data is keyed by region (optional String, null = "no region") and race name.
/// Within each (region, race) combination, tags like "BASEAGE", "HT", "WT",
/// "HAIR", "EYES", "SKINTONE" map to per-age-set lists of values.
final class BioSet extends PObject {
  // FP-128: keys as Java's BioSet. A region is Java's Optional<Region>: null
  // for none, else the name upper-cased (Region.getConstant is case-blind).
  final Map<String?, Map<int, AgeSet>> _ageMap = {};
  final Map<String, int> _ageNames = {};
  // region -> race name as written in RACENAME -> tag -> one value per age set
  final Map<String?, Map<String, Map<String, List<String>>>> _userMap = {};

  static String? _region(String? region) =>
      region == null || region.isEmpty ? null : region.toUpperCase();

  /// FP-128: a copy, so a source load can add its data files to the game
  /// mode's bio set without changing it (Java adds them to the game mode's
  /// own one, which no reload clears: a second load would append to every
  /// list). The age sets are shared: nothing changes them after the load.
  BioSet copy() {
    final c = BioSet();
    _ageMap.forEach((r, m) => c._ageMap[r] = Map.of(m));
    c._ageNames.addAll(_ageNames);
    _userMap.forEach((r, races) => c._userMap[r] = {
          for (final e in races.entries)
            e.key: {for (final t in e.value.entries) t.key: List.of(t.value)},
        });
    return c;
  }

  /// Java getAgeSet: the region's set, unless it has no bonuses: then the
  /// one with no region.
  AgeSet? getAgeSet(String? region, int index) {
    AgeSet? ageSet = _ageMap[_region(region)]?[index];
    if (ageSet == null || !ageSet.hasBonuses()) {
      ageSet = _ageMap[null]?[index];
    }
    return ageSet;
  }

  /// Java getAgeSetNamed (an exact name; the port also took any case).
  int getAgeSetNamed(String ageCategory) {
    return _ageNames[ageCategory] ?? _ageNames[ageCategory.toLowerCase()] ?? -1;
  }

  /// Java addToAgeMap: the first set for a region and index stays.
  AgeSet addToAgeMap(String? region, AgeSet ageSet) {
    final m = _ageMap.putIfAbsent(_region(region), () => <int, AgeSet>{});
    final old = m[ageSet.getIndex()];
    if (old != null) return old;
    m[ageSet.getIndex()] = ageSet;
    return ageSet;
  }

  /// Java addToNameMap: the name's index, the old one if it had one.
  int? addToNameMap(AgeSet ageSet) {
    final name = ageSet.getKeyName();
    final old = _ageNames[name];
    _ageNames[name] = ageSet.getIndex();
    _ageNames.putIfAbsent(name.toLowerCase(), () => ageSet.getIndex());
    return old;
  }

  /// Java addToUserMap: `KEY:value` for the race at [ageSetIndex], the
  /// lower indexes filled with "0".
  void addToUserMap(String? region, String race, String tag, int ageSetIndex) {
    final colonIdx = tag.indexOf(':');
    if (colonIdx < 0) return; // invalid — no colon
    final key = tag.substring(0, colonIdx);
    final value = tag.substring(colonIdx + 1);
    final raceMap = _userMap
        .putIfAbsent(_region(region), () => {})
        .putIfAbsent(race, () => {});
    final list = raceMap.putIfAbsent(key, () => []);
    while (list.length < ageSetIndex) {
      list.add('0');
    }
    list.add(value);
  }

  void clearUserMap() => _userMap.clear();

  /// Java getValueInMaps: the race's list for [key], else the list of
  /// "`race name before any '('`%" (Human (Lowlander) -> Human%), else the
  /// same with no region.
  List<String>? getValueInMaps(String? region, String raceName, String key) {
    final p = raceName.indexOf('(');
    final alt = '${p >= 0 ? raceName.substring(0, p).trim() : raceName}%';
    return _mapFind(_region(region), raceName, key, alt);
  }

  List<String>? _mapFind(String? region, String race, String key, String alt) {
    var r = _userMap[region]?[race]?[key];
    if (r != null && r.isNotEmpty) return r;
    r = _userMap[region]?[alt]?[key];
    if (r != null) return r;
    if (region != null) return _mapFind(null, race, key, alt);
    return r;
  }

  /// The value list for [race] and [key] (getValueInMaps).
  List<String>? getValuesFor(String? region, String race, String key) =>
      getValueInMaps(region, race, key);

  /// Java AgeSetFacet.getAgeSetIndex: the race's BASEAGE list (one per age
  /// set); the index of the last base age at or below [age]; 0 when the
  /// race has none or the age is below the first.
  int ageSetIndexFor(String? region, String raceKey, int age) {
    final values = getValueInMaps(region, raceKey.trim(), 'BASEAGE');
    if (values == null) return 0;
    var ageSet = -1;
    for (final s in values) {
      final base = int.tryParse(s.trim());
      if (base == null) break; // Java: NumberFormatException
      if (age < base) break;
      ++ageSet;
    }
    return ageSet < 0 ? 0 : ageSet;
  }

  void randomize(String randomizeStr, dynamic pc) {
    final tokens = randomizeStr.split('.');
    final ranList = <String>[];

    for (final token in tokens) {
      if (token.startsWith('AGECAT')) {
        final index = int.tryParse(token.substring(6));
        if (index != null) _generateAge(index, false, pc);
      } else {
        ranList.add(token);
      }
    }

    if (ranList.contains('AGE')) _generateAge(0, true, pc);
    if (ranList.contains('HT') || ranList.contains('WT')) _generateHeightWeight(pc);
    if (ranList.contains('EYES')) {
      final eyes = _generateBioValue('EYES', pc);
      try { (pc as dynamic).setEyeColor(eyes); } catch (_) {}
    }
    if (ranList.contains('HAIR')) {
      final hair = _generateBioValue('HAIR', pc);
      try { (pc as dynamic).setHairColor(hair); } catch (_) {}
    }
    if (ranList.contains('SKIN')) {
      final skin = _generateBioValue('SKINTONE', pc);
      try { (pc as dynamic).setSkinColor(skin); } catch (_) {}
    }
  }

  void _generateAge(int index, bool useFirst, dynamic pc) {
    // TODO: resolve race region, pick age-set values, parse roll formula
  }

  void _generateHeightWeight(dynamic pc) {
    // TODO: resolve race HT/WT tables, roll dice, update pc
  }

  String _generateBioValue(String addKey, dynamic pc) {
    // TODO: look up value list for race/region, pick random entry
    return '';
  }

  // ---------------------------------------------------------------------------
  // PCC text export
  // ---------------------------------------------------------------------------

  String getBaseRegionPCCText(String race) {
    final sb = StringBuffer();
    // TODO: format the user map for the given race (no-region) into LST text
    return sb.toString();
  }

  @override
  String toString() {
    return 'AgeMap: $_ageMap\nUserMap: $_userMap';
  }
}
