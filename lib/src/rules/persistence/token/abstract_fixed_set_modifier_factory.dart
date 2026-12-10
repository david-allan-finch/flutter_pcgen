// Copyright 2014 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.rules.persistence.token.AbstractFixedSetModifierFactory

import 'package:flutter_pcgen/src/rules/persistence/token/abstract_set_modifier_factory.dart';

/// A [AbstractSetModifierFactory] for format types that are *fixed* (i.e. fully
/// determined by the instruction string without reference to other objects).
///
/// Examples of fixed formats: Number, String.
/// Non-fixed examples (excluded from this class): Skill, Language, etc.
///
/// The only override is [getModifier]: it validates that [formatManager]
/// manages a type compatible with [getVariableFormat], then delegates to
/// [getFixedModifier] (inherited from [AbstractSetModifierFactory]).
///
/// [T] is the format of the object being modified.
///
/// TODO: The following Java types have not yet been ported:
///   - FormatManager<T>  (use dynamic)
///   - FormulaModifier<T> (use dynamic)
///
/// Mirrors Java: AbstractFixedSetModifierFactory<T> extends AbstractSetModifierFactory<T>
abstract class AbstractFixedSetModifierFactory<T>
    extends AbstractSetModifierFactory<T> {
  /// Returns a [FormulaModifier] by forwarding to [getFixedModifier].
  ///
  /// Validates first that [formatManager] manages a type that is assignable to
  /// [getVariableFormat]; throws [ArgumentError] otherwise.
  ///
  /// TODO: implement once FormatManager infrastructure is ported.
  @override
  dynamic getModifier(String instructions, dynamic formatManager) {
    // Java logic:
    //   if (!getVariableFormat().isAssignableFrom(formatManager.getManagedClass()))
    //       throw new IllegalArgumentException(
    //           "FormatManager must manage " + getVariableFormat().getName());
    //   return getFixedModifier(formatManager, instructions);
    throw UnimplementedError(
        'AbstractFixedSetModifierFactory.getModifier: '
        'requires FormatManager infrastructure');
  }
}
