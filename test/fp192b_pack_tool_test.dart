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

// FP-192b: the pack tool (tool/pack_data.dart) on a small fixture: two git
// repositories made here (a "PCGen checkout" and a "port"), never the real
// ones. Criteria 1-5 of FP-192b.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_pcgen/src/data_pack/pack_list.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../tool/pack/git_tree.dart';
import '../tool/pack/pack_builder.dart';
import '../tool/pack/stable_zip.dart';

late Directory tmp;

void git(String repo, List<String> args, {String date = '2025-03-04T05:06:08Z'}) {
  final r = Process.runSync('git', ['-C', repo, '-c', 'user.name=Fixture', '-c', 'user.email=fixture@example.invalid', '-c', 'core.autocrlf=false', ...args],
      environment: {'GIT_AUTHOR_DATE': date, 'GIT_COMMITTER_DATE': date});
  if (r.exitCode != 0) throw StateError('git $args: ${r.stderr}');
}

void write(String repo, Map<String, String> files) {
  files.forEach((path, text) {
    File(p.join(repo, path))
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(text);
  });
}

const set1 = 'data/gm/pub/set1';

/// The fixture PCGen checkout.
Map<String, String> pinFiles() => {
      '$set1/set1.pcc': [
        'CAMPAIGN:Set One\tGAMEMODE:gm',
        'ISOGL:YES',
        'LICENSE:FILE=licence.html',
        'LICENSE:Some licence text',
        'RACE:races.lst|(INCLUDE:Elf)', // relative, with an include
        'CLASS:@/gm/shared/classes.lst', // @ = data
        'ABILITY:*/_universal/abilities.lst', // * = homebrew, vendor, else data
        'SKILL:*/vend.lst', // * found in vendordata
        r'SPELL:@\gm\pub\spells\spells.lst', // backslashes
        'DEITY:&/vendor_only.lst', // & = vendordata
        'LOGO:@/logos/pub.png',
        'FEAT:@/gm/feats/feats.lst', // Java's deprecated CampaignFeatToken
        'COVER:http://example.invalid/cover.png', // a URL: not a file
        'EQUIPMENT:@/gm/pub/missing.lst', // not at the pin: reported
        'LSTEXCLUDE:@/gm/excl/a.lst|@/gm/excl/b.lst',
        'PCC:sub/sub.pcc', // a chain: sub.pcc includes another folder's .pcc
        '#RACE:@/gm/commented/x.lst', // a comment names nothing
        '#old line\tRACE:@/gm/commented/x.lst', // nor a comment holding a tab
      ].join('\n'),
      '$set1/races.lst': 'Elf\n',
      '$set1/licence.html': '<p>licence</p>\n',
      '$set1/readme.txt': 'readme\n',
      '$set1/sub/sub.pcc': 'PCC:@/gm/other/other.pcc\nTEMPLATE:templates.lst\n',
      '$set1/sub/templates.lst': 'T\n',
      'data/gm/other/other.pcc': 'KIT:kits.lst\n',
      'data/gm/other/kits.lst': 'K\n',
      'data/gm/other/unnamed_extra.lst': 'in an included folder\n',
      'data/gm/other/deeper/not_named.lst': 'a subfolder nobody names\n',
      'data/gm/shared/classes.lst': 'Fighter\n',
      'data/gm/shared/OGL.txt': 'shared OGL\n',
      'data/gm/pub/spells/spells.lst': 'Light\n',
      'data/gm/pub/OGL.txt': 'pub OGL\n',
      'data/gm/excl/a.lst': 'a\n',
      'data/gm/excl/b.lst': 'b\n',
      'data/gm/commented/x.lst': 'never\n',
      'data/gm/unrelated/u.lst': 'never\n',
      'data/_universal/abilities.lst': 'A\n',
      'data/logos/pub.png': 'PNG',
      'data/logos/other_publisher.png': 'not named', // LOGO takes the file only
      'data/gm/feats/feats.lst': 'Feat\n',
      'vendordata/vend.lst': 'vendor copy\n',
      'data/vend.lst': 'data copy\n',
      'vendordata/vendor_only.lst': 'V\n',
      'system/gameModes/gm/miscinfo.lst': 'GAMEMODE\n',
      'system/opengaminglicense.10a.txt': 'OGL 1.0a\n',
      'outputsheets/base.ftl': 'sheet\n',
      'preview/p.ftl': 'preview\n',
      'code/Main.java': 'class Main {}\n',
    };

