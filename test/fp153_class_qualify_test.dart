// FP-153 app check A3: "Qualified" on the Class tab refuses the monster
// classes the character's race type does not allow, as Java. Every monster
// class has PRERACETYPE:x (Java PreracetypeToken: one key, operand 1), and
// PreRaceTypeTester passes it when x is the race type (RACETYPE, any case) or
// one of the critter types (the race's TYPE, "Humanoid" with no race; exact).
// Before, a value with no count passed: 28 monster classes counted as
// qualified with no race. A tiny data set from LST text in a temp folder;
// nothing is saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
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
    tmp = Directory.systemTemp.createTempSync('fp153q_');
    final c = Campaign()..setName('FP153Q Test');
    void file(String key, List<String> lines) {
      final f = File(p.join(tmp.path, '$key.lst'))..writeAsStringSync(lines.join('\n'));
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(key), CampaignSourceEntry(c, f.uri.toString()));
    }

    file('FILE_RACE', [
      'Beholder\tSIZE:L\tTYPE:Aberration',
      'Odd Thing\tSIZE:M\tTYPE:Outsider\tRACETYPE:ABERRATION',
      'Dwarf\tSIZE:M\tTYPE:Humanoid',
    ]);
    // As ur_classes.lst: the PRE on a line of its own.
    file('FILE_CLASS', [
      'CLASS:Aberration\tHD:8\tTYPE:Monster\tMAXLEVEL:NOLIMIT',
      'CLASS:Aberration\tPRERACETYPE:Aberration',
      'CLASS:Humanoid\tHD:8\tTYPE:Monster\tMAXLEVEL:NOLIMIT',
      'CLASS:Humanoid\t!PRECLASS:1,Humanoid (Will)=1\tPRERACETYPE:Humanoid',
      'CLASS:Fighter\tHD:10\tTYPE:Base.PC',
    ]);
    final l = SourceFileLoader(_QuietDelegate(), [c], 'FP153QMode');
    await l.run();
    ds = l.getDataSetFacade()!;
  });
  tearDownAll(() {
    currentCharacter.value = null;
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  Map<String, bool> qualified({String? race}) {
    final ch = CharacterFacadeImpl({'name': 'T', 'gameMode': 'FP153QMode', 'raceKey': ?race})
      ..restoreFromDataset(ds)
      ..rebuildBonuses(ds);
    return {for (final k in ds.classes) k.getKeyName(): ch.isQualifiedForClass(k)};
  }

  test('no race: Humanoid (the critter type with no race) and Fighter, not Aberration', () {
    expect(qualified(), {'Aberration': false, 'Humanoid': true, 'Fighter': true});
  });

  test("the race's TYPE: Beholder takes Aberration, not Humanoid; Dwarf the reverse", () {
    expect(qualified(race: 'Beholder'), {'Aberration': true, 'Humanoid': false, 'Fighter': true});
    expect(qualified(race: 'Dwarf'), {'Aberration': false, 'Humanoid': true, 'Fighter': true});
  });

  test('RACETYPE matches in any case (Java equalsIgnoreCase)', () {
    expect(qualified(race: 'Odd Thing')['Aberration'], isTrue);
    expect(qualified(race: 'Odd Thing')['Humanoid'], isFalse);
  });
}
