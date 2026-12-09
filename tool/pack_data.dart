// FP-192b: makes the hosted data packs and their file list.
//
//   dart run tool/pack_data.dart --pcgen <PCGen checkout> --out <folder>
//       [--pin 798dca368e] [--port .] [--port-ref HEAD]
//
// Reads only git objects at the pin (and at the port's ref), never the
// working files, and never writes inside either repository (the output
// folder must be elsewhere). The same input gives byte-identical zips, so a
// re-run proves the pin. See tool/pack/pack_builder.dart for what goes in
// each zip.

import 'dart:io';

import 'pack/pack_builder.dart';

/// The PCGen commit the port is tested against (FP-192 D1).
const String defaultPin = '798dca368e';

Future<void> main(List<String> args) async {
  final opts = <String, String>{'pin': defaultPin, 'port': '.', 'port-ref': 'HEAD'};
  for (var i = 0; i < args.length; i++) {
    final a = args[i];
    if (!a.startsWith('--') || i + 1 >= args.length) {
      stderr.writeln('usage: dart run tool/pack_data.dart --pcgen <checkout> --out <folder> [--pin <commit>] [--port <repo>] [--port-ref <ref>]');
      stderr.writeln('  --port must have had `flutter pub get` (its .dart_tool/package_config.json gives the archive version).');
      exit(64);
    }
    opts[a.substring(2)] = args[++i];
  }
  if (opts['pcgen'] == null || opts['out'] == null) {
    stderr.writeln('--pcgen and --out are required');
    exit(64);
  }
  final r = await PackBuilder(
    pcgen: opts['pcgen']!,
    pin: opts['pin']!,
    port: opts['port']!,
    portRef: opts['port-ref']!,
    out: opts['out']!,
  ).build();
  final l = r.list;
  stdout.writeln('pin ${l.pin}  port ${l.portCommit}');
  stdout.writeln('| Zip | Files | Bytes | SHA-256 |');
  stdout.writeln('|---|---|---|---|');
  for (final z in l.zips) {
    stdout.writeln('| ${z.name} | ${z.files} | ${z.size} | ${z.sha256.substring(0, 16)}… |');
  }
  for (final c in r.sets) {
    stdout.writeln('\n${c.spec.id} (${c.spec.root}): ${c.files.length} files, ${c.pccs.length} .pcc reached; licence: ${c.licence}');
    for (final f in c.extraFolders.toList()..sort()) {
      stdout.writeln('  + $f');
    }
    for (final m in c.missing.toList()..sort()) {
      stdout.writeln('  missing at the pin: $m');
    }
    for (final u in c.urls.toList()..sort()) {
      stdout.writeln('  URL (not packed): $u');
    }
  }
  stdout.writeln('\nport additions: ${l.zip(additionsZip)!.files} files; removes: ${l.removes.length}');
  for (final s in r.additionsSkipped) {
    stdout.writeln('  changed but in no shipped zip (left out): $s');
  }
}
