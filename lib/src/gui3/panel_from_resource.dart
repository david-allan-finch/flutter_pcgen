// Copyright 2019 (C) Eitan Adler <lists@eitanadler.com>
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

// Translation of pcgen.gui3.PanelFromResource / JFXPanelFromResource

import 'package:flutter/material.dart';

/// Flutter equivalent of JavaFX's JFXPanelFromResource — loads a widget
/// defined by a resource key/asset path. In Flutter this simply returns a
/// placeholder; the actual panel widgets are constructed directly.
abstract class PanelFromResource extends StatelessWidget {
  const PanelFromResource({super.key});

  /// The resource identifier (e.g., asset path or route name).
  String get resourceName;
}

/// Simple HTML panel backed by a string of HTML content.
class SimpleHtmlPanel extends StatelessWidget {
  final String htmlContent;

  const SimpleHtmlPanel({super.key, required this.htmlContent});

  @override
  Widget build(BuildContext context) {
    // In a real implementation, use a webview or html rendering package.
    // For now, strip tags and display as plain text.
    final plain = htmlContent
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>');
    return SingleChildScrollView(
      padding: const EdgeInsets.all(8),
      child: Text(plain),
    );
  }
}
