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

// Where archive entries may be written (FP-7).
//
// An entry named like "..\..\x" or "/x" must never be written outside the
// folder the archive is extracted into ("zip slip"). Every entry is checked
// before anything is written, so a bad archive changes nothing.

import 'package:path/path.dart' as p;

/// Thrown when an archive holds entries that would land outside its target.
class UnsafeArchiveEntryException implements Exception {
  UnsafeArchiveEntryException(this.entries, this.target);
  final List<String> entries;
  final String target;

  @override
  String toString() => 'The archive has ${entries.length} entr'
      '${entries.length == 1 ? 'y' : 'ies'} that would be written outside '
      '$target, so nothing was written: ${entries.take(5).join(', ')}'
      '${entries.length > 5 ? ', ...' : ''}';
}

/// The path [entryName] extracts to inside [targetDir], or null when it would
/// leave it (or is the folder itself). Archive names use "/"; "\" is taken as
/// a separator too, as Windows would.
String? safeEntryPath(String targetDir, String entryName) {
  final name = entryName.replaceAll('\\', '/');
  if (name.isEmpty || name.startsWith('/') || p.isAbsolute(name) ||
      RegExp(r'^[A-Za-z]:').hasMatch(name)) {
    return null;
  }
  final root = p.normalize(p.absolute(targetDir));
  final out = p.normalize(p.join(root, p.joinAll(name.split('/'))));
  return p.isWithin(root, out) ? out : null;
}

/// Checks every name in [entryNames] against [targetDir]; throws an
/// [UnsafeArchiveEntryException] naming the bad ones, if any.
void checkArchiveEntries(String targetDir, Iterable<String> entryNames) {
  final bad = [
    for (final n in entryNames)
      if (safeEntryPath(targetDir, n) == null) n
  ];
  if (bad.isNotEmpty) throw UnsafeArchiveEntryException(bad, targetDir);
}
