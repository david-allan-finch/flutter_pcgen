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

// FP-192b: the file list of the hosted data packs (FP-192 D2, D2b, D3, D5).
//
// tool/pack_data.dart writes it next to the zips; the app carries it and the
// downloader (FP-192c) reads it. Only this model lives in lib/: the code that
// reads git and writes zips is under tool/, so the shipped app never runs git.
//
// The JSON is written with sorted keys, two-space indent, LF and a final
// newline, so the same input gives the same bytes.

import 'dart:convert';

/// One zip: its file name, size in bytes, SHA-256 (lower-case hex) and the
/// number of files in it.
class PackZip {
  const PackZip({required this.name, required this.size, required this.sha256, required this.files});

  final String name;
  final int size;
  final String sha256;
  final int files;

  Map<String, Object?> toJson() => {'files': files, 'name': name, 'sha256': sha256, 'size': size};

  factory PackZip.fromJson(Map<String, Object?> j) =>
      PackZip(name: j['name']! as String, size: j['size']! as int, sha256: j['sha256']! as String, files: j['files']! as int);
}

/// One data set the user can choose (FP-192 D3).
class PackSet {
  const PackSet({
    required this.id,
    required this.name,
    required this.gameMode,
    required this.source,
    required this.licence,
    required this.size,
    required this.needs,
    required this.folders,
  });

  /// A short stable id, e.g. `35e_rsrd`.
  final String id;
  final String name;

  /// The game mode folder under system/gameModes.
  final String gameMode;

  /// Where the files come from: the set's root folder in the PCGen checkout.
  final String source;

  /// The licence as its .pcc files declare it (e.g. `OGL 1.0a`), with any
  /// LICENSE file it names.
  final String licence;

  /// The size of the set's own zip in bytes.
  final int size;

  /// The zips to install, in order: the set's zip, the system zip, then the
  /// port additions last (kept separate so the layering can change, D5).
  final List<String> needs;

  /// The folders the set's zip holds besides its root (what its .pcc files
  /// include), for review.
  final List<String> folders;

  Map<String, Object?> toJson() => {
        'folders': folders,
        'gameMode': gameMode,
        'id': id,
        'licence': licence,
        'name': name,
        'needs': needs,
        'size': size,
        'source': source,
      };

  factory PackSet.fromJson(Map<String, Object?> j) => PackSet(
        id: j['id']! as String,
        name: j['name']! as String,
        gameMode: j['gameMode']! as String,
        source: j['source']! as String,
        licence: j['licence']! as String,
        size: j['size']! as int,
        needs: [for (final n in j['needs']! as List) n as String],
        folders: [for (final f in j['folders']! as List) f as String],
      );
}

/// The whole list: the PCGen commit the data comes from (the pin), the port
/// commit the additions come from, every zip and every set.
class PackList {
  const PackList({
    required this.pin,
    required this.portCommit,
    required this.zips,
    required this.sets,
    this.removes = const [],
    this.builtWith = const {},
  });

  static const int formatVersion = 1;

  final String pin;
  final String portCommit;
  final List<PackZip> zips;
  final List<PackSet> sets;

  /// Paths from the pin that the port does not have (inside a shipped zip):
  /// the installer deletes them after the port additions.
  final List<String> removes;

  /// What made the zips (FP-192b review N2): the zips' bytes depend on the
  /// pack tool's version and the archive package's Deflate, e.g.
  /// `{"archive": "4.7.1", "packTool": "1"}`.
  final Map<String, String> builtWith;

  PackZip? zip(String name) {
    for (final z in zips) {
      if (z.name == name) return z;
    }
    return null;
  }

  Map<String, Object?> toJson() => {
        'builtWith': builtWith,
        'format': formatVersion,
        'pin': pin,
        'portCommit': portCommit,
        'removes': removes,
        'sets': [for (final s in sets) s.toJson()],
        'zips': [for (final z in zips) z.toJson()],
      };

  /// The list as written to disk: sorted keys, LF, final newline.
  String encode() => '${const JsonEncoder.withIndent('  ').convert(_sorted(toJson()))}\n';

  factory PackList.decode(String text) {
    final j = jsonDecode(text) as Map<String, Object?>;
    final format = j['format'];
    if (format != formatVersion) throw FormatException('Unknown pack list format: $format');
    return PackList(
      pin: j['pin']! as String,
      portCommit: j['portCommit']! as String,
      zips: [for (final z in j['zips']! as List) PackZip.fromJson(z as Map<String, Object?>)],
      sets: [for (final s in j['sets']! as List) PackSet.fromJson(s as Map<String, Object?>)],
      removes: [for (final r in (j['removes'] as List?) ?? const []) r as String],
      builtWith: {for (final e in ((j['builtWith'] as Map?) ?? const {}).entries) e.key as String: e.value as String},
    );
  }

  static Object? _sorted(Object? v) {
    if (v is Map) {
      final keys = v.keys.cast<String>().toList()..sort();
      return {for (final k in keys) k: _sorted(v[k])};
    }
    if (v is List) return [for (final e in v) _sorted(e)];
    return v;
  }
}
