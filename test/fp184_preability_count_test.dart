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

// FP-184: PREABILITY / PREFEAT counted as Java 798dca368e
// (AbstractPrerequisiteListParser, PreAbilityParser, PrerequisiteUtilities
// passesAbilityTest / buildAbilityList / dealWithSubKey):
// - one entry (a lone CATEGORY=, or one PREFEAT key) counts each ability
//   once, unless CHECKMULT; more entries make a group whose keys count a
//   MULT ability once per choice (by SELECT); CATEGORY= is an entry, so
//   `PREABILITY:2,CATEGORY=FEAT,Name` counts Name's choices;
// - no CATEGORY (or CATEGORY=ANY) is an invalid category: nothing counts;
//   PREFEAT is category FEAT;
// - a held ability's SERVESAS targets count;
// - a TYPE= choice ("Weapon Focus (TYPE=Ranged)") counts the choices of
//   that type (a skill's TYPE, a proficiency's or its item's TYPE).
// Tiny data in a temp folder; nothing is saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_pcgen/src/rules/parsed_choose.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

/// A context with the held abilities ("Key" or "Key|choice", one entry per
/// choice as the port stores them) and the data the counting reads.
class _Ctx extends PrereqContext {
  _Ctx(this.held, {this.mult = const {}, this.select = const {}, this.servesAs = const [], this.types = const {}});
  final Map<String, List<String>> held;
  final Set<String> mult;
  final Map<String, int> select;
  final List<String> servesAs;
  final Map<String, List<String>> types;

