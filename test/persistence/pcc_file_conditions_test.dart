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

// FP-51: .pcc file lines as Java (pcgen-java 798dca368e).
// 1. A file line's PRExxx are kept and judged when the sources load
//    (SourceFileLoader.addQualifiedSources, PreCampaignTester): a failing
//    one skips the file. Before FP-51 they were dropped and every file read.
// 2. A file listed twice is read once (LstObjectFileLoader.loadLstFiles,
//    CampaignSourceEntry.equals by URI + INCLUDE + EXCLUDE). Before FP-51
//    the entries were compared by list identity, so it was read twice.
// The .lst files are written to a temp folder; campaigns are made in memory.

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/core/settings_handler.dart';
import 'package:flutter_pcgen/src/persistence/lst/ability_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_qualifier.dart';
import 'package:flutter_pcgen/src/persistence/lst/load_drop_report.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_test/flutter_test.dart';

late Directory tmp;

Campaign camp(String name, {List<String> bookTypes = const [], List<Campaign> subs = const []}) {
  final c = Campaign()
    ..setName(name)
    ..setSourceUri(Uri.file('${tmp.path}/${name.replaceAll(' ', '_')}.pcc'));
  for (final t in bookTypes) {
    c.addToListFor(ListKey.getConstant<String>('BOOK_TYPE'), t);
  }
  for (final s in subs) {
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_PCC'),
        CampaignSourceEntry(c, s.getSourceUri().toString()));
  }
  Globals.addCampaign(c);
  return c;
}

CampaignSourceEntry line(Campaign c, String value) =>
    CampaignSourceEntry.getNewCSE(c, c.getSourceUri().toString(), value)!;

