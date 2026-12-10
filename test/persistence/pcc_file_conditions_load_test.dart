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

// FP-51 (ac-check gap): the conditions on .pcc file lines, end to end. Two
// real .pcc files are read by CampaignLoader and the chosen one is loaded
// by the real SourceFileLoader. A file line whose PRECAMPAIGN fails must
// not be loaded (Java SourceFileLoader.addQualifiedSources); a passing
// one, and a line with no condition, must be. This test fails if the
// loader stops asking CampaignSourceQualifier: every line would load.
// Files are written to a temp folder.

import 'dart:io';

import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';

import '../compat/compat_support.dart' show NullDelegate;

void main() {
  late Directory tmp;
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp51_load_test_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test('a file line whose PRECAMPAIGN fails is not loaded; passing lines are', () async {
    void write(String name, String text) => File('${tmp.path}/$name').writeAsStringSync(text);
    write('kept.lst', 'Kept Tongue\n');
    write('needs_other.lst', 'Other Tongue\n');
    write('without_other.lst', 'Lone Tongue\n');
    write('needs_book.lst', 'Book Tongue\n');
    // "Fp51 Other" is installed but not chosen.
    write('fp51_other.pcc', 'CAMPAIGN:Fp51 Other\nGAMEMODE:Fp51Mode\n');
    write('fp51_book.pcc', 'CAMPAIGN:Fp51 Book\nGAMEMODE:Fp51Mode\n'
        'LANGUAGE:kept.lst\n'
        'LANGUAGE:needs_other.lst|PRECAMPAIGN:1,INCLUDES=Fp51 Other\n'
        'LANGUAGE:without_other.lst|!PRECAMPAIGN:1,INCLUDES=Fp51 Other\n'
        'LANGUAGE:needs_book.lst|PRECAMPAIGN:1,Fp51 Book\n');
    await CampaignLoader().loadCampaignLstFile(File('${tmp.path}/fp51_other.pcc').uri);
    await CampaignLoader().loadCampaignLstFile(File('${tmp.path}/fp51_book.pcc').uri);
    final book = Globals.getCampaignByUri(File('${tmp.path}/fp51_book.pcc').uri)!;
    expect(Globals.getCampaignByUri(File('${tmp.path}/fp51_other.pcc').uri), isNotNull);

    final loader = SourceFileLoader(NullDelegate(), [book], 'Fp51Mode');
    await loader.run();
    final names = (loader.getDataSetFacade() as DataSet).languages.map((l) => l.getKeyName()).toSet();

    expect(names, containsAll(['Kept Tongue', 'Lone Tongue', 'Book Tongue']));
    expect(names, isNot(contains('Other Tongue')), reason: 'its PRECAMPAIGN fails: Fp51 Other is not chosen');
  });

  // FP-183: a PRERULE file line is judged in the mode being loaded (Java
  // Globals.checkRule): loaded when the mode's rule is on, skipped when it
  // is off or the mode has no such rule (as Ultimate Magic's
  // WORDSOFPOWER lines in a mode without that rule).
  test("a file line's PRERULE is judged with the loaded mode's rules", () async {
    void write(String name, String text) => File('${tmp.path}/$name').writeAsStringSync(text);
    write('rule_on.lst', 'On Tongue\n');
    write('rule_off.lst', 'Off Tongue\n');
    write('rule_absent.lst', 'Absent Tongue\n');
    write('fp183_book.pcc', 'CAMPAIGN:Fp183 Book\nGAMEMODE:Fp183Mode\n'
        'LANGUAGE:rule_on.lst|PRERULE:1,FP183ON\n'
        'LANGUAGE:rule_off.lst|PRERULE:1,FP183OFF\n'
        'LANGUAGE:rule_absent.lst|PRERULE:1,WORDSOFPOWER\n');
    SystemCollections.addToGameModeList(GameMode('Fp183Mode')
      ..ruleDefaults['FP183ON'] = true
      ..ruleDefaults['FP183OFF'] = false);
    await CampaignLoader().loadCampaignLstFile(File('${tmp.path}/fp183_book.pcc').uri);
    final book = Globals.getCampaignByUri(File('${tmp.path}/fp183_book.pcc').uri)!;
    final loader = SourceFileLoader(NullDelegate(), [book], 'Fp183Mode');
    await loader.run();
    final names = (loader.getDataSetFacade() as DataSet).languages.map((l) => l.getKeyName()).toSet();
    expect(names, contains('On Tongue'));
    expect(names, isNot(contains('Off Tongue')), reason: 'the rule is off by default');
    expect(names, isNot(contains('Absent Tongue')), reason: 'Fp183Mode has no WORDSOFPOWER rule');
  });
}
