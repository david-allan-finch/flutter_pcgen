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

@Tags(['compat'])
// FP-214: the in-app Character Sheet tab's Standard sheet (the game mode's
// preview sheet, preview/d20/fantasy/Standard.htm.ftl, as Java's PREVIEWDIR)
// breaks no word across lines and no table overflows its width, at the tab's
// width in Java's default 1060x725 frame (PCGenFrame 233) and wider. Before
// the CSS table layout (css_table_layout.dart): 32 words broken at 1044 px
// ("Strengt/h", "IN/IT/IA/TI/VE"), 10 at 1400.
//
// Measured with the fonts the app gets on Windows (Arial, else Segoe UI);
// skipped where they are not installed.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/csheet/css_table_layout.dart';
import 'package:flutter_pcgen/src/gui2/csheet/ftl_widget_renderer.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/character_file_io.dart';
import 'package:flutter_pcgen/src/io/freemarker/ftl_engine.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/migration/migration_utils.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/system/campaign_match.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';

Future<CharacterFacadeImpl> _open(String file, Directory tmp) async {
  final text = File('${pcgenJavaDir()}/code/testsuite/PCGfiles/$file').readAsStringSync();
  var gameMode = '', version = '';
  final names = <String>[];
  for (final l in text.split(RegExp(r'\r\n?|\n'))) {
    if (l.startsWith('GAMEMODE:')) gameMode = l.substring(9).trim();
    if (l.startsWith('VERSION:')) version = l.substring(8).trim();
    if (l.startsWith('CAMPAIGN:')) names.addAll(l.trim().substring(9).split('|CAMPAIGN:').map((s) => s.trim()));
  }
  final match = matchFileCampaigns(names, gameMode, Globals.getCampaignList(),
      pcgVersion: MigrationUtils.convertVersionToNumber(version));
  final loader = SourceFileLoader(NullDelegate(), match.found, gameMode);
  await loader.run();
  registerLoadedSources(gameMode, loader.getDataSetFacade()!, match.found.map((c) => c.getDisplayName()));
  final f = File('${tmp.path}/$file')..writeAsStringSync(text);
  return (await CharacterFileIO.load(f.path, dataset: datasetRegistry[gameMode.toLowerCase()]))!;
}

const _fonts = 'C:/Windows/Fonts';

/// The words in [rp] wider than its box: each is broken across lines.
List<String> _brokenWords(RenderParagraph rp) => [
      for (final word in rp.text.toPlainText().trim().split(RegExp(r'\s+')))
        if (word.length > 1 &&
            (TextPainter(text: TextSpan(text: word, style: _styleOf(rp.text)), textDirection: TextDirection.ltr,
                        textScaler: rp.textScaler)
                      ..layout())
                    .width >
                rp.size.width + 0.5)
          word
    ];

void main() {
  final haveFonts = File('$_fonts/arial.ttf').existsSync() && File('$_fonts/segoeui.ttf').existsSync();
  final chars = <String, CharacterFacadeImpl>{};
  late Directory tmp;
  setUpAll(() async {
    if (!haveFonts) return;
    tmp = Directory.systemTemp.createTempSync('fp214_sheet_');
    // The families the sheets name, as Windows gives them: Arial is there;
    // the others fall back to the system font (Segoe UI).
    ByteData f(String n) => ByteData.sublistView(Uint8List.fromList(File('$_fonts/$n').readAsBytesSync()));
    final families = {
      'Arial': ['arial.ttf', 'arialbd.ttf', 'ariali.ttf'],
      'Times New Roman': ['times.ttf', 'timesbd.ttf'],
      for (final fam in ['Roboto', 'Segoe UI', 'Noto Sans', 'Scala Sans', 'Oleandra', 'Nexus Serif', 'sans-serif', 'serif'])
        fam: ['segoeui.ttf', 'segoeuib.ttf', 'segoeuii.ttf'],
    };
    for (final e in families.entries) {
      final l = FontLoader(e.key);
      for (final n in e.value) {
        if (File('$_fonts/$n').existsSync()) l.addFont(Future.value(f(n)));
      }
      await l.load();
    }
    await guardedZone(() async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();
      for (final file in ['35e_Quasvin.pcg', '35e_Bob.pcg']) {
        chars[file] = await _open(file, tmp);
      }
    }, printed: [], refused: []);
  });
  tearDownAll(() {
    if (!haveFonts) return;
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  for (final file in ['35e_Quasvin.pcg', '35e_Bob.pcg']) {
    // 900: the sheet's floor (the renderer never lays it out narrower; R1,
    // N1). 1044: the tab's width in Java's default 1060x725 frame.
    for (final w in [900.0, 1044.0, 1200.0, 1400.0]) {
      testWidgets('$file at $w px: no word broken across lines, no table wider than its place', (tester) async {
        final pc = chars[file]!;
        tester.view.physicalSize = Size(w, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final ctx = PcgenTokenContext(pc, pc.dataSet);
        ctx.vars['gamemodename'] = pc.getGameMode();
        final sink = FtlWidgetSink(pc: pc);
        FtlEngine().renderFileToSink('preview/d20/fantasy/Standard.htm.ftl', ctx, sink);
        await tester.pumpWidget(
            MaterialApp(theme: ThemeData(fontFamily: 'Segoe UI'), home: Scaffold(body: sink.build())));
        await tester.pump();
        final broken = [
          for (final e in find.byType(RichText).evaluate()) ..._brokenWords(e.renderObject! as RenderParagraph)
        ];
        expect(broken, isEmpty);
        final tables = find.byType(CssTable).evaluate().map((e) => e.renderObject! as RenderCssTable).toList();
        expect(tables, isNotEmpty, reason: 'the sheet has span and width tables');
        final over = [
          for (final t in tables)
            if (t.columnWidths.fold<double>(0, (a, b) => a + b) > t.size.width + 0.5) t.columnWidths
        ];
        expect(over, isEmpty, reason: 'every table fits');
        // From 1044 the page is the panel's width (no sideways scroll); at
        // 900 the sheet's tables need more, so the page is wider and scrolls
        // sideways, as a browser does (R1, N1).
        final page = tester.getSize(find.byKey(const Key('sheet_page'))).width;
        if (w >= 1044) {
          expect(page, w);
        } else {
          expect(page, greaterThan(w));
        }
      }, skip: !haveFonts); // skipped where the Windows fonts are not here
    }
  }
}

TextStyle? _styleOf(InlineSpan s) {
  TextStyle? found = s.style;
  s.visitChildren((c) {
    if (c.style != null) found = c.style!.inherit && found != null ? found!.merge(c.style) : c.style;
    return found == null || c.style == null;
  });
  return found;
}
