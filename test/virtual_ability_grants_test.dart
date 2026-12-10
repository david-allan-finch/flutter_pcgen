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

// FP-130: VIRTUAL ability grants (`ABILITY:<category>|VIRTUAL|<key>`) apply
// as Java applies them: Java's AbilityLst puts the grant in the object's
// AbilityList of that nature, and the abilities of every nature give their
// bonuses and grants (CNAbility). Before, only AUTOMATIC grants were walked,
// so the 3.5e familiar's "Master Granted / Companion ~ Cat" never gave its
// master Alertness (6 Dragon's Delve masters: Listen and Spot -2).
// Loaded from LST text through the real loader; nothing is saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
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
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp130_');
    File lst(String name, List<String> lines) =>
        File(p.join(tmp.path, name))..writeAsStringSync(lines.join('\n'));
    final files = <String, File>{
      'FILE_ABILITY_CATEGORY': lst('cats.lst', [
        'ABILITYCATEGORY:Internal\tCATEGORY:Internal\tVISIBLE:NO',
        'ABILITYCATEGORY:FEAT\tCATEGORY:FEAT',
      ]),
      'FILE_ABILITY': lst('abilities.lst', [
        'Master Granted / Companion ~ Cat\tCATEGORY:Internal\tTYPE:Familiar\tABILITY:FEAT|VIRTUAL|Alertness\tBONUS:SKILL|Move Silently|3',
        'Alertness\tCATEGORY:FEAT\tTYPE:General\tBONUS:SKILL|Listen,Spot|2',
        'Keen Nose\tCATEGORY:FEAT\tTYPE:Sense.Smell\tBONUS:SKILL|Survival|1',
        'Iron Will\tCATEGORY:FEAT\tTYPE:General\tBONUS:SKILL|Concentration|4',
        'Nimble\tCATEGORY:FEAT\tTYPE:General\tABILITY:FEAT|VIRTUAL|Iron Will\tBONUS:SKILL|Tumble|1',
      ]),
      'FILE_SKILL': lst('skills.lst', [
        'Move Silently\tKEYSTAT:DEX',
        'Listen\tKEYSTAT:WIS',
        'Spot\tKEYSTAT:WIS',
        'Survival\tKEYSTAT:WIS',
        'Concentration\tKEYSTAT:CON',
        'Tumble\tKEYSTAT:DEX',
      ]),
      'FILE_RACE': lst('races.lst', [
        'Hound Folk\tSIZE:M\tABILITY:FEAT|VIRTUAL|TYPE=Sense.Smell',
        'Plain Folk\tSIZE:M',
      ]),
      'FILE_TEMPLATE': lst('templates.lst', [
        'Watchful\tABILITY:FEAT|VIRTUAL|Alertness|PRERACE:1,Hound Folk',
      ]),
      'FILE_CLASS': lst('classes.lst', [
        'CLASS:Tumbler\tHD:6',
        '2\tABILITY:FEAT|VIRTUAL|Nimble',
      ]),
      'FILE_COMPANION_MOD': lst('mods.lst', [
        'MASTERBONUSRACE:Companion ~ Cat\tTYPE:Familiar\tABILITY:Internal|AUTOMATIC|Master Granted / Companion ~ Cat',
      ]),
    };
    final c = Campaign()..setName('FP130 Test');
    for (final e in files.entries) {
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, e.value.uri.toString()));
    }
    final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP130Mode');
    await loader.run();
    ds = loader.getDataSetFacade() as DataSet;
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  CharacterFacadeImpl master(List<Map<String, String>> companions) => CharacterFacadeImpl({
        'name': 'M',
        'gameMode': 'FP130Mode',
        'companions': [for (final c in companions) {...c, 'found': true}],
      })
        ..restoreFromDataset(ds)
        ..rebuildBonuses(ds);

  CharacterFacadeImpl read(List<String> lines) =>
      PCGCharacterIO.read(['PCGVERSION:2.0', 'CHARACTERNAME:V', ...lines].join('\n'), dataset: ds)
        ..rebuildBonuses(ds);

  int bonus(CharacterFacadeImpl c, String skill) => c.getSkillBonus(skill, skill).toInt();

  bool has(CharacterFacadeImpl c, String key) =>
      c.getShownGrantedAbilities().any((a) => a.getKeyName() == key);

  test("a cat familiar's mod: the Internal ability's VIRTUAL Alertness gives its master Listen and Spot +2", () {
    final m = master([{'name': 'Tibbs', 'type': 'Familiar', 'race': 'Companion ~ Cat'}]);
    expect(has(m, 'Alertness'), isTrue);
    expect([bonus(m, 'Listen'), bonus(m, 'Spot'), bonus(m, 'Move Silently')], [2, 2, 3]);
    expect(m.isVirtualGranted(m.getShownGrantedAbilities().firstWhere((a) => a.getKeyName() == 'Alertness')), isTrue);
    expect(m.isVirtualGranted(m.getShownGrantedAbilities().firstWhere((a) => a.getKeyName() == 'Master Granted / Companion ~ Cat')),
        isFalse, reason: 'that one is AUTOMATIC');
    final none = master(const []);
    expect([has(none, 'Alertness'), bonus(none, 'Listen')], [false, 0]);
  });

  test("a race's VIRTUAL TYPE= grant: every ability of those types", () {
    final c = read(['RACE:Hound Folk']);
    expect(has(c, 'Keen Nose'), isTrue);
    expect(bonus(c, 'Survival'), 1);
    expect(bonus(read(['RACE:Plain Folk']), 'Survival'), 0);
  });

  test("a template's VIRTUAL grant, only when its PRE passes", () {
    expect(bonus(read(['RACE:Hound Folk', 'TEMPLATESAPPLIED:[NAME:Watchful]']), 'Spot'), 2);
    expect(bonus(read(['RACE:Plain Folk', 'TEMPLATESAPPLIED:[NAME:Watchful]']), 'Spot'), 0, reason: 'PRERACE fails');
  });

  test("a class level line's VIRTUAL grant from that level, and what the granted ability grants VIRTUAL in turn", () {
    CharacterFacadeImpl tumbler(int level) => read([
          'RACE:Plain Folk',
          'CLASS:Tumbler|LEVEL:$level',
          for (var i = 1; i <= level; i++) 'CLASSABILITIESLEVEL:Tumbler=$i|HITPOINTS:3',
        ]);
    expect([bonus(tumbler(1), 'Tumble'), bonus(tumbler(1), 'Concentration')], [0, 0]);
    expect([bonus(tumbler(2), 'Tumble'), bonus(tumbler(2), 'Concentration')], [1, 4]);
  });
}
