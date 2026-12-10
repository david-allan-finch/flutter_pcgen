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

// FP-123: the Dart side of Java's token integration tests
// (pcgen-java code/src/itest/plugin/lsttokens/editcontext/testsupport).
//
// Java's AbstractIntegrationTestCase parses a token value into one object
// from a first source (testCampaign) and then from a second (modCampaign),
// writes each source's part back with the token's unparse, and parses that
// again into a second object, which must equal the first.
//
// The port reads LST data but does not write it, and keeps no per-source
// record of a change (Java's EditorLoadContext). So the write-back half of
// each Java case is not applicable here (N/A, counted in the FP-123 reports).
// What each case keeps is its runtime meaning: the values of the first
// source are a base line ("TestObj<TAB>TOKEN:a<TAB>TOKEN:b"), those of the
// second a ".MOD" line, both loaded through the port's real loader
// (SourceFileLoader), and the stored result must be Java's runtime result
// for the same lines (Java's token parse code, cited in each family below).
//
// Nothing is saved; the files live in a temp folder.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/eq_mod_equipment.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP123IT';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

/// The kind of object a Java test builds (its getCDOMClass), with the
/// campaign file key and the way its lines are written.
class ItKind {
  final String fileKey;
  final String baseLine; // the object's line before its tokens
  final String modLine; // the .MOD line before its tokens
  final Object? Function(DataSet ds) find;
  const ItKind(this.fileKey, this.baseLine, this.modLine, this.find);

  static final deity = ItKind('FILE_DEITY', 'TestObj', 'TestObj.MOD', (ds) => ds.findDeity('TestObj'));
  static final domain = ItKind('FILE_DOMAIN', 'TestObj', 'TestObj.MOD',
      (ds) => ds.domains.where((d) => d.getKeyName() == 'TestObj').firstOrNull);
  static final equipment = ItKind('FILE_EQUIP', 'TestObj', 'TestObj.MOD',
      (ds) => ds.equipment.where((e) => e.getKeyName() == 'TestObj').firstOrNull);
  static final template = ItKind('FILE_TEMPLATE', 'TestObj', 'TestObj.MOD',
      (ds) => ds.templates.where((t) => t.getKeyName() == 'TestObj').firstOrNull);
  static final skill = ItKind('FILE_SKILL', 'TestObj', 'TestObj.MOD', (ds) => ds.findSkill('TestObj'));
  static final pcClass = ItKind('FILE_CLASS', 'CLASS:TestObj', 'CLASS:TestObj.MOD', (ds) => ds.findClass('TestObj'));
  static final subClass = ItKind('FILE_CLASS', 'CLASS:Parent\nSUBCLASS:TestObj', 'CLASS:Parent.MOD\nSUBCLASS:TestObj',
      (ds) => ds.findClass('Parent')?.getSubClassKeyed('TestObj'));
  /// A class level [n] (Java PCClassLevel): the class line, then a line
  /// starting with the level; the mod is a level line under CLASS:x.MOD.
  /// Finds the class: the readers pick the level's data.
  static ItKind classLevel(int n) => ItKind('FILE_CLASS', 'CLASS:TestObj\n$n', 'CLASS:TestObj.MOD\n$n',
      (ds) => ds.findClass('TestObj'));
  /// An equipment modifier (Java EquipmentModifier), found by key.
  static final eqMod = ItKind('FILE_EQUIP_MOD', 'TestObj\tKEY:TestObj', 'TestObj.MOD',
      (ds) => ds.equipment.where((e) => e is EqModEquipment && e.getKeyName() == 'TestObj').firstOrNull);
  /// Java's BuildUtilities.getFeatCat(): an Ability in category FEAT.
  static final feat = ItKind('FILE_ABILITY', 'TestObj\tCATEGORY:FEAT', 'CATEGORY=FEAT|TestObj.MOD',
      (ds) => ds.findAbility('FEAT', 'TestObj'));
}

Directory? _tmp;
var _n = 0;

