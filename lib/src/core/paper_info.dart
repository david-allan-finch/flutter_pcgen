// Copyright 2010 (C) Thomas Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.core.PaperInfo

import 'package:flutter_pcgen/src/cdom/base/loadable.dart';
import 'package:flutter_pcgen/src/system/language_bundle.dart';
import 'package:flutter_pcgen/src/cdom/base/sort_key_required.dart';

// Holds page-size and margin info for a paper type used in character output.
final class PaperInfo implements Loadable, SortKeyRequired {
  static const int name = 0;
  static const int height = 1;
  static const int width = 2;
  static const int topMargin = 3;
  static const int bottomMargin = 4;
  static const int leftMargin = 5;
  static const int rightMargin = 6;

  final List<String?> _paperInfo = List.filled(7, null);
  String? _infoName;
  String? _sortKey;
  String? _sourceUri;

  void setPaperInfo(int infoType, String info) {
    if (!_validIndex(infoType)) {
      throw RangeError('invalid index: $infoType');
    }
    // FP-175a: as Java, an `in_` value is read from LanguageBundle.
    _paperInfo[infoType] = info.trim().isNotEmpty ? LanguageBundle.resolve(info) : info;
  }

  String? getPaperInfo(int infoType) =>
      _validIndex(infoType) ? _paperInfo[infoType] : null;

  static bool _validIndex(int index) => index >= 0 && index <= 6;

  @override
  String? getSourceURI() => _sourceUri;

  @override
  void setSourceURI(String? source) => _sourceUri = source;

  @override
  void setName(String n) {
    _infoName = n;
    _paperInfo[0] = n;
  }

  @override
  String getDisplayName() => _infoName ?? '';

  @override
  String getKeyName() => _infoName ?? '';

  @override
  bool isInternal() => false;

  @override
  bool isType(String type) => false;

  void setSortKey(String value) => _sortKey = value;

  @override
  String getSortKey() => _sortKey ?? '';
}
