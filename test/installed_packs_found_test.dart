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
import 'package:flutter_pcgen/src/gui2/startup/data_manager.dart';
import 'package:flutter_pcgen/src/persistence/campaign_file_loader.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// A .pcglst in [dir] holding one campaign keyed [key] under data/[folder].
File buildPack(Directory dir, String id, String key, {String folder = 'fp69'}) {
  final archive = Archive();
  void add(String name, String text) {
    final b = utf8.encode(text);
    archive.addFile(ArchiveFile(name, b.length, b));
  }

  add('pack.json', jsonEncode({'id': id, 'name': key, 'version': '1.0.0', 'gameMode': 'FP69'}));
  add('data/$folder/$id.pcc', 'CAMPAIGN:$key\nKEY:$key\nGAMEMODE:FP69\nCLASS:${id}_classes.lst\n');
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

    await DataManager().installFromFile(pack.path, onProgress: (_, __) {});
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
        onProgress: (_, __) {});
    await CampaignFileLoader().run();
    final twins = Globals.getCampaignList().where((c) => c.getKeyName() == 'FP69 Twin Book').toList();
    expect(twins, hasLength(1));
    expect(p.isWithin(data.path, twins.single.getSourceUri()!.toFilePath()), isTrue);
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
