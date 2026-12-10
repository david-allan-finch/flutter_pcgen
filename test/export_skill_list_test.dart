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

// FP-56: the output sheet's skills follow the character, as Java's export
// (pcgen-java 798dca368e): COUNT[SKILLS] (PCCountSkillsTermEvaluator) and
// SKILL.n (SkillToken) use the character's skill set (SkillFacet: skills
// with ranks, and with a class the usable-untrained ones), visible on
// export, kept by includeSkill for the SKILLFILTER; SKILL.n in output
// order, without those set to -1; a bare SKILL.n is the qualified name.
// Before FP-56 COUNT[SKILLS] counted the whole data set (empty rows), and
// SKILL.n alone wrote ''. In memory only: nothing is saved.

import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/skill.dart';
import 'package:flutter_pcgen/src/io/freemarker/pcgen_token_api.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_test/flutter_test.dart';

Skill skill(String name, {bool untrained = true, bool exclusive = false, String? visible}) {
  final s = Skill()..setName(name);
  s.putObject(CDOMObjectKey.getConstant<bool>('USE_UNTRAINED', defaultValue: true), untrained);
  s.putObject(CDOMObjectKey.getConstant<bool>('EXCLUSIVE', defaultValue: false), exclusive);
  if (visible != null) s.putObject(CDOMObjectKey.getConstant<String>('VISIBLE'), visible);
  return s;
}

DataSet dataset() => DataSet()
  ..addSkill(skill('Climb'))
  ..addSkill(skill('Open Lock', untrained: false))
  ..addSkill(skill('Tumble', untrained: false))
  ..addSkill(skill('Hidden Lore', visible: 'DISPLAY'))
  ..addSkill(skill('Secret Art', exclusive: true))
  ..addSkill(skill('Speak Language', untrained: false))
  ..addSkill(skill('Swim'));

PcgenTokenContext sheet({String filter = '', bool withClass = true, String swimOrder = '0'}) {
  final ds = dataset();
  final text = [
    'PCGVERSION:2.0',
    'CHARACTERNAME:Skill Test',
    if (filter.isNotEmpty) 'SKILLFILTER:$filter',
    if (withClass) 'CLASS:Fighter|LEVEL:1',
    'SKILL:Tumble|OUTPUTORDER:1|CLASSBOUGHT:[CLASS:Fighter|RANKS:2.0|COST:1|CLASSSKILL:Y]',
    'SKILL:Speak Language|OUTPUTORDER:2|CLASSBOUGHT:[CLASS:Fighter|RANKS:2.0|COST:2|CLASSSKILL:N]|ASSOCIATEDDATA:Sylvan|ASSOCIATEDDATA:Elven',
    'SKILL:Swim|OUTPUTORDER:$swimOrder|',
  ].join('\n');
  final c = PCGCharacterIO.read(text, dataset: ds)..restoreFromDataset(ds);
  return PcgenTokenContext(c, ds);
}

List<String> rows(PcgenTokenContext t) => [
      for (var i = 0; i < t.pcvar('COUNT[SKILLS]').toInt(); i++) t.pcstring('SKILL.$i'),
    ];

void main() {
  test('the character\'s skills: ranks, usable untrained, visible on export, not exclusive', () {
    final t = sheet();
    // Not Open Lock (trained only, no ranks), Hidden Lore (DISPLAY),
    // Secret Art (exclusive, not a class skill).
    expect(t.pcvar('COUNT[SKILLS]'), 4);
    expect(rows(t), ['Tumble', 'Speak Language(Elven, Sylvan)', 'Climb', 'Swim'],
        reason: 'OUTPUTORDER first (unset or 0 last), then by name; the choices sorted');
    expect(t.pcstring('SKILL.4'), '');
    expect(t.pcstring('SKILL.0.NAME'), 'Tumble');
  });

  test('without a class only the skills with ranks are the character\'s', () {
    expect(rows(sheet(withClass: false)), ['Tumble', 'Speak Language(Elven, Sylvan)']);
  });

  test('SKILLFILTER: 0 Ranks, 3 All', () {
    expect(rows(sheet(filter: '0')), ['Tumble', 'Speak Language(Elven, Sylvan)']);
    expect(sheet(filter: '3').pcvar('COUNT[SKILLS]'), 4);
  });

  test('OUTPUTORDER -1 hides a skill from SKILL.n; COUNT[SKILLS] still counts it, as Java', () {
    final t = sheet(swimOrder: '-1');
    expect(t.pcvar('COUNT[SKILLS]'), 4);
    expect(rows(t).take(3), ['Tumble', 'Speak Language(Elven, Sylvan)', 'Climb']);
    expect(t.pcstring('SKILL.3'), '');
  });
}
