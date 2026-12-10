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

// FP-192f criterion 3 (FP-192 D8, interim): the Android "bundled" flavor
// carries the pack tool's output (tool/pack_data.dart, FP-192b) as assets
// under assets/bundled_packs/, and installs it on the first start with no
// data, until the downloader (FP-192c) is done. Off by default: only
// `flutter build apk --flavor bundled` includes the folder (pubspec
// `flavors: [bundled]`); see docs/bundled-android.md.
//
// FP-192c: the install is the downloader's (DataDownloads.installSet), set by
// set, with the bundle as the source: each zip's size and SHA-256 checked
// against the bundled packs.json, then the set's zips (its own, system, the
// port additions) installed together or not at all.

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_pcgen/src/data_pack/pack_downloader.dart';
import 'package:flutter_pcgen/src/data_pack/pack_list.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_manager.dart';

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

  /// Installs every bundled set into [DataManager.baseDir], one set at a
  /// time, each all or nothing. Returns the installed sets' names. Throws
  /// when a zip's size or hash differs from packs.json (that set, and every
  /// set after it, is not installed).
  static Future<List<String>> install(DataManager dm, AssetBundle bundle,
      {void Function(double? progress, String status)? onProgress}) async {
    final l = await list(bundle);
    if (l == null) throw StateError('This build carries no bundled packs ($folder/packs.json)');
    for (final s in l.sets) {
      await DataDownloads.installSet(dm, l, s.id, AssetPackSource(bundle, folder), onProgress: onProgress, keepCache: false);
    }
    return [for (final s in l.sets) s.name];
  }
}
