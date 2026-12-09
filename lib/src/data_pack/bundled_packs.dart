// FP-192f criterion 3 (FP-192 D8, interim): the Android "bundled" flavor
// carries the pack tool's output (tool/pack_data.dart, FP-192b) as assets
// under assets/bundled_packs/, and installs it on the first start with no
// data, until the downloader (FP-192c) is done. Off by default: only
// `flutter build apk --flavor bundled` includes the folder (pubspec
// `flavors: [bundled]`); see docs/bundled-android.md.
//
// The install uses the same steps a download will: check each zip's size and
// SHA-256 against packs.json, unzip it into the packs folder
// (DataManager.extractPack: zip-slip and characters-folder checks), set zips
// first, then system, then the port additions, then delete `removes`.

import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_pcgen/src/data_pack/pack_list.dart';
import 'package:flutter_pcgen/src/gui2/startup/archive_paths.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_manager.dart';
import 'package:flutter_pcgen/src/gui2/startup/pack_metadata.dart';
import 'package:path/path.dart' as p;

class BundledPacks {
  BundledPacks._();

  /// The asset folder (pubspec: only in the `bundled` flavor).
  static const String folder = 'assets/bundled_packs';
  static const String flavor = 'bundled';

  /// Tests set this; otherwise the build's flavor decides.
  static bool? enabledForTest;

  static bool get enabled => enabledForTest ?? appFlavor == flavor;

  /// The start-up step (app.dart, mobile): in the bundled flavor, with no
  /// data installed yet, installs the bundled packs. Returns whether data is
  /// ready afterwards.
  ///
  /// A bundled zip that fails its check (or any install error) does not stop
  /// the app (FP-192f review N1): the error is kept in [lastError] and the
  /// result is false, so the app shows its download screen instead.
  static Future<bool> installIfNeeded(DataManager dm, AssetBundle bundle) async {
    lastError = null;
    if (await dm.isDataReady()) return true;
    if (!enabled) return false;
    try {
      await install(dm, bundle);
    } catch (e) {
      lastError = '$e';
      return false;
    }
    return dm.isDataReady();
  }

  /// Why the last [installIfNeeded] did not install, or null.
  static String? lastError;

  /// The packs' file list in [bundle], or null when there is none.
  static Future<PackList?> list(AssetBundle bundle) async {
    try {
      return PackList.decode(await bundle.loadString('$folder/packs.json', cache: false));
    } on FlutterError {
      return null; // not in this build
    }
  }

  /// The zips to install, in order: every set's zip, then the shared zips
  /// (system, then the port additions) as the sets' `needs` list them.
  static List<String> order(PackList list) {
    final sets = [for (final s in list.sets) s.needs.first];
    final shared = <String>[];
    for (final s in list.sets) {
      for (final n in s.needs.skip(1)) {
        if (!shared.contains(n)) shared.add(n);
      }
    }
    return [...sets, ...shared.where((n) => !sets.contains(n))];
  }

  /// Installs every bundled pack into [DataManager.baseDir]. Returns the
  /// installed sets' names. Throws when a zip's size or hash differs from
  /// packs.json (nothing after it is installed).
  static Future<List<String>> install(DataManager dm, AssetBundle bundle,
      {void Function(double progress, String status)? onProgress}) async {
    final l = await list(bundle);
    if (l == null) throw StateError('This build carries no bundled packs ($folder/packs.json)');
    final base = await DataManager.baseDir;
    final names = order(l);
    for (var i = 0; i < names.length; i++) {
      final name = names[i];
      onProgress?.call(i / names.length, name);
      final z = l.zip(name);
      if (z == null) throw StateError('packs.json names $name but does not list it');
      final data = await bundle.load('$folder/$name');
      final bytes = Uint8List.sublistView(data);
      if (bytes.length != z.size || sha256.convert(bytes).toString() != z.sha256) {
        throw StateError('$name does not match packs.json (size or SHA-256)');
      }
      final tmp = File(p.join(base.path, '_bundled_$name'));
      await tmp.writeAsBytes(bytes, flush: true);
      try {
        await DataManager.extractPack(tmp, base);
      } finally {
        if (tmp.existsSync()) tmp.deleteSync();
      }
    }
    for (final r in l.removes) {
      final path = safeEntryPath(base.path, r);
      if (path != null && File(path).existsSync()) File(path).deleteSync();
    }
    for (final s in l.sets) {
      await dm.recordInstalled(PackMetadata(
        id: s.id,
        name: s.name,
        version: l.pin.length > 10 ? l.pin.substring(0, 10) : l.pin,
        gameMode: s.gameMode,
        description: 'Bundled with this build (${s.source})',
      ));
    }
    onProgress?.call(1, '');
    return [for (final s in l.sets) s.name];
  }
}
