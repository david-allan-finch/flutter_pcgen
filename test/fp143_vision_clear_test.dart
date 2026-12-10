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

// FP-143 part 3: VISION .CLEAR and .CLEAR.<vision>, as Java's VisionLst:
// .CLEAR empties the object's visions, .CLEAR.x removes vision x (Java's
// Vision.equals: type and distance), and a clear with PRExxx is refused.
// In memory and a temp folder only.
import 'dart:io';

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tmp;
  setUpAll(() => tmp = Directory.systemTemp.createTempSync('fp143vis_'));
  tearDownAll(() => tmp.deleteSync(recursive: true));

  List<String> visions(List<String> toks) {
    final f = File('${tmp.path}/v.lst')..writeAsStringSync('');
    final src = CampaignSourceEntry(Campaign(), Uri.file(f.path).toString());
    final obj = Ability()..setName('Host');
    for (final t in toks) {
      GenericLoader<CDOMObject>(() => obj).processToken(RuntimeLoadContext(), obj, src, t);
    }
    return [...obj.getSafeListFor(ListKey.getConstant<String>('VISION_TYPES'))];
  }

  test('.CLEAR.x removes the vision with that type and distance only', () {
    expect(
        visions([
          "VISION:Darkvision (60')|Low-light|Normal (30')",
          'VISION:.CLEAR.Darkvision (60)|.CLEAR.Normal|.CLEAR.Low-light',
        ]),
        ["Normal (30')"]);
    expect(visions(["VISION:Darkvision (60')", "VISION:.CLEAR.Darkvision (120')"]), ["Darkvision (60')"]);
  });

  test('.CLEAR empties, then the visions after it in the same token are added', () {
    expect(visions(["VISION:Darkvision (60')", "VISION:.CLEAR|Blindsense (30')"]), ["Blindsense (30')"]);
  });

  test('a clear with PRExxx is refused as Java: nothing changes', () {
    expect(visions(["VISION:Darkvision (60')", 'VISION:.CLEAR|PRELEVEL:MIN=2']), ["Darkvision (60')"]);
    expect(visions(["VISION:Darkvision (60')", "VISION:.CLEAR.Darkvision (60')|!PRERACE:1,Elf"]), ["Darkvision (60')"]);
  });

  test("a vision's identity is Java's type (case ignored, part 4 N1) and distance", () {
    expect(visionIdentity("Darkvision (60')"), 'DARKVISION|60');
    expect(visionIdentity('Darkvision (60)'), 'DARKVISION|60');
    expect(visionIdentity('Normal'), 'NORMAL|0');
  });
}
