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

// FP-192e: the licence dialogs after sources load, as Java.
//
// Java SourceFileLoader.readPccFiles (896-941) gathers, per selected
// campaign in rank order, the Section 15 lines (COPYRIGHT), the OGL /
// licensed / mature flags, licence texts (LICENSE) and files
// (LICENSE:FILE=). PCGenFrame (1850-1918) then shows the OGL with
// system/opengaminglicense.10a.txt and those lines, the special licences,
// and the maturity warning, each with a "Show on source load" check box
// bound to PCGenSettings options (options.ini: pcgen.options.showLicense,
// showMatureOnLoad). The port keeps options.ini in its own settings folder.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/dialog/license_dialog.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/system/language_bundle.dart';
import 'package:flutter_pcgen/src/system/p_c_gen_settings.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/data_root.dart';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

late Directory tmp;

Future<SourceFileLoader> collected(List<String> pccFiles) async {
  final campaigns = [
    for (final f in pccFiles)
      await () async {
        final uri = File(f).absolute.uri;
        await CampaignLoader().loadCampaignLstFile(uri);
        return Globals.getCampaignByUri(uri)!;
      }()
  ];
  return SourceFileLoader(_QuietDelegate(), campaigns, '35e')..collectLicenses();
}

String pcc(String name, String text) {
  final f = File('${tmp.path}/$name')..writeAsStringSync(text);
  return f.path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp192e_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));
  setUp(() {
    PCGenSettings.reset();
    ConfigurationSettings.reset();
  });

  group('the loader gathers the licence texts (Java readPccFiles)', () {
    test("the 3.5e RSRD's Section 15 lines, under its publisher and source", () async {
      final l = await collected([testDataPath('data/35e/wizards_of_the_coast/rsrd/_revised_system_reference_document.pcc')]);
      expect(l.hasOGLCampaign(), isTrue, reason: 'ISOGL:YES');
      expect(l.hasMatureCampaign(), isFalse);
      expect(
          l.getOGL(),
          startsWith('<br><b>Source Material:</b>Wizards of the Coast - Revised (v.3.5) System Reference Document<br>'
              '<b>Section 15 Entry in Source Material:</b><br>'
              'Open Game License v 1.0a Copyright 2000, Wizards of the Coast, Inc.<br>'
              'System Reference Document Copyright 2000-2003, Wizards of the Coast, Inc.;'));
      expect('<br>'.allMatches(l.getOGL()).length, 3 + 4, reason: 'three around the heading, one after each of its 4 COPYRIGHT lines');
      expect(l.getLicenses(), isEmpty);
      expect(await l.getOtherLicenses(), isEmpty);
    });

    test("a licensed source's LICENSE line, one line each, not Java's \"[...]\" (JB-27)", () async {
      final l = await collected([testDataPath('data/35e/malhavoc_press/complete_book_of_eldritch_might/completeeldritch.pcc')]);
      expect(l.hasLicensedCampaign(), isTrue, reason: 'ISLICENSED:YES');
      expect(
          l.getLicenses(),
          'Proper names from The Complete Book of Eldritch Might are ©2004 Monte J. Cook '
          'and are used here with his permission.<br>');
      expect(l.getOGL(), startsWith('<br><b>Source Material:</b>Malhavoc Press - '));
    });

    test('sources in rank order, highest first; licence texts and files; mature sources', () async {
      File('${tmp.path}/lic.html').writeAsStringSync('<p>From a file</p>');
      final low = pcc('low.pcc', 'CAMPAIGN:Low\nSOURCELONG:Low Book\nRANK:2\nISOGL:YES\nCOPYRIGHT:Low line\n');
      final high = pcc(
          'high.pcc',
          'CAMPAIGN:High\nSOURCELONG:High Book\nPUBNAMELONG:High Press\nRANK:9\nISLICENSED:YES\n'
              'LICENSE:<p>Product Identity</p>\nLICENSE:FILE=lic.html\nCOPYRIGHT:High line\n');
      final mature = pcc('mature.pcc', 'CAMPAIGN:Dark\nSOURCELONG:Dark Book\nPUBNAMELONG:Grim Press\nISMATURE:YES\n');
      final l = await collected([low, high, mature]);
      expect(l.getOGL().indexOf('High line'), lessThan(l.getOGL().indexOf('Low line')), reason: 'RANK 9 before 2');
      expect(l.getOGL(), contains('<b>Source Material:</b>High Press - High Book<br>'));
      expect(l.getOGL(), contains('<b>Source Material:</b>Low Book<br>'), reason: 'no publisher: the source only');
      expect(l.hasOGLCampaign(), isTrue);
      expect(l.getLicenses(), '<p>Product Identity</p><br>', reason: 'the text, not Java\'s "[...]" (JB-27)');
      expect(await l.getOtherLicenses(), ['<p>From a file</p>']);
      expect(l.hasMatureCampaign(), isTrue);
      expect(l.getMatureInfo(), 'Dark Book (Grim Press)<br>');
    });

    // R1 N2: SourceFormat.getFormattedString (SourceFormat.java:205-208) puts
    // "in_custom - " first only when cdo.isType("Custom"), which reads
    // ListKey.TYPE (PObject.java:171-200). A .pcc's TYPE: is the campaign
    // TypeToken (plugin/lsttokens/campaign/TypeToken.java), which sets
    // DATA_PRODUCER and DATA_FORMAT, never ListKey.TYPE; so a campaign is
    // never of type Custom and Java's Section 15 heading has no prefix.
    test('a .pcc with TYPE:Custom gets no "Custom - " prefix, as Java (its TYPE is not ListKey.TYPE)', () async {
      final l = await collected([
        pcc('custom.pcc', 'CAMPAIGN:Mine\nSOURCELONG:My Book\nPUBNAMELONG:Home Press\nTYPE:Custom\nISOGL:YES\nCOPYRIGHT:My line\n'),
      ]);
      expect(l.getOGL(), startsWith('<br><b>Source Material:</b>Home Press - My Book<br>'));
    });

    test('a LICENSE:FILE= path is used as written, not trimmed (LicenseToken.java:48-55, R1 N3)', () async {
      // A leading blank is part of the file name in Java (substring(5), no trim).
      File('${tmp.path}/ lic4.html').writeAsStringSync('<p>Blank-named</p>');
      final l = await collected([
        pcc('lic4.pcc', 'CAMPAIGN:Lic4\nSOURCELONG:Lic4 Book\nISLICENSED:YES\nLICENSE:FILE= lic4.html\n'),
      ]);
      expect(await l.getOtherLicenses(), ['<p>Blank-named</p>']);
    });
  });

  group('which dialogs show (Java PCGenFrame.showLicenses)', () {
    late SourceFileLoader l;
    setUp(() async {
      File('${tmp.path}/lic2.html').writeAsStringSync('<p>File licence</p>');
      l = await collected([
        pcc('ogl.pcc', 'CAMPAIGN:Ogl\nSOURCELONG:Ogl Book\nISOGL:YES\nCOPYRIGHT:A line\n'),
        pcc('lic.pcc', 'CAMPAIGN:Lic\nSOURCELONG:Lic Book\nISLICENSED:YES\nLICENSE:<p>Special</p>\nLICENSE:FILE=lic2.html\n'),
        pcc('dark.pcc', 'CAMPAIGN:Dark2\nSOURCELONG:Dark2 Book\nISMATURE:YES\n'),
      ]);
    });

    test('by default: the OGL, the special licence, the licence file, then the maturity warning', () async {
      final n = await licenseNotices(l, ' OGL TEXT${l.getOGL()}');
      expect(n.map((e) => e.title), ['OGL License 1.0a', 'Special Licenses', 'Special Licenses', 'Maturity Warning']);
      expect(n[0].html, startsWith(' OGL TEXT<br><b>Source Material:</b>Ogl Book'));
      expect(n[1].html, '<p>Special</p><br>');
      expect(n[2].html, '<p>File licence</p>');
      expect(n[3].header, 'Warning: The following datasets contains mature themes.\nUser discretion is advised.');
      expect(n[3].html, 'Dark2 Book ()<br>', reason: 'no PUBNAMELONG: Java getSafe gives ""');
      expect(PCGenSettings.optionsContext.getProperty('showLicense'), 'true', reason: 'initBoolean sets the default');
    });

    test('showLicense off: no licences; the maturity warning has its own option', () async {
      PCGenSettings.optionsContext.setBoolean(PCGenSettings.optionShowLicense, false);
      expect((await licenseNotices(l, '')).map((e) => e.title), ['Maturity Warning']);
      PCGenSettings.optionsContext.setBoolean(PCGenSettings.optionShowMatureOnLoad, false);
      expect(await licenseNotices(l, ''), isEmpty);
    });
  });

  group('options.ini', () {
    test("is the port's settings file next to config.ini, with Java's key pcgen.options.showLicense", () async {
      final f = await PCGenSettings.file();
      expect(f.path, endsWith('options.ini'));
      expect(f.parent.path, (await ConfigurationSettings.configFile()).parent.path);
      addTearDown(() {
        if (f.existsSync()) f.deleteSync();
      });
      PCGenSettings.optionsContext.setBoolean(PCGenSettings.optionShowLicense, false);
      await PCGenSettings.save();
      expect(f.readAsStringSync(), contains('pcgen.options.showLicense=false\n'));
      PCGenSettings.reset();
      expect(PCGenSettings.optionsContext.initBoolean(PCGenSettings.optionShowLicense, true), isTrue);
      PCGenSettings.reset();
      await PCGenSettings.load();
      expect(PCGenSettings.optionsContext.initBoolean(PCGenSettings.optionShowLicense, true), isFalse);
    });

    test('is read at start (LanguageBundle.start, Java Main.loadProperties)', () async {
      final f = await PCGenSettings.file();
      f.writeAsStringSync('pcgen.options.showMatureOnLoad=false\n');
      addTearDown(() {
        f.deleteSync();
        LanguageBundle.initEnglishFromFiles('assets/lang');
      });
      await LanguageBundle.start();
      expect(PCGenSettings.optionsContext.getBoolean(PCGenSettings.optionShowMatureOnLoad, true), isFalse);
    });
  });

  testWidgets('the dialog: Java texts; unticking "Show on source load" turns it off and saves options.ini',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    PCGenSettings.optionsContext.initBoolean(PCGenSettings.optionShowLicense, true);
    const notice = LicenseNotice('OGL License 1.0a', '',
        ' The OGL.<br><b>Source Material:</b>Book<br><b>Section 15 Entry in Source Material:</b><br>A line<br>',
        'in_licShowOnLoad', PCGenSettings.optionShowLicense);
    await tester.pumpWidget(MaterialApp(
      home: Builder(
          builder: (ctx) =>
              TextButton(onPressed: () => showLicenseNotices(ctx, [notice, notice]), child: const Text('open'))),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('OGL License 1.0a'), findsOneWidget);
    expect(find.text('Show on source load'), findsOneWidget);
    expect(find.textContaining('Section 15 Entry in Source Material:', findRichText: true), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('licenseShowOnLoad')));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump();
    expect(PCGenSettings.optionsContext.getBoolean(PCGenSettings.optionShowLicense), isFalse);
    final f = (await tester.runAsync(PCGenSettings.file))!;
    expect(f.readAsStringSync(), contains('pcgen.options.showLicense=false'));
    f.deleteSync();
    // OK closes it; the second notice follows.
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('licenseDialog')), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('licenseDialog')), findsNothing);
  });

  test('the licence HTML as a browser lays it out: breaks, bold, entities, white space', () {
    final spans = htmlSpans('  The\n OGL &amp; more.<br><b>Source Material:</b>Book<br><p>Para</p>');
    final text = spans.map((s) => (s as TextSpan).text).join();
    expect(text, 'The OGL & more.\nSource Material:Book\n\nPara\n');
    final bold = spans.where((s) => (s as TextSpan).style?.fontWeight == FontWeight.bold).map((s) => (s as TextSpan).text);
    expect(bold, ['Source Material:']);
  });

  test('a bad numeric entity never throws: shown as a browser shows it (WebView, RememberingChoiceDialog.java:67-68; R1 N1)', () {
    String text(String html) => htmlSpans(html).map((s) => (s as TextSpan).text).join();
    expect(text('a&#99999999;b'), 'a\uFFFDb', reason: 'above U+10FFFF');
    expect(text('a&#x110000;b'), 'a\uFFFDb');
    expect(text('a&#xFFFFFFFFFFFFFFFFFF;b'), 'a\uFFFDb', reason: 'overlong hex');
    expect(text('a&#xD800;b'), 'a\uFFFDb', reason: 'a surrogate');
    expect(text('a&#0;b'), 'a\uFFFDb');
    expect(text('a&#150;b'), 'a\u2013b', reason: '0x80-0x9F read as Windows-1252');
    expect(text('a&#0000000065;&#xA9;b'), 'aA\u00a9b', reason: 'leading zeros are fine');
  });
}
