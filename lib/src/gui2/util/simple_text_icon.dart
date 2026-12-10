// Copyright 2008 Connor Petty <cpmeister@users.sourceforge.net>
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
// Translation of pcgen.gui2.util.SimpleTextIcon

import 'package:flutter/material.dart';

/// Creates a widget that renders a plain text string as an icon-like element.
/// Useful when text needs special treatment (e.g. rollover state on a button).
/// HTML is not interpreted; the text is displayed verbatim.
class SimpleTextIcon extends StatelessWidget {
  final String text;
  final Color color;
  final TextStyle? textStyle;

  const SimpleTextIcon({
    super.key,
    required this.text,
    this.color = Colors.black,
    this.textStyle,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveStyle = (textStyle ?? DefaultTextStyle.of(context).style)
        .copyWith(color: color);
    return Text(text, style: effectiveStyle);
  }
}
