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

// FP-168: PRE kinds that fell through to another kind's test (Dart's empty
// case labels share the next body). PREGENDER, PRESPELLBOOK, PRECAMPAIGN,
// PREAGEGTEQ, PREAGERANGE and PREDEITYALIGN ran PREEQUIPPRIMARY's test
// (since FP-87); PREHANDSEQ/GTEQ/LT ran PRESPELL's. Now, as Java 798's
// testers (plugin/pretokens/test):
// - PreGenderTester: the gender (Male by default) starts with the key.
// - PreHandsTester: HandsFacet's hands (race HANDS, 2 by default, a
//   template's in its place) against the number; PREHANDS alone is GTEQ.
// - PreDeityAlignTester: the deity's alignment is one of the list; no deity
//   fails; a game mode with no alignment passes.
// - PreSpellBookTester: the count of classes whose SPELLBOOK matches equals 1.
// - PRECAMPAIGN, PREAGEGTEQ, PREAGERANGE: explicit passes (FP-168 report).
// In memory and a temp folder only: nothing is saved.

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/deity.dart';
import 'package:flutter_pcgen/src/core/pc_alignment.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/pc_template.dart';
import 'package:flutter_pcgen/src/core/race.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/p_c_class_loader.dart';
import 'package:flutter_pcgen/src/rules/bonus_accumulator.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_test/flutter_test.dart';

