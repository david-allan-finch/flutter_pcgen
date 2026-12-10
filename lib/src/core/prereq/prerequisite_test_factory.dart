// PreerquisiteTestFactory.java Copyright 2003 (C) Chris Ward
// <frugal@purplewombat.co.uk>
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
// Translation of pcgen.core.prereq.PrerequisiteTestFactory

import 'package:flutter_pcgen/src/core/prereq/prerequisite.dart';
import 'package:flutter_pcgen/src/core/prereq/prerequisite_test.dart';

/// Singleton factory that maps prerequisite kinds to their tester objects.
class PrerequisiteTestFactory {
  static PrerequisiteTestFactory? _instance;
  final Map<String, PrerequisiteTest> _testLookup = {};

  PrerequisiteTestFactory._();

  static PrerequisiteTestFactory getInstance() {
    return _instance ??= PrerequisiteTestFactory._();
  }

  /// Registers a tester for the kind it reports via [PrerequisiteTest.kindHandled].
  void register(PrerequisiteTest testClass) {
    final kind = testClass.kindHandled().toUpperCase();
    if (_testLookup.containsKey(kind)) {
      // Log: duplicate registration
      return;
    }
    _testLookup[kind] = testClass;
  }

  /// Returns the appropriate tester for [kind], or null if none is registered.
  PrerequisiteTest? getTest(String? kind) {
    if (kind == null) {
      // null kind → PreMultTester equivalent (handle AND/OR composite prereqs)
      return _testLookup['MULT'];
    }
    return _testLookup[kind.toUpperCase()];
  }

  static void clear() => _instance?._testLookup.clear();
}
