// Copyright 2004 (C) Frugal <frugal@purplewombat.co.uk>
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
// Translation of pcgen.gui2.util.ShowMessageGuiObserver

import 'package:flutter_pcgen/src/app_identity.dart';
import 'package:flutter_pcgen/src/core/utils/message_type.dart';
import 'package:flutter_pcgen/src/core/utils/message_wrapper.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';

/// Observes a stream of [MessageWrapper] objects and delegates display to the
/// [UIDelegate] using the appropriate severity method.
class ShowMessageGuiObserver {
  final UIDelegate _uiDelegate;

  ShowMessageGuiObserver(this._uiDelegate);

  void update(Object? arg) {
    if (arg is MessageWrapper) {
      showMessageDialog(arg);
    }
  }

  void showMessageDialog(MessageWrapper messageWrapper) {
    final MessageType mt = messageWrapper.messageType;
    String title = messageWrapper.title ?? appDisplayName; // FP-207
    final String message = messageWrapper.message?.toString() ?? '';

    if (mt == MessageType.warning) {
      _uiDelegate.showWarningMessage(title, message);
    } else if (mt == MessageType.error) {
      _uiDelegate.showErrorMessage(title, message);
    } else {
      _uiDelegate.showInfoMessage(title, message);
    }
  }
}
