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

// FP-206: two Java fidelity fixes (pcgen-java 798dca368e).
//  (a) the game mode's stat range comes from STARTSTATMAX / STARTSTATMIN
//      (plugin/lsttokens/gamemode/StartStatMaxToken.java 34,
//      StartStatMinToken.java 34); STATMAX / STATMIN are not Java tokens.
//  (b) AbilityLoader 57 sets SOURCE_CAMPAIGN on every line, so an ability
//      in a file with no SOURCE header shows its campaign's source and
//      publisher.
// The .lst files are written to a temp folder; nothing else is touched.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/source_format.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/persistence/lst/ability_category_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/ability_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/game_mode_loader.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_test/flutter_test.dart';

late Directory tmp;
var fileNo = 0;

Campaign campaign(String long, String short, String publisher) => Campaign()
  ..putString(StringKey.sourceLong, long)
  ..putString(StringKey.sourceShort, short)
  ..putString(StringKey.pubNameLong, publisher);

CampaignSourceEntry entry(Campaign c, String text) {
  final f = File('${tmp.path}/f${fileNo++}.lst')..writeAsStringSync(text);
  return CampaignSourceEntry(c, Uri.file(f.path).toString());
}

Future<Ability> loadOne(List<CampaignSourceEntry> files, String key) async {
  final ctx = RuntimeLoadContext();
  await AbilityLoader().loadLstFiles(ctx, files);
  return ctx.getReferenceContext().getAllConstructed<Ability>(Ability).firstWhere((a) => a.getKeyName() == key);
}

void main() {
  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('fp206_test_');
    AbilityCategoryLoader().parseLine(null, 'ABILITYCATEGORY:FEAT\tCATEGORY:FEAT\tPLURAL:Feats', Uri());
  });
  tearDownAll(() => tmp.deleteSync(recursive: true));

  group('(a) the stat range tokens', () {
    void line(GameMode gm, String l) => GameModeLoader.parseMiscGameInfoLine(gm, l, Uri.parse('file:///miscinfo.lst'), 1);

    test('STARTSTATMAX / STARTSTATMIN set the range', () {
      final gm = GameMode('t');
      expect((gm.getStatMin(), gm.getStatMax()), (3, 18), reason: "Java GameMode's defaults");
      line(gm, 'STARTSTATMAX:25');
      line(gm, 'STARTSTATMIN:1');
      expect((gm.getStatMin(), gm.getStatMax()), (1, 25));
      line(gm, 'STARTSTATMAX:many');
      expect(gm.getStatMax(), 25, reason: 'not a number: Java returns false and keeps the value');
    });

    test('STATMAX / STATMIN are not Java tokens and change nothing', () {
      final gm = GameMode('t');
      line(gm, 'STATMAX:30');
      line(gm, 'STATMIN:5');
      expect((gm.getStatMin(), gm.getStatMax()), (3, 18));
    });
  });

  group('(b) an ability carries its campaign', () {
    test('a file with no SOURCE header: the source and publisher come from the campaign', () async {
      final c = campaign('Book of Feats', 'BoF', 'Some Press');
      final a = await loadOne([entry(c, 'Power Feat\tCATEGORY:FEAT\tTYPE:General\tSOURCEPAGE:p.12\n')], 'Power Feat');
      expect(identical(a.getObject<dynamic>(CDOMObjectKey.sourceCampaign), c), isTrue);
      expect(SourceFormat.getFormattedString(a, SourceFormat.long_, true), 'Some Press - Book of Feats, p.12');
      expect(SourceFormat.formatShort(a, 8), 'BoF');
    });

    test('a .MOD line sets the campaign of its own file, as Java', () async {
      final c1 = campaign('First Book', 'B1', 'P1');
      final c2 = campaign('Second Book', 'B2', 'P2');
      final a = await loadOne([
        entry(c1, 'Moved Feat\tCATEGORY:FEAT\tTYPE:General\n'),
        entry(c2, 'CATEGORY=FEAT|Moved Feat.MOD\tTYPE:Extra\n'),
      ], 'Moved Feat');
      expect(a.isType('Extra'), isTrue, reason: 'the .MOD was applied');
      expect(identical(a.getObject<dynamic>(CDOMObjectKey.sourceCampaign), c2), isTrue);
    });
  });
}
