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

// FP-64: race leftovers on the port's own data/, as Java shows them:
//  1. a Dwarf moves 20 ft and a Halfling is Small (its AC has the +1 size);
//  2. a chosen subrace (3.5e Elf ~ Wood) gives its traits;
//  3/5. the abilities the character has from race and stats are listed
//     (abilities tab, sheet, ABILITYALL) and their VISION is the
//     character's (the 3.5e Dwarf's Darkvision comes from the stats'
//     Internal `Default`, on PREVARGTEQ:DarkvisionRange,1);
//     Pathfinder's racial traits, which were dropped because every
//     BONUS:VAR applied without its PREs (Dwarf_ReplaceVision was 1);
//  6. STAT.x.NOTEMP carries the racial change;
//  7. a new race drops the old race's languages.
//
// Run:  flutter test --tags compat --run-skipped test/compat/race_leftovers_compat_test.dart
// with USERPROFILE set to a test home folder. Runs inside guardedZone.
@Tags(['compat'])
library;

import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/game_mode_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/system/character_manager.dart';
import 'package:flutter_test/flutter_test.dart';

import 'compat_support.dart';

class _Seen {
  String size = '';
  Map<String, int> speeds = const {};
  List<String> vision = const [];
  String visionToken = '';
  String visionCount = '';
  List<String> forOutput = const [];
  List<String> forTab = const [];
  List<String> specialAbilities = [];
  Map<String, String> notemp = const {};
  int acLessDex = 0;
  Map<String, double> vars = const {};
  List<String> langs = const [];
  List<String> langsAfter = const [];
}

