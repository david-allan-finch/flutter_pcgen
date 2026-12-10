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

// FP-159 phase 2b app check (per-auditor, 2026-12-07):
// - S1: a scroll needs three modifiers, as Java's customiser asks them in
//   turn: Arcane or Divine (ITYPE), then Minor (PRETYPE:1,Arcane,Divine),
//   then the spell effect (PRETYPE:3,Scroll,Arcane,Minor) with its spell.
//   The port took one modifier and bought "Scroll (Arcane)" at 0 gp.
// - S2: the Class box showed nothing: the casters are made again on each
//   build, so the picked one was not among the items.
// - S3: Java's gear list names a wand with its charges left, "(25)"
//   (Equipment.toString(true)).
// Second app check (6a434385):
// - S5: after the spell the dialog forced Intelligent Item (TYPE:Magic,
//   unlocked by the spell's ITYPE Magic). Leader's decision B: the steps up
//   to the first pick with a choice are needed, the later ones optional.
// - S6: Java names a scroll "Scroll (Alarm/Wizard/1st/Arcane/Minor)": the
//   modifiers sorted by KEY (A_1USEMI first), the ASSIGNTOALL ones last.
// Data shaped as the 3.5e RSRD (rsrd_equipmods.lst). Tiny data in a temp
// folder, nothing saved.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/analysis/eq_mod_spell_choice.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/eq_mod_equipment.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/tabs/inventory_info_tab.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP159Scroll';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _files = <String, String>{
  'FILE_CLASS': '''
CLASS:Wizard\tHD:4\tTYPE:Base.PC\tFACT:SpellType|Arcane
1\tCAST:3,1
CLASS:Cleric\tHD:8\tTYPE:Base.PC\tFACT:SpellType|Divine
1\tCAST:3,1
''',
  'FILE_SPELL': '''
Magic Missile\tCLASSES:Wizard=1
Bless\tCLASSES:Cleric=1
''',
  'FILE_EQUIP_MOD': '''
Divine\tKEY:SCROLL_DIVINE\tTYPE:Scroll\tVISIBLE:QUALIFY\tITYPE:Divine\t!PRETYPE:1,Divine,Arcane
Arcane\tKEY:SCROLL_ARCANE\tTYPE:Scroll\tVISIBLE:QUALIFY\tITYPE:Arcane\t!PRETYPE:1,Divine,Arcane
Minor\tKEY:SCROLL_MINOR\tTYPE:Scroll\tVISIBLE:QUALIFY\tITYPE:Minor\tPRETYPE:1,Arcane,Divine\t!PRETYPE:1,Minor,Medium,Major
|Spell Effect (Single Use/Completion)\tKEY:A_1USEMI\tNAMEOPT:SPELL\tTYPE:Scroll.Arcane.Minor\tCOST:(25*(max((%SPELLLEVEL),(1/2)))*%CASTERLEVEL)\tVISIBLE:QUALIFY\tITYPE:Enhancement.Magic.Consumable\tPRETYPE:3,Scroll,Arcane,Minor\tCHOOSE:EQBUILDER.SPELL|Arcane|0|3
|Spell Effect (Single Use/Completion)\tKEY:D_1USEMI\tNAMEOPT:SPELL\tTYPE:Scroll.Divine.Minor\tCOST:(25*(max((%SPELLLEVEL),(1/2)))*%CASTERLEVEL)\tVISIBLE:QUALIFY\tITYPE:Enhancement.Magic.Consumable\tPRETYPE:3,Scroll,Divine,Minor\tCHOOSE:EQBUILDER.SPELL|Divine|0|3
Intelligent Item\tKEY:INT_ITEM\tNAMEOPT:TEXT=Intelligent\tTYPE:Magic\tCOST:0\tVISIBLE:QUALIFY\tITYPE:IntItem\t!PRETYPE:1,IntItem
+1 (Enhancement to Weapon or Ammunition)\tKEY:PLUS1W\tFORMATCAT:MIDDLE\tNAMEOPT:TEXT=+1\tTYPE:Ammunition.Weapon\tPLUS:1\tVISIBLE:QUALIFY\tITYPE:Masterwork.Enhancement.Magic.Plus1\tPRETYPE:1,Ammunition,Weapon
Flaming\tKEY:FLAM\tTYPE:Weapon\tPLUS:1\tVISIBLE:QUALIFY\tPRETYPE:2,Enhancement,Weapon
Bane\tKEY:BANE_R\tTYPE:Weapon.Ranged\tPLUS:1\tVISIBLE:QUALIFY\tPRETYPE:3,Enhancement,Weapon,Ranged\tCHOOSE:STRING|Aberrations|Animals
Common\tKEY:AA_COMMON\tTYPE:Hat\tNAMEOPT:TEXT=Common\tASSIGNTOALL:YES
Own\tKEY:ZZ_OWN\tTYPE:Hat\tNAMEOPT:TEXT=Own
|Spell Effect (Charged)\tKEY:SPL_CHRG\tNAMEOPT:SPELL\tTYPE:Wand\tCOST:(15*%SPELLLEVEL*%CASTERLEVEL*%CHARGES)\tCHOOSE:EQBUILDER.SPELL\tCHARGES:1|50
''',
  'FILE_EQUIP': '''
Scroll\tTYPE:Scroll.Consumable\tCOST:0\tWT:0\tMODS:REQUIRED
Wand\tTYPE:Wand\tCOST:0\tWT:0\tMODS:REQUIRED
Hat\tTYPE:Hat\tCOST:1\tWT:0\tMODS:REQUIRED
Longbow (Composite)\tTYPE:Weapon.Martial.Ranged.Bow.Longbow.Composite\tCOST:100\tWT:3\tMODS:REQUIRED
''',
};

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp159c_');
    final c = Campaign()
      ..setName('FP159 Scroll')
      ..setKeyName('FP159 Scroll');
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

  Equipment item(String name) => ds.equipment.firstWhere((e) => e.getKeyName() == name && e is! EqModEquipment);
  EqModEquipment mod(String key) => ds.equipment.whereType<EqModEquipment>().firstWhere((e) => e.getKeyName() == key);
  CharacterFacadeImpl character([String money = '100000.00']) => PCGCharacterIO.read([
        'PCGVERSION:2.0',
        'CHARACTERNAME:FP159c',
        'GAMEMODE:$_mode',
        'ALLOWDEBT:N',
        'MONEY:$money',
      ].join('\n'), dataset: ds)
        ..restoreFromDataset(ds);
  List<String> keys(List<EqModEquipment> l) => [for (final m in l) m.getKeyName()];
  String assoc(String spell, String caster, String type, int level, int cl, [int charges = -1]) =>
      EqModSpellChoice.association(
          spell: spell, caster: caster, spellType: type, level: level, casterLevel: cl, charges: charges);
  final mm = assoc('Magic Missile', 'Wizard', 'Arcane', 1, 1);

  group('S1: a scroll asks for its modifiers in turn', () {
    test('Arcane or Divine, then Minor, then the spell effect of that kind; then Intelligent Item', () {
      final c = character(), s = item('Scroll');
      expect(keys(c.customStepMods(s, [])), ['SCROLL_ARCANE', 'SCROLL_DIVINE']);
      expect(keys(c.customStepMods(s, [(mod('SCROLL_ARCANE'), '')])), ['SCROLL_MINOR']);
      expect(keys(c.customStepMods(s, [(mod('SCROLL_ARCANE'), ''), (mod('SCROLL_MINOR'), '')])), ['A_1USEMI']);
      expect(keys(c.customStepMods(s, [(mod('SCROLL_DIVINE'), ''), (mod('SCROLL_MINOR'), '')])), ['D_1USEMI']);
      expect(keys(c.customStepMods(s, [(mod('SCROLL_ARCANE'), ''), (mod('SCROLL_MINOR'), ''), (mod('A_1USEMI'), mm)])),
          ['INT_ITEM'], reason: 'the spell makes the scroll Magic');
    });

    test('bought with all three: its modifiers, the spell, the cost; read back after a save', () {
      final c = character('100.00'), s = item('Scroll');
      final picks = [(mod('SCROLL_ARCANE'), ''), (mod('SCROLL_MINOR'), ''), (mod('A_1USEMI'), mm)];
      expect(c.customisedCostAll(s, picks), 25, reason: '25 x level 1 x caster level 1');
      final name = c.customisedNameAll(s, picks);
      expect(name, contains('Magic Missile'));
      expect(c.buyCustomisedAll(s, picks, 1), isNull);
      expect(c.getFunds(), 75);
      final back = PCGCharacterIO.read(PCGCharacterIO.write(c), dataset: ds)..restoreFromDataset(ds);
      final g = (back.toJson()['gear'] as List).single as Map;
      expect([g['name'], g['eqmods'], g['eqmodArgs']], [
        name,
        ['SCROLL_ARCANE', 'SCROLL_MINOR', 'A_1USEMI'],
        {'A_1USEMI': mm},
      ]);
    });

    test('refused until every step is taken, and a step out of turn', () {
      final c = character(), s = item('Scroll');
      for (final picks in [
        [(mod('SCROLL_ARCANE'), '')],
        [(mod('SCROLL_ARCANE'), ''), (mod('SCROLL_MINOR'), '')],
        [(mod('SCROLL_ARCANE'), ''), (mod('A_1USEMI'), mm)],
        [(mod('SCROLL_DIVINE'), ''), (mod('SCROLL_MINOR'), ''), (mod('A_1USEMI'), mm)],
      ]) {
        expect(c.buyCustomisedAll(s, picks, 1), CharacterFacadeImpl.mustCustomizeMessage,
            reason: keys([for (final (m, _) in picks) m]).join(','));
      }
      expect(c.toJson()['gear'] ?? const [], isEmpty);
    });

    test('S5: no OK before the spell (Java buys a 0 gp "Scroll (Arcane)", JB)', () {
      final c = character(), s = item('Scroll');
      expect(c.customCanFinish(s, []), isFalse);
      expect(c.customCanFinish(s, [(mod('SCROLL_ARCANE'), '')]), isFalse);
      expect(c.customCanFinish(s, [(mod('SCROLL_ARCANE'), ''), (mod('SCROLL_MINOR'), '')]), isFalse);
      expect(c.customCanFinish(s, [(mod('SCROLL_ARCANE'), ''), (mod('SCROLL_MINOR'), ''), (mod('A_1USEMI'), mm)]),
          isTrue);
    });

    test('S5: Intelligent Item is optional after the spell: bought with it and without it', () {
      final c = character(), s = item('Scroll');
      final picks = [(mod('SCROLL_ARCANE'), ''), (mod('SCROLL_MINOR'), ''), (mod('A_1USEMI'), mm)];
      final withInt = [...picks, (mod('INT_ITEM'), '')];
      expect(c.customCanFinish(s, withInt), isTrue);
      expect(c.buyCustomisedAll(s, picks, 1), isNull);
      expect(c.buyCustomisedAll(s, withInt, 1), isNull);
      final gear = (c.toJson()['gear'] as List).cast<Map>();
      expect([for (final g in gear) g['eqmods']], [
        ['SCROLL_ARCANE', 'SCROLL_MINOR', 'A_1USEMI'],
        ['SCROLL_ARCANE', 'SCROLL_MINOR', 'A_1USEMI', 'INT_ITEM'],
      ]);
    });

    test('S5: an item with no choice ahead keeps Java rule: one modifier, then OK', () {
      final c = character(), h = item('Hat');
      expect(c.customCanFinish(h, []), isFalse);
      expect(c.customCanFinish(h, [(mod('ZZ_OWN'), '')]), isTrue);
      expect(c.buyCustomisedAll(h, [(mod('ZZ_OWN'), '')], 1), isNull);
    });

    test('S5 re-review F1: +1 composite longbow: OK after +1 (Bane is one of several next steps)', () {
      final c = character(), bow = item('Longbow (Composite)');
      final next = keys(c.customStepMods(bow, [(mod('PLUS1W'), '')]));
      expect(next, containsAll(['BANE_R', 'FLAM']));
      expect(c.customCanFinish(bow, [(mod('PLUS1W'), '')]), isTrue);
      expect(c.buyCustomisedAll(bow, [(mod('PLUS1W'), '')], 1), isNull);
      expect(((c.toJson()['gear'] as List).single as Map)['eqmods'], ['PLUS1W']);
    });

    test('S6: named as Java: the spell part first (KEY order), "Scroll (Magic Missile/Wizard/1st/Arcane/Minor)"', () {
      final c = character(), s = item('Scroll');
      final picks = [(mod('SCROLL_ARCANE'), ''), (mod('SCROLL_MINOR'), ''), (mod('A_1USEMI'), mm)];
      expect(c.customisedNameAll(s, picks), 'Scroll (Magic Missile/Wizard/1st/Arcane/Minor)');
      expect(c.customisedNameAll(s, [...picks, (mod('INT_ITEM'), '')]),
          'Scroll (Magic Missile/Wizard/1st/Intelligent/Arcane/Minor)', reason: 'INT_ITEM between A_1USEMI and SCROLL_');
    });

    test('S6: the ASSIGNTOALL modifiers come after the others, whatever their KEY', () {
      expect(
          CharacterFacadeImpl.customisedNameFor('Hat', [(mod('AA_COMMON'), const []), (mod('ZZ_OWN'), const [])]),
          'Hat (Own/Common)');
      expect(CharacterFacadeImpl.customisedNameFor('Hat', [(mod('AA_COMMON'), const [])]), 'Hat (Common)');
    });

    test('a one-step item (a wand) is bought as before', () {
      final c = character();
      expect(c.customStepMods(item('Wand'), [(mod('SPL_CHRG'), assoc('Magic Missile', 'Wizard', 'Arcane', 1, 1, 25))]),
          isEmpty);
      expect(c.buyCustomised(item('Wand'), mod('SPL_CHRG'), assoc('Magic Missile', 'Wizard', 'Arcane', 1, 1, 25), 1),
          isNull);
    });
  });

  test('S2: a caster equals its copy made again', () {
    final sc = character().spellChoiceFor(item('Wand'), mod('SPL_CHRG'))!;
    final picked = sc.casters().firstWhere((x) => x.key == 'Wizard');
    expect(sc.casters(), contains(picked));
    expect(picked == const SpellCaster('Wizard', 'Other name', false, 'Arcane'), isTrue);
    expect(picked == const SpellCaster('Wizard', 'Wizard', true, 'Divine'), isFalse, reason: 'a domain of that name');
  });

  test("S3: the gear list names a wand with its charges left, as Java's toString(true)", () {
    final c = character();
    c.buyCustomised(item('Wand'), mod('SPL_CHRG'), assoc('Magic Missile', 'Wizard', 'Arcane', 1, 1, 25), 1);
    c.buyCustomised(item('Wand'), mod('SPL_CHRG'), assoc('Magic Missile', 'Wizard', 'Arcane', 1, 3, 50), 1);
    final gear = (c.toJson()['gear'] as List).cast<Map>();
    expect([for (final g in gear) c.gearListName(g)],
        ['Wand (Magic Missile/Wizard/1st)(25)', 'Wand (Magic Missile/Wizard/3rd)'],
        reason: 'no "(n)" when all the charges are left (rem < max)');
  });

  testWidgets('Add to Gear on a scroll: Arcane, Next, Minor, Next, the spell (Class shown), OK', (tester) async {
    final c = character();
    addTearDown(() {
      loadedDataSet.value = null;
      currentCharacter.value = null;
    });
    loadedDataSet.value = ds;
    currentCharacter.value = c;
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: InventoryInfoTab())));
    await tester.enterText(find.byType(TextField), 'Scroll');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Scroll').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to Gear'));
    await tester.pumpAndSettle();
    expect(find.text('OK'), findsNothing, reason: 'more to choose: Next');
    await tester.tap(find.byKey(const ValueKey('customNext')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('customPickedSCROLL_ARCANE')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('customNext')));
    await tester.pumpAndSettle();
    // The spell step: the Class box shows its caster (S2).
    expect(find.descendant(of: find.byKey(const ValueKey('spellCaster')), matching: find.text('Wizard')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('spellLevel')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1').last);
    await tester.pumpAndSettle();
    // S5: OK after the spell, with Next for the optional Intelligent Item.
    expect(find.byKey(const ValueKey('customNext')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('customOk')));
    await tester.pumpAndSettle();
    final g = (c.toJson()['gear'] as List).single as Map;
    expect([g['eqmods'], g['eqmodArgs']], [
      ['SCROLL_ARCANE', 'SCROLL_MINOR', 'A_1USEMI'],
      {'A_1USEMI': mm},
    ]);
  });
}
