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

// FP-69: a data pack Install Data extracts is found by the campaign scan,
// with no restart, on desktop as on Android and iOS. Java's Install Data
// writes a pack into the data, vendor data or homebrew folder, all of which
// its campaign scan reads; the port's Install Data extracts into its packs
// folder (DataManager.baseDir, `<documents>/pcgen`), so the scan reads that
// folder's `data` as well.
//
// Every folder here is a temp folder: DataManager.baseDirForTest stands for
// the documents folder and the pccFilesPath setting for @data, so nothing is
// written to, or read from, the user's real folders.

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/gui2/pc_gen_frame.dart' show missingSourcesNotOffered;
import 'package:flutter_pcgen/src/gui2/startup/archive_paths.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_manager.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'data_packs_screen_test.dart' show buildJavaDataSet;

/// A .pcglst in [dir] holding one campaign keyed [key] under data/[folder].
File buildPack(Directory dir, String id, String key,
    {String folder = 'fp69', String mode = 'FP69'}) {
  final archive = Archive();
  void add(String name, String text) {
    final b = utf8.encode(text);
    archive.addFile(ArchiveFile(name, b.length, b));
  }

  add('pack.json', jsonEncode({'id': id, 'name': key, 'version': '1.0.0', 'gameMode': mode}));
  add('data/$folder/$id.pcc', 'CAMPAIGN:$key\nKEY:$key\nGAMEMODE:$mode\nCLASS:${id}_classes.lst\n');
  add('data/$folder/${id}_classes.lst', 'CLASS:Packer\tHD:8\tTYPE:Base.PC\n');
  return File(p.join(dir.path, '$id.pcglst'))..writeAsBytesSync(ZipEncoder().encode(archive));
}