void main() {
  test('race leftovers: speed, size, subrace, granted abilities, vision, NOTEMP, languages', () async {
    final printed = <String>[], refused = <String>[];
    final seen = <String, _Seen>{};
    await guardedZone(printed: printed, refused: refused, () async {
      await GameModeFileLoader().run();
      await CampaignFileLoader().run();
      Future<DataSet> load(String key, String mode) async {
        final camp = Globals.getCampaignList().firstWhere((c) => c.getKeyName() == key);
        final l = SourceFileLoader(NullDelegate(), [camp], mode);
        await l.run();
        return l.getDataSetFacade() as DataSet;
      }

      void make(String label, DataSet ds, String race,
          {List<(String, String)> chosen = const [], String? thenRace}) {
        final c = CharacterManager.createNewCharacter(null, ds) as CharacterFacadeImpl
          ..restoreFromDataset(ds);
        try {
          for (final (cat, key) in chosen) {
            c.addSelectedAbility(cat, key);
          }
          c.setRace(ds.findRace(race)!);
          c.rebuildBonuses(ds);
          final s = seen[label] = _Seen();
          final j = c.toJson();
          s.size = j['raceSize'] as String? ?? '';
          s.speeds = Map<String, int>.from(j['raceSpeeds'] as Map? ?? const {});
          s.vision = c.getVisionTypes();
          final tok = PcgenTokenContext(c, ds);
          s.visionToken = tok.pcstring('VISION');
          s.visionCount = tok.pcvar('COUNT[VISION]').toInt().toString();
          s.forOutput = [
            for (final l in c.getShownGrantedByCategory(forOutput: true).values)
              for (final a in l) a.getKeyName()
          ];
          s.forTab = [
            for (final l in c.getShownGrantedByCategory(forOutput: false).values)
              for (final a in l) a.getKeyName()
          ];
          // Java's ABILITYALL (FP-70): visible ones, by output name.
          s.specialAbilities = [];
          for (var i = 0; i < 80; i++) {
            final name = tok.pcstring('ABILITYALL.Special Ability.VISIBLE.$i');
            if (name.isEmpty) break;
            s.specialAbilities.add(name);
          }
          s.notemp = {
            for (var i = 0; i < ds.stats.length; i++)
              ds.stats[i].getAbb(): '${tok.pcstring('STAT.$i.NOTEMP')}/${tok.pcstring('STAT.$i')}'
          };
          final dex = ds.stats.firstWhere((x) => x.getAbb() == 'DEX');
          s.acLessDex = c.getAC() - 10 - c.getModTotal(dex);
          s.vars = {
            for (final e in ((j['charVariables'] as Map?) ?? const {}).entries)
              if (e.key.toString().contains('Replace') || e.key.toString() == 'DarkvisionRange')
                e.key.toString(): (e.value as num).toDouble()
          };
          s.langs = ((j['languageKeys'] as List?) ?? const []).cast<String>().toList();
          if (thenRace != null) {
            c.setRace(ds.findRace(thenRace)!);
            c.rebuildBonuses(ds);
            s.langsAfter = ((c.toJson()['languageKeys'] as List?) ?? const []).cast<String>().toList();
          }
        } finally {
          CharacterManager.closeCharacter(c);
        }
      }

      final rsrd = await load('3.5 RSRD', '35e');
      make('35e Dwarf', rsrd, 'Dwarf', thenRace: 'Halfling');
      make('35e Human', rsrd, 'Human');
      make('35e Halfling', rsrd, 'Halfling');
      make('35e Elf', rsrd, 'Elf');
      make('35e Wood Elf', rsrd, 'Elf', chosen: [('Internal', 'Elf ~ Wood')]);
      final pf = await load('Pathfinder RPG Core Supplements', 'Pathfinder');
      make('PF Dwarf', pf, 'Dwarf');
      make('PF Elf', pf, 'Elf');
    });
    expect(refused, isEmpty, reason: 'the check touched a real user folder');
    for (final e in seen.entries) {
      final s = e.value;
      // ignore: avoid_print
      print('FP-64 ${e.key}: size=${s.size} speeds=${s.speeds} vision=${s.vision} '
          'VISION="${s.visionToken}" (${s.visionCount}) acLessDex=${s.acLessDex} vars=${s.vars}\n'
          '  output=${s.forOutput}\n  tab=${s.forTab}\n  SA=${s.specialAbilities}\n'
          '  notemp/total=${s.notemp}\n  langs=${s.langs} after=${s.langsAfter}');
    }

    // 1. Speed and size (Java: Dwarf 20 ft, Halfling Small with +1 size AC).
    expect(seen['35e Dwarf']!.speeds, {'Walk': 20});
    expect(seen['35e Dwarf']!.size, 'M');
    expect(seen['35e Halfling']!.speeds, {'Walk': 20});
    expect(seen['35e Halfling']!.size, 'S');
    expect(seen['35e Halfling']!.acLessDex, 1);
    expect(seen['35e Human']!.acLessDex, 0);
    expect(seen['35e Human']!.speeds, {'Walk': 30});
    expect(seen['PF Dwarf']!.speeds, {'Walk': 20});

    // 5. VISION: the 3.5e Dwarf's Darkvision from Default, worked out to 60'.
    expect(seen['35e Dwarf']!.vision, contains("Darkvision (60')"));
    // The export writes Java's VisionToken form, in the game mode's unit.
    expect(seen['35e Dwarf']!.visionToken, contains('Darkvision (60 ft.)'));
    expect(seen['35e Dwarf']!.visionCount, isNot('0'));
    expect(seen['35e Human']!.vision.where((v) => v.startsWith('Darkvision')), isEmpty);
    expect(seen['PF Dwarf']!.vision, contains("Darkvision (60')"));
    expect(seen['PF Elf']!.vision, contains('Low-Light Vision'));

    // Pathfinder's Replace variables stay 0 without an alternate trait, so
    // the racial traits are granted.
    expect(seen['PF Dwarf']!.vars['Dwarf_ReplaceVision'] ?? 0, 0);
    expect(seen['PF Dwarf']!.forTab, containsAll(['Dwarf ~ Vision', 'Dwarf ~ Hardy', 'Dwarf ~ Stability']));

    // 3. Shown where Java shows them: the tab (DISPLAY), the sheet and
    // export (EXPORT); hidden and Internal ones nowhere.
    expect(seen['35e Dwarf']!.forTab, contains('Dwarf ~ Darkvision'));
    expect(seen['35e Dwarf']!.forTab, isNot(contains('Dwarf Racial Traits')));
    expect(seen['35e Dwarf']!.forOutput, contains('Dwarf Racial Traits'));
    expect(seen['35e Dwarf']!.forOutput, isNot(contains('Dwarf ~ Darkvision')));
    expect(seen['35e Dwarf']!.specialAbilities, contains('Dwarf Racial Traits'));
    expect(seen['35e Dwarf']!.forTab, isNot(contains('Default')));
    // A Human has no senses (Default's Low-Light Vision is on a PREMULT of
    // two PREVARs, which was cut at its commas and passed).
    expect(seen['35e Human']!.vision, isEmpty);
    expect(seen['35e Human']!.visionToken, '');
    expect(seen['35e Elf']!.vision, ['Low-Light']);
    // Pathfinder's Default: no Mindless Traits for a PC (PRECHARACTERTYPE),
    // no Totem-Bonded Companion Enlargement (both PREVAR pairs) and no
    // Ability Damaged text (PREMULT of PREVARs).
    for (final name in ['Immunity to Mind-Affecting Effects', 'Totem-Bonded Companion Enlargement',
        'Ability Damaged Output Text', 'Ability Penalized Output Text']) {
      expect([...seen['PF Dwarf']!.forTab, ...seen['PF Dwarf']!.forOutput], isNot(contains(name)));
    }
    // FP-68: PRECLASS judged as Java (no pass for a character with no
    // levels): no Touch Attack (Ray) for a PF Dwarf or Elf with no class.
    for (final r in ['PF Dwarf', 'PF Elf']) {
      expect([...seen[r]!.forTab, ...seen[r]!.forOutput], isNot(contains('Touch Attack (Ray)')), reason: r);
    }
    // PRESPELL judged: a Human who knows no spells has no Spiritual Weapon.
    expect([...seen['35e Human']!.forTab, ...seen['35e Human']!.forOutput],
        isNot(contains('Spiritual Weapon')));

    // 2. The chosen subrace gives its traits (Elf ~ Wood grants them; the
    // High Elf default is not granted).
    expect([...seen['35e Wood Elf']!.forTab, ...seen['35e Wood Elf']!.forOutput],
        contains('Elf ~ Low-Light Vision'));

    // 6. NOTEMP carries the racial change: the Dwarf's CON is 12 there, as
    // in the total (no temporary bonuses).
    expect(seen['35e Dwarf']!.notemp['CON'], '12/12');
    expect(seen['35e Dwarf']!.notemp['CHA'], '8/8');

    // 7. A Dwarf turned Halfling speaks no Dwarven.
    expect(seen['35e Dwarf']!.langs, contains('Dwarven'));
    expect(seen['35e Dwarf']!.langsAfter, isNot(contains('Dwarven')));
    expect(seen['35e Dwarf']!.langsAfter, contains('Halfling'));
  }, timeout: const Timeout(Duration(minutes: 8)));
}
