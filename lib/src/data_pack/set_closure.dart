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
//
// Based on PCGen (pcgen.org)

// FP-192b/FP-192d: the data sets and the rules that say which files a set
// takes (its root folder, the closure of the .pcc files it reaches, the
// folders they name, the licence texts). Shared by the pack tool
// (tool/pack/pack_builder.dart, reading git objects at the pin) and the
// app's "latest (not tested)" download (FP-192d, reading PCGen's GitHub
// tree), so both build a set the same way.

import 'dart:typed_data';

import 'package:flutter_pcgen/src/data_pack/pcc_files.dart';
import 'package:path/path.dart' as p;

/// A tree of files at one commit: the pin in a git checkout, or a GitHub
/// tree.
abstract class SourceTree {
  String get commit;
  Iterable<String> get paths;
  bool has(String path);

  /// The bytes of each path in [paths].
  Future<Map<String, Uint8List>> read(Iterable<String> paths);
}

bool _under(String path, String folder) => path.startsWith('$folder/');

/// One data set (FP-192 D3).
class SetSpec {
  const SetSpec(this.id, this.name, this.gameMode, this.root);
  final String id;
  final String name;
  final String gameMode;

  /// The set's root folder in the checkout.
  final String root;
}

/// The first version's sets (D3 answer A, 2026-12-08).
const List<SetSpec> defaultSets = [
  SetSpec('35e_rsrd', '3.5e SRD', '35e', 'data/35e/wizards_of_the_coast/rsrd'),
  SetSpec('pf1_core', 'Pathfinder 1e core', 'Pathfinder', 'data/pathfinder/paizo/roleplaying_game/core_rulebook'),
  SetSpec('msrd', 'd20 Modern SRD', 'Modern', 'data/modern/wizards_of_the_coast/msrd'),
  SetSpec('3e_srd', '3e SRD', '3e', 'data/3e/wizards_of_the_coast/srd'),
  // The pin's 5e set is the SRD 5.0 (_system_reference_document_5.0.pcc).
  SetSpec('5e_srd50', '5e SRD 5.0', '5e', 'data/5e/wizards_of_the_coast/srd5'),
];


/// The top folders the system zip holds, and the port additions compare.
const List<String> systemFolders = ['system', 'outputsheets', 'preview'];
const String oglText = 'system/opengaminglicense.10a.txt';

/// What one set's .pcc files reach.
class SetContents {
  SetContents(this.spec);
  final SetSpec spec;
  final Set<String> files = {};
  final Set<String> pccs = {};

  /// Folders outside the root that the set takes files from.
  final Set<String> extraFolders = {};

  /// Named paths that are not files at the pin (reported, never dropped
  /// silently).
  final Set<String> missing = {};
  final Set<String> urls = {};
  final Set<String> licenceFiles = {};
  bool ogl = false;
  bool licenceText = false;

  /// The licence as the .pcc files declare it, then the OGL.txt files the
  /// zip carries (named even when no .pcc declares a licence).
  String get licence {
    final parts = <String>[
      if (ogl) 'OGL 1.0a',
      if (licenceText) 'LICENSE text in .pcc',
      for (final f in licenceFiles.toList()..sort()) 'LICENSE FILE $f',
    ];
    final declared = parts.isEmpty ? 'not declared in its .pcc files' : parts.join('; ');
    final texts = [for (final f in files) if (p.posix.basename(f).toLowerCase() == 'ogl.txt') f]..sort();
    return texts.isEmpty ? declared : '$declared; text: ${texts.join(', ')}';
  }
}

/// What [spec]'s .pcc files reach in [tree].
Future<SetContents> setContents(SourceTree tree, SetSpec spec) async {
  final c = SetContents(spec);
  final reader = PccReader(tree.has);
  final rootFiles = tree.paths.where((f) => _under(f, spec.root)).toList();
  if (rootFiles.isEmpty) throw StateError('${spec.root} is not in ${tree.commit}');
  c.files.addAll(rootFiles);
  final queue = [for (final f in rootFiles) if (f.toLowerCase().endsWith('.pcc')) f];
  while (queue.isNotEmpty) {
    final batch = [for (final f in queue) if (c.pccs.add(f)) f];
    queue.clear();
    final bytes = await tree.read(batch);
    for (final pcc in batch) {
      final info = reader.read(pcc, bytes[pcc]!);
      c.ogl |= info.ogl;
      c.licenceText |= info.licenceText;
      c.licenceFiles.addAll(info.licenceFiles);
      c.urls.addAll(info.urls);
      for (final f in info.named) {
        if (!tree.has(f)) {
          c.missing.add(f);
          continue;
        }
        c.files.add(f);
        if (!_under(f, spec.root) && !info.single.contains(f)) c.extraFolders.add(p.posix.dirname(f));
      }
      for (final inc in info.includes) {
        if (tree.has(inc) && !c.pccs.contains(inc)) queue.add(inc);
      }
      if (!_under(pcc, spec.root)) c.extraFolders.add(p.posix.dirname(pcc));
    }
  }
  // Every included folder comes whole (its own files; subfolders only
  // when something in them is named or it is the root).
  for (final folder in c.extraFolders) {
    c.files.addAll(tree.paths.where((f) => p.posix.dirname(f) == folder));
  }
  // Licence files: the nearest OGL.txt above each folder, and the game
  // system's OGL text.
  final folders = {for (final f in c.files) p.posix.dirname(f)};
  for (var folder in folders) {
    while (folder.contains('/')) {
      final ogl = tree.paths.where((f) => p.posix.dirname(f) == folder && p.posix.basename(f).toLowerCase() == 'ogl.txt');
      if (ogl.isNotEmpty) {
        c.files.addAll(ogl);
        break;
      }
      folder = p.posix.dirname(folder);
    }
  }
  if (tree.has(oglText)) c.files.add(oglText);
  return c;
}
