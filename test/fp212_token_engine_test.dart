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

// FP-212 part 1: the token-sheet engine's core (lib/src/io/token_sheet/),
// as Java's PCGenExportHandler and ExportHandler at 798dca368e.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/skill.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/io/token_sheet/java_token_names.dart';
import 'package:flutter_pcgen/src/io/token_sheet/token_jep.dart';
import 'package:flutter_pcgen/src/io/token_sheet/token_sheet_export.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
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

/// [template] exported for a character with three skills (Tumble with ranks
/// first by OUTPUTORDER, then Climb and Swim, usable untrained, apart from
/// those in [trainedOnly], which have USEUNTRAINED:NO).
String exportSkilled(String template, {Set<String> trainedOnly = const {}}) {
  Skill skill(String n) {
    final s = Skill()..setName(n);
    if (trainedOnly.contains(n)) s.putObject(CDOMObjectKey.getConstant<bool>('USE_UNTRAINED', defaultValue: true), false);
    return s;
  }
  final ds = DataSet()
    ..addSkill(skill('Climb'))
    ..addSkill(skill('Swim'))
    ..addSkill(skill('Tumble'));
  final pc = PCGCharacterIO.read(
      'PCGVERSION:2.0\nCHARACTERNAME:Sk\nCLASS:Fighter|LEVEL:1\n'
      'SKILL:Tumble|OUTPUTORDER:1|CLASSBOUGHT:[CLASS:Fighter|RANKS:2.0|COST:1|CLASSSKILL:Y]',
      dataset: ds)
    ..restoreFromDataset(ds);
  final f = File(p.join(tmp.path, 'csheet_skills.txt'))..writeAsStringSync(template);
  return TokenSheetExport(f.path).character(pc, dataset: ds);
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

    test('not yet (later parts) writes nothing: math, a %filter', () {
      expect(export('[|NAME+1|][|%SPELLLISTBOOK0|]\n'), '[][]$nl');
    });

    test('a token of only "." or "," writes nothing (Java nextToken throws; review N1)', () {
      expect(export('[|.,|][|.|]\n'), '[][]$nl');
    });
  });

  group('FOR blocks (ExportHandler processLoop, loopFOR, replaceVariables; part 2)', () {
    test('each pass writes the lines with the variable replaced; nested loops see the outer one', () {
      expect(export('|FOR,%i,0,2,1,0|\n<%i>\n|ENDFOR|\n'), '<0>$nl<1>$nl<2>$nl');
      expect(export('|FOR,%i,3,1,-1,0|\n%i\n|ENDFOR|\n'), '3${nl}2${nl}1$nl', reason: 'a negative step counts down');
      expect(export('|FOR,%i,1,2,1,0|\n|FOR,%j,0,%i,1,0|\n%j/%j!MAX/%j!STEP\n|ENDFOR|\n|ENDFOR|\n'),
          ['0/1/1', '1/1/1', '0/2/1', '1/2/1', '2/2/1'].map((l) => '$l$nl').join(),
          reason: '%j!MAX is the bound, %j!STEP the step');
    });

    test('DELIBERATE DIFFERENCE JB-31: !STEP is the step as written, not Java\'s copy of the max (ExportHandler 868)', () {
      expect(export('|FOR,%i,0,0,1,0|\n|FOR,%j,0,4,2,0|\n%j:%j!STEP\n|ENDFOR|\n|ENDFOR|\n'), '0:2${nl}2:2${nl}4:2$nl');
      // The measure's switch: JB-31 copied gives Java's max.
      TokenSheetExport.javaBugs = {'JB-31'};
      addTearDown(() => TokenSheetExport.javaBugs = {});
      expect(export('|FOR,%i,0,0,1,0|\n|FOR,%j,0,4,2,0|\n%j:%j!STEP\n|ENDFOR|\n|ENDFOR|\n'), '0:4${nl}2:4${nl}4:4$nl');
    });

    test('one loop-pass budget per export: nested loops cannot multiply past it (review N1); said once (N3)', () async {
      final saved = TokenSheetExport.maxLoopPasses;
      TokenSheetExport.maxLoopPasses = 50;
      addTearDown(() => TokenSheetExport.maxLoopPasses = saved);
      final records = <LogRecord>[];
      final sub = Logger.root.onRecord.listen(records.add);
      addTearDown(sub.cancel);
      final out = export('|FOR,%i,0,99,1,0|\n|FOR,%j,0,99,1,0|\nx\n|ENDFOR|\n|ENDFOR|\n|FOR.0,99,1,\\%0\\,NONE,NONE,0|\n');
      expect(out.split(nl).where((l) => l == 'x').length, lessThan(50), reason: 'the outer and inner passes share 50');
      expect(out, endsWith(nl), reason: 'the export goes on to its end, the loops cut short');
      await Future<void>.delayed(Duration.zero);
      final spent = records.where((r) => r.message.contains('loop passes are spent')).toList();
      expect(spent, hasLength(1), reason: 'one warning, though many loops are cut');
      expect(spent.single.message, contains('csheet_t.txt'));
    });

    test('a bound past int32 is held at 2147483647, as Java\'s intValue (review N4b)', () {
      final saved = TokenSheetExport.maxLoopPasses;
      TokenSheetExport.maxLoopPasses = 1000;
      addTearDown(() => TokenSheetExport.maxLoopPasses = saved);
      expect(export('|FOR,%i,2147483646,99999999999,1,0|\n%i\n|ENDFOR|\n'), '2147483646${nl}2147483647$nl');
      expect(export('|FOR,%i,-99999999999,-2147483647,1,0|\n%i\n|ENDFOR|\n'), '-2147483648$nl-2147483647$nl');
    });

    test('a FOR line with fewer than 6 parts: the rest empty, and a warning names the template and line (N2)', () async {
      final records = <LogRecord>[];
      final sub = Logger.root.onRecord.listen(records.add);
      addTearDown(sub.cancel);
      final f = File(p.join(tmp.path, 'csheet_bad.txt'))..writeAsStringSync('|FOR,%i,0,1|\n%i\n|ENDFOR|\n');
      TokenSheetExport(f.path).character(character('Jo'));
      await Future<void>.delayed(Duration.zero);
      expect(records.map((r) => r.message), contains(allOf(contains('csheet_bad.txt'), contains('|FOR,%i,0,1|'))));
    });

    test('COUNT[EQ. and COUNT[EQ<digit> become the EQ token\'s output; EQTYPE and EQUIPMENT are left (N5)', () {
      String token(String t) => '<$t>';
      expect(countEquipmentTokens('COUNT[EQ.Weapon.NAME]-1', token), '<EQ.Weapon.NAME>-1');
      expect(countEquipmentTokens('COUNT[EQ0.QTY]+COUNT[EQ.1.QTY]', token), '<EQ0.QTY>+<EQ.1.QTY>');
      // Every shipped bound is one of these (Java: the 9th character is a letter).
      expect(countEquipmentTokens('COUNT[EQTYPE.Weapon]-1', token), 'COUNT[EQTYPE.Weapon]-1');
      expect(countEquipmentTokens('COUNT[EQUIPMENT.Not.Coin.NOT.Gem]', token), 'COUNT[EQUIPMENT.Not.Coin.NOT.Gem]');
      expect(countEquipmentTokens('COUNT[EQ.open', token), 'COUNT[EQ.open', reason: 'no ]: left');
      // Through a bound, as Java: Jo has no equipment, so EQ.0.QTY writes
      // nothing and the formula left is "2": the loop runs 0..2.
      expect(export('|FOR,%i,0,COUNT[EQ.0.QTY]2,1,0|\n%i\n|ENDFOR|\n'), '0${nl}1${nl}2$nl');
    });

    test('the longest variable is replaced first (VariableComparator)', () {
      expect(export('|FOR,%i,0,0,1,0|\n|FOR,%ii,5,5,1,0|\n%ii-%i\n|ENDFOR|\n|ENDFOR|\n'), '5-0$nl');
    });

    test('bounds: formulas with STRLEN[], parentheses; whole numbers by truncation', () {
      expect(export('|FOR,%i,0,2*3-(1+1)*2,1,0|\n%i\n|ENDFOR|\n'), '0${nl}1${nl}2$nl', reason: 'precedence');
      // Jo: STRLEN[NAME] is 2; (7-2)/2 = 2.5 -> 2.
      expect(export('|FOR,%i,0,(7-STRLEN[NAME])/2,1,0|\n%i\n|ENDFOR|\n'), '0${nl}1${nl}2$nl');
    });

    test('DELIBERATE DIFFERENCE JB-33: (...).INTVAL in a bound is the whole number; Java 798 gives 0', () {
      // Jo: ((7-2)).INTVAL/2 = 5/2 = 2.5 -> 2. Java: the old parser reads
      // `((7` and `2)).INTVAL` as 0, so its loop runs once (0) and the text
      // sheets' padding loops write nothing.
      expect(export('|FOR,%i,0,((7-STRLEN[NAME])).INTVAL/2,1,0|\n%i\n|ENDFOR|\n'), '0${nl}1${nl}2$nl');
      expect(export('|FOR,%i,0,(7/2).TRUNC,1,0|\n%i\n|ENDFOR|\n'), '0${nl}1${nl}2${nl}3$nl');
      // The measure's switch: JB-33 copied gives Java's 0.
      TokenSheetExport.javaBugs = {'JB-33'};
      addTearDown(() => TokenSheetExport.javaBugs = {});
      expect(export('|FOR,%i,0,((7-STRLEN[NAME])).INTVAL/2,1,0|\n%i\n|ENDFOR|\n'), '0$nl');
      expect(export('|FOR.1,((18-STRLEN[NAME])).INTVAL,18, ,NONE,NONE,1|x\n'), 'x$nl', reason: 'the padding loop writes nothing');
    });

    test('after an inner FOR, the outer FOR\'s exists is back (processLoop 871: existsOnly = node.exists)', () {
      // The inner FOR has exists 0; the outer one's 1 must hold again for
      // its SKILL line, so it stops at the last skill, not at 10.
      expect(exportSkilled('|FOR,%s,0,10,1,1|\n|FOR,%j,0,0,1,0|\nx\n|ENDFOR|\n[|SKILL.%s|]\n|ENDFOR|\nend\n'),
          'x$nl[Tumble]${nl}x$nl[Climb]${nl}x$nl[Swim]${nl}end$nl');
    });

    test('a character with skills: SKILL and SKILLSIT stop AT the last item (SkillToken 138, SkillSitToken 111)', () {
      final out = exportSkilled('|FOR,%s,0,10,1,1|\n[|SKILL.%s|]\n|ENDFOR|\nend\n');
      expect(out, '[Tumble]$nl[Climb]$nl[Swim]${nl}end$nl', reason: 'no empty pass after Swim');
      expect(exportSkilled('|FOR,%s,0,10,1,1|\n[|SKILLSIT.%s.NAME|]\n|ENDFOR|\n'), '[Tumble]$nl[Climb]$nl[Swim]$nl');
    });

    test('one-line FOR: % before "." or at the end is the index, inside a token and in text; %x is not', () {
      // The one-line FOR's max is not reached (Java: iStart < cMax).
      expect(exportSkilled('|FOR.0,3,1,\\SKILL.%.NAME\\;,NONE,NONE,0|\n'), 'Tumble;Climb;Swim;$nl');
      expect(export('|FOR.0,2,1,a%,NONE,NONE,0|\n'), 'a0a1$nl');
      expect(export('|FOR.0,2,1,a%x,NONE,NONE,0|\n'), 'a%xa%x$nl');
    });

    test('exists: a list token at its last item, or past it, stops the loop (SkillToken)', () {
      // Jo has no skills: SKILL.0 is past the end.
      expect(export('|FOR,%s,0,10,1,1|\n[|SKILL.%s|]\n|ENDFOR|\nend\n'), '[]${nl}end$nl');
      expect(export('|FOR,%s,0,2,1,0|\n[|SKILL.%s|]\n|ENDFOR|\n'), '[]$nl[]$nl[]$nl', reason: 'exists 0: every pass');
    });

    test('a step of 0 runs once instead of hanging', () {
      expect(export('|FOR,%i,0,5,0,0|\n%i\n|ENDFOR|\n'), '0$nl');
    });
  });

  group('one-line FOR. and DFOR. tokens (replaceTokenForDfor; part 2)', () {
    test('FOR.min,max,step,text,start,end,exists: start and end around each pass; %0 and %1', () {
      expect(export('|FOR.0,3,1,[\\%0\\],<,>,0|\n'), '<[0]><[1]><[2]>$nl');
      expect(export('|FOR.0,2,1,\\%1\\,NONE,COMMA,0|\n'), '1,2,$nl');
    });

    test('a % at the end of a token is the index', () {
      expect(export('|FOR.0,2,1,\\NAME%\\,NONE,NONE,0|\n'), 'NAME0NAME1$nl',
          reason: 'NAME0 is no token Java knows: written as its text');
      expect(export('|FOR.0,2,1,\\SUB1.NAME%\\,NONE,NONE,0|\n'), 'NN$nl', reason: 'SUBn cuts whatever is written');
    });

    test('exists 1: stops at the first missing item, after its end text', () {
      expect(export('|FOR.0,10,1,\\SKILL.%\\,NONE,;,1|\n'), ';$nl');
    });

    test('DFOR: columns down, rows across, as Java', () {
      // min 0, max 4, step 2, line max 4, line step 2: rows 0 and 2.
      expect(export('|DFOR.0,4,2,4,2,\\%0\\,(,),0|\n'), '(02)(2)$nl');
    });
  });

  group('IIF blocks and OIF (evaluateIIF, evaluateExpression, replaceTokenOIF; part 3)', () {
    test('a block IIF writes its true or its ELSE lines; nested, and inside a FOR with the loop variable', () {
      expect(export('|IIF(EVEN:2)|\nyes\n|ELSE|\nno\n|ENDIF|\nafter\n'), 'yes${nl}after$nl');
      expect(export('|IIF(EVEN:3)|\nyes\n|ELSE|\nno\n|ENDIF|\n'), 'no$nl');
      expect(export('|FOR,%i,0,3,1,0|\n|IIF(EVEN:%i)|\ne%i\n|ELSE|\no%i\n|ENDIF|\n|ENDFOR|\n'), 'e0${nl}o1${nl}e2${nl}o3$nl');
      expect(export('|IIF(EVEN:0)|\n|IIF(EVEN:1)|\na\n|ELSE|\nb\n|ENDIF|\n|ENDIF|\n'), 'b$nl');
    });

    test('EVEN: that is no number is true, as Java (it logs and returns true)', () {
      expect(export('|IIF(EVEN:x)|\nyes\n|ENDIF|\n'), 'yes$nl');
    });

    test('.AND. is split before .OR., as Java: a.OR.b.AND.c is (a or b) and c', () {
      expect(export('|IIF(EVEN:2.OR.EVEN:1.AND.EVEN:3)|\nyes\n|ELSE|\nno\n|ENDIF|\n'), 'no$nl');
      expect(export('|IIF(EVEN:1.OR.EVEN:2.AND.EVEN:4)|\nyes\n|ELSE|\nno\n|ENDIF|\n'), 'yes$nl');
    });

    test('a JEP formula: true when it is 1; ";" in an IIF is ","', () {
      expect(export('|IIF(2>1)|\nyes\n|ELSE|\nno\n|ENDIF|\n'), 'yes$nl');
      expect(export('|IIF(1+1==3)|\nyes\n|ELSE|\nno\n|ENDIF|\n'), 'no$nl');
      expect(export('|IIF(IF(2>1;1;0)==1)|\nyes\n|ELSE|\nno\n|ENDIF|\n'), 'yes$nl');
      expect(export('|IIF(2)|\nyes\n|ELSE|\nno\n|ENDIF|\n'), 'no$nl', reason: 'a number other than 1 is false');
    });

    test('token:value: the token\'s text holds the value (case ignored), "=" for the exact text, numbers by value', () {
      expect(export('|IIF(NAME:jO)|\nyes\n|ELSE|\nno\n|ENDIF|\n'), 'yes$nl');
      expect(export('|IIF(NAME:=J)|\nyes\n|ELSE|\nno\n|ENDIF|\n'), 'no$nl');
      expect(export('|IIF(NAME:=Jo)|\nyes\n|ELSE|\nno\n|ENDIF|\n'), 'yes$nl');
      expect(export('|IIF(NAME:x:y)|\nyes\n|ELSE|\nno\n|ENDIF|\n'), 'no$nl', reason: 'three parts: false');
    });

    test('VAR. sides are the formula as Java\'s Float text ("1.0"), so ":1" is a text match', () {
      expect(export('|IIF(VAR.IF(1>0;1;0):1)|\nyes\n|ELSE|\nno\n|ENDIF|\n'), 'yes$nl');
      expect(export('|IIF(VAR.IF(1>2;1;0):1)|\nyes\n|ELSE|\nno\n|ENDIF|\n'), 'no$nl');
      expect(export('|IIF(VAR.IF(1>2;1;0):0)|\nyes\n|ELSE|\nno\n|ENDIF|\n'), 'yes$nl', reason: '"0.0" holds "0"');
      expect(export('|IIF(VAR.IF(1>0;1;0):=1.0)|\nyes\n|ELSE|\nno\n|ENDIF|\n'), 'yes$nl', reason: 'the text is exactly "1.0"');
    });

    test('a name neither a variable nor a number token is no JEP: the text is matched against TRUE', () {
      expect(export('|IIF(NOSUCHTOKEN>0)|\nyes\n|ELSE|\nno\n|ENDIF|\n'), 'no$nl');
      expect(export('|IIF(NOSUCHTOKEN==0)|\nyes\n|ELSE|\nno\n|ENDIF|\n'), 'no$nl', reason: 'not 0: no JEP at all');
      expect(export('|IIF(HASVAR:NoSuchVariable)|\nyes\n|ELSE|\nno\n|ENDIF|\n'), 'no$nl');
      expect(export('|IIF(HASFEAT:No Such Feat)|\nyes\n|ELSE|\nno\n|ENDIF|\n'), 'no$nl');
      expect(export('|IIF(HASSA:No Such SA)|\nyes\n|ELSE|\nno\n|ENDIF|\n'), 'no$nl');
      expect(export('|IIF(HASEQUIP:No Such Item)|\nyes\n|ELSE|\nno\n|ENDIF|\n'), 'no$nl');
    });

    test('UNTRAINED: the skill index from SKILL.<n> as well as SKILL<n>; Java reads only SKILL<n> (JB-32)', () {
      expect(TokenSheetExport.untrainedIndex('SKILL.3.UNTRAINED'), 3);
      expect(TokenSheetExport.untrainedIndex('SKILL12.UNTRAINED'), 12);
      expect(TokenSheetExport.untrainedIndex('SKILL.3.UNTRAINED', javaBug: true), isNull);
      expect(TokenSheetExport.untrainedIndex('SKILL12.UNTRAINED', javaBug: true), 12);
      expect(TokenSheetExport.untrainedIndex('SKILL.x.UNTRAINED'), isNull);
      // Jo has no skills: past the end is false.
      expect(export('<|OIF(SKILL.0.UNTRAINED,y,n)|>\n'), '<n>$nl');
    });

    test('UNTRAINED is the skill\'s own USEUNTRAINED (Java 519), not the SKILL token\'s text (review R1 F1)', () {
      // Tumble (SKILL.0) is trained only; Climb and Swim are usable untrained.
      expect(exportSkilled('|FOR,%s,0,10,1,1|\n[|SKILL.%s|:|OIF(SKILL.%s.UNTRAINED,u,t)|]\n|ENDFOR|\n', trainedOnly: {'Tumble'}),
          '[Tumble:t]$nl[Climb:u]$nl[Swim:u]$nl');
      expect(exportSkilled('|IIF(SKILL.0.UNTRAINED)|\nyes\n|ELSE|\nno\n|ENDIF|\n|IIF(SKILL.1.UNTRAINED)|\nyes\n|ELSE|\nno\n|ENDIF|\n',
          trainedOnly: {'Tumble'}), 'no${nl}yes$nl');
      // Past the last skill: false.
      expect(exportSkilled('|IIF(SKILL.3.UNTRAINED)|\nyes\n|ELSE|\nno\n|ENDIF|\n'), 'no$nl');
    });

    test('SKILL and SKILLSIT .UNTRAINED write Y or NO, as SkillToken 393 and SkillSitToken 301 (review R1 F2)', () {
      expect(exportSkilled('|SKILL.0.UNTRAINED| |SKILL.1.UNTRAINED| |SKILLSIT.0.UNTRAINED| |SKILLSIT.1.UNTRAINED|\n', trainedOnly: {'Tumble'}),
          'NO Y NO Y$nl');
      // The sheets' untrained mark (4e, modern, spycraft and others).
      expect(exportSkilled('|FOR,%s,0,10,1,1|\n[|SKILLSIT.%s.NAME|:|OIF(SKILLSIT.%s.UNTRAINED:Y,*,)|]\n|ENDFOR|\n', trainedOnly: {'Tumble'}),
          '[Tumble:]$nl[Climb:*]$nl[Swim:*]$nl');
    });

    test('inside an IIF, a FOR\'s !STEP is the step (Java 772) and a line does not stop on "no more items"', () {
      expect(export('|IIF(EVEN:0)|\n|FOR,%j,0,4,2,0|\n%j:%j!STEP\n|ENDFOR|\n|ENDIF|\n'), '0:2${nl}2:2${nl}4:2$nl');
      // In a FOR with exists 1, Jo's SKILL.0 is past the end: the FOR's own
      // line stops it, a line inside an IIF does not (Java 791-805).
      expect(export('|FOR,%s,0,2,1,1|\n|IIF(EVEN:0)|\n[|SKILL.%s|]\ny\n|ENDIF|\n|ENDFOR|\n'), '[]${nl}y$nl' * 3);
    });

    test('OIF(expr,true,false) writes one case; parentheses keep their commas; text after the ")" is written', () {
      expect(export('<|OIF(EVEN:2,a,b)|>\n'), '<a>$nl');
      expect(export('<|OIF(EVEN:1,a,b)|>\n'), '<b>$nl');
      expect(export('<|OIF(2>1,(y,z),n)|>\n'), '<(y,z)>$nl');
      // Only a block IIF makes ';' a ',' (evaluateIIF); in an OIF it stays.
      expect(export('<|OIF(IF(2>1;1;0)==1,y,n)|>\n'), '<n>$nl');
      expect(export('<|OIF(EVEN:2,a,b)x|>\n'), '<ax>$nl');
      expect(export('<|OIF(EVEN:2,a)|>\n'), '<>$nl', reason: 'too few parameters: nothing');
      expect(export('|FOR,%i,0,1,1,0|\n<|OIF(EVEN:%i,e,o)|>\n|ENDFOR|\n'), '<e>$nl<o>$nl');
    });
  });

  group('JEP-only formulas (PJEP through getJepOnlyVariableValue; part 3)', () {
    test('countdistinct and COUNT reach the resolver\'s count, with the name in lower case (review R1 F3)', () {
      final calls = <String>[];
      final v = TokenJep('COUNT("A","B")+countdistinct("C")+COUNTDISTINCT("D")',
          term: (_) => null, varValue: (_) => 0, count: (c) {
        calls.add(c);
        return 2;
      }).value();
      expect(v, 6);
      expect(calls, ['count("A","B")', 'countdistinct("C")', 'countdistinct("D")']);
      // Mixed case is not a PJEP function.
      expect(TokenJep('Countdistinct("C")', term: (_) => null, varValue: (_) => 0, count: (_) => 2).value(), isNull);
      // In a sheet (base.xml, csheet_PaizoForumBBcode): Jo has no feats.
      expect(export('|IIF(countdistinct("ABILITIES";"CATEGORY=FEAT")==0)|\nnone\n|ELSE|\nsome\n|ENDIF|\n'), 'none$nl');
      expect(export('|IIF(COUNT("ABILITIES";"CATEGORY=FEAT")==0)|\nnone\n|ELSE|\nsome\n|ENDIF|\n'), 'none$nl');
    });

    double? jep(String f, {Map<String, double> terms = const {}}) =>
        TokenJep(f, term: (n) => terms[n], varValue: (v) => terms[v] ?? 0, count: (c) => c.startsWith('count("A"') ? 3 : null).value();

    test('operators by JEP\'s precedence; true is 1', () {
      expect(jep('1+2*3'), 7);
      expect(jep('(1+2)*3'), 9);
      expect(jep('7%4'), 3);
      expect(jep('2^3'), 8);
      expect(jep('1<2 && 2<1'), 0);
      expect(jep('1<2 || 2<1'), 1);
      expect(jep('!0'), 1);
      expect(jep('3>=3'), 1);
      expect(jep('3!=3'), 0);
      expect(jep('-2+5'), 3);
    });

    test('names with dots and digits go to the term lookup; an unknown one makes it no JEP', () {
      expect(jep('EQ.IS.CONSUMABLE.0.QTY>0', terms: {'EQ.IS.CONSUMABLE.0.QTY': 2}), 1);
      expect(jep('AC.Armor>0'), isNull);
    });

    test('functions: all lower or all upper case; var reads a variable; count its call\'s text', () {
      expect(jep('var("CMD")!=VAR("CMD_Trip")', terms: {'CMD': 5, 'CMD_Trip': 7}), 1);
      expect(jep('Var("CMD")'), isNull);
      expect(jep('IF(1>0,4,5)'), 4);
      expect(jep('if(0,4,5)'), 5);
      expect(jep('max(1,7,3)+MIN(2,1)'), 8);
      expect(jep('floor(2.5)+ceil(2.5)'), 5);
      expect(jep('count("A","TYPE=x")>2'), 1);
      expect(jep('count("B")'), isNull);
      expect(jep('nosuch(1)'), isNull);
    });

    test('anything JEP cannot read is null: a colon, brackets, text left over', () {
      expect(jep('VAR.IF(1>0,1,0):1'), isNull);
      expect(jep('COUNT[EQTYPE.Weapon]>0'), isNull);
      expect(jep('1 2'), isNull);
      expect(jep('(1'), isNull);
    });

    test('Java Float.toString', () {
      expect(javaFloatString(1), '1.0');
      expect(javaFloatString(-3), '-3.0');
      expect(javaFloatString(2.5), '2.5');
      expect(javaFloatString(toJavaFloat(0.1)), '0.1');
      expect(javaFloatString(1e7), '1.0E7');
      expect(javaFloatString(0), '0.0');
    });
  });
}
