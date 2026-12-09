// FP-210: File > Export as Java's export dialog (gui3 ExportDialogController):
// the sheet lists, the dialog end to end (the file equals the compat
// engine's export of the same sheet), the FP-203 write guard, no dead
// entries, and Print Preview gone. Temp folders only; Java's outputsheets are
// only read.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/dialog/export_dialog.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/ui_property_context.dart';
import 'package:flutter_pcgen/src/io/freemarker/character_export_action.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/system/language_bundle.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

late Directory tmp;

Map<String, String> bundle(String path) => (jsonDecode(File(path).readAsStringSync()) as Map).cast<String, String>();

/// A sheets folder: [files] relative path -> content.
String sheets(String name, Map<String, String> files) {
  final base = p.join(tmp.path, name);
  for (final e in files.entries) {
    File(p.join(base, e.key))
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(e.value);
  }
  return base;
}

/// Java PCGen's checkout beside the worktree (read only), or FP_PCGEN_JAVA.
String javaOutputSheets() {
  final env = Platform.environment['FP_PCGEN_JAVA'];
  final java = env != null && env.isNotEmpty ? env : p.join(Directory.current.parent.path, 'pcgen-java');
  return p.join(java, 'outputsheets');
}

CharacterFacadeImpl character(String name, {String? file}) {
  final ds = DataSet();
  final c = PCGCharacterIO.read('PCGVERSION:2.0\nCHARACTERNAME:$name', dataset: ds)..restoreFromDataset(ds);
  if (file != null) c.setFilePath(file);
  return c;
}

