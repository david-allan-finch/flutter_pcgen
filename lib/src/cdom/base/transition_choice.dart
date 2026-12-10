// Copyright 2007, 2008 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.cdom.base.TransitionChoice

import 'package:flutter_pcgen/src/cdom/base/basic_choice.dart';
import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/base/selectable_set.dart';

// Holds a set of choices and the count allowed for the legacy CHOOSE system.
abstract interface class TransitionChoice<T> implements BasicChoice<T> {
  void allowStack(bool allowStack);
  bool allowsStacking();
  List<T> driveChoice(dynamic pc);
  void setStackLimit(int limit);
  int? getStackLimit();
  dynamic getCount(); // Formula
  void act(List<T> choices, CDOMObject owner, dynamic pc);
  void setRequired(bool required);
  SelectableSet<T> getChoices();
}
