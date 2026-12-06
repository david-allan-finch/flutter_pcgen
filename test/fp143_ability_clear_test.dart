// FP-143: ABILITY .CLEAR and .CLEAR.<item>, as Java AbilityLst: they take
// back what earlier ABILITY tokens of that category and nature put on the
// object, AUTOMATIC grants included. In memory and a temp folder only.

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_test/flutter_test.dart';

late Directory tmp;

Ability feat(List<String> toks) {
  final f = File('${tmp.path}/f.lst')..writeAsStringSync('');
  final src = CampaignSourceEntry(Campaign(), Uri.file(f.path).toString());
  final obj = Ability()..setName('Host');
  for (final t in toks) {
    GenericLoader<CDOMObject>(() => obj).processToken(RuntimeLoadContext(), obj, src, t);
  }
  return obj;
}

List<String> list(CDOMObject o, String key) => [for (final e in o.getSafeListFor(ListKey.getConstant<String>(key))) '$e'];

void main() {
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp143ab_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  test('.CLEAR.x takes back one AUTOMATIC grant, .CLEAR all of that category', () {
    final a = feat([
      'ABILITY:FEAT|AUTOMATIC|Alertness|Dodge|PRELEVEL:MIN=2',
      'ABILITY:Special Ability|AUTOMATIC|Darkvision',
      'ABILITY:FEAT|AUTOMATIC|.CLEAR.Dodge',
    ]);
    expect(list(a, 'AUTO_ABILITY_REFS'), ['FEAT|Alertness', 'Special Ability|Darkvision']);
    expect(list(a, 'AUTO_ABILITY_REF_PRES'), ['FEAT|Alertness\tPRELEVEL:MIN=2', 'Special Ability|Darkvision']);
    expect(list(a, 'AUTO_ABILITIES'), ['Alertness', 'Darkvision']);

    final b = feat([
      'ABILITY:FEAT|AUTOMATIC|Alertness|Dodge',
      'ABILITY:FEAT|VIRTUAL|Toughness',
      'ABILITY:Special Ability|AUTOMATIC|Darkvision',
      'ABILITY:FEAT|AUTOMATIC|.CLEAR|Endurance',
    ]);
    expect(list(b, 'AUTO_ABILITY_REFS'), ['Special Ability|Darkvision', 'FEAT|Endurance']);
    expect(list(b, 'AUTO_ABILITIES'), ['Darkvision', 'Endurance']);
    expect(list(b, 'ABILITY_TOKEN_ENTRIES'),
        ['FEAT|VIRTUAL|Toughness', 'Special Ability|AUTOMATIC|Darkvision', 'FEAT|AUTOMATIC|Endurance']);
  });

  test('refused as Java: .CLEAR not first, or a clear with PRExxx', () {
    final a = feat([
      'ABILITY:FEAT|AUTOMATIC|Alertness',
      'ABILITY:FEAT|AUTOMATIC|Dodge|.CLEAR',
      'ABILITY:FEAT|AUTOMATIC|.CLEAR.Alertness|PRELEVEL:MIN=2',
    ]);
    expect(list(a, 'AUTO_ABILITY_REFS'), ['FEAT|Alertness']);
    expect(list(a, 'ABILITY_TOKEN_ENTRIES'), ['FEAT|AUTOMATIC|Alertness']);
  });
}
