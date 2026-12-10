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

// FP-146: class DOMAIN grants, ADDDOMAINS and a deity's DOMAINS as Java
// (DomainApplication.addDomainsUpToLevel / removeDomainsForLevel and
// CharacterFacadeImpl.buildAvailableDomainsList / addDomain). Before, the
// tokens were kept as strings nothing read: no class granted a domain, and
// the Domain tab listed every domain with no limit.
// Loaded from LST text through the real loader; nothing is saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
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
    tmp = Directory.systemTemp.createTempSync('fp146_');
    File lst(String name, List<String> lines) =>
        File(p.join(tmp.path, name))..writeAsStringSync(lines.join('\n'));
    final files = <String, File>{
      'FILE_DOMAIN': lst('domains.lst', [
        'Good', 'Evil', 'Luck', 'War', 'Sun', 'Fire',
        'Picky\tPRECLASS:1,Wizard=1',
      ]),
      'FILE_DEITY': lst('deities.lst', [
        'Pelor\tDOMAINS:Good,Sun|PRECLASS:1,Cleric=1\tDOMAINS:Picky\tDOMAINS:Luck',
        'Everyone\tDOMAINS:ALL',
      ]),
      'FILE_CLASS': lst('classes.lst', [
        'CLASS:Cleric\tHD:8\tTYPE:Base.PC\tMAXLEVEL:20',
        '1\tBONUS:DOMAIN|NUMBER|2',
        'CLASS:Paladin\tHD:10\tTYPE:Base.PC\tMAXLEVEL:20\tADDDOMAINS:Fire',
        '1\tDOMAIN:War',
        '2\tDOMAIN:Luck|PRECLASS:1,Wizard=1',
        '3\tDOMAIN:Sun',
        'CLASS:Wizard\tHD:4\tTYPE:Base.PC\tMAXLEVEL:20',
      ]),
      'FILE_RACE': lst('races.lst', ['Human\tSIZE:M']),
    };
    final c = Campaign()..setName('FP146 Test');
    for (final e in files.entries) {
      c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, e.value.uri.toString()));
    }
    final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP146Mode');
    await loader.run();
    ds = loader.getDataSetFacade() as DataSet;
  });
  tearDownAll(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {/* a load may still hold a file */}
  });

  CharacterFacadeImpl pc({String deity = ''}) => CharacterFacadeImpl({
        'name': 'P',
        'gameMode': 'FP146Mode',
        'raceKey': 'Human',
        'deityKey': deity,
        'classLevels': <dynamic>[],
        'selectedDomains': <String>[],
      })
        ..restoreFromDataset(ds)
        ..rebuildBonuses(ds);

  void levels(CharacterFacadeImpl c, String cls, int n) =>
      c.addCharacterLevels([for (var i = 0; i < n; i++) ds.findClass(cls)!]);

  List<String> avail(CharacterFacadeImpl c) => [for (final e in c.availableDomains()) e.domain.getKeyName()];

  test("a class level's DOMAIN grants the domain when the level is taken, with that class as its source", () {
    final c = pc();
    levels(c, 'Paladin', 1);
    expect(c.getSelectedDomainKeys(), ['War']);
    expect((c.toJson()['domainLineRest'] as Map)['War'], 'SOURCE:[TYPE:PCClass|NAME:Paladin|LEVEL:1]');
    levels(c, 'Paladin', 2);
    // Level 2's Luck needs a Wizard level; level 3's Sun has no PRE.
    expect(c.getSelectedDomainKeys(), ['War', 'Sun']);
  });

  test("a granted domain's source is the granting class, not the default domain source", () {
    final c = pc();
    levels(c, 'Cleric', 1); // opens 2 domain slots: Cleric 1 is the default source
    levels(c, 'Paladin', 1);
    expect(c.getSelectedDomainKeys(), ['War']);
    expect((c.toJson()['domainLineRest'] as Map)['War'], 'SOURCE:[TYPE:PCClass|NAME:Paladin|LEVEL:1]');
  });

  test("FP-146 review F1: a grant after a chosen domain keeps its own class, and leaves the default alone", () {
    final c = pc(deity: 'Pelor');
    levels(c, 'Cleric', 1);
    expect(c.chooseDomain('Good'), isNull); // the default domain source is now Cleric 1
    levels(c, 'Paladin', 1);
    expect(c.getSelectedDomainKeys(), ['Good', 'War']);
    expect(c.domainSourceClass('War')?.getKeyName(), 'Paladin');
    expect(c.domainSourceClass('Good')?.getKeyName(), 'Cleric');
    expect((c.toJson()['defaultDomainSource'] as Map)['class'], 'Cleric');
    // A grant with no chosen domain before it sets no default.
    final g = pc();
    levels(g, 'Paladin', 1);
    expect(g.toJson()['defaultDomainSource'], isNull);
  });

  test('FP-146 review N1: losing a level removes every domain whose source level is now above it (validateCharacterDomains)', () {
    final c = pc(deity: 'Pelor');
    levels(c, 'Cleric', 1);
    expect(c.chooseDomain('Good'), isNull); // source Cleric 1
    levels(c, 'Paladin', 1);
    c.removeCharacterLevels(1); // Paladin 1 goes: its War goes, Good stays
    expect(c.getSelectedDomainKeys(), ['Good']);
    c.removeCharacterLevels(1); // Cleric 1 goes: Good's source is gone
    expect(c.getSelectedDomainKeys(), isEmpty);
  });

  test('removing the level a DOMAIN is on removes its domain', () {
    final c = pc();
    levels(c, 'Paladin', 3);
    c.removeCharacterLevels(1);
    expect(c.getSelectedDomainKeys(), ['War']);
  });

  test("the Domain tab lists the deity's domains and the classes' DOMAIN and ADDDOMAINS, not every domain", () {
    final c = pc(deity: 'Pelor');
    expect(avail(c), ['Good', 'Sun', 'Picky', 'Luck']);
    levels(c, 'Paladin', 1);
    // Java: the class line (ADDDOMAINS Fire) before level 1 (DOMAIN War).
    expect(avail(c), ['Good', 'Sun', 'Picky', 'Luck', 'Fire', 'War']);
    expect(avail(pc(deity: 'Everyone')), ['Good', 'Evil', 'Luck', 'War', 'Sun', 'Fire', 'Picky']);
    expect(avail(pc()), isEmpty);
  });

  test("an entry's PREs and the domain's own decide whether it can be chosen", () {
    final c = pc(deity: 'Pelor');
    levels(c, 'Cleric', 1);
    bool q(String k) => c.isDomainQualified(c.availableDomains().firstWhere((e) => e.domain.getKeyName() == k));
    expect(q('Good'), isTrue); // PRECLASS:1,Cleric=1 passes
    expect(q('Picky'), isFalse); // the domain's own PRECLASS:1,Wizard=1
    expect(pc(deity: 'Pelor').isDomainQualified(pc(deity: 'Pelor').availableDomains().first), isFalse);
  });

  test('choosing is limited by BONUS:DOMAIN|NUMBER and refuses what is not listed or not qualified', () {
    final c = pc(deity: 'Pelor');
    levels(c, 'Cleric', 1);
    expect(c.maxDomains(), 2);
    expect(c.chooseDomain('Evil'), isNotNull); // not offered
    expect(c.chooseDomain('Picky'), isNotNull); // not qualified
    expect(c.chooseDomain('Good'), isNull);
    expect(c.chooseDomain('Sun'), isNull);
    expect(c.remainingDomains(), 0);
    expect(c.chooseDomain('Luck'), isNotNull); // listed and qualified, but no slot left
    expect(c.getSelectedDomainKeys(), ['Good', 'Sun']);
    c.removeDomainKey('Sun');
    expect(c.remainingDomains(), 1);
  });

  test("a granted domain's SOURCE is saved and read back as Java writes it", () {
    final c = pc();
    levels(c, 'Paladin', 1);
    final text = PCGCharacterIO.write(c);
    expect(text, contains('DOMAIN:War|SOURCE:[TYPE:PCClass|NAME:Paladin|LEVEL:1]'));
    final back = PCGCharacterIO.read(text, dataset: ds);
    expect(back.getSelectedDomainKeys(), ['War']);
    expect((back.toJson()['domainLineRest'] as Map)['War'], 'SOURCE:[TYPE:PCClass|NAME:Paladin|LEVEL:1]');
  });
}