late String pcgen;
late String port;
late String pin;

String outDir(String name) => p.join(tmp.path, 'out', name);

PackBuilder builder(String out, {String? pinRef, String? portRef, List<SetSpec>? sets}) => PackBuilder(
      pcgen: pcgen,
      pin: pinRef ?? pin,
      port: port,
      portRef: portRef ?? 'HEAD',
      out: out,
      sets: sets ?? const [SetSpec('set1', 'Set One', 'gm', set1)],
    );

Map<String, String> tree(String dir) => {
      for (final e in Directory(dir).listSync(recursive: true))
        if (e is File) p.relative(e.path, from: dir).replaceAll(r'\', '/'): base64.encode(e.readAsBytesSync()),
    };

Map<String, Uint8List> unzip(String file) => {
      for (final f in ZipDecoder().decodeBytes(File(file).readAsBytesSync()).files) f.name: Uint8List.fromList(f.content as List<int>),
    };

void main() {
  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('fp192b_');
    pcgen = p.join(tmp.path, 'pcgen');
    Directory(pcgen).createSync();
    git(pcgen, ['init', '-q']);
    write(pcgen, pinFiles());
    git(pcgen, ['add', '-A']);
    git(pcgen, ['commit', '-q', '-m', 'pin']);
    pin = Process.runSync('git', ['-C', pcgen, 'rev-parse', 'HEAD']).stdout.toString().trim();
    // Local edits and logs in the checkout: never packed.
    write(pcgen, {'$set1/races.lst': 'EDITED LOCALLY\n', 'pcgen.log': 'log\n', '$set1/untracked.lst': 'local\n'});

    // The port: the same data, plus its own changes.
    port = p.join(tmp.path, 'port');
    Directory(port).createSync();
    git(port, ['init', '-q']);
    // The archive version is read from the port's package config (review N3).
    File(p.join(port, '.dart_tool', 'package_config.json'))
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(File('.dart_tool/package_config.json')
          .readAsStringSync()
          .replaceAll(RegExp(r'archive-[0-9][^/"]*'), 'archive-0.0.0-fixture'));
    final portFiles = Map.of(pinFiles())
      ..remove('code/Main.java')
      ..remove('outputsheets/base.ftl') // a folder the port does not carry: not a removal
      ..remove('data/gm/excl/b.lst') // a shipped file the port removed
      ..['$set1/races.lst'] = 'Elf\nPort elf fix\n' // changed, shipped
      ..['$set1/backgrounds.lst'] = 'Sage\n' // added
      ..['data/gm/unrelated/u.lst'] = 'port change, not shipped\n' // changed, in no zip
      ..['data/gm/unrelated/new.lst'] = 'port file, not shipped\n' // new, in no shipped folder
      ..['data/gm/other/port_new.lst'] = 'new in an included folder\n'; // new, in a shipped folder
    write(port, portFiles);
    git(port, ['add', '-A']);
    git(port, ['commit', '-q', '-m', 'port']);
  });
  tearDownAll(() => tmp.deleteSync(recursive: true));

  group('the files a set includes (Java URIFactory / CampaignSourceEntry)', () {
    late SetContents c;
    setUpAll(() async {
      final t = await GitTree.open(pcgen, pin);
      c = await builder(outDir('x')).contents(t, const SetSpec('set1', 'Set One', 'gm', set1));
    });

    test('the root folder whole, the PCC chain, and every named file', () {
      expect(c.pccs, {'$set1/set1.pcc', '$set1/sub/sub.pcc', 'data/gm/other/other.pcc'});
      for (final f in [
        '$set1/readme.txt', // the root, whole
        '$set1/sub/templates.lst',
        'data/gm/other/kits.lst', // through the chain, relative to other.pcc
        'data/gm/other/unnamed_extra.lst', // an included folder comes whole
        'data/gm/shared/classes.lst', // @/
        'data/gm/pub/spells/spells.lst', // @\ with backslashes
        'data/_universal/abilities.lst', // */ falls back to data
        'vendordata/vend.lst', // */ finds vendordata first
        'vendordata/vendor_only.lst', // &/
        'data/logos/pub.png', // LOGO
        'data/gm/feats/feats.lst', // FEAT
        'data/gm/excl/a.lst', 'data/gm/excl/b.lst', // LSTEXCLUDE, two paths
        '$set1/licence.html', // LICENSE:FILE=
        'system/opengaminglicense.10a.txt',
        'data/gm/shared/OGL.txt', 'data/gm/pub/OGL.txt', // the nearest OGL.txt above
      ]) {
        expect(c.files, contains(f), reason: f);
      }
      for (final f in ['data/logos/other_publisher.png', 'data/vend.lst', 'data/gm/commented/x.lst', 'data/gm/unrelated/u.lst', 'data/gm/other/deeper/not_named.lst', 'code/Main.java']) {
        expect(c.files, isNot(contains(f)), reason: f);
      }
      expect(c.extraFolders, {
        'data/gm/other', 'data/gm/shared', 'data/gm/pub/spells', 'data/_universal', 'vendordata', 'data/gm/excl', 'data/gm/feats',
      });
    });

    test('a missing file and a URL are reported, not packed', () {
      expect(c.missing, {'data/gm/pub/missing.lst'});
      expect(c.urls, {'http://example.invalid/cover.png'});
    });

    test('the licence as the .pcc files declare it', () {
      expect(c.licence,
          'OGL 1.0a; LICENSE text in .pcc; LICENSE FILE $set1/licence.html; text: data/gm/pub/OGL.txt, data/gm/shared/OGL.txt');
      // A set whose .pcc files declare nothing still names the OGL.txt it carries.
      final bare = SetContents(const SetSpec('b', 'B', 'gm', 'data/b'))..files.addAll(['data/b/x.lst', 'data/b/OGL.txt']);
      expect(bare.licence, 'not declared in its .pcc files; text: data/b/OGL.txt');
      expect(SetContents(const SetSpec('c', 'C', 'gm', 'data/c')).licence, 'not declared in its .pcc files');
    });

    test("Java's prefixes, one by one", () {
      final r = PccReader({'homebrewdata/h.lst', 'vendordata/h.lst'}.contains);
      const pcc = 'data/a/b/x.pcc';
      expect(r.resolve(pcc, '@/c/d.lst'), 'data/c/d.lst');
      expect(r.resolve(pcc, '@c/d.lst'), 'data/c/d.lst');
      expect(r.resolve(pcc, '&/v.lst'), 'vendordata/v.lst');
      expect(r.resolve(pcc, r'$/h.lst'), 'homebrewdata/h.lst');
      expect(r.resolve(pcc, '*/h.lst'), 'homebrewdata/h.lst', reason: 'homebrew first (URIFactory 176-190)');
      expect(r.resolve(pcc, '*/none.lst'), 'data/none.lst');
      expect(r.resolve(pcc, 'http://x/y.lst'), isNull);
      expect(r.resolve(pcc, 'data/c/d.lst'), 'data/c/d.lst', reason: 'a relative "data" path is the data folder (URIFactory 214-219)');
      expect(r.resolve(pcc, '../up.lst'), 'data/a/up.lst');
      expect(r.resolve(pcc, r'sub\s.lst'), 'data/a/b/sub/s.lst');
    });
  });

  group('the build', () {
    late BuildResult r;
    late String out;
    setUpAll(() async {
      out = outDir('a');
      r = await builder(out).build();
    });

    test('one zip per set, the system zip, the port additions, and the file list', () {
      expect(Directory(out).listSync().map((e) => p.basename(e.path)).toSet(),
          {'set1.zip', 'system.zip', 'port-additions.zip', 'packs.json'});
      expect(unzip(p.join(out, 'system.zip')).keys.toSet(),
          {'system/gameModes/gm/miscinfo.lst', 'system/opengaminglicense.10a.txt', 'outputsheets/base.ftl', 'preview/p.ftl'});
    });

    test('the zips hold the pin\'s bytes, not the working files', () {
      final z = unzip(p.join(out, 'set1.zip'));
      expect(utf8.decode(z['$set1/races.lst']!), 'Elf\n');
      expect(z.keys, isNot(contains('$set1/untracked.lst')));
      expect(z.keys, isNot(contains('pcgen.log')));
      expect(z.keys.toSet(), r.sets.single.files);
    });

    test('the file list: pin, every zip with size and SHA-256, every set and what it needs', () {
      final l = PackList.decode(File(p.join(out, 'packs.json')).readAsStringSync());
      expect(l.pin, pin);
      expect(l.portCommit, Process.runSync('git', ['-C', port, 'rev-parse', 'HEAD']).stdout.toString().trim());
      for (final z in l.zips) {
        final bytes = File(p.join(out, z.name)).readAsBytesSync();
        expect(z.size, bytes.length, reason: z.name);
        expect(z.sha256, sha256.convert(bytes).toString(), reason: z.name);
        expect(z.files, unzip(p.join(out, z.name)).length, reason: z.name);
      }
      final s = l.sets.single;
      expect([s.id, s.name, s.gameMode, s.source], ['set1', 'Set One', 'gm', set1]);
      expect(s.needs, ['set1.zip', 'system.zip', 'port-additions.zip']);
      expect(s.size, l.zip('set1.zip')!.size);
      expect(s.licence, startsWith('OGL 1.0a'));
      expect(s.folders, contains('data/gm/other'));
      expect(PackList.decode(l.encode()).encode(), l.encode());
      expect(File(p.join(out, 'packs.json')).readAsStringSync(), isNot(contains('\r')));
    });

    test('port additions: only what the port adds or changes in a shipped zip; removals listed', () {
      final z = unzip(p.join(out, 'port-additions.zip'));
      expect(z.keys.toSet(), {'$set1/races.lst', '$set1/backgrounds.lst', 'data/gm/other/port_new.lst'});
      expect(utf8.decode(z['$set1/races.lst']!), 'Elf\nPort elf fix\n');
      expect(r.additionsSkipped, ['data/gm/unrelated/new.lst', 'data/gm/unrelated/u.lst']);
      expect(r.list.removes, ['data/gm/excl/b.lst'], reason: 'outputsheets the port does not carry are not removals');
    });

    test('every entry has the pin\'s commit time, in UTC fields; names sorted', () {
      final bytes = File(p.join(out, 'set1.zip')).readAsBytesSync();
      final d = ByteData.sublistView(bytes);
      // 2025-03-04 05:06:08 UTC
      expect(d.getUint16(10, Endian.little), (5 << 11) | (6 << 5) | 4);
      expect(d.getUint16(12, Endian.little), ((2025 - 1980) << 9) | (3 << 5) | 4);
      final names = ZipDecoder().decodeBytes(bytes).files.map((f) => f.name).toList();
      expect(names, [...names]..sort());
    });
  });

  group('re-runs and safety', () {
    test('the same input gives byte-identical output', () async {
      await builder(outDir('r1')).build();
      await builder(outDir('r2')).build();
      expect(tree(outDir('r2')), tree(outDir('r1')));
    });

    test('a one-byte change at another pin changes only that zip\'s hash', () async {
      final copy = p.join(tmp.path, 'pcgen2');
      git(tmp.path, ['clone', '-q', '-c', 'core.autocrlf=false', pcgen, copy]); // LF as committed
      write(copy, {'data/gm/shared/classes.lst': 'Fightex\n'});
      git(copy, ['commit', '-q', '-am', 'one byte']);
      final a = (await builder(outDir('p1')).build()).list;
      final b = (await PackBuilder(pcgen: copy, pin: 'HEAD', port: port, portRef: 'HEAD', out: outDir('p2'),
              sets: const [SetSpec('set1', 'Set One', 'gm', set1)])
          .build())
          .list;
      expect(b.zip('set1.zip')!.sha256, isNot(a.zip('set1.zip')!.sha256));
      expect(b.zip('system.zip')!.sha256, a.zip('system.zip')!.sha256);
      expect(b.pin, isNot(a.pin));
    });

    test('the tool never writes inside the checkout (or the port)', () async {
      String status(String repo) => Process.runSync('git', ['-C', repo, 'status', '--porcelain', '--ignored']).stdout.toString();
      final st = status(pcgen); // git status may refresh .git/index: take it first
      final before = tree(pcgen);
      await builder(outDir('s')).build();
      expect(tree(pcgen), before);
      expect(status(pcgen), st);
      for (final bad in [pcgen, p.join(pcgen, 'out'), p.join(port, 'packs')]) {
        await expectLater(builder(bad).build(), throwsArgumentError, reason: bad);
      }
      expect(tree(pcgen), before);
    });

    test("FP-192f: the port's assets/bundled_packs is the one in-repo output, and only while git ignores it", () async {
      final bundled = p.join(port, 'assets', 'bundled_packs');
      await expectLater(builder(bundled).build(), throwsArgumentError, reason: 'not ignored yet');
      final ignore = File(p.join(port, '.gitignore'))..writeAsStringSync('assets/bundled_packs/*\n!assets/bundled_packs/README.md\n');
      addTearDown(ignore.deleteSync);
      // Review N2: an older run's zip is cleared; the README stays.
      File(p.join(bundled, 'README.md'))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('readme');
      File(p.join(bundled, 'old_name.zip')).writeAsStringSync('stale');
      final r = await builder(bundled).build();
      expect(File(p.join(bundled, 'packs.json')).existsSync(), isTrue);
      expect(File(p.join(bundled, 'old_name.zip')).existsSync(), isFalse);
      expect(File(p.join(bundled, 'README.md')).readAsStringSync(), 'readme');
      expect(Directory(bundled).listSync().map((e) => p.basename(e.path)).toSet(),
          {'README.md', 'packs.json', ...r.list.zips.map((z) => z.name)});
      expect(r.list.zips, hasLength(3));
      await expectLater(builder(p.join(port, 'assets', 'other')).build(), throwsArgumentError);
      await expectLater(builder(p.join(bundled, 'sub')).build(), throwsArgumentError);
    });

    test('FP-192b review N2: packs.json records the archive version and the tool version', () async {
      final l = PackList.decode(File(p.join(outDir('a'), 'packs.json')).readAsStringSync());
      final lock = File('pubspec.lock').readAsStringSync().replaceAll('\r\n', '\n');
      final v = RegExp(r'\n  archive:\n(?:    .*\n)*?    version: "([^"]+)"').firstMatch(lock)!.group(1);
      expect(l.builtWith, {'archive': '0.0.0-fixture', 'packTool': packToolVersion}, reason: "--port's package config (review N3)");
      expect(File('pubspec.yaml').readAsStringSync(), contains('  archive: $v'), reason: 'pinned exactly');
      // Review N3: from --port's package config, not the working folder's.
      expect(await archiveVersion(), v, reason: 'this checkout runs the archive the lock names');
      final noConfig = Directory(p.join(tmp.path, 'no_config'))..createSync();
      await expectLater(archiveVersion(noConfig.path), throwsA(isA<FileSystemException>()));
    });

    test('StableZip refuses paths that could leave the install folder', () {
      final z = StableZip(DateTime.utc(2025));
      for (final bad in ['/abs', r'a\b', '../x', 'a/../../x', '']) {
        expect(() => z.add(bad, Uint8List(0)), throwsArgumentError, reason: bad);
      }
    });
  });
}
