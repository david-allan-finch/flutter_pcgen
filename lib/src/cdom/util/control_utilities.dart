// Copyright 2016 (C) Tom Parker <thpr@sourceforge.net>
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
// Translation of pcgen.cdom.util.ControlUtilities

import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';

/// Convenience methods for working with Code Controls.
class ControlUtilities {
  ControlUtilities._();

  /// Returns the value of a code control token in the given LoadContext.
  static String? getControlToken(dynamic context, dynamic command) {
    final commandName = command is String ? command : command.getName();
    final controller = context
        .getReferenceContext()
        .silentlyGetConstructedCDOMObject('CodeControl', 'Controller');
    if (controller != null) {
      return controller.get(
          CDOMObjectKey.getConstant<String>('*$commandName'));
    }
    return command is String ? null : command.defaultValue;
  }

  /// Returns true if a feature code control is enabled in the given LoadContext.
  static bool isFeatureEnabled(dynamic context, String feature) {
    final controller = context
        .getReferenceContext()
        .silentlyGetConstructedCDOMObject('CodeControl', 'Controller');
    if (controller != null) {
      final val = controller.getObject(CDOMObjectKey.getConstant<bool>('*$feature'));
      return val == true;
    }
    return false;
  }

  /// Returns true if the code control has a value in the given LoadContext.
  static bool hasControlToken(dynamic context, dynamic command) {
    final commandName = command is String ? command : command.getName();
    final controller = context
        .getReferenceContext()
        .silentlyGetConstructedCDOMObject('CodeControl', 'Controller');
    if (controller != null) {
      return controller.getObject(CDOMObjectKey.getConstant<String>('*$commandName')) != null;
    }
    return false;
  }
}