/// Loads the object with [base] tokens on its line and, when [mod] is not
/// null, a .MOD line with [mod] (an empty list: Java's emptyCommit on the
/// second source). [base] null is Java's emptyCommit on the first source:
/// the object's line with no such token. Returns the loaded object.
Future<dynamic> loadIt(ItKind kind, String token, List<String>? base, [List<String>? mod]) async {
  final tmp = _tmp ??= Directory.systemTemp.createTempSync('fp123_it_');
  String line(String head, List<String>? vals) =>
      [head, for (final v in vals ?? const <String>[]) '$token:$v'].join('\t');
  final c = Campaign()
    ..setName('FP123 IT')
    ..setKeyName('FP123 IT');
  c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), _mode);
  void add(String key, String text) {
    final f = File(p.join(tmp.path, 'it${_n++}.lst'))..writeAsStringSync(text);
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(key), CampaignSourceEntry(c, f.uri.toString()));
  }

  if (kind.fileKey == 'FILE_ABILITY') {
    add('FILE_ABILITY_CATEGORY', 'ABILITYCATEGORY:FEAT\tVISIBLE:YES\tEDITABLE:YES\tEDITPOOL:YES\tCATEGORY:FEAT\n');
  }
  add(kind.fileKey, '${line(kind.baseLine, base)}\n');
  if (mod != null) add(kind.fileKey, '${line(kind.modLine, mod)}\n');
  final l = SourceFileLoader(_QuietDelegate(), [c], _mode);
  await l.run();
  return kind.find(l.getDataSetFacade() as DataSet);
}

