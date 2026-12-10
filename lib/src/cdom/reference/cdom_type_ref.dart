// Copyright (c) 2007-18 Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.cdom.reference.CDOMTypeRef

import 'package:flutter_pcgen/src/cdom/base/class_identity.dart';
import 'package:flutter_pcgen/src/cdom/base/cdom_reference.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/grouping_state.dart';
import 'package:flutter_pcgen/src/cdom/reference/cdom_group_ref.dart';

// A CDOMGroupRef that contains objects matching one or more TYPE tags.
final class CDOMTypeRef<T> extends CDOMReference<T> implements CDOMGroupRef<T> {
  final ClassIdentity<T> _identity;
  final List<String> _types;
  List<T>? _referencedList;

  CDOMTypeRef(ClassIdentity<T> identity, List<String> typeArray)
      : _identity = identity,
        _types = List.unmodifiable(typeArray),
        super('${identity.getReferenceDescription()} $typeArray');

  @override
  String getLSTformat([bool useAny = false]) =>
      'TYPE=${_types.join('.')}';

  @override
  bool contains(T item) {
    if (_referencedList == null) {
      throw StateError('Cannot ask for contains: Reference has not been resolved');
    }
    return _referencedList!.contains(item);
  }

  @override
  void addResolution(T item) {
    _referencedList ??= [];
    _referencedList!.add(item);
  }

  @override
  int getObjectCount() => _referencedList?.length ?? 0;

  @override
  List<T> getContainedObjects() {
    if (_referencedList == null) {
      throw StateError('Cannot ask for contained objects: Reference has not been resolved');
    }
    return List.unmodifiable(_referencedList!);
  }

  @override
  GroupingState getGroupingState() => GroupingState.any;

  @override
  String? getChoice() => null;

  @override
  Type getReferenceClass() => _identity.getReferenceClass();

  @override
  String getReferenceDescription() =>
      '${_identity.getReferenceDescription()} of TYPE=$_types';

  @override
  String getPersistentFormat() => _identity.getPersistentFormat();

  @override
  bool operator ==(Object other) {
    if (other is CDOMTypeRef<T>) {
      return getReferenceClass() == other.getReferenceClass() &&
          getName() == other.getName() &&
          _types.length == other._types.length &&
          _types.every((t) => other._types.contains(t));
    }
    return false;
  }

  @override
  int get hashCode => getReferenceClass().hashCode ^ getName().hashCode;
}
