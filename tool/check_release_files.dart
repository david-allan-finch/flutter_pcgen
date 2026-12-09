// FP-192f criterion 2: checks that a built app carries no PCGen data.
//
//   dart run tool/check_release_files.dart [--bundled] [--pcgen <checkout>] <build output>
//
// <build output> is a folder (Windows build/windows/x64/runner/Release, the
// Linux bundle, a macOS .app) or an archive read as a zip (.apk, .aab, .ipa).
// --bundled allows the Android bundled flavor's packs folder (and only that).
// --pcgen adds the content net: a file whose bytes are any PCGen file at the
// pin (assets/data_packs/packs.json) or one of the port's own data files is
// flagged, whatever its name and folder (the app's own OGL copy aside).
// Exit 0 when clean; 1 with the offending paths listed.

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;

import 'release/release_files.dart';

Future<void> main(List<String> args) async {
  final bundled = args.contains('--bundled');
  final i = args.indexOf('--pcgen');
  final pcgen = i >= 0 && i + 1 < args.length ? args[i + 1] : null;
  final rest = [
    for (var k = 0; k < args.length; k++)
      if (args[k] != '--bundled' && args[k] != '--pcgen' && (k == 0 || args[k - 1] != '--pcgen')) args[k]
  ];
  if (rest.length != 1 || (i >= 0 && pcgen == null)) {
    stderr.writeln('usage: dart run tool/check_release_files.dart [--bundled] [--pcgen <checkout>] <build folder or .apk/.aab/.ipa>');
    exit(64);
  }
  final paths = listBuild(rest.single);
  final bad = pcgenDataIn(paths, bundled: bundled).toSet();
  if (pcgen != null) {
    final pin = (jsonDecode(File('assets/data_packs/packs.json').readAsStringSync()) as Map<String, Object?>)['pin']! as String;
    final blobs = pcgenBlobs(pcgen, pin, Directory.current.path);
    final content = pcgenContentIn(readBuild(rest.single), blobs, oglBlob: pinOglBlob(pcgen, pin));
    stdout.writeln('content net: ${blobs.length} PCGen files at ${pin.substring(0, 10)}; ${content.length} copies found');
    bad.addAll(content);
  } else {
    stdout.writeln('content net: off (give --pcgen <checkout>)');
  }
  stdout.writeln('${paths.length} files in ${rest.single}');
  if (bad.isEmpty) {
    stdout.writeln('no PCGen data${bundled ? ' (bundled packs allowed)' : ''}');
    return;
  }
  stdout.writeln('${bad.length} PCGen data files:');
  for (final b in (bad.toList()..sort()).take(50)) {
    stdout.writeln('  $b');
  }
  if (bad.length > 50) stdout.writeln('  ...');
  exitCode = 1;
}

/// The file list of a build folder or archive, as relative '/' paths.
List<String> listBuild(String target) {
  if (FileSystemEntity.isDirectorySync(target)) {
    return [
      for (final e in Directory(target).listSync(recursive: true, followLinks: false))
        if (e is File) p.relative(e.path, from: target).replaceAll(r'\', '/'),
    ];
  }
  final input = InputFileStream(target);
  try {
    return [for (final f in ZipDecoder().decodeStream(input).files) if (f.isFile) f.name];
  } finally {
    input.closeSync();
  }
}

/// The files of a build folder or archive with a reader of their bytes.
Map<String, List<int> Function()> readBuild(String target) {
  if (FileSystemEntity.isDirectorySync(target)) {
    return {
      for (final e in Directory(target).listSync(recursive: true, followLinks: false))
        if (e is File) p.relative(e.path, from: target).replaceAll(r'\', '/'): e.readAsBytesSync,
    };
  }
  final input = InputFileStream(target);
  try {
    return {
      for (final f in ZipDecoder().decodeStream(input).files)
        if (f.isFile) f.name: (() {
          final bytes = f.content as List<int>;
          return () => bytes;
        })(),
    };
  } finally {
    input.closeSync();
  }
}
