// FP-10: PCG writer basics. Each tag group is read, written and read again,
// and the written line is compared with the form Java's PCGVer2Creator uses.
// Everything here is in memory: no file is read or written.

import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_test/flutter_test.dart';

/// The lines of [text] that start with `TAG:` for one of [tags], in order.
List<String> linesFor(String text, Iterable<String> tags) => text
    .split('\n')
    .map((l) => l.trimRight())
    .where((l) => tags.any((t) => l.startsWith('$t:')))
    .toList();

String roundTrip(String pcg) => PCGCharacterIO.write(PCGCharacterIO.read(pcg));

/// [text] without the port's own FLUTTERPCG_* lines (save counter, time).
String withoutPortLines(String text) =>
    text.split('\n').where((l) => !l.startsWith('FLUTTERPCG_')).join('\n');

const header = 'PCGVERSION:2.0\n\n# System Information\nGAMEMODE:35e\n';

void main() {
  group('settings tags are written back as read', () {
    // Java form: PCGVer2Creator appendRollMethodLine, appendPurchasePointsLine,
    // appendCharacterTypeLine, appendPreviewSheetLine, appendPoolPointsLine,
    // appendAutoSpellsLine, appendUseHigherSpellSlotsLines,
    // appendLoadCompanionLine, appendUseTempModsLine, appendAutoSortLines,
    // appendSkillFilterLine, appendGearCostSizeLines, appendRegionLine,
    // appendFeatPoolLine (FEATPOOL), appendAgeSetLine (AGESET).
    const settings = [
      'ROLLMETHOD:0|EXPRESSION:0',
      'PURCHASEPOINTS:Y|TYPE:High Fantasy',
      'CHARACTERTYPE:NPC',
      'PREVIEWSHEET:Spells.htm.ftl',
      'POOLPOINTS:25',
      'POOLPOINTSAVAIL:3',
      'AUTOSPELLS:N',
      'USEHIGHERKNOWN:Y',
      'USEHIGHERPREPPED:Y',
      'LOADCOMPANIONS:Y',
      'USETEMPMODS:N',
      'SKILLSOUTPUTORDER:2',
      'SKILLFILTER:4',
      'IGNORECOST:Y',
      'ALLOWDEBT:Y',
      'AUTORESIZEGEAR:N',
      'REGION:Cormyr',
      'FEATPOOL:2.0',
      'AGESET:0:1:0:1:0:0:0:0:0:0',
    ];
    final tags = settings.map((s) => s.substring(0, s.indexOf(':')));

    test('every value survives a round trip', () {
      final out = roundTrip('$header${settings.join('\n')}\n');
      expect(linesFor(out, tags).toSet(), settings.toSet());
    });

    test('a second round trip changes nothing', () {
      final once = roundTrip('$header${settings.join('\n')}\n');
      expect(withoutPortLines(roundTrip(once)), withoutPortLines(once));
    });

    test('system settings come in Java order', () {
      final out = roundTrip('$header${settings.join('\n')}\n');
      const order = [
        'ROLLMETHOD', 'PURCHASEPOINTS', 'CHARACTERTYPE', 'PREVIEWSHEET',
        'POOLPOINTS', 'POOLPOINTSAVAIL', 'GAMEMODE', 'AUTOSPELLS',
        'USEHIGHERKNOWN', 'USEHIGHERPREPPED', 'LOADCOMPANIONS', 'USETEMPMODS',
        'SKILLSOUTPUTORDER', 'SKILLFILTER', 'IGNORECOST', 'ALLOWDEBT',
        'AUTORESIZEGEAR',
      ];
      final got = linesFor(out, order).map((l) => l.substring(0, l.indexOf(':'))).toList();
      expect(got, order);
    });

    test('a new character gets the old defaults', () {
      final out = roundTrip(header);
      for (final e in PCGCharacterIO.settingDefaults.entries) {
        expect(linesFor(out, [e.key]), ['${e.key}:${e.value}'], reason: e.key);
      }
    });
  });

  group('the read fall-through is fixed', () {
    test('VERSION, ROLLMETHOD, PURCHASEPOINTS and POOLPOINTS* do not set the game mode', () {
      const pcg = 'PCGVERSION:2.0\nGAMEMODE:Pathfinder\nVERSION:6.09.08.RC1\n'
          'ROLLMETHOD:0|EXPRESSION:0\nPURCHASEPOINTS:N\nPOOLPOINTS:0\nPOOLPOINTSAVAIL:0\n';
      final c = PCGCharacterIO.read(pcg);
      expect(c.toJson()['gameMode'], 'Pathfinder');
      expect(linesFor(PCGCharacterIO.write(c), ['GAMEMODE']), ['GAMEMODE:Pathfinder']);
    });

    test('settings after GAMEMODE do not overwrite it', () {
      const pcg = 'PCGVERSION:2.0\nVERSION:6.09.08.RC1\nGAMEMODE:Pathfinder\n'
          'ROLLMETHOD:0|EXPRESSION:0\nPOOLPOINTSAVAIL:0\n';
      expect(PCGCharacterIO.read(pcg).toJson()['gameMode'], 'Pathfinder');
    });

    test('settings no longer feed the equipment-set id', () {
      // Before FP-10 every settings line from TABLABEL to SKILLFILTER set
      // calcEquipSet, so the last of them (e.g. SKILLFILTER:4) became the
      // active equipment set id.
      const pcg = '${header}CALCEQUIPSET:0.1\nSKILLFILTER:4\nCHARACTERTYPE:PC\n';
      final c = PCGCharacterIO.read(pcg);
      expect(c.toJson()['pcgSettings'], {'SKILLFILTER': '4', 'CHARACTERTYPE': 'PC'});
    });
  });

  group('tags Java 6.09 does not have', () {
    test('TABLABEL, AUTOSORTGEAR and SUPPRESSBIOFIELDS are read and not written', () {
      final out = roundTrip('${header}TABLABEL:0\nAUTOSORTGEAR:Y\nSUPPRESSBIOFIELDS:\n');
      expect(linesFor(out, ['TABLABEL', 'AUTOSORTGEAR', 'SUPPRESSBIOFIELDS']), isEmpty);
    });
  });
}