void main() {
  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('fp210_');
    LanguageBundle.setBundles(const {}, {...bundle('assets/lang/en.json'), ...bundle('assets/lang/port/en.json')});
  });
  tearDownAll(() => tmp.deleteSync(recursive: true));
  tearDown(ConfigurationSettings.reset);

  group('the sheet lists (Java ExportUtilities)', () {
    test('only character sheets this app can write: .ftl, csheet_, in the type folder', () {
      final base = sheets('lists', {
        'htmlxml/csheet_a.htm.ftl': 'a',
        'htmlxml/csheet_b.htm': 'token sheet',
        'htmlxml/psheet_p.htm.ftl': 'party',
        'htmlxml/common/misc.ftl': 'include',
        'htmlxml/sub/csheet_s.xml.ftl': 'nested',
        'text/csheet_t.txt.ftl': 't',
        'pdf/csheet_x.xslt': 'pdf',
      });
      expect(ExportSheets.templates(base, SheetFilter.htmlxml), ['csheet_a.htm.ftl'],
          reason: 'Java accept: the file\'s own folder is the type folder');
      expect(ExportSheets.templates(base, SheetFilter.text), ['csheet_t.txt.ftl']);
      expect(SheetFilter.values.map((f) => f.path), ['htmlxml', 'text'], reason: 'no PDF: FOP is not ported');
    });

    test('the output extension, as Java getOutputExtension', () {
      expect(ExportSheets.outputExtension('csheet_fantasy_std.htm.ftl'), 'htm');
      expect(ExportSheets.outputExtension('base-xml.ftl'), 'xml');
      expect(ExportSheets.outputExtension('csheet_test-html.ftl'), 'html');
      expect(ExportSheets.outputExtension('csheet_t.txt.ftl'), 'txt');
    });

    test("Java's own sheets: d20/fantasy lists its 6 .ftl sheets; Text and d20/modern have none", () {
      final os = javaOutputSheets();
      if (!Directory(os).existsSync()) return markTestSkipped('no Java PCGen checkout at $os');
      expect(ExportSheets.templates(p.join(os, 'd20', 'fantasy'), SheetFilter.htmlxml), [
        'csheet_FantasyGrounds2_pc_PFv3.xml.ftl',
        'csheet_fantasy_generic_export.xml.ftl',
        'csheet_fantasy_statblock_pathfinder.htm.ftl',
        'csheet_fantasy_std.htm.ftl',
        'csheet_fantasy_troubleshooting.htm.ftl',
        'csheet_test-html.ftl',
      ]);
      expect(ExportSheets.templates(p.join(os, 'd20', 'fantasy'), SheetFilter.text), isEmpty);
      for (final f in SheetFilter.values) {
        expect(ExportSheets.templates(p.join(os, 'd20', 'modern'), f), isEmpty, reason: f.name);
      }
    });
  });

  test('a child property context keeps its values in the parent as <name>.<key>, as Java', () {
    UIPropertyContext.createContext('FP210').setProperty('k', 'v');
    expect(UIPropertyContext.getInstance().getProperty('FP210.k'), 'v');
    expect(UIPropertyContext.createContext('FP210').getProperty('k'), 'v');
  });

  group('the dialog', () {
    Future<void> pumpDialog(WidgetTester tester, Widget dialog) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: dialog)));
      await tester.pump();
    }

    Future<void> until(WidgetTester tester, bool Function() done) async {
      for (var i = 0; i < 200 && !done(); i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
      expect(done(), isTrue);
    }

    Future<void> exportsLikeCompat(WidgetTester tester, String base, String sheet, String name) async {
      final c = character(name, file: p.join(tmp.path, 'chars', '$name.pcg'));
      final out = p.join(tmp.path, 'out', '$name-${p.basename(sheet)}.out');
      Directory(p.dirname(out)).createSync(recursive: true);
      final asked = <String, String>{};
      String? opened;
      await pumpDialog(
          tester,
          ExportDialog(
            characters: [c],
            baseDir: base,
            chooseFile: ({required title, required initialDirectory, required suggestedName, required extension}) async {
              asked.addAll({'title': title, 'dir': initialDirectory, 'name': suggestedName, 'ext': extension});
              return out;
            },
            openFile: (path) async {
              opened = path;
              return true;
            },
          ));
      expect(find.text('Standard'), findsOneWidget, reason: 'the type');
      expect(find.byKey(const ValueKey('exportSheet:csheet_token.htm')), findsNothing, reason: 'a token sheet is not listed');
      expect(find.byKey(ValueKey('exportSheet:$sheet')), findsOneWidget);
      expect(find.text('Text'), findsNothing, reason: 'no Text sheet exports: not offered');
      expect(tester.widget<TextButton>(find.byKey(const ValueKey('exportDo'))).onPressed, isNull,
          reason: 'no sheet chosen yet');
      await tester.tap(find.byKey(ValueKey('exportSheet:$sheet')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('exportDo')));
      await until(tester, () => find.byKey(const ValueKey('exportOpenAsk')).evaluate().isNotEmpty);
      expect(asked, {'title': 'Export $name', 'dir': p.join(tmp.path, 'chars'), 'name': '$name.${ExportSheets.outputExtension(sheet)}', 'ext': ExportSheets.outputExtension(sheet)});
      expect(find.text('Do you want to open ${p.basename(out)}?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('exportOpenYes')));
      await until(tester, () => opened != null);
      expect(opened, out);
      final compat = CharacterExportAction(c, dataset: dataSetFor(c)).executeFromTemplate(p.join(base, 'htmlxml', sheet));
      expect(File(out).readAsStringSync(), compat, reason: 'the compat engine on the same sheet');
      expect(UIPropertyContext.getInstance().getProperty(UIPropertyContext.defaultHtmlOutputSheet),
          p.normalize(p.join(base, 'htmlxml', sheet)));
    }

    testWidgets('exports a character to the chosen file; it equals the compat export; then asks to open it',
        (tester) async {
      final base = sheets('dialog', {
        'htmlxml/csheet_one.htm.ftl': '<html><body><@pcstring tag="NAME"/></body></html>',
        'htmlxml/csheet_token.htm': 'not listed',
      });
      await exportsLikeCompat(tester, base, 'csheet_one.htm.ftl', 'Jo');
      expect(File(p.join(tmp.path, 'out', 'Jo-csheet_one.htm.ftl.out')).readAsStringSync(), '<html><body>Jo</body></html>');
    });

    testWidgets("Java's standard sheet (csheet_fantasy_std.htm.ftl) exports as compat does", (tester) async {
      final os = javaOutputSheets();
      if (!Directory(os).existsSync()) return markTestSkipped('no Java PCGen checkout at $os');
      await exportsLikeCompat(tester, p.join(os, 'd20', 'fantasy'), 'csheet_fantasy_std.htm.ftl', 'Mara');
    });

    testWidgets('a game mode with no sheet that exports says so, with no type and no Export', (tester) async {
      final base = sheets('none', {'htmlxml/csheet_token.htm': 'token', 'pdf/csheet_x.xslt': 'pdf'});
      await pumpDialog(tester, ExportDialog(characters: [character('Ann')], baseDir: base));
      expect(find.byKey(const ValueKey('exportNoSheets')), findsOneWidget);
      expect(find.byKey(const ValueKey('exportType')), findsNothing);
      expect(tester.widget<TextButton>(find.byKey(const ValueKey('exportDo'))).onPressed, isNull);
    });

    testWidgets('a file in a read-only folder (the Java install) is refused and not written (FP-203)', (tester) async {
      final root = p.join(tmp.path, 'java_install');
      for (final d in ['system/gameModes/35e', 'data']) {
        Directory(p.join(root, d)).createSync(recursive: true);
      }
      ConfigurationSettings.useJavaInstall(root);
      final base = sheets('guard', {'htmlxml/csheet_g.htm.ftl': '<@pcstring tag="NAME"/>'});
      final out = p.join(root, 'Bo.htm');
      await pumpDialog(
          tester,
          ExportDialog(
            characters: [character('Bo', file: p.join(tmp.path, 'Bo.pcg'))],
            baseDir: base,
            chooseFile: ({required title, required initialDirectory, required suggestedName, required extension}) async => out,
          ));
      await tester.tap(find.byKey(const ValueKey('exportSheet:csheet_g.htm.ftl')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('exportDo')));
      await until(tester, () => find.textContaining(root).evaluate().isNotEmpty);
      expect(File(out).existsSync(), isFalse);
      expect(find.byKey(const ValueKey('exportOpenAsk')), findsNothing);
    });
  });

  test('Print Preview is not offered (Java: FOP/PDF, not ported); no "not ported" text left', () {
    expect(File('lib/src/gui2/pc_gen_menu_bar.dart').readAsStringSync(), isNot(contains('printCommand')));
    expect(File('lib/src/gui2/pc_gen_action_map.dart').readAsStringSync(), isNot(contains('showPrintPreviewDialog')));
    expect(bundle('assets/lang/port/en.json').keys, isNot(contains('fp_notPortedPrintPreview')));
  });
}
