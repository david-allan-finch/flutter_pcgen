// Copyright 2001 (C) Greg Bingleman <byngl@hotmail.com>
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
// Translation of pcgen.core.Kit

import 'package:flutter_pcgen/src/core/description.dart';
import 'package:flutter_pcgen/src/base/formula/formula.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/kit_apply.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/pcobject.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_pcgen/src/util/enumeration/visibility.dart';

/// Java `QualifiedObject<Formula>` for EQUIPBUY and TOTALCOST: a formula and the
/// PRExxx that must pass for it to apply.
class KitQualifiedFormula {
  final Formula formula;
  final List<ParsedPrereq> prereqs;
  KitQualifiedFormula(this.formula, this.prereqs);
}

// Represents a starting kit for character creation.
final class Kit extends PObject {
  int _region = 0;

  int getRegion() => _region;

  /// FP-143: the DESC list (Description.plainText); before, one string.
  String getDescription() => Description.plainText(getSafeListFor(ListKey.getConstant<Description>('DESCRIPTION')), getDisplayName());

  List<dynamic> getKitTasks() =>
      getSafeListFor<dynamic>(ListKey.getConstant<dynamic>('KIT_TASKS'));

  // STARTPACK tokens (FP-18): Java ObjectKey EQUIP_BUY, KIT_TOTAL_COST,
  // APPLY_MODE and VISIBILITY.
  KitQualifiedFormula? equipBuy;
  KitQualifiedFormula? totalCost;
  KitApply? applyMode;
  Visibility? visibility;

  @override
  String toString() => getDisplayName();
}
