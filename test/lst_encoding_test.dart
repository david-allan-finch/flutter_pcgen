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

// FP-5: how LST/PCC files that are not UTF-8 are read and reported.
// No network; files live in a temp folder.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/facade/core/chooser_facade.dart';
import 'package:flutter_pcgen/src/facade/core/equipment_builder_facade.dart';
import 'package:flutter_pcgen/src/facade/core/spell_builder_facade.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/lst_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/lst_text_decoder.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;

final String fffd = String.fromCharCode(0xFFFD);

/// "Café — naïve ½ ’" in Windows-1252.
const List<int> cp1252Text = [
  0x43, 0x61, 0x66, 0xE9, 0x20, 0x97, 0x20, 0x6E, 0x61, 0xEF, 0x76, 0x65, //
  0x20, 0xBD, 0x20, 0x92,
];

class _RecordingDelegate implements UIDelegate {
  final errors = <String>[];
  @override
  void showErrorMessage(String title, String message) => errors.add(message);
  @override
  void showWarningMessage(String title, String message) => errors.add(message);
  @override
  void showInfoMessage(String title, String message) {}
  @override
  bool showWarningConfirm(String title, String message) => true;
  @override
  void showLevelUpInfo(dynamic character, int oldLevel) {}
  @override
  bool showGeneralChooser(ChooserFacade chooserFacade) => false;
  @override
  CustomEquipResult showCustomEquipDialog(
          dynamic character, EquipmentBuilderFacade equipBuilder) =>
      CustomEquipResult.cancelled;
  @override
  bool showCustomSpellDialog(SpellBuilderFacade spellBuilderFacade) => false;
}

