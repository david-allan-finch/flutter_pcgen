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

// FP-58 review F1: scanning the campaign folders again (after Install
// sources...) does not merge a sub-campaign's file lists into its parent a
// second time. Each scan is a new CampaignFileLoader and CampaignLoader; the
// "already set up" mark is kept on the campaign across them.
//
// A temp folder stands for @data; nothing outside it is read or written.

import 'dart:io';

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tmp;
  final settings = ConfigurationSettings.getInstance();
  late String? pccBefore;
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('fp58f1_');
    pccBefore = settings.getProperty(ConfigurationSettings.pccFilesDir);
    settings.setProperty(ConfigurationSettings.pccFilesDir, tmp.path);
  });
  tearDown(() {
    settings.setProperty(ConfigurationSettings.pccFilesDir, pccBefore ?? '@data');
    tmp.deleteSync(recursive: true);
  });

  test('a second and third scan do not grow a parent\'s file lists', () async {
    final child = File(p.join(tmp.path, 'f1_child.pcc'))
      ..writeAsStringSync('CAMPAIGN:F1 Child\nKEY:F1 Child\nGAMEMODE:F1\nCLASS:f1_child_classes.lst\n');
    File(p.join(tmp.path, 'f1_parent.pcc')).writeAsStringSync(
        'CAMPAIGN:F1 Parent\nKEY:F1 Parent\nGAMEMODE:F1\nCLASS:f1_parent_classes.lst\n'
        'PCC:${child.uri}\n');
    final classes = ListKey.getConstant<CampaignSourceEntry>('FILE_CLASS');
    int count() => Globals.getCampaignList()
        .firstWhere((c) => c.getKeyName() == 'F1 Parent')
        .getSafeListFor<CampaignSourceEntry>(classes)
        .length;

    await CampaignFileLoader().run();
    final first = count();
    expect(first, 2, reason: "its own class file and its sub-campaign's");
    await CampaignFileLoader().run();
    await CampaignFileLoader().run();
    expect(count(), first);
  });

  test('a sub-campaign found only by a later scan is merged into its parent '
      '(FP-69, delta review N4)', () async {
    final child = File(p.join(tmp.path, 'n4_child.pcc'));
    File(p.join(tmp.path, 'n4_parent.pcc')).writeAsStringSync(
        'CAMPAIGN:N4 Parent\nKEY:N4 Parent\nGAMEMODE:F1\nCLASS:n4_parent_classes.lst\n'
        'PCC:${child.uri}\n');
    final classes = ListKey.getConstant<CampaignSourceEntry>('FILE_CLASS');
    List<String> files() => Globals.getCampaignList()
        .firstWhere((c) => c.getKeyName() == 'N4 Parent')
        .getSafeListFor<CampaignSourceEntry>(classes)
        .map((e) => p.basename(Uri.parse(e.getURI()).path))
        .toList();

    await CampaignFileLoader().run();
    expect(files(), ['n4_parent_classes.lst'], reason: 'its sub-campaign is not there yet');
    child.writeAsStringSync('CAMPAIGN:N4 Child\nKEY:N4 Child\nGAMEMODE:F1\nCLASS:n4_child_classes.lst\n');
    await CampaignFileLoader().run();
    expect(files(), ['n4_parent_classes.lst', 'n4_child_classes.lst']);
    await CampaignFileLoader().run();
    expect(files(), hasLength(2), reason: 'and not merged again');
  });
}
