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

// FP-143 part 3: SPELLLIST and SKILLLIST on a class line, as Java's
// SpelllistToken / SkilllistToken: "count|list|list" is one choice, the last
// token wins, and a token Java refuses is dropped. The inputs are Java's
// SpellListTokenTest and SkillListTokenTest's. In memory and a temp folder
// only.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tmp;
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp143cl_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test("Java's refused SPELLLIST / SKILLLIST values are refused", () {
    for (final v in [
      'String', '1', '1|', '|TestWP1', '1||TestWP1', 'NaN|TestWP1', 'x|TestWP1|TestWP2', '1|TYPE=Test',
      '|TestWP1|TestWP2', '1|TestWP1|', '0|TestWP1', '-1|TestWP1|TestWP2', '1|TestWP2||TestWP1',
      '1|ALL|TestWP1', '1|TestWP1|ALL', '1|TestWP3|ALL', '',
    ]) {
      expect(classListChoiceValid(v), isFalse, reason: v);
    }
  });

  test("Java's accepted values are kept", () {
    for (final v in [
      '1|String', '1|DOMAIN.String', '1|TestWP1.TestWP2', '1|ALL', '1|TestWP1|TestWP2',
      '1|DOMAIN.TestWP1', '2|TestWP1|TestWP2|DOMAIN.AestWP3',
    ]) {
      expect(classListChoiceValid(v), isTrue, reason: v);
    }
  });

  test('on a class: the last good token wins; a refused one changes nothing', () {
    final f = File('${tmp.path}/c.lst')..writeAsStringSync('');
    final src = CampaignSourceEntry(Campaign(), Uri.file(f.path).toString());
    final cls = PCClass()..setName('Bard');
    for (final t in [
      'SPELLLIST:1|Wizard',
      'SPELLLIST:2|Cleric|DOMAIN.Sun',
      'SPELLLIST:0|Druid',
      'SKILLLIST:1|Rogue',
      'SKILLLIST:1|Fighter|ALL',
    ]) {
      GenericLoader<CDOMObject>(() => cls).processToken(RuntimeLoadContext(), cls, src, t);
    }
    expect(cls.getObject(CDOMObjectKey.getConstant<String>('SPELLLIST_CHOICE_TEXT')), '2|Cleric|DOMAIN.Sun');
    expect(cls.getObject(CDOMObjectKey.getConstant<String>('SKILLLIST_CHOICE_TEXT')), '1|Rogue');
  });
}
