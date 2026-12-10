// Copyright 2001 (C) Bryan McRoberts <merton_monk@yahoo.com>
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
// Translation of pcgen.core.PObject

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/type.dart';

// Base class for several objects in the PCGen database.
// PCObject is an alias kept for files that reference it by the old name.
typedef PCObject = PObject;

class PObject extends CDOMObject implements Comparable<Object> {

  @override
  void setName(String aString) {
    if (!aString.endsWith('.MOD')) {
      super.setName(aString);
      putString(StringKey.keyName, aString);
    }
  }

  @override
  int compareTo(Object obj) {
    if (obj is PObject) {
      return getKeyName().toLowerCase().compareTo(obj.getKeyName().toLowerCase());
    }
    return 1;
  }

  @override
  bool operator ==(Object other) {
    return other is PObject &&
        getKeyName().toLowerCase() == other.getKeyName().toLowerCase();
  }

  @override
  int get hashCode => getKeyName().toLowerCase().hashCode;

  String getOutputName() {
    // OutputNameFormatting.getOutputName deferred - use display name for now
    final outputName = getString(StringKey.outputName);
    if (outputName != null && outputName.isNotEmpty) return outputName;
    return getDisplayName();
  }

  String getType() {
    final types = getTrueTypeList(false);
    return types.map((t) => t.toString()).join('.');
  }

  // TYPE list stores plain String tokens (e.g. "Weapon", "Martial").
  List<String> getTrueTypeList(bool visibleOnly) {
    return getSafeListFor<String>(ListKey.getConstant<String>('TYPE'));
  }

  @override
  bool isType(String aType) {
    if (aType.isEmpty) return false;
    String myType;
    if (aType.startsWith('!')) {
      myType = aType.substring(1).toUpperCase();
    } else if (aType.startsWith('TYPE=') || aType.startsWith('TYPE.')) {
      myType = aType.substring(5).toUpperCase();
    } else {
      myType = aType.toUpperCase();
    }
    final typeList = getSafeListFor<String>(ListKey.getConstant<String>('TYPE'));
    for (final part in myType.split('.')) {
      if (!typeList.any((t) => t.toUpperCase() == part)) return false;
    }
    return true;
  }

  @override
  String toString() => getDisplayName();

  bool isNamePI() {
    return getSafeObject<bool>(CDOMObjectKey.getConstant<bool>('NAME_PI')) ?? false;
  }

  /// Returns the raw bonus list for this object. [pc] may be null.
  /// Subclasses may override to add conditional bonuses.
  List<dynamic> getRawBonusList(dynamic pc) {
    return getSafeListFor<dynamic>(ListKey.getConstant<dynamic>('BONUS'));
  }

  PObject clone() {
    throw UnimplementedError('PObject.clone() not implemented');
  }
}
