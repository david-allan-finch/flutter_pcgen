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

// FP-164: a new character was saved with "GENDER:" and no value, and Java
// 798 warned "Gender could not be found: GENDER:" when opening it. As Java:
// - GenderFacet.getGender: a template's GENDERLOCK, else the gender set,
//   else Gender.getDefaultValue() (Male);
// - PCGVer2Creator.appendGenderLine writes getGenderObject().name();
// - PCGVer2Parser.parseGenderLine reads M, F or a gender's name, else Male;
// - template GenderlockToken: Gender.valueOf (exact), the last wins.
// In memory and a temp folder only.
import 'dart:io';

import 'package:flutter/material.dart';

import 'package:flutter_pcgen/src/cdom/enumeration/gender.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/tabs/summary_info_tab.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  late Directory tmp;
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp164_'));
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* still held */}
  });

  String genderLine(CharacterFacadeImpl c) =>
      PCGCharacterIO.write(c).split(RegExp(r'\r?\n')).singleWhere((l) => l.startsWith('GENDER:'));

  test('a new character is Male and is saved as GENDER:Male, never an empty GENDER', () {
    final c = CharacterFacadeImpl({'name': 'New'});
    expect(c.getGender(), 'Male');
    expect(genderLine(c), 'GENDER:Male');
  });

  test("setGender takes one of Java's genders by name; other text changes nothing", () {
    final c = CharacterFacadeImpl({'name': 'N'})..setGender('Female');
    expect(genderLine(c), 'GENDER:Female');
    for (final other in ['', 'female', 'F', 'Woman']) {
      c.setGender(other);
      expect(c.getGender(), 'Female', reason: other);
    }
    expect([for (final g in Gender.values) g.javaName], ['Male', 'Female', 'Neuter', 'Host', 'Unknown']);
  });

  test("the reader as Java's parseGenderLine: M, F or a name; else Male", () {
    String read(String v) => PCGCharacterIO.read('NAME:R\nGENDER:$v\n').getGender();
    expect([for (final v in ['M', 'F', 'Male', 'Female', 'Neuter', 'Host', 'Unknown']) read(v)],
        ['Male', 'Female', 'Male', 'Female', 'Neuter', 'Host', 'Unknown']);
    for (final bad in ['', 'female', 'm', 'Woman']) {
      expect(read(bad), 'Male', reason: 'Java: Gender.getDefaultValue() and a warning, for "$bad"');
    }
    expect(PCGCharacterIO.read('NAME:R\n').getGender(), 'Male', reason: 'no GENDER line');
  });

  test("the short forms: parseGenderLine reads M as Male and F as Female, with no warning", () {
    // Male is also the default for text Java cannot read, so M must be found
    // as a short form, not fall through to the default (Java warns then).
    expect(Gender.tryFromPcg('M'), Gender.male);
    expect(Gender.tryFromPcg('F'), Gender.female);
    expect(Gender.fromPcg('F'), Gender.female);
    for (final notShort in ['m', 'f', 'N', 'H', 'U', 'Ma', '']) {
      expect(Gender.tryFromPcg(notShort), isNull, reason: 'Java maps only "M" and "F": "$notShort" warns');
    }
    expect(Gender.tryFromPcg('Neuter'), Gender.neuter);
  });

  test("a template's GENDERLOCK is the gender (the last valid one); an invalid lock fails", () async {
    final f = File(p.join(tmp.path, 'templates.lst'))
      ..writeAsStringSync([
        'Lady\tGENDERLOCK:Female',
        'Bad\tGENDERLOCK:female',
        'Twice\tGENDERLOCK:Neuter\tGENDERLOCK:Host',
        'Kept\tGENDERLOCK:Female\tGENDERLOCK:female',
      ].join('\n'));
    final camp = Campaign()..setName('FP164');
    camp.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_TEMPLATE'), CampaignSourceEntry(camp, f.uri.toString()));
    final loader = SourceFileLoader(_QuietDelegate(), [camp], 'FP164Mode');
    await loader.run();
    final ds = loader.getDataSetFacade() as DataSet;
    CharacterFacadeImpl pc(List<String> templates) =>
        CharacterFacadeImpl({'name': 'T', 'appliedTemplates': templates})..restoreFromDataset(ds);

    final lady = pc(['Lady'])..setGender('Male');
    expect(lady.getGender(), 'Female', reason: 'the lock wins over the gender set');
    expect(genderLine(lady), 'GENDER:Female');
    expect(pc(['Bad']).getGender(), 'Male', reason: 'GENDERLOCK:female fails (Gender.valueOf)');
    expect(pc(['Twice']).getGender(), 'Host', reason: 'the last GENDERLOCK token');
    expect(pc(['Kept']).getGender(), 'Female', reason: 'a failed token leaves the earlier lock');
    expect(pc(['Lady', 'Twice']).getGender(), 'Host', reason: 'the last template with a lock (GenderFacet)');
    expect(pc(['Twice', 'Lady']).getGender(), 'Female');
  });

  testWidgets("the Summary tab offers Java's genders in a list; a new character shows Male", (tester) async {
    final c = CharacterFacadeImpl({'name': 'W'});
    tester.view.physicalSize = const Size(1600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(() => currentCharacter.value = null);
    currentCharacter.value = c;
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SummaryInfoTabWidget())));
    await tester.pump();
    final box = find.byKey(const ValueKey('summary_gender'));
    expect(find.descendant(of: box, matching: find.text('Male')), findsOneWidget);
    await tester.tap(box);
    await tester.pumpAndSettle();
    for (final g in ['Female', 'Neuter', 'Host', 'Unknown']) {
      expect(find.text(g).hitTestable(), findsOneWidget, reason: g);
    }
    await tester.tap(find.text('Neuter').hitTestable());
    await tester.pumpAndSettle();
    expect(c.getGender(), 'Neuter');
    expect(find.descendant(of: box, matching: find.text('Neuter')), findsOneWidget);
  });
}
