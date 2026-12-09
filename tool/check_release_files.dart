// FP-192f criterion 2: checks that a built app carries no PCGen data.
//
//   dart run tool/check_release_files.dart [--bundled] <build output>
//
// <build output> is a folder (Windows build/windows/x64/runner/Release, the
// Linux bundle, a macOS .app) or an archive read as a zip (.apk, .aab, .ipa).
// --bundled allows the Android bundled flavor's packs folder (and only that).
// Exit 0 when clean; 1 with the offending paths listed.

import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;

import 'release/release_files.dart';

Future<void> main(List<String> args) async {
  final bundled = args.contains('--bundled');
  final rest = args.where((a) => a != '--bundled').toList();
  if (rest.length != 1) {
    stderr.writeln('usage: dart run tool/check_release_files.dart [--bundled] <build folder or .apk/.aab/.ipa>');
    exit(64);
  }
  final paths = listBuild(rest.single);
  final bad = pcgenDataIn(paths, bundled: bundled);
  stdout.writeln('${paths.length} files in ${rest.single}');
  if (bad.isEmpty) {
    stdout.writeln('no PCGen data${bundled ? ' (bundled packs allowed)' : ''}');
    return;
  }
  stdout.writeln('${bad.length} PCGen data files:');
  for (final b in bad.take(50)) {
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
