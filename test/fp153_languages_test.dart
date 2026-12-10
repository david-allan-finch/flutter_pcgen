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

// FP-153 point 4: languages from the facade, as Java (pcgen-java
// 798dca368e): CharacterFacadeImpl.refreshLanguageList (the bonus count
// less the *LANGBONUS ability's languages, 0 after level 1 unless
// INTBONUSLANG; the Speak Language skill's rank less its languages),
// getLanguageChoosers, getLaguageOwner / removeLanguage / isRemovable,
// PlayerCharacter.getBonusLanguageCount (BONUS:LANG|BONUS, the INT line's,
// plus LANGUAGES|NUMBER) and DataSet.getSpeakLanguageSkill (CHOOSE:LANG).
// Before, the Summary tab counted INT bonus slots itself and offered every
// language with no limit.
// Tiny data in a temp folder and a game mode made here; nothing is saved.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/tabs/summary_info_tab.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP153L';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _files = <String, String>{
  'FILE_STAT': 'Intelligence\tSORTKEY:1\tABB:INT\tKEY:INT\tSTATMOD:floor(SCORE/2)-5\tBONUS:LANG|BONUS|INT\n',
  'FILE_LANGUAGE': 'Common\tTYPE:Spoken\nElven\tTYPE:Spoken\nOrc\tTYPE:Spoken\nGnome\tTYPE:Spoken\nDwarven\tTYPE:Spoken\nDruidic\tTYPE:Secret\nRunes\tTYPE:Written.Spoken\n',
  'FILE_RACE': 'Elf\tSIZE:M\tMOVE:Walk,30\tLANGAUTO:Common,Elven\tLANGBONUS:Orc,Gnome,Dwarven\n'
      'Human\tSIZE:M\tMOVE:Walk,30\tLANGAUTO:Common\tLANGBONUS:TYPE=Spoken\n'
      'Shifter\tSIZE:M\tMOVE:Walk,30\tLANGAUTO:Common\tLANGBONUS:ALL\n',
  'FILE_SIZE': 'Medium\tABB:M\tDISPLAYNAME:Medium\tISDEFAULTSIZE:Y\n',
  'FILE_CLASS': 'CLASS:Fighter\tHD:10\tTYPE:Base.PC\n',
  'FILE_SKILL': 'Speak Language\tKEYSTAT:INT\tCHOOSE:LANG|ALL\n',
};

