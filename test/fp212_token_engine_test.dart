// FP-212 part 1: the token-sheet engine's core (lib/src/io/token_sheet/),
// as Java's PCGenExportHandler and ExportHandler at 798dca368e.
import 'dart:io';

import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/io/token_sheet/java_token_names.dart';
import 'package:flutter_pcgen/src/io/token_sheet/token_sheet_export.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

late Directory tmp;
final nl = TokenSheetExport.lineSeparator;

CharacterFacadeImpl character(String name) {
  final ds = DataSet();
  return PCGCharacterIO.read('PCGVERSION:2.0\nCHARACTERNAME:$name\nPLAYERNAME:Pat', dataset: ds)..restoreFromDataset(ds);
}

/// [template] written as a sheet named [name], exported for a character Jo.
String export(String template, {String name = 'csheet_t.txt'}) {
  final f = File(p.join(tmp.path, name))..writeAsStringSync(template);
  return TokenSheetExport(f.path).character(character('Jo'));
}

void main() {
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp212e_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  group('reading the template (PCGenExportHandler prepareTemplate, parseFORsAndIIFs)', () {
    test('Java StringTokenizer: empty runs dropped', () {
      expect(javaTokenize('|a||b|', '|'), ['a', 'b']);
      expect(javaTokenize('x\r\n\r\ny\n', '\r\n'), ['x', 'y']);
      expect(javaTokenize('', '|'), isEmpty);
    });

    test('getParameters: a formula\'s commas are kept (ExportHandler 1293)', () {
      expect(TokenSheetExport.getParameters('|FOR,%x,0,COUNT[SKILLS]-1,1,0|'), ['|FOR', '%x', '0', 'COUNT[SKILLS]-1', '1', '0|']);
      expect(TokenSheetExport.getParameters('|FOR,%x,0,max(1,2),1,1|'), ['|FOR', '%x', '0', 'max(1,2)', '1', '1|']);
      expect(TokenSheetExport.getParameters('a,b,,'), ['a', 'b'], reason: 'Java split drops trailing empties');
    });

    test('the tree: blank lines dropped; FOR blocks, IIF with ELSE, one-line FOR and IIF left as lines', () {
      final root = TokenSheetExport.parse([
        'top',
        '',
        '|FOR,%i,0,2,1,1|',
        'in for %i',
        '|IIF(HASFEAT:Dodge)|',
        'yes',
        '|ELSE|',
        'no',
        '|ENDIF|',
        '|ENDFOR|',
        '|FOR.0,3,1,\\SKILL.%\\,,1|',
        '|IIF(A,B,C)|',
        'a||b',
      ].join('\r\n'));
      expect(root.children.length, 5);
      expect(root.children[0], 'top');
      final f = root.children[1] as TokenForNode;
      expect([f.variable, f.min, f.max, f.step, f.exists], ['%i', '0', '2', '1', true]);
      expect(f.children[0], 'in for %i');
      final iif = f.children[1] as TokenIifNode;
      expect([iif.expression, iif.trueChildren, iif.falseChildren], [
        'HASFEAT:Dodge',
        ['yes'],
        ['no'],
      ]);
      expect(root.children[2], '|FOR.0,3,1,\\SKILL.%\\,,1|', reason: 'a one-line FOR is a token');
      expect(root.children[3], '|IIF(A,B,C)|', reason: 'an IIF with commas is a one-line token');
      expect(root.children[4], 'a| |b', reason: '|| becomes | | (prepareTemplate)');
    });
  });

  group('writing lines (ExportHandler replaceLine, replaceToken)', () {
    test('text is written, each template line ends with the line separator', () {
      expect(export('Hello\n\nWorld\n'), 'Hello${nl}World$nl');
    });

    test('a token is the port\'s value; text around it kept; a lone pipe at the end is dropped', () {
      expect(export('Name: |NAME| by |PLAYERNAME|.\n'), 'Name: Jo by Pat.$nl');
      expect(export('broken |NAME\n'), 'broken $nl', reason: 'Java: a malformed last token is ignored');
    });

    test('a token Java does not know is written as its own text (replaceToken 1670)', () {
      expect(javaTokenNames, contains('NAME'));
      expect(javaTokenNames, isNot(contains('NOSUCHTOKEN')));
      expect(export('|NOSUCHTOKEN.X|\n'), 'NOSUCHTOKEN.X$nl');
    });

    test('SUBn. cuts the value to n characters (replaceSubToken)', () {
      final c = File(p.join(tmp.path, 'csheet_sub.txt'))..writeAsStringSync('|SUB2.NAME|\n');
      expect(TokenSheetExport(c.path).character(character('Jonathan')), 'Jo$nl');
    });

    test('SPACE, BR and PIPE are Java\'s engine tokens; BR is "[BR]" through the filter', () {
      expect(export('a|SPACE|b|PIPE|c|BR|\n'), 'a b|c\n$nl', reason: 'retxt.lst: [BR] is a line end');
      final h = File(p.join(tmp.path, 'csheet_br.htm'))..writeAsStringSync('|BR|\n');
      expect(TokenSheetExport(h.path).character(character('Jo')), '<BR/>$nl', reason: 'rehtm.lst');
    });

    test('MANUALWHITESPACE: spaces and tabs dropped, no line ends, until ENDMANUALWHITESPACE', () {
      expect(export('|MANUALWHITESPACE|\n a b\t|NAME|\nc d\n|ENDMANUALWHITESPACE|\ne f\n'), 'abJocd${nl}e f$nl',
          reason: 'the ENDMANUALWHITESPACE line ends with a line end: processLoop checks the flag after the line');
    });

    test('the html filter encodes a value, not the template text (FileAccess.encodeWrite)', () {
      final f = File(p.join(tmp.path, 'csheet_h.htm'))..writeAsStringSync('<b>|NAME|</b>\n');
      expect(TokenSheetExport(f.path).character(character('A&B')), '<b>A&amp;B</b>$nl');
    });

    test('not yet (later parts) writes nothing: a FOR/IIF block, a one-line FOR, math, a %filter', () {
      expect(export('a\n|FOR,%i,0,1,1,0|\nx\n|ENDFOR|\n|IIF(1)|\ny\n|ENDIF|\nb\n'), 'a${nl}b$nl');
      expect(export('[|FOR.0,1,1,X,,0|][|NAME+1|][|%SPELLLISTBOOK0|]\n'), '[][][]$nl');
    });
  });
}
