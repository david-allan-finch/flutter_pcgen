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

import 'dart:io';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/gui2/startup/first_run_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_pcgen/src/gui2/pc_gen_frame.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_manager.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_pcgen/src/data_pack/bundled_packs.dart';
import 'package:flutter_pcgen/src/data_pack/pack_downloader.dart';
import 'package:flutter_pcgen/src/gui3/preloader/pc_gen_preloader.dart';
import 'package:flutter_pcgen/src/gui3/preloader/pc_gen_preloader_controller.dart';
import 'package:flutter_pcgen/src/gui2/ui_context.dart';
import 'package:flutter_pcgen/src/gui2/ui_text.dart';
import 'package:flutter_pcgen/src/gui2/ui_property_context.dart';
import 'package:flutter_pcgen/src/persistence/lst/lst_system_loader.dart';
import 'package:flutter_pcgen/src/system/language_bundle.dart';

class PCGenApp extends StatelessWidget {
  const PCGenApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => UIContext()),
        // FP-204 (FP-203 review): the singleton is not the provider's to
        // dispose; .value leaves it alive, so the app can start again.
        ChangeNotifierProvider.value(value: UIPropertyContext.instance),
        ChangeNotifierProvider(create: (_) => PCGenPreloaderController()),
      ],
      child: Consumer<UIPropertyContext>(
        builder: (ctx, prefs, _) => MaterialApp(
          title: applicationName,
          debugShowCheckedModeBanner: false,
          theme: _buildTheme(prefs),
          home: const _PCGenRoot(),
        ),
      ),
    );
  }

  ThemeData _buildTheme(UIPropertyContext prefs) {
    return ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.indigo,
        brightness: Brightness.light,
      ),
      useMaterial3: true,
    );
  }
}

/// Root widget: shows the preloader until initialisation completes,
/// then switches to the main PCGen frame.
class _PCGenRoot extends StatefulWidget {
  const _PCGenRoot();

  @override
  State<_PCGenRoot> createState() => _PCGenRootState();
}

/// FP-68 (ac-check 1): called as the start-up begins, with the root's
/// context; true stops the start-up there. Tests only.
@visibleForTesting
bool Function(BuildContext context)? debugOnStartUp;

class _PCGenRootState extends State<_PCGenRoot> {
  bool _ready = false;
  bool _needsDownload = false;
  bool _needsFirstRun = false; // FP-192a
  String? _dataFolderError; // FP-192a R1 N4

  final _dataMgr = DataManager();

  @override
  void initState() {
    super.initState();
    // FP-68: start after the first frame. The load reports progress through
    // PCGenPreloaderController.notifyListeners at once; called from
    // initState that is during the build, which Flutter refuses ("setState()
    // or markNeedsBuild() called during build"). Before, only the await in
    // _checkData (FP-69's configurePackRoot) put it after the build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _checkData();
    });
  }

  Future<void> _checkData() async {
    if (debugOnStartUp?.call(context) ?? false) return;
    // FP-175a: the settings, then the chosen language's texts, before any
    // game mode is read (its `in_` values are read from the bundle).
    await LanguageBundle.start();
    if (!mounted) return;
    // FP-192c: an install a crash left half done is rolled back first.
    await DataDownloads.recoverAtStart();
    // Only mobile platforms need the download gate.
    if (Platform.isAndroid || Platform.isIOS) {
      // FP-192f (D8 interim): the "bundled" flavor installs the packs it
      // carries instead of asking for a download.
      final ready = await BundledPacks.installIfNeeded(_dataMgr, rootBundle);
      if (BundledPacks.lastError != null) {
        // ignore: avoid_print
        print('PCGen: the bundled data did not install (${BundledPacks.lastError})');
      }
      if (!ready) {
        if (mounted) setState(() => _needsDownload = true);
        return;
      }
      await _dataMgr.configureDataRoot();
    } else {
      // FP-69: data packs installed on desktop are found by the campaign scan.
      try {
        await _dataMgr.configurePackRoot();
      } catch (e) {
        // ignore: avoid_print
        print('PCGen: no data packs folder ($e); installed packs are not scanned');
        // FP-192a R1 N4: a release build has no other safe folder (its
        // working folder may be the exe folder): say so and stop.
        if (DataFolderErrorScreen.blocks(e)) {
          if (mounted) setState(() => _dataFolderError = '$e');
          return;
        }
      }
      // FP-192a (FP-192 criterion 6): no game data: the first-run screen,
      // not an empty app.
      if (!ConfigurationSettings.hasData()) {
        if (mounted) setState(() => _needsFirstRun = true);
        return;
      }
    }
    _initialise();
  }

  Future<void> _initialise() async {
    final controller = context.read<PCGenPreloaderController>();

    await LstSystemLoader().loadSystemResources(
      onProgress: (fraction, message) {
        controller.setProgress(fraction * 0.9, message);
      },
    );

    controller.setProgress(0.95, LanguageBundle.getString('in_taskInitUi'));
    controller.complete();
    if (mounted) setState(() { _ready = true; _needsDownload = false; });
  }

  @override
  Widget build(BuildContext context) {
    // Mobile with no data: the first-run screen (FP-192c: the same data set
    // list as desktop; no Java install or folder choice there).
    if (_needsDownload) {
      return FirstRunScreen(
        onComplete: () {
          setState(() => _needsDownload = false);
          _initialise();
        },
      );
    }

    if (_dataFolderError != null) return DataFolderErrorScreen(message: _dataFolderError!);

    if (_needsFirstRun) {
      return FirstRunScreen(
        onComplete: () {
          setState(() => _needsFirstRun = false);
          _initialise();
        },
      );
    }

    if (!_ready) {
      return PCGenPreloader(
        controller: context.read<PCGenPreloaderController>(),
      );
    }
    return PCGenFrame(context.read<UIContext>());
  }
}
