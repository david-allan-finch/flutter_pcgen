// FP-192f criterion 2: a release build carries no PCGen data (data/,
// system/, preview/, output sheets): the data is downloaded (FP-192c) or
// read from a Java install (FP-192a), never shipped inside the app.
//
// The check reads a build's file list: a folder (Windows runner/Release,
// the Linux bundle, a macOS .app) or an archive read as a zip (.apk, .aab,
// .ipa). Flutter's own files are allowed, including Windows/Linux
// `<exe>/data` (flutter_assets, icudtl.dat, app.so).

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

/// The kinds of PCGen file a release must not carry.
const Set<String> pcgenExtensions = {'.pcc', '.lst', '.ftl', '.pcg', '.pcgft', '.pcglst'};

/// PCGen's own top folders. A build carries none of them, whatever the files
/// in them are (FP-192f review F1: preview/ and system/ hold .htm, .css,
/// .png, .txt and more): not directly under `flutter_assets/`, not at the top
/// of a desktop bundle, and not in a macOS app's `Contents/Resources/`.
const Set<String> pcgenFolders = {'data', 'system', 'preview', 'outputsheets'};

/// PCGen file names flagged wherever they are (FP-192f check, item 1: the
/// name net). The app's own copy of the OGL is [allowedCopies].
const Set<String> pcgenNames = {'opengaminglicense.10a.txt'};

/// The one PCGen text the app carries on purpose (FP-192d: shown before a
/// data set is downloaded), as a path under `flutter_assets/`.
const Set<String> allowedCopies = {'assets/licences/ogl_1.0a.txt'};

/// Whether [path] is one of [allowedCopies] in a build.
bool isAllowedCopy(String path) {
  final n = path.replaceAll(r'\', '/').toLowerCase();
  return allowedCopies.any((a) => n.endsWith('flutter_assets/$a'));
}

/// What Flutter itself puts under a desktop bundle's top `data/` folder.
const Set<String> flutterDataEntries = {'flutter_assets', 'icudtl.dat', 'app.so'};

/// The paths in [paths] (relative, any separator) that are PCGen data.
/// [bundled] allows the interim Android "bundled" flavor's packs folder.
List<String> pcgenDataIn(Iterable<String> paths, {bool bundled = false}) {
  final bad = <String>[];
  for (final raw in paths) {
    final path = raw.replaceAll(r'\', '/');
    final segs = path.toLowerCase().split('/').where((s) => s.isNotEmpty).toList();
    if (segs.isEmpty) continue;
    final name = segs.last;
    final dot = name.lastIndexOf('.');
    final ext = dot < 0 ? '' : name.substring(dot);
    bool seq(String a, String b) {
      for (var i = 0; i + 1 < segs.length; i++) {
        if (segs[i] == a && segs[i + 1] == b) return true;
      }
      return false;
    }

    // A PCGen folder where an asset or bundle root starts.
    bool pcgenFolderAt(int i) => i < segs.length - 1 && pcgenFolders.contains(segs[i]);
    var inFolder = segs.first != 'data' && pcgenFolderAt(0); // desktop top (data/ below)
    for (var i = 0; i + 1 < segs.length && !inFolder; i++) {
      if (segs[i] == 'flutter_assets') inFolder = pcgenFolderAt(i + 1);
      if (segs[i] == 'contents' && segs[i + 1] == 'resources') inFolder = pcgenFolderAt(i + 2);
    }

    final packs = segs.contains('bundled_packs');
    if (packs && bundled) continue;
    if (isAllowedCopy(path)) continue;
    if (packs ||
        inFolder ||
        pcgenExtensions.contains(ext) || // a second net
        pcgenNames.contains(name) || // the name net
        segs.contains('gamemodes') || // a game mode folder anywhere
        seq('system', 'gamemodes') ||
        segs.contains('outputsheets') ||
        (segs.first == 'data' && (segs.length < 2 || !flutterDataEntries.contains(segs[1])))) {
      bad.add(path);
    }
  }
  bad.sort();
  return bad;
}

/// Git's blob hash: SHA-1 of `blob <size>\0` and the bytes.
String gitBlob(List<int> bytes) => sha1.convert([...utf8.encode('blob ${bytes.length}\u0000'), ...bytes]).toString();

/// The git blob hashes of PCGen's files (FP-192f check, item 1: the content
/// net): every file of data/, system/, outputsheets/ and preview/ at [pin] in
/// the PCGen checkout [pcgen], and the port's own files there ([port], its
/// repository). Git stores text with LF line ends.
Set<String> pcgenBlobs(String pcgen, String pin, String port) {
  Iterable<String> blobs(String repo, List<String> args) {
    final r = Process.runSync('git', ['-C', repo, ...args]);
    if (r.exitCode != 0) throw StateError('git ${args.join(' ')} in $repo: ${r.stderr}');
    return [
      for (final l in (r.stdout as String).split('\n'))
        if (l.trim().isNotEmpty) l.split(RegExp(r'\s+'))[args.first == 'ls-files' ? 1 : 2] // ls-files -s: mode sha stage; ls-tree: mode type sha
    ];
  }

  const folders = ['data', 'system', 'outputsheets', 'preview'];
  return {
    ...blobs(pcgen, ['ls-tree', '-r', pin, '--', ...folders]),
    ...blobs(port, ['ls-files', '-s', '--', ...folders]),
  }..remove(_emptyBlob);
}

const String _emptyBlob = 'e69de29bb2d1d6434b8b29ae775ad8c2e48c5391';

/// The git blob of PCGen's OGL text at [pin] in the checkout [pcgen]: the
/// only bytes the app's own copy ([allowedCopies]) may hold.
String pinOglBlob(String pcgen, String pin) {
  final r = Process.runSync('git', ['-C', pcgen, 'rev-parse', '$pin:system/opengaminglicense.10a.txt']);
  if (r.exitCode != 0) throw StateError('no OGL text at $pin in $pcgen: ${r.stderr}');
  return (r.stdout as String).trim();
}

/// The files of [files] (path to bytes) whose bytes are a PCGen file of
/// [blobs], as they are or with CRLF line ends turned to LF. Files under 16
/// bytes are not compared (too short to tell). An [allowedCopies] path
/// passes only when its bytes are [oglBlob] (192d review N2): any other
/// content under that name is flagged.
List<String> pcgenContentIn(Map<String, List<int> Function()> files, Set<String> blobs, {required String oglBlob}) {
  final bad = <String>[];
  for (final e in files.entries) {
    if (isAllowedCopy(e.key)) {
      if (gitBlob(e.value()) != oglBlob) bad.add(e.key);
      continue;
    }
    final bytes = e.value();
    if (bytes.length < 16) continue;
    if (blobs.contains(gitBlob(bytes))) {
      bad.add(e.key);
      continue;
    }
    final lf = <int>[];
    for (var i = 0; i < bytes.length; i++) {
      if (bytes[i] == 13 && i + 1 < bytes.length && bytes[i + 1] == 10) continue;
      lf.add(bytes[i]);
    }
    if (lf.length != bytes.length && blobs.contains(gitBlob(lf))) bad.add(e.key);
  }
  bad.sort();
  return bad;
}
