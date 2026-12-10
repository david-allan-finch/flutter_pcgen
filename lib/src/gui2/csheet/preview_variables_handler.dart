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
// Translation of pcgen.gui2.csheet.PreviewVariablesHandler

/// Handles variable substitution for character sheet preview rendering.
class PreviewVariablesHandler {
  final dynamic character;

  PreviewVariablesHandler(this.character);

  /// Replaces variable tokens in [template] with values from the character.
  String processTemplate(String template) {
    String result = template;
    result = result.replaceAll('%NAME%', _getName());
    result = result.replaceAll('%RACE%', _getRace());
    result = result.replaceAll('%CLASS%', _getClass());
    result = result.replaceAll('%LEVEL%', _getLevel().toString());
    return result;
  }

  String _getName() {
    try { return character?.getNameRef()?.get() ?? ''; } catch (_) { return ''; }
  }

  String _getRace() {
    try { return character?.getRace()?.toString() ?? ''; } catch (_) { return ''; }
  }

  String _getClass() {
    try { return character?.getClasses()?.toString() ?? ''; } catch (_) { return ''; }
  }

  int _getLevel() {
    try { return character?.getTotalLevels() as int? ?? 0; } catch (_) { return 0; }
  }
}
