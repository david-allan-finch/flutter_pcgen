// FP-75: stat totals as Java's StatCalcFacet.getTotalStatFor: the stored
// score (STAT:x|SCORE:n) plus the BONUS:STAT bonuses. A PCG's
// CLASSABILITIESLEVEL ...|PRESTAT:CHA=1 entries are Java's PCLevelInfo
// history of level-up changes, already in the score; the port added them
// again (35e_Bard: DEX 12 → 14, CHA 15 → 20). Each entry is written back as
// read. Tiny data in a temp folder, no game mode, nothing saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _mode = 'FP75U';

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

const _files = <String, String>{
  'FILE_STAT': '''
Strength\tSORTKEY:1\tABB:STR\tKEY:STR\tSTATMOD:floor(SCORE/2)-5
Dexterity\tSORTKEY:2\tABB:DEX\tKEY:DEX\tSTATMOD:floor(SCORE/2)-5
Constitution\tSORTKEY:3\tABB:CON\tKEY:CON\tSTATMOD:floor(SCORE/2)-5
Intelligence\tSORTKEY:4\tABB:INT\tKEY:INT\tSTATMOD:floor(SCORE/2)-5
Wisdom\tSORTKEY:5\tABB:WIS\tKEY:WIS\tSTATMOD:floor(SCORE/2)-5
Charisma\tSORTKEY:6\tABB:CHA\tKEY:CHA\tSTATMOD:floor(SCORE/2)-5
''',
  'FILE_RACE': '''
Stoutling\tSIZE:M\tMOVE:Walk,20\tBONUS:STAT|CHA|-2
''',
  'FILE_CLASS': '''
CLASS:Bard\tHD:6\tTYPE:Base.PC
''',
};

const _pcg = [
  'PCGVERSION:2.0',
  'CHARACTERNAME:Stat Test',
  'STAT:STR|SCORE:10',
  'STAT:DEX|SCORE:12',
  'STAT:CHA|SCORE:15',
  'RACE:Stoutling',
  'CLASS:Bard|LEVEL:4',
  'CLASSABILITIESLEVEL:Bard=1|HITPOINTS:6|SKILLSGAINED:0|SKILLSREMAINING:0',
  'CLASSABILITIESLEVEL:Bard=2|HITPOINTS:1|SKILLSGAINED:0|SKILLSREMAINING:0',
  'CLASSABILITIESLEVEL:Bard=3|HITPOINTS:4|SKILLSGAINED:0|SKILLSREMAINING:0',
  'CLASSABILITIESLEVEL:Bard=4|HITPOINTS:2|PRESTAT:CHA=1|PRESTAT:CHA=4|PRESTAT:DEX=2|SKILLSGAINED:0|SKILLSREMAINING:0',
];

void main() {
  late Directory tmp;
  late DataSet ds;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('fp75_unit_');
    final c = Campaign()
      ..setName('FP75 Unit')
      ..setKeyName('FP75 Unit');
    c.addToListFor(ListKey.getConstant<String>('GAMEMODES'), _mode);
    var n = 0;
    for (final e in _files.entries) {
      final f = File(p.join(tmp.path, 'f${n++}.lst'))..writeAsStringSync(e.value);
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key),
          CampaignSourceEntry(c, f.uri.toString()));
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

  CharacterFacadeImpl load() => PCGCharacterIO.read(_pcg.join('\n'), dataset: ds)..restoreFromDataset(ds);
  PcgenTokenContext sheet() => PcgenTokenContext(load(), ds);

  test('level-up history (PRESTAT) is not added again: score + BONUS:STAT, as Java', () {
    final t = sheet();
    // DEX: 12 stored, PRESTAT:DEX=2 is history → 12 (was 14).
    expect(t.pcstring('STAT.1'), '12');
    expect(t.pcstring('STAT.1.MOD'), '+1');
    // CHA: 15 stored, race -2 → 13 (was 15 + 1 + 4 - 2 = 18).
    expect(t.pcstring('STAT.5'), '13');
    for (final col in ['NOTEMP', 'NOEQUIP', 'NOTEMP.NOEQUIP']) {
      expect(t.pcstring('STAT.5.$col'), '13', reason: col);
    }
    expect(t.pcstring('STAT.5.MOD.NOTEMP.NOEQUIP'), '+1');
    expect(t.pcstring('STAT.0'), '10');
  });

  test('each PRESTAT entry is written back as read (not summed)', () {
    final out = PCGCharacterIO.write(load()).split(RegExp(r'\r?\n'));
    expect(out.where((l) => l.startsWith('CLASSABILITIESLEVEL:Bard=4')).single,
        contains('|PRESTAT:CHA=1|PRESTAT:CHA=4|PRESTAT:DEX=2|'));
  });
}