class _Ctx implements PrereqContext {
  _Ctx({this.gender, this.hands, this.deityAlignment, this.books});
  @override
  final String? gender;
  @override
  final int? hands;
  @override
  final String? deityAlignment;
  final Map<bool, int>? books;
  @override
  int? spellBookClassCount(bool usesBook) => books?[usesBook];
  // No weapons and no spells: the tests these kinds fell into fail here.
  @override
  List<EquippedWeapon>? weaponsAt(String location) => const [];
  @override
  Set<String> get knownSpellNamesLower => const {};
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

bool pass(String token, PrereqContext ctx) => ParsedPrereq.parse(token)!.evaluate(ctx);

late Directory tmp;
var fileNo = 0;

CampaignSourceEntry entry(String text) {
  final f = File('${tmp.path}/f${fileNo++}.lst')..writeAsStringSync(text);
  return CampaignSourceEntry(Campaign(), Uri.file(f.path).toString());
}

T withTokens<T extends CDOMObject>(T obj, List<String> toks) {
  for (final t in toks) {
    GenericLoader<CDOMObject>(() => obj).processToken(RuntimeLoadContext(), obj, entry(''), t);
  }
  return obj;
}

Future<CharacterFacadeImpl> character(
    {String gender = '', String raceHands = '', String templateHands = '', String deity = '', String cls = 'Cleric'}) async {
  final ds = DataSet()..gameModeStr = 'FP168Pre';
  final ctx = RuntimeLoadContext();
  final loader = PCClassLoader();
  await loader.loadLstFiles(ctx, [entry('CLASS:Cleric\tHD:8\nCLASS:Wizard\tHD:4\tSPELLBOOK:YES\n')]);
  loader.loadSubLines(ctx);
  for (final c in ctx.getReferenceContext().getAllConstructed<PCClass>(PCClass)) {
    ds.addClass(c);
  }
  ds.addRace(withTokens(Race()..setName('Kin'), [
    if (raceHands.isNotEmpty) 'HANDS:$raceHands',
    if (templateHands.isNotEmpty) 'TEMPLATE:Kin Blood',
    for (final v in ['Fem', 'Male', 'Hands3', 'DeityLaw', 'Book', 'Camp', 'NotCamp']) 'DEFINE:$v|0',
    'BONUS:VAR|Fem|1|PREGENDER:F',
    'BONUS:VAR|Male|1|!PREGENDER:F',
    'BONUS:VAR|Hands3|1|PREHANDSGTEQ:3',
    'BONUS:VAR|DeityLaw|1|PREDEITYALIGN:LG,LN,LE',
    'BONUS:VAR|Book|1|PRESPELLBOOK:YES',
    'BONUS:VAR|Camp|1|PRECAMPAIGN:1,Some Book',
    'BONUS:VAR|NotCamp|1|!PRECAMPAIGN:1,Some Book',
  ]));
  ds.addTemplate(withTokens(PCTemplate()..setName('Kin Blood'), ['HANDS:$templateHands']));
  ds.addAlignment(withTokens(PCAlignment()..setName('LG'), const []));
  ds.addDeity(withTokens(Deity()..setName('Law God'), ['ALIGN:LN']));
  ds.addDeity(withTokens(Deity()..setName('Wild God'), ['ALIGN:CN']));
  return PCGCharacterIO.read([
    'PCGVERSION:2.0',
    'CHARACTERNAME:FP168',
    'RACE:Kin',
    'ALIGN:LG',
    if (gender.isNotEmpty) 'GENDER:$gender',
    if (deity.isNotEmpty) 'DEITY:$deity',
    'CLASS:$cls|LEVEL:1',
    'CLASSABILITIESLEVEL:$cls=1|HITPOINTS:4',
  ].join('\n'), dataset: ds)
    ..restoreFromDataset(ds)
    ..rebuildBonuses(ds);
}

void main() {
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp168_'));
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  group('PREGENDER (PreGenderTester: startsWith)', () {
    test('F passes for Female only; the full name; negation', () {
      expect(pass('PREGENDER:F', _Ctx(gender: 'Female')), isTrue);
      expect(pass('PREGENDER:F', _Ctx(gender: 'Male')), isFalse);
      expect(pass('PREGENDER:Female', _Ctx(gender: 'Female')), isTrue);
      expect(pass('!PREGENDER:F', _Ctx(gender: 'Male')), isTrue);
      expect(pass('!PREGENDER:F', _Ctx(gender: 'Female')), isFalse);
      expect(pass('PREGENDER:f', _Ctx(gender: 'Female')), isFalse, reason: 'case kept, as startsWith');
    });

    test('"PREGENDER:1,Female" never passes, as in Java (the key is the whole text)', () {
      expect(pass('PREGENDER:1,Female', _Ctx(gender: 'Female')), isFalse);
    });

    test('a context that does not know the gender passes, as before', () {
      expect(pass('PREGENDER:F', _Ctx()), isTrue);
    });

    test('the character: GENDER:F is Female, none is Male (Java default)', () async {
      final f = await character(gender: 'F');
      expect(f.genderForPrereq(), 'Female');
      expect([f.getVariable('Fem'), f.getVariable('Male')], [1, 0]);
      final m = await character();
      expect(m.genderForPrereq(), 'Male');
      expect([m.getVariable('Fem'), m.getVariable('Male')], [0, 1]);
      expect((await character(gender: 'Female')).getVariable('Fem'), 1);
    });
  });

  group('PREHANDS (PreHandsTester)', () {
    test('each operator; PREHANDS alone is GTEQ', () {
      final two = _Ctx(hands: 2), four = _Ctx(hands: 4);
      expect([pass('PREHANDSGTEQ:3', two), pass('PREHANDSGTEQ:3', four)], [false, true]);
      expect([pass('PREHANDSEQ:2', two), pass('PREHANDSEQ:2', four)], [true, false]);
      expect([pass('PREHANDSGT:2', two), pass('PREHANDSGT:2', four)], [false, true]);
      expect([pass('PREHANDSLT:3', two), pass('PREHANDSLT:3', four)], [true, false]);
      expect([pass('PREHANDSLTEQ:2', two), pass('PREHANDSNEQ:2', two)], [true, false]);
      expect([pass('PREHANDS:4', two), pass('PREHANDS:4', four)], [false, true]);
      expect(pass('!PREHANDSGTEQ:3', two), isTrue);
    });

    test('the character: the race HANDS (2 when not said), a template in its place', () async {
      expect((await character()).getHands(), 2);
      final four = await character(raceHands: '4');
      expect([four.getHands(), four.getVariable('Hands3')], [4, 1]);
      final t = await character(raceHands: '2', templateHands: '6');
      expect([t.getHands(), t.getVariable('Hands3')], [6, 1]);
      expect((await character()).getVariable('Hands3'), 0);
    });
  });

  group('PREDEITYALIGN (PreDeityAlignTester)', () {
    test('the deity alignment in the list; no deity fails; unknown passes', () {
      expect(pass('PREDEITYALIGN:LG,LN,LE', _Ctx(deityAlignment: 'LN')), isTrue);
      expect(pass('PREDEITYALIGN:LG,LN,LE', _Ctx(deityAlignment: 'CN')), isFalse);
      expect(pass('PREDEITYALIGN:LG,LN,LE', _Ctx(deityAlignment: '')), isFalse);
      expect(pass('PREDEITYALIGN:LG,LN,LE', _Ctx()), isTrue);
      expect(pass('!PREDEITYALIGN:LN', _Ctx(deityAlignment: 'CN')), isTrue);
    });

    // Java looks the alignment up by key without case: the reference
    // context's KeyMap is a TreeMap with String.CASE_INSENSITIVE_ORDER
    // (PreDeityAlignTester.getPCAlignment -> getActiveObject).
    test('the letter case does not matter, as Java', () {
      expect(pass('PREDEITYALIGN:lg,ln', _Ctx(deityAlignment: 'LN')), isTrue);
      expect(pass('PREDEITYALIGN:Ln', _Ctx(deityAlignment: 'LN')), isTrue);
      expect(pass('PREDEITYALIGN:LN', _Ctx(deityAlignment: 'ln')), isTrue);
      expect(pass('PREDEITYALIGN:lg,le', _Ctx(deityAlignment: 'LN')), isFalse);
      expect(pass('!PREDEITYALIGN:ln', _Ctx(deityAlignment: 'LN')), isFalse);
    });

    test('the character: its deity ALIGN', () async {
      expect((await character(deity: 'Law God')).getVariable('DeityLaw'), 1);
      expect((await character(deity: 'Wild God')).getVariable('DeityLaw'), 0);
      expect((await character()).getVariable('DeityLaw'), 0, reason: 'no deity');
    });
  });

  group('PRESPELLBOOK (PreSpellBookTester: count EQ 1)', () {
    test('exactly one class with a spellbook', () {
      expect(pass('PRESPELLBOOK:YES', _Ctx(books: {true: 1, false: 0})), isTrue);
      expect(pass('PRESPELLBOOK:YES', _Ctx(books: {true: 0, false: 1})), isFalse);
      expect(pass('PRESPELLBOOK:YES', _Ctx(books: {true: 2, false: 0})), isFalse);
      expect(pass('PRESPELLBOOK:NO', _Ctx(books: {true: 0, false: 1})), isTrue);
      expect(pass('PRESPELLBOOK:YES', _Ctx()), isTrue, reason: 'not known here');
    });

    test('the character: a Wizard (SPELLBOOK:YES) passes, a Cleric does not', () async {
      expect((await character(cls: 'Wizard')).getVariable('Book'), 1);
      expect((await character()).getVariable('Book'), 0);
    });
  });

  test('the bonus pass context (CharacterBonusState) reads the four facts from the hooks', () {
    CharacterBonusState state(PrereqCharacterHooks hooks) => CharacterBonusState(
          statMods: const {},
          statScores: const {},
          totalLevel: 1,
          classLevelCounts: const {},
          definedVars: const {},
          alignmentKey: 'LG',
          raceKey: 'Kin',
          objectTypes: const [],
          classSkillNames: const [],
          selectedAbilityKeys: const {},
          skillRanks: const {},
          hooks: hooks,
        );
    PrereqCharacterHooks hooks(String gender, int hands, String deity, int books) => PrereqCharacterHooks(
          weaponProfs: () => const [],
          weaponProfIsType: (_, _) => false,
          exportVariable: (_) => null,
          gender: () => gender,
          hands: () => hands,
          deityAlignment: () => deity,
          spellBookClassCount: (usesBook) => usesBook ? books : 0,
        );
    double total(PrereqCharacterHooks h) => CharacterBonusEngine.itemBonus(
        state(h),
        [
          for (final pre in ['PREGENDER:F', 'PREHANDSGTEQ:3', 'PREDEITYALIGN:LN', 'PRESPELLBOOK:YES'])
            ParsedBonus.parse('VAR|X|1|$pre')!,
        ],
        'VAR',
        'X');
    expect(total(hooks('Female', 4, 'LN', 1)), 4);
    expect(total(hooks('Male', 2, 'CN', 0)), 0);
  });

  test('PRECAMPAIGN, PREAGEGTEQ and PREAGERANGE pass (explicitly not supported)', () async {
    final c = _Ctx();
    expect([pass('PRECAMPAIGN:1,Some Book', c), pass('PREAGEGTEQ:20', c), pass('PREAGERANGE:20,30', c)],
        [true, true, true]);
    expect((await character()).getVariable('Camp'), 1);
  });

  test('R1: a kind not judged passes negated too (!PRECAMPAIGN, !PRETEXT, an unknown kind)', () async {
    final c = _Ctx();
    expect([
      pass('!PRECAMPAIGN:1,Inner Sea World Guide', c),
      pass('!PREAGEGTEQ:20', c),
      pass('!PRETEXT:Some text', c),
      pass('!PREITEM:1,Rope', c),
      pass('!PREKIT:1,Some Kit', c),
    ], [true, true, true, true, true]);
    // A negated PRECAMPAIGN on the character grants too (BotD2 DOMAINS lines).
    expect((await character()).getVariable('NotCamp'), 1);
  });

  test('no PRE kind shares another kind body through an empty case label', () {
    // The labels in ParsedPrereq.evaluate's switch that run the next
    // label's body. Each group here is one Java kind under several names.
    const aliases = <Set<String>>[
      {'PREABILITY', 'PREFEAT'},
      {'PRECHECK', 'PRECHECKBASE'},
      {'PREAGESET', 'PREAGESETGTEQ'},
      {'PREHANDS', 'PREHANDSGTEQ'},
      {'PREAGEGTEQ', 'PREAGERANGE'},
      {'PREITEM', 'PREARMORTYPE', 'PRESREQ', 'PREREGION', 'PRESUBCLASS', 'PRETEXT'},
    ];
    final src = File('lib/src/rules/parsed_bonus.dart').readAsLinesSync();
    final start = src.indexWhere((l) => l.contains('switch (type)'));
    expect(start, isNot(-1));
    final groups = <Set<String>>[];
    var run = <String>{};
    final label = RegExp(r"^\s*case '([A-Z]+)':\s*(.*)$");
    for (var i = start + 1; i < src.length; i++) {
      final l = src[i];
      if (l.trim().startsWith('default:')) break;
      final m = label.firstMatch(l);
      if (m == null) continue;
      run.add(m.group(1)!);
      if (m.group(2)!.isNotEmpty) {
        if (run.length > 1) groups.add(run);
        run = <String>{};
      }
    }
    final unknown = [
      for (final g in groups)
        if (!aliases.any((a) => a.length == g.length && a.containsAll(g))) g.join('/')
    ];
    expect(unknown, isEmpty, reason: 'empty case labels that share another kind test');
  });
}
