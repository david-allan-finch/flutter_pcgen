// Copyright 2010 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.cdom.content.TabInfo

import 'package:flutter_pcgen/src/cdom/base/loadable.dart';
import 'package:flutter_pcgen/src/system/language_bundle.dart';

// Defines display settings for a UI tab in the character sheet.
class TabInfo implements Loadable {
  String? _sourceURI;
  String _tabID = '';
  String _tabName = '';
  bool _isVisible = true;
  String? _helpFilePath;
  String? _helpContext;
  Set<int>? _hiddenColumns;

  @override
  String? getSourceURI() => _sourceURI;

  @override
  void setSourceURI(String? source) { _sourceURI = source; }

  @override
  void setName(String name) { _tabID = name; }

  void setTab(String tab) { _tabID = tab; }
  String getTab() => _tabID;

  @override
  String getDisplayName() => _tabID;

  @override
  String getKeyName() => _tabID;

  @override
  bool isInternal() => false;

  @override
  bool isType(String type) => false;

  void setTabName(String name) { _tabName = name; }
  String getTabName() => _tabName;
  /// Java getResolvedName: an `in_` name is read from LanguageBundle
  /// (FP-175a).
  String getResolvedName() => LanguageBundle.resolve(_tabName);

  void setVisible(bool visible) { _isVisible = visible; }
  bool isVisible() => _isVisible;

  void clearHiddenColumns() { _hiddenColumns?.clear(); }

  void hideColumn(int column) {
    _hiddenColumns ??= {};
    _hiddenColumns!.add(column);
  }

  bool isColumnVisible(int column) =>
      _hiddenColumns == null || !_hiddenColumns!.contains(column);

  Set<int> getHiddenColumns() =>
      _hiddenColumns == null ? const {} : Set.unmodifiable(_hiddenColumns!);

  void setHelpContext(String? path) { _helpFilePath = path; }
  String? getHelpContext() => _helpFilePath;

  void setRawHelpContext(String? value) { _helpContext = value; }
  String? getRawHelpContext() => _helpContext;
}
