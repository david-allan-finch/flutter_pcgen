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

// FP-18: every kit file in the port's data/ (a .lst with a STARTPACK: line)
// loads with the kit loader: no token or line is left unhandled, and every
// error logged is one Java logs too (printed for the report).
// Tagged compat: run with `flutter test --tags compat --run-skipped`.
@Tags(['compat'])
library;

import 'dart:io';

import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/kit.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/kit_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/load_drop_report.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_load_context.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';

void main() {
  test('every kit file in data/ loads with no unhandled kit token or line', () async {
    // FP-195: the data folder in use (FP_PCGEN_ROOT's, else the port's).
    final files = Directory(ConfigurationSettings.getPccFilesDir())
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.lst') && f.readAsLinesSync().any((l) => l.startsWith('STARTPACK:')))
        .toList();
    final drops = <String, int>{}, errors = <String>[];
    final sub = Logger.root.onRecord.where((r) => r.level >= Level.WARNING).listen((r) => errors.add(r.message));
    final before = LoadDropReport.listener;
    LoadDropReport.listener = (kind, detail) => drops.update('$kind: $detail', (n) => n + 1, ifAbsent: () => 1);
    final ctx = RuntimeLoadContext();
    try {
      await KitLoader().loadLstFiles(ctx, [
        for (final f in files) CampaignSourceEntry(Campaign(), Uri.file(f.absolute.path).toString()),
      ]);
    } finally {
      LoadDropReport.listener = before;
    }
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();
    final kits = ctx.getReferenceContext().getAllConstructed<Kit>(Kit);
    final tasks = kits.fold<int>(0, (a, k) => a + k.getKitTasks().length);
    // ignore: avoid_print
    print('FP-18 kit scan: ${files.length} files, ${kits.length} kits, $tasks kit tasks, '
        '${errors.length} errors logged, drops $drops');
    for (final e in errors.take(40)) {
      // ignore: avoid_print
      print('  error: $e');
    }
    expect(drops.keys.where((k) => k.startsWith('KIT')), isEmpty);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
