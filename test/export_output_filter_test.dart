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

// FP-70: the export's output filter, as Java (pcgen-java 798dca368e).
// FreeMarker export of base-xml.ftl picks system/outputFilters/rexml.lst
// (FreeMarkerExportHandler, PatternFilter), and every encoded token's value
// goes through it (ExportHandler.replaceToken, FileAccess.encodeWrite): Java's
// sheets have "Map Maker&#39;s Kit". Before FP-70 the port escaped nothing.
// In memory and a temp folder only: nothing is saved.

import 'dart:io';

import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/io/filters/export_pattern_filter.dart';
import 'package:flutter_pcgen/src/io/freemarker/character_export_action.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/data_root.dart';
void main() {
  final xml = ExportPatternFilter.forTemplate(ExportPatternFilter.freeMarkerName('base-xml.ftl'), testDataPath('system'));

  test('base-xml.ftl uses rexml.lst: & " \' < > and 128-255 as entities', () {
    expect(ExportPatternFilter.freeMarkerName('/x/base-xml.ftl'), 'base-xml');
    expect(xml.isEmpty, isFalse, reason: 'system/outputFilters/rexml.lst');
    expect(xml.filterString("Map Maker's Kit"), 'Map Maker&#39;s Kit');
    expect(xml.filterString('5\' 5"'), '5&#39; 5&quot;');
    expect(xml.filterString('a & b < c > d'), 'a &amp; b &lt; c &gt; d');
    expect(xml.filterString('3×4 café'), '3&#215;4 caf&#233;');
    expect(xml.filterString('en–em—'), 'en&#8211;em&#8212;');
  });

  test('the layout rules: lines become <para>, [BR] a new line', () {
    expect(xml.filterString('one\ntwo'), '<para>one</para><para>two</para>');
    expect(xml.filterString('a[BR]b'), 'a\nb');
  });

  test('Java regex octal escapes are read', () {
    expect(ExportPatternFilter.javaRegex(r'\046'), r'\u0026');
    expect(ExportPatternFilter.javaRegex(r'\0200'), r'\u0080');
    final f = ExportPatternFilter.parse('# comment\n\\047\t&#39;\t# note\nX\n');
    expect(f.filterString("it's X"), 'it&#39;s ');
  });

  test('a missing filter file filters nothing', () {
    expect(ExportPatternFilter.forTemplate('sheet.nosuch', testDataPath('system')).filterString("a'b"), "a'b");
  });

  test('encoded tokens: not math mode, not TEXT or PORTRAIT', () {
    expect(PcgenTokenContext.isEncoded('EQ.MERGELOC.0.NAME'), isTrue);
    expect(PcgenTokenContext.isEncoded('TEXT.UPPER.NAME'), isFalse);
    expect(PcgenTokenContext.isEncoded('PORTRAIT'), isFalse);
    expect(PcgenTokenContext.isEncoded('STAT.0.MOD+1'), isFalse);
    expect(PcgenTokenContext.isEncoded('VAR.X.INTVAL'), isFalse);
    expect(PcgenTokenContext.isEncoded('SKILL.0,a-b'), isTrue, reason: 'only before the comma counts');
  });

  test('an export from an -xml template writes encoded values through rexml.lst', () {
    final ds = DataSet();
    final c = PCGCharacterIO.read("PCGVERSION:2.0\nCHARACTERNAME:Jo's \"Best\"", dataset: ds)..restoreFromDataset(ds);
    final tmp = Directory.systemTemp.createTempSync('fp70_filter_');
    try {
      final t = File('${tmp.path}/fp70-xml.ftl')..writeAsStringSync('<n><@pcstring tag="NAME"/></n>');
      expect(CharacterExportAction(c, dataset: ds).executeFromTemplate(t.path), '<n>Jo&#39;s &quot;Best&quot;</n>');
      final h = File('${tmp.path}/fp70.txt.ftl')..writeAsStringSync('<@pcstring tag="NAME"/>');
      expect(CharacterExportAction(c, dataset: ds).executeFromTemplate(h.path), 'Jo\'s "Best"',
          reason: 'retxt.lst has no rule for these');
    } finally {
      tmp.deleteSync(recursive: true);
    }
  });
}
