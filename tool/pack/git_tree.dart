// FP-192b: read a git repository at one commit, from git's objects only.
//
// Only read-only git commands are run (rev-parse, show, ls-tree, cat-file),
// so the checkout's working files and index are never read or written, and
// local edits or logs in the checkout cannot leak into a pack.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_pcgen/src/data_pack/set_closure.dart';

class GitTree implements SourceTree {
  @override
  Iterable<String> get paths => blobs.keys;
  @override
  bool has(String path) => blobs.containsKey(path);

  GitTree._(this.repo, this.commit, this.commitTime, this.blobs);

  /// The repository folder.
  final String repo;

  /// The full commit hash.
  @override
  final String commit;

  /// The commit time (seconds since the epoch, UTC).
  final int commitTime;

  /// Every file at the commit: repo-relative path ('/' separators) -> blob
  /// hash. Symbolic links and submodules are left out.
  final Map<String, String> blobs;

  static Future<String> _git(String repo, List<String> args) async {
    final r = await Process.run('git', ['-C', repo, ...args], stdoutEncoding: utf8);
    if (r.exitCode != 0) throw StateError('git ${args.join(' ')} in $repo failed: ${r.stderr}');
    return r.stdout as String;
  }

  /// Reads [ref] in [repo]: its commit, time and file list.
  static Future<GitTree> open(String repo, String ref) async {
    final commit = (await _git(repo, ['rev-parse', '--verify', '$ref^{commit}'])).trim();
    final time = int.parse((await _git(repo, ['show', '-s', '--format=%ct', commit])).trim());
    final out = await _git(repo, ['-c', 'core.quotePath=false', 'ls-tree', '-r', '-z', '--full-tree', commit]);
    final blobs = <String, String>{};
    for (final entry in out.split('\x00')) {
      if (entry.isEmpty) continue;
      final tab = entry.indexOf('\t');
      final meta = entry.substring(0, tab).split(' '); // mode type hash
      if (meta[1] != 'blob' || meta[0] == '120000') continue;
      blobs[entry.substring(tab + 1)] = meta[2];
    }
    return GitTree._(repo, commit, time, blobs);
  }

  /// The bytes of each path in [paths], read in one `git cat-file --batch`.
  @override
  Future<Map<String, Uint8List>> read(Iterable<String> paths) async {
    final list = paths.toList();
    final result = <String, Uint8List>{};
    if (list.isEmpty) return result;
    final p = await Process.start('git', ['-C', repo, 'cat-file', '--batch']);
    final err = p.stderr.transform(utf8.decoder).join();
    final buf = BytesBuilder(copy: false);
    final done = p.stdout.forEach(buf.add);
    for (final path in list) {
      final hash = blobs[path];
      if (hash == null) throw ArgumentError('$path is not in $commit');
      p.stdin.add(utf8.encode('$hash\n'));
    }
    await p.stdin.close();
    await done;
    final code = await p.exitCode;
    if (code != 0) throw StateError('git cat-file failed: ${await err}');
    final bytes = buf.takeBytes();
    var pos = 0;
    for (final path in list) {
      final nl = bytes.indexOf(10, pos);
      final header = ascii.decode(bytes.sublist(pos, nl)).split(' '); // hash type size
      if (header.length != 3 || header[1] != 'blob') throw StateError('Unexpected cat-file header for $path: $header');
      final size = int.parse(header[2]);
      result[path] = Uint8List.sublistView(bytes, nl + 1, nl + 1 + size);
      pos = nl + 1 + size + 1; // the content, then a newline
    }
    return result;
  }
}