void tearDownIt() {
  tearDownAll(() {
    try {
      _tmp?.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
    _tmp = null;
  });
}

/// One ported case: [name] is the Java test method; [skips] maps a method
/// to its FP-123 cause when the port fails it (kept, not deleted).
void itCase(String name, Map<String, String> skips, Future<void> Function() body) {
  final why = skips[name];
  test(name, body, skip: why == null ? false : 'FP-123 $why');
}

// ---------------------------------------------------------------------------
// The families. Each reader gives the port's stored value in the form the
// expectations use: a single value (or null) for the one-value families,
// the list of values for the list family.
// ---------------------------------------------------------------------------

/// AbstractStringIntegrationTestCase (7 cases). Java's string tokens
/// (AbstractStringToken, e.g. SourcelongLst) put the value: the last wins.
/// .CLEAR (only where isClearLegal) removes it.
void stringFamily(ItKind kind, String token, String? Function(dynamic o) read,
    {required bool clearLegal, Map<String, String> skips = const {}}) {
  Future<void> check(List<String>? base, List<String>? mod, String? want) async {
    expect(read(await loadIt(kind, token, base, mod)), want);
  }

  itCase('testRoundRobinSimple', skips,
      () => check(['Languedoc-Roussillon'], ['Niederösterreich'], 'Niederösterreich'));
  itCase('testRoundRobinOverwrite', skips,
      () => check(['Languedoc-Roussillon', 'Niederösterreich'], null, 'Niederösterreich'));
  itCase('testRoundRobinSame', skips, () => check(['Finger Lakes'], ['Finger Lakes'], 'Finger Lakes'));
  if (clearLegal) {
    itCase('testRoundRobinDotClear', skips, () => check(['Finger Lakes'], ['.CLEAR'], null));
    itCase('testRoundRobinDotClearSet', skips, () => check(['.CLEAR', 'Finger Lakes'], null, 'Finger Lakes'));
  }
  itCase('testRoundRobinNoSet', skips, () => check(null, ['Niederösterreich'], 'Niederösterreich'));
  itCase('testRoundRobinNoReset', skips, () => check(['Yarra Valley'], [], 'Yarra Valley'));
}

/// AbstractIntegerIntegrationTestCase (15 cases, by the token's flags).
/// Java's integer tokens (AbstractIntToken) put the number: the last wins
/// (doesOverwrite), .CLEAR removes it where allowed.
void integerFamily(ItKind kind, String token, int? Function(dynamic o) read,
    {required bool zero, required bool negative, required bool positive, required bool overwrite,
    required bool clear, Map<String, String> skips = const {}, Map<String, int?> javaOverride = const {}}) {
  void k(String name, List<String>? base, List<String>? mod, int? want) => itCase(name, skips, () async {
        expect(read(await loadIt(kind, token, base, mod)), javaOverride.containsKey(name) ? javaOverride[name] : want);
      });

  itCase('testArchitectire', skips, () async => expect(positive || negative, isTrue));
  if (positive) k('testRoundRobinSimple', ['1'], ['2'], 2);
  if (positive && overwrite) k('testRoundRobinSimpleOverwrite', ['1', '2'], null, 2);
  if (negative && overwrite) k('testRoundRobinNegativeOverwrite', ['-1', '-2'], null, -2);
  // Java's doesOverwrite() false (MONSKILL, MONNONSKILLHD): two values on one line are both kept.
  if (positive && !overwrite) k('testRoundRobinSimpleAppend', ['1', '2'], null, 2);
  if (negative && !overwrite) k('testRoundRobinNegativeAppend', ['-1', '-2'], null, -2);
  if (positive) k('testRoundRobinIdentical', ['1'], ['1'], 1);
  if (zero) k('testRoundRobinZero', negative ? ['-4'] : ['1'], ['0'], 0);
  if (negative) k('testRoundRobinNegative', ['-1'], ['-2'], -2);
  positive ? k('testRoundRobinNoSet', null, ['2'], 2) : k('testRoundRobinNoSet', null, ['-3'], -3);
  positive ? k('testRoundRobinNoReset', ['3'], [], 3) : k('testRoundRobinNoReset', ['-2'], [], -2);
  if (clear) {
    positive
        ? k('testRoundRobinSimpleClear', ['.CLEAR'], ['3'], 3)
        : k('testRoundRobinSimpleClear', ['.CLEAR'], ['-2'], -2);
    positive
        ? k('testRoundRobinClearSet', ['.CLEAR', '3'], null, 3)
        : k('testRoundRobinClearSet', ['.CLEAR', '-2'], null, -2);
    k('testRoundRobinClearNoSet', null, ['.CLEAR'], null);
    k('testRoundRobinClearNoReset', ['.CLEAR'], [], null);
  }
}

/// AbstractFormulaIntegrationTestCase (7 cases). Java's formula tokens
/// (SelectLst, SrLst) put the formula: the last wins.
void formulaFamily(ItKind kind, String token, String? Function(dynamic o) read,
    {required bool negative, Map<String, String> skips = const {}}) {
  Future<void> check(List<String>? base, List<String>? mod, String? want) async {
    expect(read(await loadIt(kind, token, base, mod)), want);
  }

  itCase('testRoundRobinSimple', skips, () => check(['1'], ['2'], '2'));
  itCase('testRoundRobinOverwrite', skips, () => check(['1', '2'], null, '2'));
  itCase('testRoundRobinIdentical', skips, () => check(['Identical'], ['Identical'], 'Identical'));
  itCase('testRoundRobinFormula', skips, () => check(['1'], ['Formula'], 'Formula'));
  if (negative) itCase('testRoundRobinNegative', skips, () => check(['Formula'], ['-2'], '-2'));
  itCase('testRoundRobinNoSet', skips, () => check(null, ['ModForm'], 'ModForm'));
  itCase('testRoundRobinNoReset', skips, () => check(['StartForm'], [], 'StartForm'));
}

/// AbstractTypeSafeListIntegrationTestCase (15 cases). Java's list tokens
/// (TypeLst, DescLst, SabLst) add each value; .CLEAR empties the list,
/// .CLEAR.x removes x (where isClearDotLegal). [join] is the token's join
/// character; [one] makes the stored entry of a single value.
void typeSafeListFamily(ItKind kind, String token, List<String> Function(dynamic o) read,
    {required String join, required bool clearLegal, required bool clearDotLegal,
    Map<String, String> skips = const {},
    Map<String, List<String>> javaOverride = const {}}) {
  Future<void> check(String name, List<String>? base, List<String>? mod, List<String> want) async {
    expect(read(await loadIt(kind, token, base, mod)), javaOverride[name] ?? want);
  }

  void c(String name, List<String>? base, List<String>? mod, List<String> want) =>
      itCase(name, skips, () => check(name, base, mod, want));

  c('testRoundRobinAdd', ['Languedoc-Roussillon'], ['Finger Lakes'], ['Languedoc-Roussillon', 'Finger Lakes']);
  c('testRoundRobinAppend', ['Languedoc-Roussillon', 'Finger Lakes'], null, ['Languedoc-Roussillon', 'Finger Lakes']);
  if (clearLegal) c('testRoundRobinClear', ['Languedoc-Roussillon', '.CLEAR'], null, []);
  c('testRoundRobinAddSame', ['Finger Lakes'], ['Finger Lakes'], ['Finger Lakes', 'Finger Lakes']);
  c('testRoundRobinNoOriginal', null, ['TestWP2'], ['TestWP2']);
  c('testRoundRobinNoMod', ['TestWP2'], [], ['TestWP2']);
  if (clearLegal) {
    c('testRoundRobinDotClearJoinedOne', ['.CLEAR${join}TestWP2'], ['TestWP1'], ['TestWP2', 'TestWP1']);
    c('testRoundRobinDotClearJoinedTwo', ['TestWP1'], ['.CLEAR${join}TestWP2'], ['TestWP2']);
    c('testRoundRobinDotClearSecond', ['TestWP2'], ['.CLEAR'], []);
    c('testRoundRobinDotClearFirst', ['.CLEAR'], ['TestWP2'], ['TestWP2']);
    c('testRoundRobinDoubleDotClear', ['.CLEAR'], ['.CLEAR'], []);
    c('testRoundRobinUselessDotClear', null, ['.CLEAR'], []);
  }
  if (clearDotLegal) {
    c('testRoundRobinDotClearDot', ['TestWP1${join}TestWP2'], ['.CLEAR.TestWP1'], ['TestWP2']);
    c('testRoundRobinUselessDotClearDot', ['TestWP1${join}TestWP2'], ['.CLEAR.TestWP3'], ['TestWP1', 'TestWP2']);
    c('testRoundRobinDotClearDotAll', ['TestWP1${join}TestWP2'], ['.CLEAR.TestWP1$join.CLEAR.TestWP2'], []);
  }
}

/// AbstractListIntegrationTestCase (up to 18 cases, by the token's flags).
/// Java's list tokens (CskillLst, CcskillLst, TemplateLst, KitLst,
/// CompanionListLst, ServesAsToken) add each reference in order (a repeat
/// too); .CLEAR empties the list, .CLEAR.x removes x (x a name, TYPE=...,
/// the all-reference or LIST). [read] gives the port's entries. Without a
/// [prefix] an entry is one reference ("a|b" two entries); with a prefix
/// ("Familiar|", "1|", "SKILL|") the port keeps each token's text whole,
/// so an entry is the token text (Java's entries of one token, grouped).
void listFamily(ItKind kind, String token, List<String> Function(dynamic o) read,
    {String prefix = '', String allString = 'ALL', required bool typeLegal, required bool allLegal,
    required bool clearLegal, required bool clearDotLegal, required bool prereqLegal,
    bool merge = true, String join = '|', String clear = '.CLEAR', bool overwrite = false,
    Map<String, String> skips = const {}}) {
  final p = prefix, j = join;
  Future<void> check(List<String>? base, List<String>? mod, List<String> want) async {
    expect(read(await loadIt(kind, token, base, mod)), want);
  }

  // [overwrite]: Java puts one object per token (the last token wins), so
  // the result is the last token's text.
  List<String> lastOf(List<String>? base, List<String>? mod) {
    final last = (mod != null && mod.isNotEmpty) ? mod.last : base?.last;
    return last == null || last == '$p$clear' ? [] : [last];
  }

  void c(String name, List<String>? base, List<String>? mod, List<String> want) =>
      itCase(name, skips, () => check(base, mod, overwrite ? lastOf(base, mod) : want));
  // An entry as the port should hold it: [item] with the prefix when the
  // token keeps its text whole.
  String e(String item) => '$p$item';

  c('testRoundRobinAdd', ['${p}TestWP1'], ['${p}TestWP2'], [e('TestWP1'), e('TestWP2')]);
  if (merge) c('testRoundRobinMerge', ['${p}TestWP1', '${p}TestWP2'], null, [e('TestWP1'), e('TestWP2')]);
  c('testRoundRobinAddSame', ['${p}TestWP1'], ['${p}TestWP1'], [e('TestWP1'), e('TestWP1')]);
  if (typeLegal) {
    c('testRoundRobinAddType', ['${p}TestWP1'], ['${p}TYPE=TestType'], [e('TestWP1'), e('TYPE=TestType')]);
  }
  if (allLegal) c('testRoundRobinAddAll', ['${p}TestWP1'], ['$p$allString'], [e('TestWP1'), e(allString)]);
  if (prereqLegal) {
    c('testRoundRobinAddPrereq', ['${p}TestWP1'], ['${p}TestWP1|PRERACE:1,Human'],
        [e('TestWP1'), e('TestWP1|PRERACE:1,Human')]);
    c('testRoundRobinRemovePrereq', ['${p}TestWP1|PRERACE:1,Human'], ['${p}TestWP1'],
        [e('TestWP1|PRERACE:1,Human'), e('TestWP1')]);
  }
  if (typeLegal) {
    c('testRoundRobinStartType', ['${p}TYPE=TestAltType.TestThirdType.TestType'], ['${p}TestWP2'],
        [e('TYPE=TestAltType.TestThirdType.TestType'), e('TestWP2')]);
  }
  if (allLegal) c('testRoundRobinStartAll', ['$p$allString'], ['${p}TestWP2'], [e(allString), e('TestWP2')]);
  if (clearLegal) c('testRoundRobinDotClear', ['${p}TestWP2'], ['$p$clear'], []);
  if (clearDotLegal) {
    c('testRoundRobinDotClearDot', ['${p}TestWP1${j}TestWP2'], ['$p.CLEAR.TestWP1'], [e('TestWP2')]);
    if (typeLegal) {
      c('testRoundRobinDotClearDotType', ['${p}TestWP1${j}TYPE=TestType'], ['$p.CLEAR.TYPE=TestType'], [e('TestWP1')]);
    }
    if (allLegal) c('testRoundRobinDotClearDotAll', ['$p$allString'], ['$p.CLEAR.$allString'], []);
    c('testRoundRobinDotClearDotComplete', ['${p}TestWP1${j}TestWP2'], ['$p.CLEAR.TestWP1$j.CLEAR.TestWP2'], []);
  }
  c('testRoundRobinNoOriginal', null, ['${p}TestWP2'], [e('TestWP2')]);
  c('testRoundRobinNoMod', ['${p}TestWP2'], [], [e('TestWP2')]);
  if (clearLegal) {
    c('testRoundRobinNoOriginalClear', null, ['$p$clear'], []);
    c('testRoundRobinNoModClear', ['$p$clear'], [], []);
  }
}

/// A3: a Java test's own cases (AbstractIntegrationTestCase): each
/// (method, base, mod, want) loads [base] and [mod] for [token] on [kind]
/// and compares [read] of the object with Java's runtime result [want].
void ownCases(ItKind kind, String token, Object? Function(dynamic o) read,
    List<(String, List<String>?, List<String>?, Object?)> cases,
    {Map<String, String> skips = const {}}) {
  for (final (name, base, mod, want) in cases) {
    itCase(name, skips, () async => expect(read(await loadIt(kind, token, base, mod)), want));
  }
}

/// AbstractBigDecimalIntegrationTestCase. Java's BigDecimal tokens (COST,
/// WT) put the value: the last wins. [read] gives the port's number.
void bigDecimalFamily(ItKind kind, String token, double? Function(dynamic o) read,
    {required bool zero, required bool negative, required bool positive, Map<String, String> skips = const {}}) {
  void k(String name, List<String>? base, List<String>? mod, double want) => itCase(name, skips, () async {
        expect(read(await loadIt(kind, token, base, mod)), want);
      });

  itCase('testArchitectire', skips, () async => expect(positive || negative, isTrue));
  if (positive) k('testRoundRobinSimple', ['1.11'], ['2.4'], 2.4);
  if (positive) k('testRoundRobinSimpleOverwrite', ['1.11', '2.4'], null, 2.4);
  if (negative) k('testRoundRobinNegativeOverwrite', ['-1.11', '-2.4'], null, -2.4);
  if (positive) k('testRoundRobinIdentical', ['2.4'], ['2.4'], 2.4);
  if (zero) k('testRoundRobinZero', negative ? ['-4.5'] : ['1.2'], ['0'], 0);
  if (negative) k('testRoundRobinNegative', ['-1'], ['-2'], -2);
  positive ? k('testRoundRobinNoSet', null, ['2.718'], 2.718) : k('testRoundRobinNoSet', null, ['-3.09'], -3.09);
  positive ? k('testRoundRobinNoReset', ['3.7'], [], 3.7) : k('testRoundRobinNoReset', ['-2.3'], [], -2.3);
}

/// AbstractItemIntegrationTestCase (5 cases). Java's item tokens (BASEITEM)
/// put one reference: the last wins.
void itemFamily(ItKind kind, String token, String? Function(dynamic o) read, {Map<String, String> skips = const {}}) {
  void k(String name, List<String>? base, List<String>? mod, String want) => itCase(name, skips, () async {
        expect(read(await loadIt(kind, token, base, mod)), want);
      });

  k('testRoundRobinAdd', ['TestWP1'], ['TestWP2'], 'TestWP2');
  k('testRoundRobinOverwrite', ['TestWP1', 'TestWP2'], null, 'TestWP2');
  k('testRoundRobinAddSame', ['TestWP1'], ['TestWP1'], 'TestWP1');
  k('testRoundRobinNoOriginal', null, ['TestWP2'], 'TestWP2');
  k('testRoundRobinNoMod', ['TestWP2'], [], 'TestWP2');
}

/// AbstractTextPropertyIntegrationTestCase (up to 11 cases). Java's text
/// property tokens (SPROP) add one property (text|vars|PREs) per token;
/// .CLEAR removes them all. [read] gives the port's entries as token texts.
void textPropertyFamily(ItKind kind, String token, List<String> Function(dynamic o) read,
    {required bool clearLegal, Map<String, String> skips = const {}}) {
  const ni = 'Nieder\u00f6sterreich';
  const r = 'Rheinhessen|VarOne|VarTwo';
  const rp = 'Rheinhessen|VarOne|VarTwo|PRECLASS:1,Fighter=1|PRELEVEL:MIN=5';
  void k(String name, List<String>? base, List<String>? mod, List<String> want) => itCase(name, skips, () async {
        expect(read(await loadIt(kind, token, base, mod)), want);
      });

  k('testRoundRobinSimple', ['Languedoc-Roussillon'], [ni], ['Languedoc-Roussillon', ni]);
  k('testRoundRobinIdentical', [ni], [ni], [ni, ni]);
  k('testRoundRobinAdd', [r], [rp], [r, rp]);
  k('testRoundRobinRemove', [rp], ['Rheinhessen'], [rp, 'Rheinhessen']);
  k('testRoundRobinTrickRemove', ['Rheinhessen(% of % or %)|VarOne|VarTwo|VarThree'], ['Rheinhessen'],
      ['Rheinhessen(% of % or %)|VarOne|VarTwo|VarThree', 'Rheinhessen']);
  k('testRoundRobinNoSet', null, ['Rheinhessen (% of %)|VarOne|VarTwo|PRELEVEL:MIN=5'],
      ['Rheinhessen (% of %)|VarOne|VarTwo|PRELEVEL:MIN=5']);
  k('testRoundRobinNoReset', ['Rheinhessen|VarOne|VarTwo|!PRELEVEL:MIN=5'], [], ['Rheinhessen|VarOne|VarTwo|!PRELEVEL:MIN=5']);
  if (clearLegal) {
    k('testRoundRobinDotClear', ['Rheinhessen'], ['.CLEAR'], []);
    k('testRoundRobinDotClearSet', ['.CLEAR', 'Rheinhessen'], null, ['Rheinhessen']);
    k('testRoundRobinNoOriginalClear', null, ['.CLEAR'], []);
    k('testRoundRobinNoModClear', ['.CLEAR'], [], []);
  }
}
