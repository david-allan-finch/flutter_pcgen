// Copyright 2014 (C) Stefan Radermacher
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
// Translation of pcgen.util.enumeration.Visibility

import 'package:flutter_pcgen/src/util/enumeration/view.dart';

enum Visibility {
  hidden('No'),
  defaultVisibility('Yes'),
  outputOnly('Export'),
  displayOnly('Display'),
  qualify('Qualify');

  final String text;

  const Visibility(this.text);

  @override
  String toString() => text;

  String getLSTFormat() => text.toUpperCase();

  bool isVisibleTo(View view) {
    return switch (view) {
      View.all => true,
      View.hiddenDisplay =>
        this == Visibility.hidden || this == Visibility.outputOnly,
      View.hiddenExport =>
        this == Visibility.hidden || this == Visibility.displayOnly,
      View.visibleExport =>
        this == Visibility.defaultVisibility || this == Visibility.outputOnly,
      View.visibleDisplay =>
        this == Visibility.defaultVisibility || this == Visibility.displayOnly,
    };
  }
}
