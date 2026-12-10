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

// FP-180: DESC as Java's description list. Java 798:
// - plugin/lsttokens/DescLst.parseTokenWithSeparator: .CLEAR, .CLEAR.x, the
//   text (decoded), variables, then PREs; one entry per DESC.
// - pcgen/core/PlayerCharacter.getDescription(List): every entry whose PREs
//   pass, the non-empty ones joined by one space.
// - pcgen/core/Description.getDescription: qualifies, then %n filled
//   (%NAME, %CHOICE, %LIST, "quoted", else the variable's value).
// In memory and a temp folder only: nothing is saved.

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/core/settings_handler.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/core/description.dart';
import 'package:flutter_pcgen/src/core/pc_alignment.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/race.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/p_c_class_loader.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_test/flutter_test.dart' hide Description;

class _Ctx implements DescriptionContext {
  _Ctx({this.pass = const {}, this.outputName = 'Thing', this.choices = const [], this.vars = const {}});
  final Set<String> pass;
  @override
  final String outputName;
  @override
  final List<String> choices;
  final Map<String, int> vars;
  @override
  bool passesPre(String preText) => pass.contains(preText);
  @override
  int variableValue(String formula) => vars[formula] ?? 0;
}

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

String _descOf(CDOMObject o, _Ctx ctx) =>
    [for (final d in Description.of(o)) d.getDescription(ctx)].where((t) => t.isNotEmpty).join(' ');

// The core rulebook's Aura of Good (cr_abilities_class.lst), its DESC lines.
const auraDescs = [
  'DESC:You project a faint good aura.|PREVAREQ:AuraGoodLVL,1',
  'DESC:You project a moderate good aura.|PREVARGTEQ:AuraGoodLVL,2|PREVARLTEQ:AuraGoodLVL,4',
  'DESC:You project a strong good aura.|PREVARGTEQ:AuraGoodLVL,5|PREVARLTEQ:AuraGoodLVL,10',
  'DESC:You project an overwhelming good aura.|PREVARGTEQ:AuraGoodLVL,11',
];

/// A Cleric of [level] whose race sets AuraGoodLVL to the cleric level, and
/// whose race carries the four aura DESCs.
Future<(CharacterFacadeImpl, Race, Ability, PCClass, DataSet)> cleric(int level) async {
  final ds = DataSet()..gameModeStr = 'FP180Desc';
  final ctx = RuntimeLoadContext();
  final loader = PCClassLoader();
  await loader.loadLstFiles(ctx, [entry('CLASS:Cleric\tHD:8\tDESC:A priest of %1.|"the gods"\n')]);
  loader.loadSubLines(ctx);
  for (final c in ctx.getReferenceContext().getAllConstructed<PCClass>(PCClass)) {
    ds.addClass(c);
  }
  final race = withTokens(Race()..setName('Kin'), [
    'DEFINE:AuraGoodLVL|0',
    'BONUS:VAR|AuraGoodLVL|TL',
    'DESC:Kin folk.',
    ...auraDescs,
  ]);
  ds.addRace(race);
  ds.addAlignment(withTokens(PCAlignment()..setName('LG'), const []));
  final focus = withTokens(Ability()..setName('Focus'), [
    'CATEGORY:FEAT',
    'MULT:YES',
    'DESC:You chose %1 (first %2).|%LIST|%CHOICE',
  ]);
  ds.addAbility(AbilityCategory.feat, focus);
  ds.addAbility(AbilityCategory.feat, withTokens(Ability()..setName('Aura Feat'), ['CATEGORY:FEAT', ...auraDescs]));
  final c = PCGCharacterIO.read([
    'VERSION:6.08.00',
    'GAMEMODE:FP180Desc',
    'RACE:Kin',
    'ALIGN:LG',
    'CLASS:Cleric|LEVEL:$level',
    for (var l = 1; l <= level; l++) 'CLASSABILITIESLEVEL:Cleric=$l|HITPOINTS:4',
    'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Focus|APPLIEDTO:Sword,Axe',
    'ABILITY:FEAT|TYPE:NORMAL|CATEGORY:FEAT|KEY:Aura Feat',
  ].join('\n'), dataset: ds)
    ..restoreFromDataset(ds)
    ..rebuildBonuses(ds);
  return (c, race, focus, ds.findClass('Cleric')!, ds);
}

