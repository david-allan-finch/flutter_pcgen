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

// FP-1: the .pcgch and .pcglst zip code after the move from archive 3 to 4
// (decodeBuffer became decodeStream; decoders stopped throwing on damaged
// data unless asked). No network; files live in a temp folder.

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_pcgen/src/gui2/startup/character_archive_manager.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tmp;

  setUp(() => tmp = Directory.systemTemp.createTempSync('fp1_archive_'));
  tearDown(() => tmp.deleteSync(recursive: true));

  File pcg(String name, String body) =>
      File(p.join(tmp.path, name))..writeAsStringSync(body);

  test('export writes a zip that readMetadata and a decoder read back', () async {
    final tordek = pcg('tordek.pcg',
        'CHARACTERNAME:Tordek\nRACE:Dwarf\nCLASS:Fighter=4\tCLASS:Rogue=1\n');
    final mialee = pcg('mialee.pcg', 'CHARACTERNAME:Mialee\nRACE:Elf\n');
    final out = p.join(tmp.path, 'out', 'party.pcgch');

    final path = await CharacterArchiveManager()
        .export(pcgFiles: [tordek, mialee], outputPath: out);
    expect(path, out);

    final meta = await CharacterArchiveManager().readMetadata(out);
    expect(meta, isNotNull);
    expect(meta!.characters.map((c) => c.name), ['Tordek', 'Mialee']);
    expect(meta.characters.first.level, 5);
    expect(meta.characters.first.classes, 'Fighter 4/Rogue 1');

    final zip = ZipDecoder().decodeBytes(File(out).readAsBytesSync());
    expect(zip.findFile('tordek.pcg')!.content, tordek.readAsBytesSync());
    expect(zip.findFile('mialee.pcg')!.content, mialee.readAsBytesSync());
  });

  test('readMetadata gives null for a file that is not a zip', () async {
    final bad = pcg('bad.pcgch', 'not a zip at all');
    expect(await CharacterArchiveManager().readMetadata(bad.path), isNull);
  });

  test('import of a damaged archive throws, as with archive 3', () async {
    final big = pcg('big.pcg', 'CHARACTERNAME:Big\n${'NOTE:x\n' * 5000}');
    final out = p.join(tmp.path, 'big.pcgch');
    await CharacterArchiveManager().export(pcgFiles: [big], outputPath: out);
    final bytes = File(out).readAsBytesSync();
    final cut = File(p.join(tmp.path, 'cut.pcgch'))
      ..writeAsBytesSync(bytes.sublist(0, bytes.length ~/ 2));

    await expectLater(
        CharacterArchiveManager()
            .import(cut.path, destination: p.join(tmp.path, 'chosen')),
        throwsA(isA<ArchiveException>()));
    expect(Directory(p.join(tmp.path, 'chosen')).existsSync(), isFalse,
        reason: 'nothing is written from a damaged archive');
  });

  test('readPackMetadata reads pack.json from a .pcglst', () async {
    final json = utf8.encode(jsonEncode({
      'id': 'srd35',
      'name': 'SRD 3.5',
      'version': '1.2.0',
      'contents': ['data/srd35'],
    }));
    final archive = Archive()
      ..addFile(ArchiveFile('pack.json', json.length, json));
    final file = File(p.join(tmp.path, 'srd.pcglst'))
      ..writeAsBytesSync(ZipEncoder().encode(archive));

    final meta = await DataManager().readPackMetadata(file.path);
    expect(meta, isNotNull);
    expect(meta!.id, 'srd35');
    expect(meta.version, '1.2.0');
    expect(meta.contents, ['data/srd35']);

    final notZip = pcg('x.pcglst', 'nope');
    expect(await DataManager().readPackMetadata(notZip.path), isNull);
  });
}
