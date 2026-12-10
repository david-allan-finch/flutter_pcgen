// Copyright 2003 (C) Devon Jones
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
// Translation of pcgen.core.doomsdaybook.RuleSet

import 'dart:math';

import 'package:flutter_pcgen/src/core/doomsdaybook/data_element.dart';
import 'package:flutter_pcgen/src/core/doomsdaybook/data_value.dart';
import 'package:flutter_pcgen/src/core/doomsdaybook/variable_hash_map.dart';
import 'package:flutter_pcgen/src/core/doomsdaybook/weighted_data_value.dart';

/// A RuleSet is a weighted collection of DataElement keys. When evaluated, it
/// randomly selects one key using weighted random selection and returns the
/// result of evaluating that element.
///
/// Extends List<String> (list of element-id keys with associated weights).
class RuleSet extends DataElement {
  final String _id;
  final String _title;
  final int _weight;
  final List<WeightedDataValue> _entries = [];
  DataValue? _lastData;

  static final Random _random = Random();

  RuleSet(this._id, this._title, this._weight);

  void add(WeightedDataValue entry) => _entries.add(entry);

  @override
  String getId() => _id;

  @override
  String getTitle() => _title;

  @override
  int getWeight() => _weight;

  @override
  DataValue? getLastData() => _lastData;

  /// Randomly selects one entry using weighted random selection, then evaluates
  /// the chosen DataElement via [allVars].
  @override
  DataValue getData([VariableHashMap? allVars]) {
    if (_entries.isEmpty) {
      _lastData = DataValue('');
      return _lastData!;
    }
    final totalWeight =
        _entries.fold(0, (sum, e) => sum + e.getWeight());
    var roll = _random.nextInt(totalWeight);
    WeightedDataValue chosen = _entries.last;
    for (final entry in _entries) {
      roll -= entry.getWeight();
      if (roll < 0) {
        chosen = entry;
        break;
      }
    }
    if (allVars != null) {
      final key = chosen.getValue();
      final elem = allVars.getDataElement(key);
      if (elem != null) {
        _lastData = elem.getData() as DataValue?;
        return _lastData ?? DataValue('');
      }
    }
    _lastData = DataValue(chosen.getValue());
    return _lastData!;
  }
}
