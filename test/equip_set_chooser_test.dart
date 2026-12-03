// FP-45 criterion 4: the equip tab lists the character's sets from its file,
// and choosing one makes it the active set.
// The character is copied from pcgen-java into a temp folder; the real
// characters folder is never touched.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/tabs/equip_info_tab.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  final javaDir = Platform.environment['FP_PCGEN_JAVA'] ??
      'P:/projects/personal/teamPersonal/wt/pcgen-java';
  final src = File(p.join(javaDir, 'code', 'testsuite', 'PCGfiles', '35e_Quasvin.pcg'));
  late Directory tmp;
  CharacterFacadeImpl? c;

  setUpAll(() async {
    if (!src.existsSync()) return;
    tmp = Directory.systemTemp.createTempSync('fp45_ui_');
    final text = src.readAsStringSync().replaceFirst(
        RegExp(r'\r?\nCALCEQUIPSET:0\.1'),
        '\nEQUIPSET:Unarmored|ID:0.2|USETEMPMODS:Y'
        '\nEQUIPSET:Primary Hand|ID:0.2.1|VALUE:Shortspear|QUANTITY:1.0|USETEMPMODS:Y'
        '\nCALCEQUIPSET:0.1');
    final f = File(p.join(tmp.path, 'Two.pcg'))..writeAsStringSync(text);
    c = await CharacterFileIO.load(f.path);
  });
  tearDownAll(() {
    currentCharacter.value = null;
    if (c != null) tmp.deleteSync(recursive: true);
  });

  testWidgets('the set chooser shows the file\'s sets and switches the active set',
      (tester) async {
    if (c == null) return markTestSkipped('pcgen-java not found');
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    currentCharacter.value = c;
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: EquipInfoTab())));

    final chooser = find.byKey(const ValueKey('equip_set_chooser'));
    expect(chooser, findsOneWidget);
    expect(find.descendant(of: chooser, matching: find.text('Default Set')), findsOneWidget);
    expect((c!.toJson()['equippedSlots'] as Map).containsKey('Armor'), isTrue);

    await tester.tap(chooser);
    await tester.pumpAndSettle();
    expect(find.text('Unarmored').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Unarmored').hitTestable());
    await tester.pumpAndSettle();

    expect(c!.getEquippedItems().toString(), 'Unarmored');
    expect((c!.toJson()['equippedSlots'] as Map).containsKey('Armor'), isFalse);
    expect(find.descendant(of: chooser, matching: find.text('Unarmored')), findsOneWidget);
  });
}