void main() {
  late Directory tmp;
  late List<LogRecord> logged;
  late NonUtf8Mode savedMode;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('fp5_lst_');
    logged = [];
    Logger.root.onRecord.listen(logged.add);
    savedMode = LstFileLoader.nonUtf8Mode;
  });
  tearDown(() {
    LstFileLoader.nonUtf8Mode = savedMode;
    Logger.root.clearListeners();
    tmp.deleteSync(recursive: true);
  });

  String fileWith(String name, List<int> bytes) {
    final f = File(p.join(tmp.path, name))..writeAsBytesSync(bytes);
    return Uri.file(f.path).toString();
  }

  test('the default is the Windows-1252 fallback (A), as David chose (Q12)', () {
    // setUp saved the value the loader starts with; nothing has changed it.
    expect(savedMode, NonUtf8Mode.windows1252Fallback);
    expect(LstFileLoader.nonUtf8Mode, NonUtf8Mode.windows1252Fallback);
  });

  group('a UTF-8 file', () {
    test('reads exactly as Java does, with nothing logged', () async {
      const text = 'Elvish\tTYPE:Spoken.Written\tDESC:Café — naïve ½ ’ “x”\n';
      final uri = fileWith('u.lst', utf8.encode(text));
      for (final mode in NonUtf8Mode.values) {
        LstFileLoader.nonUtf8Mode = mode;
        expect(await LstFileLoader.readFromURI(uri), text);
        expect(LstFileLoader.readFromURISync(uri), text);
      }
      expect(logged, isEmpty);
    });

    test('a BOM is removed, with Java\'s warning', () async {
      final uri = fileWith('b.lst', [0xEF, 0xBB, 0xBF, ...utf8.encode('A\n')]);
      expect(await LstFileLoader.readFromURI(uri), 'A\n');
      expect(logged.single.level, Level.WARNING);
      expect(logged.single.message,
          'The file $uri uses UTF-8-BOM encoding. LST files must be UTF-8');
    });
  });

  group('a Windows-1252 file with accented letters', () {
    test('fallback: the letters as written, and a warning', () async {
      LstFileLoader.nonUtf8Mode = NonUtf8Mode.windows1252Fallback;
      final uri = fileWith('w.lst', cp1252Text);
      expect(await LstFileLoader.readFromURI(uri), 'Café — naïve ½ ’');
      expect(logged.single.level, Level.WARNING);
      expect(logged.single.message, 'WARNING: file $uri\n'
          'The file does not use UTF-8 encoding. LST files must be UTF-8. '
          'It was loaded with its non-UTF-8 bytes read as Windows-1252 '
          '(Latin-1 where Windows-1252 has no character).');
    });

    test('fallback: the five bytes Windows-1252 leaves undefined load as '
        'Latin-1, with the warning', () async {
      LstFileLoader.nonUtf8Mode = NonUtf8Mode.windows1252Fallback;
      final uri = fileWith('u5.lst', [0x41, 0x81, 0x8D, 0x8F, 0x90, 0x9D, 0x42, 0x0A]);
      final want = 'A${String.fromCharCodes([0x81, 0x8D, 0x8F, 0x90, 0x9D])}B\n';
      expect(await LstFileLoader.readFromURI(uri), want);
      expect(LstFileLoader.readFromURISync(uri), want);
      expect(logged, hasLength(2));
      expect(logged.every((r) => r.level == Level.WARNING), isTrue);
      expect(logged.first.message, contains('does not use UTF-8 encoding'));
    });

    test('skip (Java 6.09.08): not loaded, Java\'s error logged', () async {
      LstFileLoader.nonUtf8Mode = NonUtf8Mode.skip;
      final uri = fileWith('w.lst', cp1252Text);
      expect(await LstFileLoader.readFromURI(uri), isNull);
      expect(LstFileLoader.readFromURISync(uri), isNull);
      expect(logged, hasLength(2));
      expect(logged.first.level, Level.SEVERE);
      expect(logged.first.message,
          'ERROR: file $uri\nThe file does not use UTF-8 encoding. LST files must be UTF-8');
    });

    test('replace (Java 6.09.07): U+FFFD for each bad byte, and a warning',
        () async {
      LstFileLoader.nonUtf8Mode = NonUtf8Mode.replaceInvalid;
      final uri = fileWith('w.lst', cp1252Text);
      expect(await LstFileLoader.readFromURI(uri),
          'Caf$fffd $fffd na${fffd}ve $fffd $fffd');
      expect(logged.single.level, Level.WARNING);
    });
  });

  group('fallback decoding of bytes Java would reject or replace', () {
    String dec(List<int> b) => decodeUtf8WithWindows1252Fallback(b);

    test('valid UTF-8 in the same file stays UTF-8', () {
      // ’ in UTF-8, then a lone Windows-1252 en dash (0x96)
      expect(dec([0xE2, 0x80, 0x99, 0x20, 0x96, 0x35]), '’ –5');
    });

    test('a cut-off sequence: each byte as Windows-1252', () {
      // E2 80 then '"': what several PF2e files hold
      expect(dec([0x36, 0xE2, 0x80, 0x22, 0x39]), '6â€"9');
    });

    test('overlong, surrogate and too-high forms are not UTF-8', () {
      expect(dec([0xC0, 0xAF]), 'À¯');
      expect(dec([0xED, 0xA0, 0x80]), String.fromCharCodes([0xED, 0xA0, 0x20AC]));
      // 0x90 is one of the five bytes Windows-1252 leaves undefined: Latin-1
      expect(dec([0xF4, 0x90, 0x80, 0x80]),
          'ô${String.fromCharCode(0x90)}€€');
    });

    test('the five bytes Windows-1252 leaves undefined read as Latin-1', () {
      expect(dec([0x81, 0x8D, 0x8F, 0x90, 0x9D]),
          String.fromCharCodes([0x81, 0x8D, 0x8F, 0x90, 0x9D]));
      expect(dec([0x81]), isNot(contains(fffd)));
    });

    test('any UTF-8 text decodes as utf8.decode does', () {
      final s = 'a é ½ — ’ € ${String.fromCharCodes([0x1F600, 0x10FFFF])}';
      expect(dec(utf8.encode(s)), s);
    });
  });

  test('a missing file is logged as an error, not only on stderr', () async {
    final uri = Uri.file(p.join(tmp.path, 'missing.lst')).toString();
    expect(await LstFileLoader.readFromURI(uri), isNull);
    expect(logged.single.level, Level.SEVERE);
    expect(logged.single.message, startsWith('ERROR: $uri\nException type: '));
  });

  group('a source load tells the user', () {
    Future<_RecordingDelegate> loadLanguageFile(String uri) async {
      final c = Campaign()..setName('FP5 Test');
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_LANGUAGE'),
          CampaignSourceEntry(c, uri));
      final ui = _RecordingDelegate();
      await SourceFileLoader(ui, [c], 'FP5Mode').run();
      return ui;
    }

    test('of a file that is not UTF-8', () async {
      LstFileLoader.nonUtf8Mode = NonUtf8Mode.skip;
      final uri = fileWith('lang.lst', cp1252Text);
      final ui = await loadLanguageFile(uri);
      expect(ui.errors, hasLength(1));
      expect(ui.errors.single, startsWith('1 problem while loading sources:'));
      expect(ui.errors.single, contains(uri));
      expect(ui.errors.single, contains('LST files must be UTF-8'));
    });

    test('and says nothing after a clean load', () async {
      final uri = fileWith('lang.lst', utf8.encode('Common\tTYPE:Spoken\n'));
      final ui = await loadLanguageFile(uri);
      expect(ui.errors, isEmpty);
    });
  });

  test('loadErrorSummary lists the first ones and counts the rest', () {
    final s = SourceFileLoader.loadErrorSummary(
        [for (var i = 1; i <= 4; i++) 'e$i'],
        shown: 2);
    expect(s, '4 problems while loading sources:\n\ne1\n\ne2\n\n'
        '...and 2 more, see the log.');
  });
}