late GameMode gm;

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    SystemCollections.addToGameModeList(gm = GameMode(_mode));
    gm.ruleDefaults['INTBONUSLANG'] = false; // 35e's rules.lst: DEFAULT:No
    tmp = Directory.systemTemp.createTempSync('fp153l_');
    final c = Campaign()
      ..setName('FP153L Test')
      ..setKeyName('FP153L Test');
    c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), _mode);
    var n = 0;
    for (final e in _files.entries) {
      final f = File(p.join(tmp.path, 'f${n++}.lst'))..writeAsStringSync(e.value);
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, f.uri.toString()));
    }
    final l = SourceFileLoader(_QuietDelegate(), [c], _mode);
    await l.run();
    ds = l.getDataSetFacade() as DataSet;
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  CharacterFacadeImpl load({int intScore = 14, List<String> extra = const []}) {
    final c = PCGCharacterIO.read(
        ['PCGVERSION:2.0', 'GAMEMODE:$_mode', 'CHARACTERNAME:FP153L', 'STAT:INT|SCORE:$intScore', ...extra].join('\n'),
        dataset: ds)
      ..restoreFromDataset(ds);
    c.setRace(ds.findRace('Elf')!);
    return c;
  }

  List<String> known(CharacterFacadeImpl c) => [for (final l in (c.toJson()['languageKeys'] as List?) ?? const []) '$l'];

  test("the bonus count is the INT line's BONUS:LANG|BONUS; taken from the race's LANGBONUS only", () {
    final c = load();
    expect(known(c), ['Common', 'Elven']);
    expect(c.bonusLanguageCount(), 2);
    expect(c.bonusLanguagesRemaining(), 2);
    expect(c.bonusLanguageChoices(), ['Dwarven', 'Gnome', 'Orc'], reason: 'sorted, as Java (LanguageChooserFacadeImpl)');
    expect(c.addBonusLanguage('Orc'), isNull);
    expect(c.addBonusLanguage('Common'), 'Common is not a bonus language choice');
    expect(c.addBonusLanguage('Gnome'), isNull);
    expect(c.bonusLanguagesRemaining(), 0);
    expect(c.addBonusLanguage('Dwarven'), 'No bonus languages remain');
    expect(c.bonusLanguagesTaken(), ['Orc', 'Gnome']);
    expect(load(intScore: 8).bonusLanguageCount(), 0, reason: 'a negative modifier: at least 0');
  });

  test("app check A1: LANGBONUS:TYPE=Spoken offers the spoken languages, not the text 'TYPE=Spoken'", () {
    final h = load()..setRace(ds.findRace('Human')!);
    expect(known(h), ['Common']);
    expect(h.bonusLanguageChoices(), ['Dwarven', 'Elven', 'Gnome', 'Orc', 'Runes'],
        reason: 'every language with TYPE Spoken (Runes is Written.Spoken), less Common, which is known; no Druidic');
    expect(h.addBonusLanguage('TYPE=Spoken'), 'TYPE=Spoken is not a bonus language choice');
    expect(h.addBonusLanguage('Runes'), isNull);
    expect(known(h), ['Common', 'Runes']);
    final s = load()..setRace(ds.findRace('Shifter')!);
    expect(s.bonusLanguageChoices(), ['Druidic', 'Dwarven', 'Elven', 'Gnome', 'Orc', 'Runes'], reason: 'ALL');
    expect(h.languagesOf(['TYPE.Written.Spoken', 'elven', 'Nonesuch']), ['Elven', 'Runes'],
        reason: 'TYPE. with every type; a name in any case; an unknown name is no choice');
  });

  test('automatic languages cannot be removed; a bonus language can, and its slot comes back', () {
    final c = load();
    c.addBonusLanguage('Orc');
    expect(c.isLanguageRemovable('Common'), isFalse);
    expect(c.removeLanguageKey('Common'), isFalse);
    expect(c.removeLanguageKey('Orc'), isTrue);
    expect(known(c), ['Common', 'Elven']);
    expect(c.bonusLanguagesRemaining(), 2);
    expect(PCGCharacterIO.write(c), isNot(contains('KEY:*LANGBONUS|APPLIEDTO:Orc')), reason: 'the choice goes from the ability too');
  });

  test('after level 1 no bonus languages remain unless the INTBONUSLANG rule is on', () {
    final c = load();
    c.addCharacterLevels([ds.findClass('Fighter')!]);
    expect(c.bonusLanguagesRemaining(), 2);
    c.addCharacterLevels([ds.findClass('Fighter')!]);
    expect(c.bonusLanguagesRemaining(), 0);
    gm.ruleDefaults['INTBONUSLANG'] = true;
    try {
      expect(c.bonusLanguagesRemaining(), 2);
    } finally {
      gm.ruleDefaults['INTBONUSLANG'] = false;
    }
  });

  test('the Speak Language skill (CHOOSE:LANG): one language a rank, beyond the automatic and bonus ones', () {
    final c = load();
    final sk = c.speakLanguageSkill();
    expect(sk?.getKeyName(), 'Speak Language');
    expect(c.skillLanguagesRemaining(), 0);
    expect(c.addSkillLanguage('Dwarven'), 'No Speak Language ranks remain');
    c.setSkillRanks('Speak Language', 1);
    c.addBonusLanguage('Orc');
    expect(c.skillLanguagesRemaining(), 1);
    expect(c.addSkillLanguage('Elven'), 'Elven is already known');
    expect(c.addSkillLanguage('Dwarven'), isNull);
    expect(c.skillLanguagesRemaining(), 0);
    expect(c.skillLanguagesTaken(), ['Dwarven']);
  });

  test("a bonus language is saved as Java's *LANGBONUS line and read back as one", () {
    final c = load();
    c.addBonusLanguage('Orc');
    final out = PCGCharacterIO.write(c);
    expect(out, contains('ABILITY:*LANGBONUS|TYPE:VIRTUAL|CATEGORY:*LANGBONUS|KEY:*LANGBONUS|APPLIEDTO:Orc|TYPE:'));
    final back = PCGCharacterIO.read(out, dataset: ds)..restoreFromDataset(ds);
    expect(back.bonusLanguagesTaken(), ['Orc']);
    expect(back.bonusLanguagesRemaining(), 1);
  });

  testWidgets("the Summary tab shows Java's two choosers with the facade's counts", (tester) async {
    final c = load();
    c.addBonusLanguage('Orc');
    tester.view.physicalSize = const Size(1600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    loadedDataSet.value = ds;
    currentCharacter.value = c;
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SummaryInfoTabWidget())));
    await tester.pump();
    expect(find.text('Bonus languages remaining: 1'), findsOneWidget);
    expect(find.text('Speak Language remaining: 0'), findsOneWidget);
    final common = tester.widget<InputChip>(find.widgetWithText(InputChip, 'Common'));
    expect(common.onDeleted, isNull, reason: 'automatic: not removable');
    final orc = tester.widget<InputChip>(find.widgetWithText(InputChip, 'Orc'));
    expect(orc.onDeleted, isNotNull);
    final skillAdd = tester.widget<TextButton>(find.widgetWithText(TextButton, 'Add with Speak Language'));
    expect(skillAdd.onPressed, isNull);
    await tester.tap(find.widgetWithText(TextButton, 'Add Bonus Language'));
    await tester.pumpAndSettle();
    expect(find.text('Common'), findsOneWidget, reason: 'the dialog offers only the bonus choices');
    await tester.tap(find.widgetWithText(ListTile, 'Gnome'));
    await tester.pumpAndSettle();
    expect(c.bonusLanguagesTaken(), ['Orc', 'Gnome']);
    expect(find.text('Bonus languages remaining: 0'), findsOneWidget);
    currentCharacter.value = null;
    loadedDataSet.value = null;
  });
}
