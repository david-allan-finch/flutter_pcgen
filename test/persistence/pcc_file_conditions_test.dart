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

  test('an unknown campaign counts 0; PRERULE follows the setting (unset passes)', () {
    expect(CampaignSourceQualifier.passes(line(core, 'x.lst|PRECAMPAIGN:1,INCLUDES=No Such Book'), [core]), isFalse);
    final rule = line(core, 'x.lst|PRERULE:1,FP51RULE');
    expect(CampaignSourceQualifier.passes(rule, [core]), isTrue);
    SettingsHandler.setRuleCheck('FP51RULE', false);
    expect(CampaignSourceQualifier.passes(rule, [core]), isFalse);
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
