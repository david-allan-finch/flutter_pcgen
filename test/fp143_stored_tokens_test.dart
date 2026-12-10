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

// FP-143 part 3: tokens the loader dropped or kept unread, now stored as
// Java's: XTRAFEATS (IntegerKey.START_FEATS), EDR (IntegerKey.EDR), class
// PRERACETYPE (ObjectKey.PRERACETYPE), class DEITY (ListKey.DEITY, each
// token replaces it), NAMEOPT (ObjectKey.NAME_OPT, NAME_TEXT) and FORMATCAT
// (ObjectKey.FORMAT). Values Java refuses change nothing. In memory and a
// temp folder only.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/integer_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tmp;
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp143st_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  T load<T extends CDOMObject>(T obj, List<String> toks) {
    final f = File('${tmp.path}/s.lst')..writeAsStringSync('');
    final src = CampaignSourceEntry(Campaign(), Uri.file(f.path).toString());
    for (final t in toks) {
      GenericLoader<CDOMObject>(() => obj).processToken(RuntimeLoadContext(), obj, src, t);
    }
    return obj;
  }

  String? str(CDOMObject o, String k) => o.getSafeObject(CDOMObjectKey.getConstant<String>(k));

  test('XTRAFEATS: a whole number, 0 kept, a negative or a word refused', () {
    PCClass cls(List<String> t) => load(PCClass()..setName('C'), t);
    expect(cls(['XTRAFEATS:2', 'XTRAFEATS:3']).getInt(IntegerKey.startFeats), 3);
    expect(cls(['XTRAFEATS:2', 'XTRAFEATS:0']).getInt(IntegerKey.startFeats), 0);
    expect(cls(['XTRAFEATS:2', 'XTRAFEATS:-1', 'XTRAFEATS:x']).getInt(IntegerKey.startFeats), 2);
  });

  test('EDR: at least 1', () {
    final e = load(Equipment()..setName('E'), ['EDR:5', 'EDR:0', 'EDR:-2', 'EDR:x']);
    expect(e.getInt(IntegerKey.edr), 5);
  });

  test('class PRERACETYPE: kept, the last wins; no prerequisite until the process step (part 4 N5)', () {
    final c = load(PCClass()..setName('C'), ['PRERACETYPE:Humanoid', 'PRERACETYPE:Dragon']);
    expect(str(c, 'PRERACETYPE'), 'Dragon');
    expect(c.getSafeListFor(ListKey.getConstant<ParsedPrereq>('PARSED_PREREQ')), isEmpty);
    final e = load(Equipment()..setName('E'), ['PRERACETYPE:Humanoid']);
    expect(str(e, 'PRERACETYPE'), isNull, reason: 'only a class has the token');
  });

  test('class DEITY: each token replaces the list; an empty part is refused', () {
    final c = load(PCClass()..setName('C'), ['DEITY:Ares|Zeus', 'DEITY:Hera|Athena', 'DEITY:Pan|', 'DEITY:|Pan', 'DEITY:A||B']);
    expect([...c.getSafeListFor(ListKey.getConstant<String>('DEITY'))], ['Hera', 'Athena']);
  });

  test('NAMEOPT: an EqModNameOpt (case ignored) or TEXT=x; anything else refused', () {
    final a = load(Equipment()..setName('M'), ['NAMEOPT:nolist']);
    expect(str(a, 'NAME_OPT'), 'NOLIST');
    final b = load(Equipment()..setName('M'), ['NAMEOPT:TEXT=Fine Bow', 'NAMEOPT:BOGUS', 'NAMEOPT:TEXT=', 'NAMEOPT:TEXTX']);
    expect([str(b, 'NAME_OPT'), str(b, 'EQMOD_NAME_TEXT')], ['TEXT', 'Fine Bow']);
  });

  // Java's race and pcclass LangbonusToken (the race goes through the
  // generic loader, a class line through the class loader's helper).
  test('LANGBONUS: .CLEAR first only, .CLEAR.x (TYPE. or TYPE=), ALL alone; a refused token changes nothing', () {
    List<String> langs(List<String> t) =>
        [...load(PCClass()..setName('C'), t).getSafeListFor(ListKey.getConstant<String>('LANG_BONUS'))];
    expect(langs(['LANGBONUS:Elven,Orc,TYPE=Spoken', 'LANGBONUS:.CLEAR.Orc,.CLEAR.TYPE.Spoken,Giant']), ['Elven', 'Giant']);
    expect(langs(['LANGBONUS:Elven', 'LANGBONUS:.CLEAR,Draconic']), ['Draconic']);
    expect(langs(['LANGBONUS:Elven', 'LANGBONUS:Orc,.CLEAR']), ['Elven'], reason: '.CLEAR not first');
    expect(langs(['LANGBONUS:Elven', 'LANGBONUS:.CLEAR.Elven,ALL,Orc']), ['Elven'], reason: 'ALL with Orc');
    expect(langs(['LANGBONUS:Elven', 'LANGBONUS:Orc,,Giant', 'LANGBONUS:,Orc', 'LANGBONUS:Orc,.CLEAR.']), ['Elven']);
    expect(langs(['LANGBONUS:Elven', 'LANGBONUS:ALL']), ['Elven', 'ALL'], reason: 'ALL in its own token');
  });

  test('FORMATCAT: FRONT, MIDDLE or PARENS as written', () {
    final m = load(Equipment()..setName('M'), ['FORMATCAT:FRONT', 'FORMATCAT:parens', 'FORMATCAT:SIDE']);
    expect(str(m, 'FORMAT'), 'FRONT');
  });
}