void main() {
  late Campaign apg, core, ultimate, unchained;

  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('fp51_test_');
    apg = camp("Advanced Player's Guide", bookTypes: ['Supplement']);
    core = camp('Core Rulebook', bookTypes: ['Core Rules']);
    unchained = camp('Pathfinder Unchained');
    // A book that pulls in the APG (a PCC: line), as many do.
    ultimate = camp('Ultimate Combat', subs: [apg]);
  });
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test('the PRExxx parts of a file line are kept, INCLUDE too', () {
    final cse = line(ultimate, "uc_abilities_class_wmh.lst|(INCLUDE:A|B)|PRECAMPAIGN:1,INCLUDES=Advanced Player's Guide");
    expect(cse.getPrereqStrings(), ["PRECAMPAIGN:1,INCLUDES=Advanced Player's Guide"]);
    expect(cse.getIncludeItems(), ['A', 'B']);
  });

  test('INCLUDES=: the campaign in a chosen one\'s tree', () {
    final cse = line(core, "x.lst|PRECAMPAIGN:1,INCLUDES=Advanced Player's Guide");
    expect(CampaignSourceQualifier.passes(cse, [core]), isFalse, reason: 'APG not chosen');
    expect(CampaignSourceQualifier.passes(cse, [apg]), isTrue);
    expect(CampaignSourceQualifier.passes(cse, [ultimate]), isTrue, reason: 'Ultimate Combat includes the APG');
  });

  test('a bare name: only the chosen campaign itself, not one it includes', () {
    final cse = line(core, "x.lst|PRECAMPAIGN:1,Advanced Player's Guide");
    expect(CampaignSourceQualifier.passes(cse, [apg]), isTrue);
    expect(CampaignSourceQualifier.passes(cse, [ultimate]), isFalse);
    expect(CampaignSourceQualifier.passes(cse, [core]), isFalse);
  });

  test('! inverts', () {
    final cse = line(core, 'x.lst|(INCLUDE:BONE)|!PRECAMPAIGN:1,INCLUDES=Pathfinder Unchained');
    expect(CampaignSourceQualifier.passes(cse, [core]), isTrue);
    expect(CampaignSourceQualifier.passes(cse, [unchained]), isFalse);
  });

  test('BOOKTYPE= counts chosen campaigns; INCLUDESBOOKTYPE= also their sub-campaigns', () {
    expect(CampaignSourceQualifier.passes(line(core, 'x.lst|PRECAMPAIGN:1,BOOKTYPE=core rules'), [core]), isTrue);
    expect(CampaignSourceQualifier.passes(line(core, 'x.lst|PRECAMPAIGN:1,BOOKTYPE=Supplement'), [ultimate]), isFalse);
    expect(CampaignSourceQualifier.passes(line(core, 'x.lst|PRECAMPAIGN:1,INCLUDESBOOKTYPE=Supplement'), [ultimate]), isTrue);
  });

  test('several items: N of them must pass (Java PREMULT)', () {
    final two = line(core, "x.lst|PRECAMPAIGN:2,INCLUDES=Advanced Player's Guide,INCLUDES=Core Rulebook");
    expect(CampaignSourceQualifier.passes(two, [ultimate]), isFalse);
    expect(CampaignSourceQualifier.passes(two, [ultimate, core]), isTrue);
    final one = line(core, "x.lst|PRECAMPAIGN:1,INCLUDES=Advanced Player's Guide,INCLUDES=Core Rulebook");
    expect(CampaignSourceQualifier.passes(one, [core]), isTrue);
  });

  test('an unknown campaign counts 0', () {
    expect(CampaignSourceQualifier.passes(line(core, 'x.lst|PRECAMPAIGN:1,INCLUDES=No Such Book'), [core]), isFalse);
  });

  // FP-183: Java PreRuleTester with Globals.checkRule (798: 531) in the
  // mode being loaded. Ultimate Magic's lines are
  // `um_*_wordsofpower.lst|PRERULE:1,WORDSOFPOWER`; Pathfinder's rules.lst
  // has WORDSOFPOWER DEFAULT:YES.
  test("PRERULE: the mode's rule, its default, the user's choice; a rule the mode lacks fails", () {
    final mode = GameMode('Fp183Mode')
      ..ruleDefaults['FP183YES'] = true
      ..ruleDefaults['FP183NO'] = false
      ..ruleDefaults['FP183SETOFF'] = true
      ..ruleDefaults['FP183SETON'] = false;
    bool pass(String pre) => CampaignSourceQualifier.passes(line(core, 'x.lst|$pre'), [core], mode);
    expect(pass('PRERULE:1,FP183YES'), isTrue, reason: 'DEFAULT:YES');
    expect(pass('PRERULE:1,FP183NO'), isFalse, reason: 'DEFAULT:NO');
    expect(pass('PRERULE:1,FP183ABSENT'), isFalse, reason: "not in the mode's rules.lst: Java's checkRule is false");
    SettingsHandler.setRuleCheck('FP183ABSENT2', true);
    expect(pass('PRERULE:1,FP183ABSENT2'), isFalse, reason: "the user's choice counts only for a rule the mode has");
    SettingsHandler.setRuleCheck('FP183SETOFF', false);
    SettingsHandler.setRuleCheck('FP183SETON', true);
    expect(pass('PRERULE:1,FP183SETOFF'), isFalse, reason: "the user's choice over DEFAULT:YES");
    expect(pass('PRERULE:1,FP183SETON'), isTrue, reason: "the user's choice over DEFAULT:NO");
    expect(pass('!PRERULE:1,FP183ABSENT'), isTrue);
    expect(pass('PRERULE:2,FP183YES,FP183SETON'), isTrue);
    expect(pass('PRERULE:2,FP183YES,FP183NO'), isFalse, reason: 'one of two');
    expect(pass('PRERULE:1,FP183NO,FP183YES'), isTrue);
  });

  // FP-200 (FP-183 review N1, N2): Java's parse throws on a count that is
  // no integer or a count alone, and CampaignSourceEntry drops the line,
  // inverted or not; the rule is found ignoring case.
  test('PRERULE: a bad count drops the line; the rule in any case', () {
    final mode = GameMode('Fp200Mode')..ruleDefaults['FP200YES'] = true;
    bool pass(String pre) => CampaignSourceQualifier.passes(line(core, 'x.lst|$pre'), [core], mode);
    expect(pass('PRERULE:1,FP200YES'), isTrue);
    expect(pass('PRERULE:FP200YES'), isFalse, reason: 'no count');
    expect(pass('!PRERULE:FP200YES'), isFalse, reason: 'a parse error, not a test: the line goes');
    expect(pass('PRERULE:1'), isFalse, reason: 'a count alone');
    expect(pass('!PRERULE:1'), isFalse);
    expect(pass('PRERULE:x,FP200YES'), isFalse);
    expect(pass('PRERULE:1,fp200yes'), isTrue, reason: 'the rule found ignoring case');
  });

  test('a PRExxx that needs a character passes (Java: ignored with an LST error)', () {
    expect(CampaignSourceQualifier.passes(line(core, 'x.lst|PRESTAT:1,STR=10'), [core]), isTrue);
  });

  test('entries are equal by URI + INCLUDE + EXCLUDE content', () {
    expect(line(core, 'a.lst|(INCLUDE:X|Y)'), line(core, 'a.lst|(INCLUDE:X|Y)'));
    expect(line(core, 'a.lst'), line(core, 'a.lst'));
    expect(line(core, 'a.lst|(INCLUDE:X)'), isNot(line(core, 'a.lst|(INCLUDE:Y)')));
    expect(line(core, 'a.lst|(INCLUDE:X)'), isNot(line(core, 'a.lst')));
  });

  test('a file listed twice is read once', () async {
    AbilityCategory('FEAT');
    File('${tmp.path}/twice.lst').writeAsStringSync('Power Attack\tCATEGORY:FEAT\n');
    final made = <String>[];
    final before = LoadDropReport.madeListener;
    LoadDropReport.madeListener = (kind, detail) => made.add(kind);
    final ctx = RuntimeLoadContext();
    try {
      await AbilityLoader().loadLstFiles(ctx, [line(core, 'twice.lst'), line(core, 'twice.lst')]);
    } finally {
      LoadDropReport.madeListener = before;
    }
    expect(ctx.getReferenceContext().getAllConstructed<Ability>(Ability), hasLength(1));
    expect(made, isNot(contains('Duplicate key forgotten')), reason: 'the second read made the duplicate');
  });
}
