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

// FP-57: opening a character whose sources must be loaded closes the
// "Loading ... sources" box, also when the load reports errors (the error
// dialog is shown on top of it).
//
// Real data: the auditor's FP-4 Tordek (3.5e), opened through PCGenFrame's
// open flow as the start list opens it (the start list closes itself, then
// calls the same flow).
//
// Run:  flutter test --tags compat --run-skipped test/compat/open_hang_compat_test.dart
// with USERPROFILE set to a test home folder.
@Tags(['compat'])
library;

import 'dart:io';

import 'package:flutter_pcgen/src/app_identity.dart';
import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/pc_gen_frame.dart';
import 'package:flutter_pcgen/src/gui2/ui_context.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/system/character_manager.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';

void main() {
  setUpAll(initGuard);

  testWidgets('opening Tordek loads his sources and the loading box closes',
      (tester) async {
    final path = Platform.environment['FP_AUDIT_PCG'] ??
        '${Directory.current.parent.parent.path}/auditor-work/FP-4/pcg/'
            'Audit Tordek - 35e - saved after reload.pcg';
    final text = File(path).readAsStringSync();
    expect(isForbiddenPath(path), isFalse);
    await tester.runAsync(() async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();
    });
    CharacterManager.getCharacters().clearContents();
    addTearDown(() => CharacterManager.getCharacters().clearContents());
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey<PCGenFrameState>();
    await tester.pumpWidget(MaterialApp(home: PCGenFrame(UIContext(), key: key)));
    final frame = key.currentState!;
    // The start list opens 300 ms after start; picking a character there
    // closes it, then runs the open flow.
    await tester.pump(const Duration(milliseconds: 400));
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pump(const Duration(milliseconds: 500));

    await tester.runAsync(() => frame.openCharacterForTest(path, PCGCharacterIO.peekHeader(text)));
    // Removing a route under another one takes a frame or two.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.textContaining('sources…'), findsNothing,
        reason: 'the "Loading 35e sources…" box must close');
    final c = currentCharacter.value as CharacterFacadeImpl?;
    expect(c?.getNameRef().get(), contains('Tordek'));
    // Any load-error dialog is still there for the user, and closes on OK.
    final errors = find.widgetWithText(AlertDialog, appDisplayName);
    // ignore: avoid_print
    print('FP-57: load-error dialogs shown: ${errors.evaluate().length}');
    if (errors.evaluate().isNotEmpty) {
      await tester.tap(find.descendant(of: errors, matching: find.text('OK')));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(errors, findsNothing);
      expect(c?.getNameRef().get(), contains('Tordek'), reason: 'OK closes only the error dialog');
    }
    await tester.pumpWidget(const SizedBox());
  });
}
