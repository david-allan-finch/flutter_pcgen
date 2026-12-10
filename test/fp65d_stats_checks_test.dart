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

// FP-65 step D1: the ac-check's tests left for D, review N1, and the attack
// sub-tokens now that the stat lines' bonuses count.
// - A VAR's bonuses stack as Java's BonusManager.setActiveBonusStack with
//   the game mode's BONUSSTACKS types: two bonuses of a stacking type add,
//   of any other type only the highest counts (before FP-65 C every bonus
//   was added; the game mode's types were not passed).
// - COUNT[EQTYPE...EQUIPPED] in a PREVAR (as sf_mechanic's Fleet) counts an
//   item equipped elsewhere (a ring, a cloak: equippedOther) as equipped, as
//   _equippedDatasetKeys does (review N1: the term read the slots alone).
// - ATTACK.x.STAT / MISC / GRAPPLE as Java's AttackInfo (the port added the
//   stat modifier itself).
// (INITIATIVEMISC is held by initiative_as_java_test.dart.)
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/rules/formula_evaluator.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  group("a VAR's bonuses stack by the game mode's BONUSSTACKS types", () {
    Map<String, double> run(List<String> bonuses, String stacks) {
      final vars = <String, double>{'Speedy': 0};
      CharacterFacadeImpl.processVarBonuses(
          [for (final b in bonuses) (bonus: ParsedBonus.parse(b)!, classLevel: 0)],
          vars,
          (_) => const FormulaContext(),
          (t) => t.toUpperCase() == 'SPEEDY',
          bonusStacks: stacks);
      return vars;
    }

    test('a stacking type adds', () {
      expect(run(['VAR|Speedy|2|TYPE=Dodge', 'VAR|Speedy|3|TYPE=Dodge'], 'Dodge.Circumstance')['Speedy'], 5);
    });
    test('without it, only the highest of the type', () {
      expect(run(['VAR|Speedy|2|TYPE=Dodge', 'VAR|Speedy|3|TYPE=Dodge'], '')['Speedy'], 3);
      expect(run(['VAR|Speedy|2|TYPE=Base', 'VAR|Speedy|3|TYPE=Base'], 'Dodge')['Speedy'], 3);
    });
    test('untyped bonuses add whatever the mode', () {
      expect(run(['VAR|Speedy|2', 'VAR|Speedy|3'], '')['Speedy'], 5);
    });
  });

  late Directory tmp;
  late DataSet ds;
  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp65d_');
    final c = Campaign()..setName('FP65D')..setKeyName('FP65D');
    c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), 'FP65D');
    void file(String key, String text) {
      final f = File(p.join(tmp.path, '$key.lst'))..writeAsStringSync(text);
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(key), CampaignSourceEntry(c, f.uri.toString()));
    }
    file('FILE_STAT', 'Strength\tSORTKEY:1\tABB:STR\tKEY:STR\tSTATMOD:floor(SCORE/2)-5'
        '\tDEFINE:Rings|0\tBONUS:VAR|Rings|1|PREVARGTEQ:COUNT[EQTYPE.RING.EQUIPPED],1'
        '\tBONUS:VAR|Rings|10|PREVARGTEQ:COUNT[EQTYPE.RING.EQUIPPED],2'
        // As the Strength line of rsrd__stats.lst.
        '\tBONUS:COMBAT|TOHIT.Melee|STR|TYPE=Ability\tBONUS:COMBAT|DAMAGE.Melee,DAMAGE.Thrown|STR');
    file('FILE_RACE', 'Plainfolk\tSIZE:M\tMOVE:Walk,30\tBONUS:COMBAT|TOHIT|2');
    file('FILE_EQUIP', 'Test Ring\tTYPE:Ring.Magic\nOther Ring\tTYPE:Ring.Magic');
    final l = SourceFileLoader(_QuietDelegate(), [c], 'FP65D');
    await l.run();
    ds = l.getDataSetFacade() as DataSet;
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  CharacterFacadeImpl make(Map<String, dynamic> extra) => CharacterFacadeImpl({
        'name': 'T',
        'gameMode': 'FP65D',
        'raceKey': 'Plainfolk',
        'statScores': {'STR': 16},
        'gear': [
          for (final n in ['Test Ring', 'Other Ring']) {'name': n, 'key': n, 'qty': 1, 'weight': 0.0, 'cost': 1.0},
        ],
        ...extra,
      })
        ..restoreFromDataset(ds)
        ..rebuildBonuses(ds);

  test('review N1: COUNT[EQTYPE.RING.EQUIPPED] counts a ring equipped elsewhere', () {
    expect(make({}).getVariable('Rings'), 0);
    expect(make({'equippedSlots': {'Ring1': 'Test Ring'}}).getVariable('Rings'), 1);
    expect(make({'equippedOther': ['Test Ring']}).getVariable('Rings'), 1,
        reason: 'the term read the slots alone: 0');
    expect(make({'equippedSlots': {'Ring1': 'Test Ring'}, 'equippedOther': ['Other Ring']}).getVariable('Rings'), 11);
  });

  test("ATTACK as Java's AttackInfo: STAT the stat lines' share, MISC the rest, grapple with COMBAT|TOHIT", () {
    final c = make({});
    final t = PcgenTokenContext(c, ds);
    expect(c.getStatModByAbb('STR'), 3);
    expect(t.pcstring('ATTACK.MELEE.TOTAL'), '+5', reason: 'BAB 0, STR 3 (the Strength line), +2');
    expect(t.pcstring('ATTACK.MELEE.STAT'), '+3');
    expect(t.pcstring('ATTACK.MELEE.MISC'), '+2');
    expect(t.pcstring('ATTACK.GRAPPLE.TOTAL'), '+2',
        reason: 'Java: BAB + COMBAT|TOHIT + TOHIT.GRAPPLE; the port added STR');
    expect(t.pcstring('ATTACK.GRAPPLE.STAT'), '+0', reason: 'no stat line bonus to TOHIT.GRAPPLE here');
    expect(t.pcstring('ATTACK.RANGED.STAT'), '+0');
  });
}
