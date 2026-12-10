// Copyright 2016 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.cdom.formula.PluginFunctionLibrary

/// Singleton registry of formula functions loaded via plugin mechanism.
class PluginFunctionLibrary {
  static PluginFunctionLibrary? _instance;
  final List<dynamic> _functions = [];

  PluginFunctionLibrary._();

  static PluginFunctionLibrary getInstance() {
    return _instance ??= PluginFunctionLibrary._();
  }

  void loadPlugin(Type clazz) {
    // TODO: Dart plugin loading requires explicit registration, not reflection.
    // Individual formula functions register themselves via registerFunction().
  }

  void registerFunction(dynamic function) {
    if (_existingFunction(function.getFunctionName()) != null) {
      // Log: Duplicate function found
      return;
    }
    _functions.add(function);
  }

  dynamic _existingFunction(String name) {
    for (final f in _functions) {
      if ((f.getFunctionName() as String).toLowerCase() == name.toLowerCase()) {
        return f;
      }
    }
    return null;
  }

  List<dynamic> getFunctions() => List.unmodifiable(_functions);

  static void clear() => _instance?._functions.clear();
}