void main() {
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp180_'));
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  group('DescLst: one entry per DESC', () {
    test('text, variables, PREs; LST text back', () {
      final o = withTokens(Race()..setName('R'), ['DESC:Plain.', 'DESC:%1 ft.|Range|PREVARGTEQ:Range,10']);
      final d = Description.of(o);
      expect(d.length, 2);
      expect(d[1].prereqTexts, ['PREVARGTEQ:Range,10']);
      expect(d[1].toString(), '%1 ft.|Range|PREVARGTEQ:Range,10');
    });

    test('.CLEAR removes every entry; .CLEAR.x the matching ones', () {
      final o = withTokens(Race()..setName('R'), ['DESC:One.', 'DESC:Two.', 'DESC:.CLEAR', 'DESC:Three.']);
      expect(Description.of(o).map((d) => d.toString()), ['Three.']);
      final p = withTokens(Race()..setName('R'), ['DESC:Keep.', 'DESC:Drop me.', 'DESC:.CLEAR.Drop']);
      expect(Description.of(p).map((d) => d.toString()), ['Keep.']);
    });

    test('rejected as Java: only a PRE, a non-PRE after a PRE, unbalanced parentheses, a PRE with no parser', () {
      final o = withTokens(Race()..setName('R'), [
        'DESC:PRELEVEL:MIN=1',
        'DESC:Text|PRELEVEL:MIN=1|Var',
        'DESC:Open (paren.',
        'DESC:No such kind.|PRENOSUCHKIND:1,X',
        'DESC:No colon.|PRELEVEL',
        'DESC:No value.|!PREVARGT:',
      ]);
      expect(Description.of(o), isEmpty);
    });

    test('a .MOD-style second DESC adds an entry (Java), the plain string keeps the first', () {
      final o = withTokens(Race()..setName('R'), ['DESC:Base text.', 'DESC:Extra.|PREVARGTEQ:X,1']);
      expect(Description.of(o).length, 2);
      expect(_descOf(o, _Ctx(pass: {'PREVARGTEQ:X,1'})), 'Base text. Extra.');
      expect(_descOf(o, _Ctx()), 'Base text.');
    });
  });

  group('Description.getDescription (fill)', () {
    test('%NAME, %LIST (sorted, " and " for two), %CHOICE, "quoted", a variable, %%, a missing %n', () {
      String fill(String text, List<String> vars, _Ctx ctx) {
        final d = Description(text);
        for (final v in vars) {
          d.addVariable(v);
        }
        return d.getDescription(ctx);
      }

      final ctx = _Ctx(outputName: 'Weapon Focus', choices: ['Sword', 'Axe'], vars: {'Bonus': 3});
      expect(fill('%1 (%2)', ['%NAME', '%LIST'], ctx), 'Weapon Focus (Axe and Sword)');
      expect(fill('%1', ['%LIST'], _Ctx(choices: ['c', 'a', 'b'])), 'a, b, c');
      expect(fill('first %1', ['%CHOICE'], ctx), 'first Sword');
      expect(fill('+%1 to %2, 100%%', ['Bonus', '"hit"'], ctx), '+3 to hit, 100%');
      expect(fill('a %2 b', ['Bonus'], ctx), 'a  b');
      expect(fill('%{1} and %', ['Bonus'], ctx), '3 and %');
    });

    test('every PRE must pass (Java qualifies)', () {
      final d = Description('x')
        ..addPrereqText('PREA:1')
        ..addPrereqText('PREB:1');
      expect([d.getDescription(_Ctx(pass: {'PREA:1'})), d.getDescription(_Ctx(pass: {'PREA:1', 'PREB:1'}))], ['', 'x']);
    });
  });

  group('the export: ABILITYALL ... DESC as Java PlayerCharacter.getDescription', () {
    for (final (level, word) in [(3, 'a moderate'), (6, 'a strong')]) {
      test('a held feat with the tiered DESC, Cleric $level: $word', () async {
        final (c, _, _, _, ds) = await cleric(level);
        expect(PcgenTokenContext(c, ds).pcstring('ABILITYALL.FEAT.0.KEY=Aura Feat.DESC'),
            'You project $word good aura.');
      });
    }

    test('%LIST and %CHOICE from the line APPLIEDTO', () async {
      final (c, _, _, _, ds) = await cleric(1);
      expect(PcgenTokenContext(c, ds).pcstring('ABILITYALL.FEAT.0.KEY=Focus.DESC'), 'You chose Axe and Sword (first Sword).');
    });
  });

  group('the character: tiered DESC (Aura of Good) through descriptionOf', () {
    for (final (level, word) in [(1, 'faint'), (3, 'moderate'), (6, 'strong'), (11, 'overwhelming')]) {
      test('Cleric $level: $word', () async {
        final (c, race, _, _, _) = await cleric(level);
        expect(c.descriptionOf(race), 'Kin folk. You project a${word == 'overwhelming' ? 'n' : ''} $word good aura.');
      });
    }

    test('a class DESC with a quoted variable; %LIST and %CHOICE from the choices', () async {
      final (c, _, focus, cls, _) = await cleric(1);
      expect(c.descriptionOf(cls), 'A priest of the gods.');
      expect(c.descriptionOf(focus, outputName: 'Focus', assocs: ['Sword', 'Axe']), 'You chose Axe and Sword (first Sword).');
    });

    test('R1 N2: an object with no DESC entry gives an empty text, also with a plain string (Java)', () async {
      final (c, _, _, _, _) = await cleric(1);
      final o = Race()..setName('Bare');
      expect(c.descriptionOf(o), '');
      o.putString(StringKey.description, 'Role: Healer');
      expect(c.descriptionOf(o), '');
    });

    test('R1 N1: %NAME is the OUTPUTNAME (Java getOutputName)', () async {
      final (c, _, _, _, _) = await cleric(1);
      final a = withTokens(Ability()..setName('Crush'), ['CATEGORY:FEAT', 'OUTPUTNAME:Crushing Blow', 'DESC:%1 hits.|%NAME']);
      expect(c.descriptionOf(a), 'Crushing Blow hits.');
      expect(c.descriptionOf(a, outputName: 'Given'), 'Given hits.');
    });
  });

  group('R1 F1: rule defaults stay with their game mode (Java Globals.checkRule)', () {
    test('two modes with opposite defaults; only a user choice overrides', () {
      final first = GameMode('FP180First'), second = GameMode('FP180Second');
      GameModeFileLoader.parseRuleCheckLine('NAME:Full	VAR:FP180Full	DEFAULT:No', first);
      GameModeFileLoader.parseRuleCheckLine('NAME:Full	VAR:FP180Full	DEFAULT:Yes', second);
      expect(SettingsHandler.hasRuleCheck('FP180Full'), isFalse, reason: 'a default is no user choice');
      expect([Globals.checkRule('FP180Full', first), Globals.checkRule('FP180Full', second)], [false, true]);
      expect(Globals.checkRule('FP180NoSuchRule', second), isFalse);
      GameModeFileLoader.parseRuleCheckLine('NAME:User	VAR:FP180User	DEFAULT:No', first);
      GameModeFileLoader.parseRuleCheckLine('NAME:User	VAR:FP180User	DEFAULT:Yes', second);
      SettingsHandler.setRuleCheck('FP180User', false);
      expect([Globals.checkRule('FP180User', first), Globals.checkRule('FP180User', second)], [false, false]);
    });

    test('a PRERULE DESC follows the character mode, not the first mode loaded', () async {
      final first = GameMode('FP180Other'), mine = GameMode('FP180Desc');
      GameModeFileLoader.parseRuleCheckLine('NAME:Full	VAR:DisplayFullAbility	DEFAULT:No', first);
      GameModeFileLoader.parseRuleCheckLine('NAME:Full	VAR:DisplayFullAbility	DEFAULT:Yes', mine);
      SystemCollections.addToGameModeList(first);
      SystemCollections.addToGameModeList(mine);
      final (c, _, _, _, _) = await cleric(1);
      final crush = withTokens(Ability()..setName('Crush'), [
        'CATEGORY:FEAT',
        'DESC:A crush attack deals %1.|"4d8"|PRERULE:1,DisplayFullAbility',
        'DESC:Crush.|!PRERULE:1,DisplayFullAbility',
      ]);
      expect(c.descriptionOf(crush), 'A crush attack deals 4d8.');
      SystemCollections.clearGameModeList();
    });
  });
}
