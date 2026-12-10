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

// FP-44: opening another character must show its own values on the Summary
// tab, and saving it must never write the previous character's values.
// Characters are copied from pcgen-java into a temp folder; the real
// characters folder is never touched.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/facade/core/character_facade.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/tabs/summary_info_tab.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  final javaDir = Platform.environment['FP_PCGEN_JAVA'] ??
      'P:/projects/personal/teamPersonal/wt/pcgen-java';
  final pcgDir = p.join(javaDir, 'code', 'testsuite', 'PCGfiles');
  late Directory tmp;
  CharacterFacade? a, b;

  setUpAll(() async {
    if (!File(p.join(pcgDir, '35e_Bard.pcg')).existsSync()) return;
    tmp = Directory.systemTemp.createTempSync('fp44_');
    Future<CharacterFacade?> open(String name) async {
      final f = File(p.join(tmp.path, name))
        ..writeAsBytesSync(File(p.join(pcgDir, name)).readAsBytesSync());
      return CharacterFileIO.load(f.path);
    }

    a = await open('35e_Bard.pcg');
    b = await open('35e_Dave.pcg');
  });
  tearDownAll(() {
    currentCharacter.value = null;
    if (a != null) tmp.deleteSync(recursive: true);
  });

  List<String> boxes(WidgetTester tester) => [
        for (final t in tester.widgetList<TextField>(find.byType(TextField)))
          t.controller?.text ?? ''
      ];

  Future<void> show(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SummaryInfoTabWidget())));
  }

  Finder nameBox(String text) => find.byWidgetPredicate(
      (w) => w is TextField && w.controller?.text == text);

  testWidgets('the two test characters have different names', (tester) async {
    if (a == null || b == null) return markTestSkipped('pcgen-java not found');
    expect(a!.getName(), isNotEmpty);
    expect(b!.getName(), isNot(a!.getName()));
  });

  testWidgets('switching characters shows the new one\'s values', (tester) async {
    if (a == null || b == null) return markTestSkipped('pcgen-java not found');
    currentCharacter.value = a;
    await show(tester);
    expect(boxes(tester), contains(a!.getName()));
    currentCharacter.value = b;
    await tester.pump();
    expect(boxes(tester), contains(b!.getName()));
    expect(boxes(tester), isNot(contains(a!.getName())));
  });

  testWidgets('after typing a name in A (no Enter), B still shows its own name, '
      'and saving B writes B\'s name', (tester) async {
    if (a == null || b == null) return markTestSkipped('pcgen-java not found');
    final aName = a!.getName(), bName = b!.getName();
    currentCharacter.value = a;
    await show(tester);
    await tester.enterText(nameBox(aName), '${aName}X');
    await tester.pump();
    expect(a!.getName(), '${aName}X');

    currentCharacter.value = b;
    await tester.pump();
    expect(boxes(tester), contains(bName));
    expect(boxes(tester), isNot(contains('${aName}X')));
    expect(b!.getName(), bName);

    // Typing in B now edits B's own name, starting from B's name.
    await tester.enterText(nameBox(bName), '${bName}Y');
    await tester.pump();
    expect(b!.getName(), '${bName}Y');
    expect(a!.getName(), '${aName}X');

    final text = CharacterFileIO.saveText(b! as CharacterFacadeImpl);
    expect(text, contains('CHARACTERNAME:${bName}Y'));
    expect(text, isNot(contains(aName)));

    // Put the names back for the other tests.
    a!.setName(aName);
    b!.setName(bName);
  });

  testWidgets('switching back and forth keeps every Summary box in step',
      (tester) async {
    if (a == null || b == null) return markTestSkipped('pcgen-java not found');
    currentCharacter.value = a;
    await show(tester);
    final forA = boxes(tester);
    currentCharacter.value = b;
    await tester.pump();
    final forB = boxes(tester);
    currentCharacter.value = a;
    await tester.pump();
    expect(boxes(tester), forA);
    currentCharacter.value = b;
    await tester.pump();
    expect(boxes(tester), forB);
  });

  testWidgets('text typed in a box without Enter never shows for the next '
      'character (stat boxes too)', (tester) async {
    if (a == null || b == null) return markTestSkipped('pcgen-java not found');
    currentCharacter.value = b;
    await show(tester);
    final forB = boxes(tester);
    currentCharacter.value = a;
    await tester.pump();
    // Type into every box of A, commit nothing.
    final n = find.byType(TextField).evaluate().length;
    for (var i = 0; i < n; i++) {
      await tester.enterText(find.byType(TextField).at(i), '77');
    }
    await tester.pump();
    currentCharacter.value = b;
    await tester.pump();
    expect(boxes(tester), forB);
    expect(boxes(tester), isNot(contains('77')));
    // Put A's name back for any later test.
    a!.setName(File(p.join(pcgDir, '35e_Bard.pcg')).readAsLinesSync()
        .firstWhere((l) => l.startsWith('CHARACTERNAME:'))
        .substring('CHARACTERNAME:'.length));
  });
}
