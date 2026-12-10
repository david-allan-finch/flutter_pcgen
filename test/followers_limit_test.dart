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

// FP-63 N5: FOLLOWERS as Java's FollowersLst (one FollowerLimit: a
// CompanionList and a formula) and FollowerLimitFacet.getMaxFollowers (the
// highest limit for the list on what the character has, plus
// BONUS:FOLLOWERS|<list>). Before, FOLLOWERS was two loose strings that
// nothing read. Loaded from LST text through the real loader; nothing saved.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/helper/follower_limit.dart';
import 'package:flutter_pcgen/src/cdom/list/companion_list.dart';
import 'package:flutter_pcgen/src/core/character/companion_mod.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/ui_delegate.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/io/pcg_character_io.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/tabs/companion_info_tab.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _QuietDelegate implements UIDelegate {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  final key = ListKey.getConstant<FollowerLimit>('FOLLOWERS');

  group("the token, as Java's FollowersLst", () {
    test('one FollowerLimit: the list and the formula', () {
      final a = Ability();
      expect(followersToken(a, 'Familiar|max(1,CL/2)'), isNull);
      final fl = a.getSafeListFor(key).single;
      expect(fl.getCompanionList().get().getKeyName(), 'Familiar');
      expect(fl.getValue().toString(), 'max(1,CL/2)');
    });

    test("a '|' inside () or [] does not split", () {
      final a = Ability();
      expect(followersToken(a, 'Cohort|var("A|B")'), isNull);
      expect(a.getSafeListFor(key).single.getValue().toString(), 'var("A|B")');
      expect(followersToken(a, 'Cohort|x[a|b]'), isNull);
    });

    test("Java's errors, and nothing added", () {
      final a = Ability();
      expect(followersToken(a, ''), 'Argument in FOLLOWERS cannot be empty');
      expect(followersToken(a, '|1'), 'Follower Type in FOLLOWERS cannot be empty');
      expect(followersToken(a, 'Familiar'), contains('has no PIPE character'));
      expect(followersToken(a, 'Familiar|1|2'), contains('has too many PIPE characters'));
      expect(followersToken(a, 'Familiar|'), 'Follower Count in FOLLOWERS cannot be empty');
      expect(a.getSafeListFor(key), isEmpty);
    });
  });

  test('CompanionList: a Category of CompanionMods, equal by key with case ignored', () {
    final l = CompanionList()..setName('Familiar');
    expect(l, CompanionList()..setName('FAMILIAR'));
    expect(l == (CompanionList()..setName('Mount')), isFalse);
    final m = l.newInstance();
    expect(m.getCDOMCategory(), same(l));
    expect(l.isMember(m), isTrue);
    expect(l.getReferenceClass(), CompanionMod);
    expect(l.getPersistentFormat(), 'COMPANIONLIST=Familiar');
  });

  group('getMaxFollowers', () {
    late Directory tmp;
    late DataSet ds;

    setUpAll(() async {
      tmp = Directory.systemTemp.createTempSync('fp63fl_');
      File lst(String name, List<String> lines) =>
          File(p.join(tmp.path, name))..writeAsStringSync(lines.join('\n'));
      final files = <String, File>{
        'FILE_CLASS': lst('classes.lst', [
          'CLASS:Paladin\tHD:10\tTYPE:Base.PC',
          '5\tFOLLOWERS:Special Mount|1',
          'CLASS:Druid\tHD:8\tTYPE:Base.PC',
        ]),
        'FILE_RACE': lst('races.lst', ['Human\tSIZE:M']),
        'FILE_TEMPLATE': lst('templates.lst', [
          'Two Mounts\tBONUS:FOLLOWERS|Special Mount|1',
          'Pack\tFOLLOWERS:Companion Pack|3\tFOLLOWERS:Companion Pack|2+3',
          'Wizardly\tDEFINE:FamLvl|1',
        ]),
        // FP-63 N2: lists with no FOLLOWERS limit, for Java's old limit.
        'FILE_COMPANION_MOD': lst('mods.lst', [
          'FOLLOWER:FamLvl=1\tTYPE:Familiar',
          'FOLLOWER:Paladin=2\tTYPE:Warhorse',
          'FOLLOWER:Druid=1\tTYPE:Animal Companion',
        ]),
      };
      final c = Campaign()..setName('FP63 FL');
      for (final e in files.entries) {
        c.addToListFor(ListKey.getConstant<CampaignSourceEntry>(e.key), CampaignSourceEntry(c, e.value.uri.toString()));
      }
      final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP63FL');
      await loader.run();
      ds = loader.getDataSetFacade() as DataSet;
    });
    tearDownAll(() {
      try {
        tmp.deleteSync(recursive: true);
      } on FileSystemException {/* a load may still hold a file */}
    });

    CharacterFacadeImpl read(int level, List<String> templates, {List<String> extra = const []}) {
      final c = PCGCharacterIO.read([
        'PCGVERSION:2.0',
        'CHARACTERNAME:FL',
        'RACE:Human',
        'CLASS:Paladin|LEVEL:$level',
        for (var i = 1; i <= level; i++) 'CLASSABILITIESLEVEL:Paladin=$i|HITPOINTS:5',
        for (final t in templates) 'TEMPLATESAPPLIED:[NAME:$t]',
        ...extra,
      ].join('\n'), dataset: ds);
      return c..rebuildBonuses(ds);
    }

    test("a class level's FOLLOWERS counts from that level", () {
      expect(read(4, []).getMaxFollowers('Special Mount'), 0);
      expect(read(5, []).getMaxFollowers('Special Mount'), 1);
      expect(read(5, []).getMaxFollowers('special mount'), 1);
      expect(read(5, []).getMaxFollowers('Familiar'), 0);
    });

    test('BONUS:FOLLOWERS adds to it', () {
      expect(read(5, ['Two Mounts']).getMaxFollowers('Special Mount'), 2);
    });

    test('BONUS:FOLLOWERS alone gives nothing (Java: no limit for the list)', () {
      expect(read(1, ['Two Mounts']).getMaxFollowers('Special Mount'), 0);
    });

    test("N2: no FOLLOWERS limit: Java's old limit from the list's companion mods", () {
      expect(read(5, ['Wizardly']).getMaxFollowers('Familiar'), -1, reason: 'a FOLLOWER variable above 0: no limit');
      expect(read(5, []).getMaxFollowers('Familiar'), 0, reason: 'the variable is 0');
      expect(read(1, []).getMaxFollowers('Warhorse'), 2, reason: "a FOLLOWER class it has: the mod's level, as Java");
      expect(read(1, []).getMaxFollowers('Animal Companion'), 0, reason: 'a class it does not have');
      expect(read(1, ['Two Mounts']).getMaxFollowers('Warhorse'), 2, reason: 'no BONUS:FOLLOWERS on the old limit');
    });

    group("FP-134: the Companions tab's lists (Java initCompData, CompanionInfoTab)", () {
      test('each list with its limit; lists at 0 left out; FOLLOWERS-only lists too', () {
        expect(read(5, ['Wizardly']).getMaxCompanionsMap(), {'Familiar': -1, 'Warhorse': 2, 'Special Mount': 1});
        expect(read(1, []).getMaxCompanionsMap(), {'Warhorse': 2});
      });

      test("the lists in Java's tab order (case ignored collator)", () {
        expect(read(5, ['Wizardly']).getCompanionTypes(), ['Familiar', 'Special Mount', 'Warhorse']);
      });

      testWidgets('the tab: a row per list in that order; Create New only on a row with room', (tester) async {
        final c = read(5, ['Wizardly'],
            extra: ['FOLLOWER:Nightmare|TYPE:Special Mount|RACE:Human|HITDICE:0|FILE:nightmare.pcg']);
        currentCharacter.value = c;
        addTearDown(() => currentCharacter.value = null);
        await tester.pumpWidget(const MaterialApp(home: Scaffold(body: CompanionInfoTab())));
        final labels = [
          for (final w in tester.widgetList<Text>(find.byType(Text)))
            if (RegExp(r'\(\d+/(\d+|\*)\)$').hasMatch(w.data ?? '')) w.data,
        ];
        expect(labels, ['Familiar (0/*)', 'Special Mount (1/1)', 'Warhorse (0/2)']);
        expect(find.byKey(const ValueKey('companion-create-Familiar')), findsOneWidget);
        expect(find.byKey(const ValueKey('companion-create-Warhorse')), findsOneWidget);
        expect(find.byKey(const ValueKey('companion-create-Special Mount')), findsNothing, reason: '1 of 1');
        expect(find.text('Add'), findsNothing, reason: 'no tab-wide add');
      });

      test('adding while below the limit or with none; the label as Java', () {
        final c = read(5, ['Wizardly'],
            extra: ['FOLLOWER:Nightmare|TYPE:Special Mount|RACE:Human|HITDICE:0|FILE:nightmare.pcg']);
        expect(c.companionCount('special mount'), 1);
        expect(c.canAddCompanion('Special Mount'), isFalse, reason: '1 of 1');
        expect(c.companionTypeLabel('Special Mount'), 'Special Mount (1/1)');
        expect(c.canAddCompanion('Familiar'), isTrue, reason: 'no limit');
        expect(c.companionTypeLabel('Familiar'), 'Familiar (0/*)');
        expect(c.canAddCompanion('Animal Companion'), isFalse, reason: 'no Druid level: not a list it has');
      });
    });

    test('two limits for one list: the highest, formulas worked out', () {
      expect(read(1, ['Pack']).getMaxFollowers('Companion Pack'), 5);
    });
  });
}
