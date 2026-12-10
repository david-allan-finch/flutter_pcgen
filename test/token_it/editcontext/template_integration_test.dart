// Copyright (c) 2009 Tom Parker <thpr@users.sourceforge.net>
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
// Translation of plugin.lsttokens.editcontext.TemplateIntegrationTest

// FP-123 A2: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/TemplateIntegrationTest.java
// (AbstractListIntegrationTestCase + 10 own; token TEMPLATE, on PCTemplate). Java's
// write-back half of each case is N/A here (the port does not write LST);
// each case checks the runtime result of the same base and .MOD lines. See
// token_it_support.dart.
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_test/flutter_test.dart';

import '../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

/// Java TemplateLst's lists, in this order: ListKey.TEMPLATE (granted),
/// REMOVE_TEMPLATES ("x.REMOVE"), TEMPLATE_CHOOSE ("CHOOSE:a|b", each a)
/// and TEMPLATE_ADDCHOICE ("ADDCHOICE:a|b"). The port keeps the granted and
/// removed names and each choice token whole (TEMPLATE_CHOICES).
List<String> _read(dynamic o) {
  final choose = <String>[], add = <String>[];
  for (final c in _list(o, 'TEMPLATE_CHOICES')) {
    final i = c.indexOf(':');
    final kind = c.substring(0, i).toUpperCase();
    for (final n in c.substring(i + 1).split('|')) {
      (kind == 'CHOOSE' ? choose : add).add('$kind:$n');
    }
  }
  return [..._list(o, 'AUTO_TEMPLATES'), for (final r in _list(o, 'REMOVE_TEMPLATES')) '$r.REMOVE', ...choose, ...add];
}

void main() {
  tearDownIt();
  const skips = <String, String>{};
  listFamily(ItKind.template, 'TEMPLATE', _read,
      typeLegal: true, allLegal: false, clearLegal: false, clearDotLegal: false, prereqLegal: false, skips: skips);

  Future<void> check(List<String>? base, List<String>? mod, List<String> want) async {
    expect(_read(await loadIt(ItKind.template, 'TEMPLATE', base, mod)), want);
  }

  // TemplateIntegrationTest's own cases.
  itCase('testRoundRobinAddRemove', skips,
      () => check(['TestWP1.REMOVE'], ['TestWP2.REMOVE'], ['TestWP1.REMOVE', 'TestWP2.REMOVE']));
  itCase('testRoundRobinMergeRemove', skips,
      () => check(['TestWP1.REMOVE', 'TestWP2.REMOVE'], null, ['TestWP1.REMOVE', 'TestWP2.REMOVE']));
  itCase('testRoundRobinRemoveSame', skips,
      () => check(['TestWP1.REMOVE'], ['TestWP1.REMOVE'], ['TestWP1.REMOVE', 'TestWP1.REMOVE']));
  itCase('testRoundRobinNoOriginalRemove', skips, () => check(null, ['TestWP2.REMOVE'], ['TestWP2.REMOVE']));
  itCase('testRoundRobinNoModRemove', skips, () => check(['TestWP2.REMOVE'], [], ['TestWP2.REMOVE']));
  itCase('testRoundRobinAddChoose', skips, () => check(['CHOOSE:TestWP1|TestWP2'], ['CHOOSE:TestWP3|TestWP4'],
      ['CHOOSE:TestWP1', 'CHOOSE:TestWP2', 'CHOOSE:TestWP3', 'CHOOSE:TestWP4']));
  itCase('testRoundRobinChooseSame', skips, () => check(['CHOOSE:TestWP3|TestWP4'], ['CHOOSE:TestWP3|TestWP4'],
      ['CHOOSE:TestWP3', 'CHOOSE:TestWP4', 'CHOOSE:TestWP3', 'CHOOSE:TestWP4']));
  itCase('testRoundRobinNoOriginalChoose', skips,
      () => check(null, ['CHOOSE:TestWP3|TestWP4'], ['CHOOSE:TestWP3', 'CHOOSE:TestWP4']));
  itCase('testRoundRobinNoModChoose', skips,
      () => check(['CHOOSE:TestWP3|TestWP4'], [], ['CHOOSE:TestWP3', 'CHOOSE:TestWP4']));
  itCase('testRoundRobinAddchoice', skips, () => check(['CHOOSE:TestWP1|TestWP2'], ['ADDCHOICE:TestWP3|TestWP4'],
      ['CHOOSE:TestWP1', 'CHOOSE:TestWP2', 'ADDCHOICE:TestWP3', 'ADDCHOICE:TestWP4']));
}
