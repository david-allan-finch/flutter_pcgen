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

// Groups the character files of a folder for the Open Character dialog and
// the start list (FP-30 R1). Before, both lists keyed their groups by the
// character's display name, so a Java "Sorcerer.pcg" and the port's
// "Sorcerer.pcgft" collided and one of them vanished from the list.
import 'dart:io';

import 'package:flutter_pcgen/src/app_identity.dart';
import 'package:path/path.dart' as p;

/// The label suffix for each kind of character file.
String characterFileKind(String path) {
  switch (p.extension(path).toLowerCase()) {
    case '.pcg':
      return 'PCGen';
    case '.pcgft':
      // FP-211g: the app's name, not "port" (a user never sees that word).
      return appDisplayName;
    case '.json':
      return 'JSON';
    default:
      return p.extension(path).replaceFirst('.', '');
  }
}

/// Groups [files] by character and returns label -> files (newest first),
/// sorted by label.
///
/// - A group holds the saves of one character of one file kind: by
///   FLUTTERPCG_UUID when the header has one, else by name, race and first
///   class, else by name. A Java .pcg and a port .pcgft are never in one group.
/// - The label is the character's name from the newest file and the kind:
///   "Sorcerer (PCGen)", "Sorcerer (PCGenApp)". Labels are unique: a second group
///   with the same label gets " 2", " 3", ... so no group is ever dropped.
/// - [headers] holds PCGCharacterIO.peekHeader results by path; [query]
///   filters on the name.
Map<String, List<File>> groupCharacterFiles(
  List<File> files,
  Map<String, Map<String, String>?> headers, {
  String query = '',
}) {
  final q = query.trim().toLowerCase();
  final byId = <String, List<File>>{};
  final names = <String, String>{};

  for (final file in files) {
    final header = headers[file.path];
    final name = header?['name']?.isNotEmpty == true
        ? header!['name']!
        : p.basenameWithoutExtension(file.path);
    if (q.isNotEmpty && !name.toLowerCase().contains(q)) continue;

    final kind = characterFileKind(file.path);
    final uuid = header?['charUuid'] ?? '';
    final race = header?['race'] ?? '';
    final firstClass = header?['firstClass'] ?? '';
    final String id;
    if (uuid.isNotEmpty) {
      id = 'uuid|$uuid';
    } else if (race.isNotEmpty || firstClass.isNotEmpty) {
      id = 'nrc|${name.toLowerCase()}|${race.toLowerCase()}|${firstClass.toLowerCase()}';
    } else {
      id = 'name|$name';
    }
    final key = '$kind|$id';
    byId.putIfAbsent(key, () => []).add(file);
    names[key] = name;
  }

  // Newest first: highest save version, then save time, then file time.
  for (final group in byId.values) {
    group.sort((a, b) {
      final ha = headers[a.path];
      final hb = headers[b.path];
      final va = int.tryParse(ha?['saveVersion'] ?? '') ?? -1;
      final vb = int.tryParse(hb?['saveVersion'] ?? '') ?? -1;
      if (va != vb) return vb.compareTo(va);
      final ta = ha?['savedAt'] ?? '';
      final tb = hb?['savedAt'] ?? '';
      if (ta.isNotEmpty && tb.isNotEmpty) return tb.compareTo(ta);
      return b.lastModifiedSync().compareTo(a.lastModifiedSync());
    });
  }

  final result = <String, List<File>>{};
  for (final entry in byId.entries) {
    final group = entry.value;
    final newest = headers[group.first.path];
    final name = newest?['name']?.isNotEmpty == true
        ? newest!['name']!
        : names[entry.key]!;
    final base = '$name (${characterFileKind(group.first.path)})';
    var label = base;
    for (var n = 2; result.containsKey(label); n++) {
      label = '$base $n';
    }
    result[label] = group;
  }

  return Map.fromEntries(
    result.entries.toList()
      ..sort((a, b) => a.key.toLowerCase().compareTo(b.key.toLowerCase())),
  );
}
