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

// FP-96: buying and selling as Java's CharacterFacadeImpl
// (addPurchasedEquipment, canAfford, calcItemCost, removePurchasedEquipment,
// adjustFunds, the buy/sell schemes, Allow Debt). David's case: a new
// character with no gold and ALLOWDEBT:N bought 40 gp of gear and was saved
// at MONEY:-40.00; Java refuses a purchase the funds do not cover. In
// memory and a temp folder only: nothing is saved to disk.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/settings_handler.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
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
    SystemCollections.addToGameModeList(GameMode('FP96Mode'));
    tmp = Directory.systemTemp.createTempSync('fp96_');
    final f = File(p.join(tmp.path, 'equip.lst'))
      ..writeAsStringSync([
        'Longsword\tTYPE:Weapon.Melee.Martial\tCOST:15\tWT:4',
        'Studded Leather\tTYPE:Armor.Light.Suit\tCOST:25\tWT:20',
        'Ruby\tTYPE:Gem\tCOST:50\tWT:0',
        'Candle\tTYPE:Goods\tCOST:0.01\tWT:0',
        'Torch\tTYPE:Goods\tCOST:0.1\tWT:1',
      ].join('\n'));
    final c = Campaign()..setName('FP96 Test');
    c.addToListFor(ListKey.getConstant<CampaignSourceEntry>('FILE_EQUIP'), CampaignSourceEntry(c, f.uri.toString()));
    final loader = SourceFileLoader(_QuietDelegate(), [c], 'FP96Mode');
    await loader.run();
    ds = loader.getDataSetFacade() as DataSet;
  });
  tearDownAll(() => tmp.deleteSync(recursive: true));
  // The scheme's rates are the preferences' (static): back to Market price.
  tearDown(() {
    SettingsHandler.setGearTab_BuyRate(100);
    SettingsHandler.setGearTab_SellRate(50);
    SettingsHandler.setGearTab_AllowDebt(false);
  });

  Equipment item(String key) => ds.equipment.firstWhere((e) => e.getKeyName() == key);

  CharacterFacadeImpl character({String money = '0.00', String? allowDebt = 'N'}) => PCGCharacterIO.read([
        'PCGVERSION:2.0',
        'CHARACTERNAME:FP96',
        'GAMEMODE:FP96Mode',
        if (allowDebt != null) 'ALLOWDEBT:$allowDebt',
        'MONEY:$money',
      ].join('\n'), dataset: ds)
        ..restoreFromDataset(ds);

  List<String> saved(CharacterFacadeImpl c, String tag) =>
      [for (final l in PCGCharacterIO.write(c).split('\n')) if (l.startsWith('$tag:')) l.trim()];

  test("David's case: no gold and ALLOWDEBT:N, a Longsword and Studded Leather are refused, MONEY stays 0", () {
    final c = character();
    expect(c.isAllowDebt(), isFalse);
    expect(c.buyEquipment(item('Longsword'), 1), 'Insufficient funds for purchase of 1 Longsword');
    expect(c.buyEquipment(item('Studded Leather'), 1), 'Insufficient funds for purchase of 1 Studded Leather');
    expect(c.getFunds(), 0);
    expect(c.toJson()['gear'], isEmpty);
    expect(saved(c, 'MONEY').single, 'MONEY:0.00');
  });

  test('with 40 gp both are bought, the funds go to 0, and a third purchase is refused', () {
    final c = character(money: '40.00');
    expect(c.buyEquipment(item('Longsword'), 1), isNull);
    expect(c.buyEquipment(item('Studded Leather'), 1), isNull);
    expect(c.getFunds(), 0);
    expect(c.buyEquipment(item('Longsword'), 1), isNotNull);
    expect([for (final g in c.toJson()['gear'] as List) (g as Map)['name']], ['Longsword', 'Studded Leather']);
    expect(c.getWealth(), 40, reason: 'Java totalValue: cost times quantity');
  });

  test('Allow Debt: the purchase goes below 0, and is saved as ALLOWDEBT:Y; a saved Y is honoured', () {
    final c = character();
    c.setAllowDebt(true);
    expect(c.buyEquipment(item('Longsword'), 2), isNull);
    expect(c.getFunds(), -30);
    expect(c.getWealth(), 30, reason: '2 x 15');
    expect(saved(c, 'ALLOWDEBT').single, 'ALLOWDEBT:Y');
    expect(character(allowDebt: 'Y').buyEquipment(item('Longsword'), 1), isNull);
  });

  test('review F1: the funds check is exact to the cent, as Java BigDecimal: 0.30 gp buys three 0.1 gp torches', () {
    final c = character(money: '0.30');
    for (var i = 0; i < 3; i++) {
      expect(c.buyEquipment(item('Torch'), 1), isNull, reason: 'torch ${i + 1}');
    }
    expect(c.getFunds(), 0);
    expect(c.buyEquipment(item('Torch'), 1), isNotNull);
    // 3 x 0.1 as a double is 0.30000000000000004: three at once still fit 0.30.
    expect(character(money: '0.30').buyEquipment(item('Torch'), 3), isNull);
    final d = character(money: '0.03');
    for (var i = 0; i < 3; i++) {
      expect(d.buyEquipment(item('Candle'), 1), isNull, reason: 'candle ${i + 1}');
    }
    expect(d.getFunds(), 0);
    // Sold back at 50%: 0.05 gp each, the funds stay whole cents.
    c.sellGearAt(0, 3);
    expect(c.getFunds(), 0.15);
    expect(saved(c, 'MONEY').single, 'MONEY:0.15');
  });

  test('review N1: with no ALLOWDEBT read (a new character), the GearTab.allowDebt preference', () {
    expect(character(allowDebt: null).isAllowDebt(), isFalse);
    expect(saved(character(allowDebt: null), 'ALLOWDEBT').single, 'ALLOWDEBT:N');
    SettingsHandler.setGearTab_AllowDebt(true);
    final c = character(allowDebt: null);
    expect(c.isAllowDebt(), isTrue);
    expect(c.buyEquipment(item('Longsword'), 1), isNull);
    expect(saved(c, 'ALLOWDEBT').single, 'ALLOWDEBT:Y');
    expect(character(allowDebt: 'N').isAllowDebt(), isFalse, reason: 'a saved N wins over the preference');
  });

  test('a free purchase costs nothing; buying an item carried adds to its quantity', () {
    final c = character(money: '15.00');
    expect(c.buyEquipment(item('Longsword'), 1, free: true), isNull);
    expect(c.getFunds(), 15);
    expect(c.buyEquipment(item('Longsword'), 1), isNull);
    expect(c.getFunds(), 0);
    expect([for (final g in c.toJson()['gear'] as List) (g as Map)['qty']], [2]);
  });

  test('the buy and sell rates: Crafting buys at half price; Sell refunds at the sell rate, a gem at the cash rate', () {
    final c = character(money: '100.00');
    c.setGearBuySellScheme(CharacterFacadeImpl.gearBuySellSchemes.firstWhere((g) => g.name == 'Crafting'));
    expect(c.buyEquipment(item('Longsword'), 2), isNull);
    expect(c.getFunds(), 85, reason: '2 x 50% x 15');
    c.setGearBuySellScheme(CharacterFacadeImpl.gearBuySellSchemes.first); // Market price: 100 / 50 / 100
    expect(c.getGearBuySellScheme().name, 'Market price');
    expect(c.buyEquipment(item('Ruby'), 1), isNull);
    expect(c.getFunds(), 35);
    c.sellGearAt(0, 1); // a Longsword at 50%
    expect(c.getFunds(), 42.5);
    expect([for (final g in c.toJson()['gear'] as List) (g as Map)['qty']], [1, 1]);
    c.sellGearAt(1, 1); // the Ruby: a gem, at the cash-sell rate (100%)
    expect(c.getFunds(), 92.5);
    c.sellGearAt(0, 5); // at most what is carried
    expect(c.getFunds(), 100);
    expect(c.toJson()['gear'], isEmpty);
  });

  test('Remove gives nothing back; Add or Subtract Funds; the scheme follows the preference rates', () {
    final c = character(money: '15.00');
    c.buyEquipment(item('Longsword'), 1);
    c.sellGearAt(0, 1, free: true);
    expect(c.getFunds(), 0);
    expect(c.toJson()['gear'], isEmpty);
    c.adjustFunds(12.5);
    c.adjustFunds(-2.5);
    expect(c.getFunds(), 10);
    SettingsHandler.setGearTab_BuyRate(100);
    SettingsHandler.setGearTab_SellRate(10);
    expect(character().getGearBuySellScheme().name, 'Starfinder');
    SettingsHandler.setGearTab_SellRate(30);
    final custom = character().getGearBuySellScheme();
    expect([custom.name, custom.buyRate, custom.sellRate], ['Custom', 100, 30]);
  });
}
