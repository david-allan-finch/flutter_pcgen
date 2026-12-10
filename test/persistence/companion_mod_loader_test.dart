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

// FP-19: the COMPANIONMOD loader reads its lines as Java's
// CompanionModLoader and plugin.lsttokens.companionmod do (pcgen-java
// 798dca368e): the TYPE: names the companion list, the nine COMPANIONMOD
// tokens are stored on the CompanionMod, and any other token is a global
// token, as on other objects. The .lst files are written to a temp folder.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/integer_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/character/companion_mod.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/companion_mod_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/load_drop_report.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';

late Directory tmp;
var fileNo = 0;

typedef Loaded = ({List<CompanionMod> mods, List<String> logs, List<String> drops});

/// Loads [text] as a companion mod file, with a Druid class already loaded
/// (Java loads classes before companion mods).
Future<Loaded> load(String text) async {
  final f = File('${tmp.path}/m${fileNo++}.lst')..writeAsStringSync(text);
  final logs = <String>[], drops = <String>[];
  final sub = Logger.root.onRecord.where((r) => r.level >= Level.WARNING).listen((r) => logs.add(r.message));
  final before = LoadDropReport.listener;
  LoadDropReport.listener = (kind, detail) => drops.add('$kind: $detail');
  final ctx = RuntimeLoadContext();
  ctx.getReferenceContext().register(PCClass()..setName('Druid'));
  try {
    await CompanionModLoader().loadLstFiles(ctx, [CampaignSourceEntry(Campaign(), Uri.file(f.path).toString())]);
  } finally {
    LoadDropReport.listener = before;
  }
  await Future<void>.delayed(Duration.zero);
  await sub.cancel();
  return (mods: ctx.getReferenceContext().getAllConstructed<CompanionMod>(CompanionMod), logs: logs, drops: drops);
}

Map<String, List<String>> extraTokens(CompanionMod m) =>
    m.getSafeObject(CDOMObjectKey.getConstant<Map<String, List<String>>>('EXTRA_TOKENS_MAP')) ?? {};

void main() {
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp19_test_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test('a line with FOLLOWER, COPYMASTERBAB, HD and a BONUS is stored on the CompanionMod', () async {
    final r = await load('FOLLOWER:Druid,EmpyrealCompanion=4\tTYPE:Animal Companion\tCOPYMASTERBAB:MASTER'
        '\tCOPYMASTERCHECK:MASTER\tCOPYMASTERHP:MASTER\tHD:2\tUSEMASTERSKILL:YES\tMASTERBONUSRACE:Elf|Human'
        '\tRACETYPE:Magical Beast\tBONUS:STAT|STR,DEX|1\tDEFINE:MasterLevel|0\n');
    final m = r.mods.single;
    expect(m.getKeyName(), startsWith('COMPANIONMOD_'));
    expect(m.getCompanionList(), 'Animal Companion');
    expect(m.getSafeListFor<String>(ListKey.getConstant<String>('TYPE')), ['Animal Companion']);
    expect(m.getInt(IntegerKey.level), 4);
    expect(m.getLevelApplied(PCClass()..setName('Druid')), 4, reason: 'Druid is a loaded class');
    expect(m.getVariableApplied('EmpyrealCompanion'), 4, reason: 'not a class, so a variable');
    expect(m.getString(StringKey.masterBabFormula), 'MASTER');
    expect(m.getString(StringKey.masterCheckFormula), 'MASTER');
    expect(m.getString(StringKey.masterHpFormula), 'MASTER');
    expect(m.getInt(IntegerKey.hitDie), 2);
    expect(m.getSafeObject(CompanionMod.useMasterSkillKey), isTrue);
    expect(m.getSafeListFor<dynamic>(CompanionMod.appliedRaceKey), ['Elf', 'Human']);
    expect(m.getSafeObject(CompanionMod.raceTypeKey), 'Magical Beast');
    final bonuses = m.getSafeListFor<ParsedBonus>(ListKey.getConstant<ParsedBonus>('PARSED_BONUS'));
    expect(bonuses, hasLength(1), reason: 'BONUS goes through the global path, as on other objects');
    expect(extraTokens(m), isEmpty);
    expect(r.drops, isEmpty);
    expect(r.logs, isEmpty);
  });

  test('each line is its own CompanionMod with a unique name; an unknown token is kept and reported as generic', () async {
    final r = await load('FOLLOWER:Druid=1\tTYPE:Animal Companion\tWOBBLE:3\n'
        'FOLLOWER:Druid=1\tTYPE:Animal Companion\tHD:1\n');
    expect(r.mods, hasLength(2));
    expect(r.mods.map((m) => m.getKeyName()).toSet(), hasLength(2));
    expect(extraTokens(r.mods.firstWhere((m) => m.getInt(IntegerKey.hitDie) == null)), {'WOBBLE': ['3']});
  });

  test('bad values log Java\'s messages; TYPE twice ignores the line; no TYPE is reported', () async {
    final r = await load('FOLLOWER:Druid=x\tTYPE:Familiar\tHD:0\tUSEMASTERSKILL:MAYBE\n'
        'FOLLOWER:Druid=1\tTYPE:Familiar\tTYPE:Animal Companion\n'
        'FOLLOWER:Druid=1\tHD:3\n');
    // As Java: the second line's mod is imported at its first TYPE:, then the
    // line is ignored at the second, so it stays with no tokens.
    expect(r.mods, hasLength(2));
    for (final m in r.mods) {
      expect(m.getCompanionList(), 'Familiar');
      expect(m.getInt(IntegerKey.level), isNull);
      expect(m.getInt(IntegerKey.hitDie), isNull);
    }
    expect(r.mods.where((m) => m.getSafeListFor<String>(ListKey.getConstant<String>('TYPE')).isEmpty), hasLength(1));
    expect(r.logs.any((l) => l.contains('Token processing failed')), isTrue);
    expect(r.logs.any((l) => l.contains('HD must be an integer >= 1')), isTrue);
    expect(r.logs.any((l) => l.contains("You should use 'YES' or 'NO' as the USEMASTERSKILL: MAYBE")), isTrue);
    expect(r.logs.any((l) => l.contains('Ignoring line: Found TYPE: twice')), isTrue);
    expect(r.drops, ['COMPANIONMOD line without TYPE: FOLLOWER']);
  });
}
