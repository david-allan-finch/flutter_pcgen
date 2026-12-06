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
    required bool clear, Map<String, String> skips = const {}}) {
  Future<void> check(List<String>? base, List<String>? mod, int? want) async {
    expect(read(await loadIt(kind, token, base, mod)), want);
  }

  itCase('testArchitectire', skips, () async => expect(positive || negative, isTrue));
  if (positive) itCase('testRoundRobinSimple', skips, () => check(['1'], ['2'], 2));
  if (positive && overwrite) itCase('testRoundRobinSimpleOverwrite', skips, () => check(['1', '2'], null, 2));
  if (negative && overwrite) itCase('testRoundRobinNegativeOverwrite', skips, () => check(['-1', '-2'], null, -2));
  if (positive) itCase('testRoundRobinIdentical', skips, () => check(['1'], ['1'], 1));
  if (zero && negative) itCase('testRoundRobinZero', skips, () => check(['-4', '1'], ['0'], 0));
  if (negative) itCase('testRoundRobinNegative', skips, () => check(['-1'], ['-2'], -2));
  itCase('testRoundRobinNoSet', skips,
      () => positive ? check(null, ['2'], 2) : check(null, ['-3'], -3));
  itCase('testRoundRobinNoReset', skips,
      () => positive ? check(['3'], [], 3) : check(['-2'], [], -2));
  if (clear) {
    itCase('testRoundRobinSimpleClear', skips,
        () => positive ? check(['.CLEAR'], ['3'], 3) : check(['.CLEAR'], ['-2'], -2));
    itCase('testRoundRobinClearSet', skips,
        () => positive ? check(['.CLEAR', '3'], null, 3) : check(['.CLEAR', '-2'], null, -2));
    itCase('testRoundRobinClearNoSet', skips, () => check(null, ['.CLEAR'], null));
    itCase('testRoundRobinClearNoReset', skips, () => check(['.CLEAR'], [], null));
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