void main() {
  late Directory tmp, docs, data;
  final settings = ConfigurationSettings.getInstance();
  late String? pccBefore;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('fp69_');
    docs = Directory(p.join(tmp.path, 'documents', 'pcgen'));
    data = Directory(p.join(tmp.path, 'app', 'data'))..createSync(recursive: true);
    DataManager.baseDirForTest = docs.path;
    pccBefore = settings.getProperty(ConfigurationSettings.pccFilesDir);
    settings.setProperty(ConfigurationSettings.pccFilesDir, data.path);
    ConfigurationSettings.setPackRoot(null);
  });
  tearDown(() {
    DataManager.baseDirForTest = null;
    ConfigurationSettings.setPackRoot(null);
    settings.setProperty(ConfigurationSettings.pccFilesDir, pccBefore ?? '@data');
    tmp.deleteSync(recursive: true);
  });

  Iterable<String> keys() => Globals.getCampaignList().map((c) => c.getKeyName());

  test('baseDirForTest: the packs folder is the test folder, not the documents folder', () async {
    expect((await DataManager.baseDir).path, docs.path);
    expect(docs.existsSync(), isTrue);
  });

  test('a pack installed by Install Data is found by the next scan, with no restart', () async {
    final pack = buildPack(tmp, 'fp69a', 'FP69 Installed Book');
    await CampaignFileLoader().run();
    expect(keys(), isNot(contains('FP69 Installed Book')), reason: 'not installed yet');

    await DataManager().installFromFile(pack.path, onProgress: (_, _) {});
    expect(File(p.join(docs.path, 'data', 'fp69', 'fp69a.pcc')).existsSync(), isTrue,
        reason: 'extracted into the packs folder');
    expect(ConfigurationSettings.packRoot, docs.path);

    await CampaignFileLoader().run();
    expect(keys(), contains('FP69 Installed Book'));
    final c = Globals.getCampaignList().firstWhere((c) => c.getKeyName() == 'FP69 Installed Book');
    expect(p.isWithin(p.join(docs.path, 'data'), c.getSourceUri()!.toFilePath()), isTrue);
  });

  test('start-up on desktop (configurePackRoot): packs installed before are found', () async {
    // Installed in an earlier run: extracted, and the pack root not yet set.
    await DataManager.extractPack(buildPack(tmp, 'fp69b', 'FP69 Earlier Book'), docs..createSync(recursive: true));
    await CampaignFileLoader().run();
    expect(keys(), isNot(contains('FP69 Earlier Book')), reason: 'no packs folder set: not scanned');

    await DataManager().configurePackRoot();
    await CampaignFileLoader().run();
    expect(keys(), contains('FP69 Earlier Book'));
  });

  test('a campaign in both @data and a pack keeps the @data copy', () async {
    final own = Directory(p.join(data.path, 'own'))..createSync();
    File(p.join(own.path, 'twin.pcc'))
        .writeAsStringSync('CAMPAIGN:FP69 Twin Book\nKEY:FP69 Twin Book\nGAMEMODE:FP69\n');
    await DataManager().installFromFile(buildPack(tmp, 'fp69c', 'FP69 Twin Book').path,
        onProgress: (_, _) {});
    await CampaignFileLoader().run();
    final twins = Globals.getCampaignList().where((c) => c.getKeyName() == 'FP69 Twin Book').toList();
    expect(twins, hasLength(1));
    expect(p.isWithin(data.path, twins.single.getSourceUri()!.toFilePath()), isTrue);
  });

  test("Java's data set (.zip with install.lst): its data/ files are installed "
      'and found; the rest is not installed', () async {
    final zip = buildJavaDataSet(tmp, 'fp69j', 'FP69 Javan Book');
    final meta = await DataManager().installFromFile(zip.path, onProgress: (_, _) {});
    expect(meta.name, 'FP69 Javan Book');
    expect(meta.description, contains('1 file(s) outside data/ are not'));
    expect(File(p.join(docs.path, 'data', 'fp69j', 'fp69j.pcc')).existsSync(), isTrue);
    expect(File(p.join(docs.path, 'outputsheets', 'fp69j.htm')).existsSync(), isFalse);
    await CampaignFileLoader().run();
    expect(keys(), contains('FP69 Javan Book'));
    expect((await DataManager().getInstalledPacks()).map((x) => x.metadata.name),
        contains('FP69 Javan Book'));
  });

  test("a Java data set entry that would land outside the packs folder (zip "
      'slip) refuses the whole set, nothing written', () async {
    final archive = Archive();
    void add(String n, String text) {
      final b = utf8.encode(text);
      archive.addFile(ArchiveFile(n, b.length, b));
    }
    add('install.lst', 'CAMPAIGN:Slip\n');
    add('data/slip/slip.pcc', 'CAMPAIGN:Slip\nKEY:Slip\n');
    add('data/../../escaped.txt', 'out');
    final zip = File(p.join(tmp.path, 'slip.zip'))..writeAsBytesSync(ZipEncoder().encode(archive));
    await expectLater(DataManager().installFromFile(zip.path, onProgress: (_, _) {}),
        throwsA(isA<UnsafeArchiveEntryException>()));
    expect(Directory(p.join(docs.path, 'data')).existsSync(), isFalse);
    expect(File(p.join(docs.path, '..', 'escaped.txt')).existsSync(), isFalse);
    expect(File(p.join(tmp.path, 'escaped.txt')).existsSync(), isFalse);
  });

  test('a zip with neither pack.json nor install.lst is refused, nothing written', () async {
    final archive = Archive();
    final b = utf8.encode('CAMPAIGN:Stray\n');
    archive.addFile(ArchiveFile('data/stray/stray.pcc', b.length, b));
    final zip = File(p.join(tmp.path, 'stray.zip'))..writeAsBytesSync(ZipEncoder().encode(archive));
    await expectLater(DataManager().installFromFile(zip.path, onProgress: (_, _) {}),
        throwsA(predicate((e) => '$e'.contains('install.lst'))));
    expect(Directory(p.join(docs.path, 'data')).existsSync(), isFalse);
  });

  test("the question names the missing sources no offered pack holds", () {
    expect(missingSourcesNotOffered(['book one', 'Book Two'], ['Book One']), ['Book Two']);
    expect(missingSourcesNotOffered(['Book One']), ['Book One'],
        reason: 'FP-192c: the data sets list no campaign keys');
  });

  test('Android and iOS: the packs folder is @data itself, scanned once', () async {
    await DataManager.extractPack(buildPack(tmp, 'fp69d', 'FP69 Mobile Book'), docs..createSync(recursive: true));
    settings.setProperty(ConfigurationSettings.pccFilesDir, p.join(docs.path, 'data'));
    ConfigurationSettings.setPackRoot(docs.path);
    final loader = CampaignFileLoader();
    await loader.run();
    expect(keys(), contains('FP69 Mobile Book'));
    expect(loader.getMaximum(), 1, reason: 'one .pcc, listed once');
  });
}
