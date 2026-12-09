// FP-151: ACHECK:NONPROF (3e SRD Ride, Darwin's World, Deadlands) as Java's
// SkillArmorCheck.NONPROF: the armour check penalty of only the equipped
// armour and shields the character is not proficient with
// (useEquipment: !isProficientWith), and no load part (calculateMin 0).
// Before, the kind was not known: no penalty.
// A tiny data set from LST text in a temp folder; nothing is saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/settings_handler.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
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
    // FP-200: the mode has the rule, as every d20 rules.lst (Java's
    // checkRule is false for a rule the mode lacks).
    SystemCollections.addToGameModeList(GameMode('FP151NMode')..ruleDefaults['SYS_WTPSK'] = true);
    SettingsHandler.setRuleCheck('SYS_WTPSK', true);
    tmp = Directory.systemTemp.createTempSync('fp151n_');
    final c = Campaign()..setName('FP151N Test');
    void file(String key, List<String> lines) {
      final f = File(p.join(tmp.path, '$key.lst'))..writeAsStringSync(lines.join('\n'));
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(key), CampaignSourceEntry(c, f.uri.toString()));
    }

    file('FILE_STAT', ['Dexterity\tSORTKEY:2\tABB:DEX\tKEY:DEX\tSTATMOD:floor(SCORE/2)-5']);
    file('FILE_RACE', ['Rider\tSIZE:M\tMOVE:Walk,30\tAUTO:ARMORPROF|Leather']);
    file('FILE_EQUIP', [
      'Leather\tTYPE:Armor.Light.Suit\tPROFICIENCY:ARMOR|Leather\tACCHECK:-1\tBONUS:COMBAT|AC|2|TYPE=Armor',
      'Plate\tTYPE:Armor.Heavy.Suit\tPROFICIENCY:ARMOR|Plate\tACCHECK:-6\tBONUS:COMBAT|AC|8|TYPE=Armor',
    ]);
    file('FILE_SKILL', [
      'Ride\tKEYSTAT:DEX\tUSEUNTRAINED:YES\tACHECK:NONPROF',
      'Climb\tKEYSTAT:DEX\tUSEUNTRAINED:YES\tACHECK:YES',
    ]);
    final l = SourceFileLoader(_QuietDelegate(), [c], 'FP151NMode');
    await l.run();
    ds = l.getDataSetFacade()!;
  });
  tearDownAll(() {
    currentCharacter.value = null;
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  CharacterFacadeImpl character() => CharacterFacadeImpl({
        'name': 'T',
        'gameMode': 'FP151NMode',
        'raceKey': 'Rider',
        'statScores': {'DEX': 10},
        'gear': [
          for (final n in ['Leather', 'Plate']) {'name': n, 'key': n, 'qty': 1, 'weight': 1.0, 'cost': 1.0},
        ],
      })
        ..restoreFromDataset(ds)
        ..rebuildBonuses(ds);

  dynamic skill(String k) => ds.skills.firstWhere((s) => s.getKeyName() == k);

  test('proficient armour: no NONPROF penalty; YES still takes it', () {
    final c = character()..equipItem('Armor', 'Leather');
    expect(c.isProficientWithArmor(ds.equipment.firstWhere((e) => e.getKeyName() == 'Leather')), isTrue);
    expect(c.getSkillArmorCheck(skill('Ride')), 0);
    expect(c.getSkillArmorCheck(skill('Climb')), -1);
  });

  test('armour the character is not proficient with: its penalty', () {
    final c = character()..equipItem('Armor', 'Plate');
    expect(c.getSkillArmorCheck(skill('Ride')), -6);
    expect(c.getSkillArmorCheck(skill('Climb')), -6);
    expect(c.getSkillModifier(skill('Ride')), -6);
  });

  test('nothing worn: 0', () {
    expect(character().getSkillArmorCheck(skill('Ride')), 0);
  });
}
