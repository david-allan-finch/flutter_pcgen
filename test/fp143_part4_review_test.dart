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

// FP-143 part 4: the part 3 review notes N1-N6, each as Java:
// - N1: VISION and LANGBONUS .CLEAR.x ignore case (VisionType.getVisionType,
//   a CaseInsensitiveString; language references found without case);
// - N2: a .CLEAR.x vision Vision.getVision throws on fails the whole token
//   (VisionLst returns a failure, so nothing changes);
// - N3: equipment EDR fails when the game mode sets the EDR code control
//   (EdrToken, ControlUtilities.hasControlToken);
// - N4: the SPELLLIST / SKILLLIST count is a static FormulaFactory formula
//   with intValue() above 0: any number, not an expression (JEPFormula is
//   never static);
// - N5: class PRERACETYPE becomes a prerequisite only for a monster class
//   (PreracetypeToken.process);
// - N6: class DEITY names are kept as written (DeityToken), not trimmed.
// In memory and a temp folder only.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/integer_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  late Directory tmp;
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp143p4_'));
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  T load<T extends CDOMObject>(T obj, List<String> toks) {
    final f = File('${tmp.path}/s.lst')..writeAsStringSync('');
    final src = CampaignSourceEntry(Campaign(), Uri.file(f.path).toString());
    for (final t in toks) {
      GenericLoader<CDOMObject>(() => obj).processToken(RuntimeLoadContext(), obj, src, t);
    }
    return obj;
  }

  List<String> list(CDOMObject o, String key) => [...o.getSafeListFor(ListKey.getConstant<String>(key))];

  Future<DataSet> loadFiles(String mode, Map<String, List<String>> files) async {
    final c = Campaign()..setName('FP143P4 $mode');
    for (final e in files.entries) {
      final f = File(p.join(tmp.path, '$mode-${e.key}.lst'))..writeAsStringSync(e.value.join('\n'));
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, f.uri.toString()));
    }
    final loader = SourceFileLoader(_QuietDelegate(), [c], mode);
    await loader.run();
    return loader.getDataSetFacade() as DataSet;
  }

  group('N1: .CLEAR.x ignores case', () {
    test('VISION', () {
      expect(list(load(Ability()..setName('A'), ["VISION:Darkvision (60')|Low-Light", "VISION:.CLEAR.darkvision (60')"]), 'VISION_TYPES'),
          ['Low-Light']);
      expect(visionIdentity("darkVISION (60')"), visionIdentity("Darkvision (60')"));
    });
    test('LANGBONUS (a name and a TYPE.)', () {
      final c = load(PCClass()..setName('C'), ['LANGBONUS:Elven,Draconic,TYPE=Spoken', 'LANGBONUS:.CLEAR.elven,.CLEAR.type.spoken']);
      expect(list(c, 'LANG_BONUS'), ['Draconic']);
    });
  });

  group('N2: a bad .CLEAR.x vision fails the whole token', () {
    test('nothing removed and nothing added', () {
      for (final bad in ['Darkvision (60),x', "Darkvision 60')", "Dark'vision", "Darkvision (60')x", "Darkvision (6'0)", 'Darkvision ()',
        "Darkvision (sixty')"]) {
        expect(
            list(load(Ability()..setName('A'), ["VISION:Darkvision (60')", 'VISION:.CLEAR.Darkvision (60)|.CLEAR.$bad|Blindsense (30)']),
                'VISION_TYPES'),
            ["Darkvision (60')"],
            reason: bad);
      }
    });
    test("Java's accepted forms", () {
      for (final good in ["Darkvision (60')", 'Darkvision (60)', 'Darkvision', 'Darkvision (60+x)']) {
        expect(isValidVisionText(good), isTrue, reason: good);
      }
      expect(isValidVisionText("Darkvision ( 60')"), isFalse, reason: "Integer.parseInt(' 60') fails");
      expect(isValidVisionText('Dark,vision (60)'), isFalse, reason: 'a comma, else well formed');
      expect(isValidVisionText("Dark'vision (60)"), isFalse, reason: "a ' not just before the ')'");
    });
  });

  group('N3: EDR and the EDR code control', () {
    tearDown(() => GenericLoader.edrControlled = false);
    test('refused while the control is set', () {
      GenericLoader.edrControlled = true;
      final e = load(Equipment()..setName('E'), ['EDR:5']);
      expect(e.getInt(IntegerKey.edr), isNull);
    });
    test("the loader reads the game mode's control", () async {
      SystemCollections.addToGameModeList(GameMode('FP143EdrOn')..setCodeControl('EDR', 'EquipmentDR'));
      final on = await loadFiles('FP143EdrOn', {'FILE_EQUIP': ['Shield\tTYPE:Shield\tEDR:5']});
      expect(on.equipment.firstWhere((x) => x.getKeyName() == 'Shield').getInt(IntegerKey.edr), isNull);
      final off = await loadFiles('FP143EdrOff', {'FILE_EQUIP': ['Shield\tTYPE:Shield\tEDR:5']});
      expect(off.equipment.firstWhere((x) => x.getKeyName() == 'Shield').getInt(IntegerKey.edr), 5);
    });
  });

  test('N4: the count is any number with intValue() above 0, not an expression', () {
    for (final ok in ['2|Wizard', '+2|Wizard', '2.5|Wizard', '1.0|Wizard', '1e1|Wizard', '99999999999|Wizard']) {
      expect(classListChoiceValid(ok), isTrue, reason: ok);
    }
    for (final no in ['1+1|Wizard', '0.5|Wizard', '0|Wizard', '-1|Wizard', 'NaN|Wizard', 'x|Wizard']) {
      expect(classListChoiceValid(no), isFalse, reason: no);
    }
  });

  test('N5: class PRERACETYPE is a prerequisite of a monster class only, the last token', () async {
    final ds = await loadFiles('FP143Pre', {
      'FILE_CLASS': [
        'CLASS:Beast\tTYPE:Monster\tPRERACETYPE:Humanoid\tPRERACETYPE:Animal',
        'CLASS:Fighter\tTYPE:Base.PC\tPRERACETYPE:Humanoid',
      ],
    });
    List<String> pres(String k) => [
          for (final x in ds.findClass(k)!.getSafeListFor(ListKey.getConstant<ParsedPrereq>('PARSED_PREREQ')))
            '${x.type}:${x.raw}'
        ];
    expect(pres('Beast'), ['PRERACETYPE:Animal']);
    expect(pres('Fighter'), isEmpty, reason: 'Java: "is not a Monster, but used PRERACETYPE"');
  });

  test('N6: DEITY names as written', () {
    final c = load(PCClass()..setName('C'), ['DEITY:Pelor| Hextor']);
    expect(list(c, 'DEITY'), ['Pelor', ' Hextor']);
  });
}