  @override
  List<String> selectedAbilityKeys([String? category]) =>
      category == null ? [for (final l in held.values) ...l] : held[category] ?? const [];
  @override
  List<String> abilityTypes(String key, [String? category]) => types[key] ?? const [];
  @override
  ({bool mult, int select, ChooseType? choose})? abilityChoiceInfo(String key, [String? category]) =>
      (mult: mult.contains(key), select: select[key] ?? 1, choose: ChooseType.weaponProficiency);
  @override
  List<String> servesAsAbilityKeys() => servesAs;
  @override
  bool? choiceIsType(ChooseType? kind, String choice, String type) => (types[choice] ?? const []).contains(type);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

bool _pre(String text, PrereqContext ctx) => ParsedPrereq.parse(text)!.evaluate(ctx);

void main() {
  group('the counting rules', () {
    // Weapon Focus is MULT, taken for two weapons: two port entries, one
    // Java ability with two choices.
    final twice = _Ctx({
      'FEAT': ['Weapon Focus|Longsword', 'Weapon Focus|Dagger', 'Power Attack'],
    }, mult: {'Weapon Focus'});

    test('a lone CATEGORY= counts each ability once; CHECKMULT counts the choices', () {
      expect(_pre('PREABILITY:2,CATEGORY=FEAT', twice), isTrue, reason: 'Weapon Focus and Power Attack');
      expect(_pre('PREABILITY:3,CATEGORY=FEAT', twice), isFalse, reason: 'two abilities, not three entries');
      expect(_pre('PREABILITY:3,CATEGORY=FEAT,CHECKMULT', twice), isTrue, reason: 'CHECKMULT: 1 + (2 - 1) + 1');
    });

    test("a key beside CATEGORY= is a group: it counts a MULT ability's choices", () {
      expect(_pre('PREABILITY:2,CATEGORY=FEAT,Weapon Focus', twice), isTrue);
      expect(_pre('PREABILITY:3,CATEGORY=FEAT,Weapon Focus', twice), isFalse);
      expect(_pre('PREABILITY:2,CATEGORY=FEAT,Power Attack', twice), isFalse, reason: 'not MULT: 1');
    });

    test('one PREFEAT key counts once; CHECKMULT or a second key counts the choices', () {
      expect(_pre('PREFEAT:2,Weapon Focus', twice), isFalse);
      expect(_pre('PREFEAT:2,CHECKMULT,Weapon Focus', twice), isTrue);
      expect(_pre('PREFEAT:3,Weapon Focus,Power Attack', twice), isTrue, reason: 'group: 2 + 1');
    });

    test('SELECT divides the choices', () {
      final sel = _Ctx({'FEAT': ['Pair|a', 'Pair|b', 'Pair|c', 'Pair|d']}, mult: {'Pair'}, select: {'Pair': 2});
      expect(_pre('PREABILITY:2,CATEGORY=FEAT,Pair', sel), isTrue, reason: '4 choices / 2');
      expect(_pre('PREABILITY:3,CATEGORY=FEAT,Pair', sel), isFalse);
    });

    test('no CATEGORY, or CATEGORY=ANY, finds nothing; PREFEAT is FEAT only', () {
      final c = _Ctx({'FEAT': ['Power Attack'], 'Special Ability': ['Darkvision']});
      expect(_pre('PREABILITY:1,Power Attack', c), isFalse);
      expect(_pre('!PREABILITY:1,Power Attack', c), isTrue);
      expect(_pre('PREABILITY:1,CATEGORY=ANY,Power Attack', c), isFalse);
      expect(_pre('PREABILITY:1,CATEGORY=FEAT,Power Attack', c), isTrue);
      expect(_pre('PREFEAT:1,Darkvision', c), isFalse, reason: 'a Special Ability, not a feat');
      expect(_pre('PREABILITY:1,CATEGORY=Special Ability,Darkvision', c), isTrue);
    });

    test("SERVESAS targets count, whatever the category asked", () {
      final c = _Ctx({'Special Ability': ['Feint Trick']}, servesAs: ['Improved Feint']);
      expect(_pre('PREABILITY:1,CATEGORY=FEAT,Improved Feint', c), isTrue);
      expect(_pre('PREABILITY:1,CATEGORY=FEAT,Improved Feint', _Ctx({'Special Ability': ['Feint Trick']})), isFalse);
    });

    test('a TYPE= choice counts the choices of that type', () {
      final c = _Ctx({'FEAT': ['Weapon Focus|Longsword', 'Weapon Focus|Longbow']}, mult: {'Weapon Focus'}, types: {
        'Longsword': ['Slashing', 'Melee'],
        'Longbow': ['Ranged'],
      });
      expect(_pre('PREABILITY:1,CATEGORY=FEAT,Weapon Focus (TYPE=Ranged)', c), isTrue);
      expect(_pre('PREABILITY:1,CATEGORY=FEAT,Weapon Focus (TYPE=Piercing)', c), isFalse);
      expect(_pre('PREABILITY:2,CATEGORY=FEAT,Weapon Focus (TYPE=Slashing),Weapon Focus (TYPE=Ranged)', c), isTrue);
    });
  });

  // The facade's lookups on loaded data: MULT and CHOOSE from the ability,
  // SERVESAS:ABILITY=, a proficiency's TYPE and a skill's TYPE.
  group('on loaded data', () {
    late Directory tmp;
    late DataSet ds;

    setUpAll(() async {
      tmp = Directory.systemTemp.createTempSync('fp184_');
      File lst(String name, List<String> lines) => File(p.join(tmp.path, name))..writeAsStringSync(lines.join('\n'));
      final files = <String, File>{
        'FILE_ABILITY_CATEGORY': lst('cats.lst', [
          'ABILITYCATEGORY:FEAT\tCATEGORY:FEAT\tPLURAL:Feats',
          'ABILITYCATEGORY:Special Ability\tCATEGORY:Special Ability\tPLURAL:Special Abilities',
        ]),
        'FILE_SKILL': lst('skills.lst', ['Knowledge (Arcana)\tTYPE:Knowledge.Intelligence', 'Climb\tTYPE:Strength']),
        'FILE_WEAPON_PROF': lst('wp.lst', ['Longsword\tTYPE:Martial.Melee.Slashing', 'Longbow\tTYPE:Martial.Ranged']),
        'FILE_ABILITY': lst('abilities.lst', [
          'Weapon Focus\tCATEGORY:FEAT\tMULT:YES\tCHOOSE:WEAPONPROFICIENCY|ALL',
          'Skill Focus\tCATEGORY:FEAT\tMULT:YES\tCHOOSE:SKILL|ALL',
          'Improved Feint\tCATEGORY:FEAT',
          'Feint Trick\tCATEGORY:Special Ability\tSERVESAS:ABILITY=FEAT|Improved Feint',
          'Sword Path\tCATEGORY:FEAT\tPREABILITY:1,CATEGORY=FEAT,Weapon Focus (TYPE=Slashing)',
          'Bow Path\tCATEGORY:FEAT\tPREABILITY:1,CATEGORY=FEAT,Weapon Focus (TYPE=Ranged)',
          'Lore Path\tCATEGORY:FEAT\tPREABILITY:1,CATEGORY=FEAT,Skill Focus (TYPE.Knowledge)',
          'Feint Path\tCATEGORY:FEAT\tPREABILITY:1,CATEGORY=FEAT,Improved Feint',
          'Two Focus\tCATEGORY:FEAT\tPREABILITY:2,CATEGORY=FEAT,Weapon Focus',
          'Two Feats\tCATEGORY:FEAT\tPREABILITY:2,CATEGORY=FEAT',
          'No Category\tCATEGORY:FEAT\tPREABILITY:1,Weapon Focus',
        ]),
      };
      final c = Campaign()..setName('FP184 Test');
      for (final e in files.entries) {
        c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, e.value.uri.toString()));
      }
      final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP184Mode');
      await loader.run();
      ds = loader.getDataSetFacade() as DataSet;
    });
    tearDownAll(() {
      try {
        tmp.deleteSync(recursive: true);
      } on FileSystemException {/* a load may still hold a file */}
    });

    CharacterFacadeImpl pc(Map<String, List<String>> abilities) => CharacterFacadeImpl({
          'name': 'P',
          'gameMode': 'FP184Mode',
          'selectedAbilities': abilities,
        })
          ..restoreFromDataset(ds)
          ..rebuildBonuses(ds);
    Ability feat(String key) => ds.findAbility('FEAT', key)!;

    test('Weapon Focus twice (Longsword): the choices by their TYPE, the count by its choices', () {
      final c = pc({'FEAT': ['Weapon Focus|Longsword', 'Weapon Focus|Longbow']});
      expect(c.isQualifiedForAbility(feat('Sword Path')), isTrue);
      expect(c.isQualifiedForAbility(feat('Bow Path')), isTrue);
      expect(c.isQualifiedForAbility(feat('Two Focus')), isTrue, reason: 'MULT: two choices');
      expect(c.isQualifiedForAbility(feat('Two Feats')), isFalse, reason: 'one ability');
      expect(c.isQualifiedForAbility(feat('No Category')), isFalse);
      final one = pc({'FEAT': ['Weapon Focus|Longsword']});
      expect(one.isQualifiedForAbility(feat('Bow Path')), isFalse, reason: 'a Longsword is no Ranged weapon');
      expect(one.isQualifiedForAbility(feat('Two Focus')), isFalse);
    });

    test("Skill Focus (TYPE.Knowledge): the skill's TYPE", () {
      expect(pc({'FEAT': ['Skill Focus|Knowledge (Arcana)']}).isQualifiedForAbility(feat('Lore Path')), isTrue);
      expect(pc({'FEAT': ['Skill Focus|Climb']}).isQualifiedForAbility(feat('Lore Path')), isFalse);
    });

    test('SERVESAS:ABILITY=FEAT|Improved Feint on a held Special Ability', () {
      expect(pc({'Special Ability': ['Feint Trick']}).isQualifiedForAbility(feat('Feint Path')), isTrue);
      expect(pc({'FEAT': ['Weapon Focus|Longsword']}).isQualifiedForAbility(feat('Feint Path')), isFalse);
    });
  });
}
