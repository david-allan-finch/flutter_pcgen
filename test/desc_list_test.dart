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

// FP-143: DESC as Java's list of Descriptions (DescLst), shown per character
// as PlayerCharacter.getDescription: each entry whose PREs pass, its
// variables filled, joined with a space. Before, one string: a .MOD's DESC
// replaced the text, .CLEAR was kept as text, the PREs were dropped and the
// variables printed as "text|var".
// Also PRE:.CLEAR (Java PreLst), which empties the object's PREs.
// Loaded from LST text through the real loader; nothing is saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/description.dart' as pd;
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp143_');
    File lst(String name, List<String> lines) =>
        File(p.join(tmp.path, name))..writeAsStringSync(lines.join('\n'));
    final files = <String, File>{
      'FILE_ABILITY_CATEGORY': lst('cats.lst', ['ABILITYCATEGORY:FEAT\tCATEGORY:FEAT\tPLURAL:Feats']),
      'FILE_CLASS': lst('classes.lst', [
        'CLASS:Fighter\tHD:10\tTYPE:Base.PC\tMAXLEVEL:20\tDESC:Fights.\tDESC:Hard.',
        'CLASS:Wizard\tHD:4\tTYPE:Base.PC\tMAXLEVEL:20',
      ]),
      'FILE_RACE': lst('races.lst', ['Human\tSIZE:M']),
      'FILE_ABILITY': lst('abilities.lst', [
        'Two\tCATEGORY:FEAT\tDESC:First.',
        'Gated\tCATEGORY:FEAT\tDESC:Always.\tDESC:Fighters only.|PRECLASS:1,Fighter=1',
        'Named\tCATEGORY:FEAT\tDESC:%1 adds %2 to %3.|%NAME|"three"|2',
        'Cleared\tCATEGORY:FEAT\tDESC:Old one.\tDESC:Old two.',
        'Picked\tCATEGORY:FEAT\tDESC:Old one.\tDESC:Keep me.\tDESC:Old two.',
        'Chosen\tCATEGORY:FEAT\tMULT:YES\tCHOOSE:STRING|A|B\tDESC:On %1.|%CHOICE\tDESC:All: %1.|%LIST',
        'CATEGORY=FEAT|Two.MOD\tDESC:Second.',
        'CATEGORY=FEAT|Cleared.MOD\tDESC:.CLEAR\tDESC:New.',
        'CATEGORY=FEAT|Picked.MOD\tDESC:.CLEAR.Old',
        'Swapped\tCATEGORY:FEAT\tPRECLASS:1,Fighter=1\tPREVARGT:x,1',
        'CATEGORY=FEAT|Swapped.MOD\tPRE:.CLEAR\tPRECLASS:1,Wizard=1',
        'Bad\tCATEGORY:FEAT\tDESC:Kept.\tDESC:PREVARGT:x,1\tDESC:Open (bracket.',
      ]),
    };
    final c = Campaign()..setName('FP143 Test');
    for (final e in files.entries) {
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, e.value.uri.toString()));
    }
    final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP143Mode');
    await loader.run();
    ds = loader.getDataSetFacade() as DataSet;
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  CharacterFacadeImpl pc(String cls, {List<String> feats = const []}) => CharacterFacadeImpl({
        'name': 'P',
        'gameMode': 'FP143Mode',
        'raceKey': 'Human',
        'classLevels': [{'classKey': cls}],
        'selectedAbilities': {'FEAT': [...feats]},
      })
        ..restoreFromDataset(ds)
        ..rebuildBonuses(ds);

  List<String> pcc(CDOMObject o) => [
        for (final d in o.getSafeListFor(ListKey.getConstant<pd.Description>('DESCRIPTION'))) d.getPCCText()
      ];
  CDOMObject feat(String key) => ds.findAbility('FEAT', key)!;

  test('a .MOD DESC is one more entry; both are shown, joined with a space', () {
    expect(pcc(feat('Two')), ['First.', 'Second.']);
    expect(pc('Wizard').descriptionOf(feat('Two')), 'First. Second.');
  });

  test("an entry's PRE is judged for the character", () {
    expect(pcc(feat('Gated')), ['Always.', 'Fighters only.|PRECLASS:1,Fighter=1']);
    expect(pc('Fighter').descriptionOf(feat('Gated')), 'Always. Fighters only.');
    expect(pc('Wizard').descriptionOf(feat('Gated')), 'Always.');
  });

  test('%NAME, a "literal" and a number fill the %n places', () {
    expect(pc('Wizard').descriptionOf(feat('Named')), 'Named adds three to 2.');
  });

  test('.CLEAR empties the list; .CLEAR.x removes the entries x finds', () {
    expect(pcc(feat('Cleared')), ['New.']);
    expect(pcc(feat('Picked')), ['Keep me.']);
  });

  test('%CHOICE is the first choice, %LIST them all', () {
    expect(pc('Wizard').descriptionOf(feat('Chosen'), assocs: ['B', 'A']), 'On B. All: A and B.');
  });

  test('a PRE alone and unbalanced brackets are refused; the rest is kept', () {
    expect(pcc(feat('Bad')), ['Kept.']);
  });

  test('PRE:.CLEAR on a .MOD empties the old PREs; the new one is kept', () {
    final pres = feat('Swapped').getSafeListFor(ListKey.getConstant<ParsedPrereq>('PARSED_PREREQ'));
    expect([for (final x in pres) '${x.type}:${x.raw}'], ['PRECLASS:1,Wizard=1']);
  });

  test("a class's DESC uses the same list", () {
    final f = ds.classes.firstWhere((c) => c.getKeyName() == 'Fighter');
    expect(pcc(f), ['Fights.', 'Hard.']);
  });

  test('without a character, plainText shows every entry, PREs not judged', () {
    final list = feat('Gated').getSafeListFor(ListKey.getConstant<pd.Description>('DESCRIPTION'));
    expect(pd.Description.plainText(list, 'Gated'), 'Always. Fighters only.');
  });
}
