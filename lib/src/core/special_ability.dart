// Copyright 2004 (C) Devon Jones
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
// Translation of pcgen.core.SpecialAbility

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/text_property.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';

/// One SAB token, as Java's SabLst reads it (FP-74): `.CLEAR` first, then
/// the special ability ([sa], null for a bare `.CLEAR`). [error] is set when
/// Java's loader would refuse the token.
typedef SabToken = ({bool clear, SpecialAbility? sa, String? error});

/// Represents a Special Ability in PCGen.
///
/// A special ability has a name and an optional property description (propDesc)
/// that is appended to the display text in parentheses.
final class SpecialAbility extends TextProperty implements Comparable<Object> {
  String _propDesc = '';

  /// Default constructor.
  SpecialAbility();

  /// Constructor with name.
  SpecialAbility.withName(String name) : super.withName(name);

  /// Constructor with name and property description.
  SpecialAbility.withNameAndDesc(String name, String propDesc)
      : _propDesc = propDesc,
        super.withName(name);

  /// The class level line this SAB is on (FP-74; Java keeps it on that
  /// PCClassLevel). Null elsewhere.
  int? classLevel;

  /// Java SabLst.parseTokenWithSeparator: `SAB:[.CLEAR|]text[|var...][|PRE...]`.
  /// The name is the text and its variables joined by `|` (Java's "HACK"),
  /// the PREs go on the special ability. Empty `|` parts are skipped, as
  /// Java's StringTokenizer skips them. Before FP-74 the port split the
  /// token on every `|`, so each variable and PRE became a text of its own.
  static SabToken parseSab(String value) {
    bool isPre(String t) => t.startsWith('PRE') || t.startsWith('!PRE');
    final toks = value.split('|').where((t) => t.isNotEmpty).toList();
    if (toks.isEmpty) return (clear: false, sa: null, error: 'empty SAB');
    var i = 0;
    if (isPre(toks[0])) return (clear: false, sa: null, error: 'only PRExxx in SAB');
    var clear = false;
    if (toks[0] == '.CLEAR') {
      clear = true;
      i++;
      if (i == toks.length) return (clear: true, sa: null, error: null);
      if (isPre(toks[i])) return (clear: true, sa: null, error: 'PRExxx after .CLEAR in SAB');
      if (toks[i] == '.CLEAR') return (clear: true, sa: null, error: 'redundant .CLEAR in SAB');
    }
    final name = StringBuffer(toks[i++]);
    while (i < toks.length && !isPre(toks[i])) {
      if (toks[i] == '.CLEAR') return (clear: clear, sa: null, error: '.CLEAR in the middle of SAB');
      name..write('|')..write(toks[i++]);
    }
    final sa = SpecialAbility.withName(name.toString());
    for (; i < toks.length; i++) {
      if (!isPre(toks[i])) return (clear: clear, sa: null, error: 'text after PRExxx in SAB');
      final pre = ParsedPrereq.parse(toks[i]);
      if (pre != null) sa.addToListFor(ListKey.getConstant<ParsedPrereq>('PARSED_PREREQ'), pre);
    }
    return (clear: clear, sa: sa, error: null);
  }

  /// Set the description of the Special Ability.
  void setSADesc(String saDesc) => setPropDesc(saDesc);

  /// Get the description of the Special Ability.
  String getSADesc() => getPropDesc();

  @override
  int compareTo(Object obj) {
    return getKeyName().toLowerCase().compareTo(obj.toString().toLowerCase());
  }

  @override
  String toString() => getDisplayName();

  /// Set the property description.
  void setPropDesc(String propDesc) {
    _propDesc = propDesc;
  }

  String getPropDesc() => _propDesc;

  @override
  String getText() {
    final base = super.getText();
    if (_propDesc.isEmpty) {
      return base;
    }
    return '$base ($_propDesc)';
  }
}
