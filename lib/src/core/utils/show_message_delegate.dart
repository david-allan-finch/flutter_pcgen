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
// Translation of pcgen.core.utils.ShowMessageDelegate

import 'package:flutter_pcgen/src/core/utils/message_type.dart';
import 'package:flutter_pcgen/src/core/utils/message_wrapper.dart';

typedef MessageObserver = void Function(MessageWrapper msg);

/// Singleton facade for displaying dialog messages from core code.
/// GUI layers register observers; core code calls [showMessageDialog].
class ShowMessageDelegate {
  static final ShowMessageDelegate _instance = ShowMessageDelegate._();
  final List<MessageObserver> _observers = [];

  ShowMessageDelegate._();

  static ShowMessageDelegate getInstance() => _instance;

  void addObserver(MessageObserver observer) => _observers.add(observer);
  void removeObserver(MessageObserver observer) => _observers.remove(observer);

  static void showMessageDialog(Object message, String title,
      MessageType messageType) {
    showMessageWrapper(MessageWrapper(message, title, messageType));
  }

  static void showMessageWrapper(MessageWrapper wrapper) {
    if (_instance._observers.isEmpty) {
      final msg = wrapper.getMessage();
      if (msg != null && msg.toString().isNotEmpty) {
        print('${wrapper.getTitle()}: $msg');
      }
      return;
    }
    for (final obs in _instance._observers) {
      obs(wrapper);
    }
  }
}
