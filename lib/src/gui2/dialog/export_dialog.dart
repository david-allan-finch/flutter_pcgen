// Copyright 2013 (C) James Dempsey <jdempsey@users.sourceforge.net>
// Copyright 2021 (C) Eitan Adler <lists@eitanadler.com>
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

// FP-210: File > Export, as Java's export dialog at the pin
// (pcgen.gui3.dialog.ExportDialogController and ExportDialog.fxml; the sheet
// lists from pcgen.io.ExportUtilities): a character (or the party), a sheet
// type, a sheet from the game mode's output sheets; Export asks where to write
// the file, then whether to open it.
//
// The port writes only FreeMarker sheets (.ftl, CharacterExportAction, the
// engine the compat export measures). Java's token sheets (csheet_*.htm and
// .xml without .ftl, every psheet_* party sheet) need PCGenExportHandler,
// which is not ported, and PDF needs FOP: they are not listed, so the dialog
// has no dead entries. A type shows only when it has a sheet that exports.
// Java's Entire Party box is left out: a party export needs the party sheets
// (psheet_*, all token sheets) and Java's party export, neither ported.

import 'dart:io';

import 'package:file_selector/file_selector.dart' as fs;
import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/app_identity.dart';
import 'package:flutter_pcgen/src/core/settings_handler.dart';
import 'package:flutter_pcgen/src/facade/core/character_facade.dart';
import 'package:flutter_pcgen/src/gui2/app_state.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';
import 'package:flutter_pcgen/src/gui2/startup/data_manager.dart';
import 'package:flutter_pcgen/src/gui2/ui_property_context.dart';
import 'package:flutter_pcgen/src/gui2/ui_text.dart';
import 'package:flutter_pcgen/src/io/freemarker/character_export_action.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/system/p_c_gen_settings.dart';
import 'package:path/path.dart' as p;
import 'package:url_launcher/url_launcher.dart';

/// Java ExportUtilities.SheetFilter, less PDF (FOP is not ported).
enum SheetFilter {
  htmlxml('htmlxml', 'fp_exportTypeStandard', 'HTM'),
  text('text', 'fp_exportTypeText', 'TXT');

  const SheetFilter(this.path, this.textKey, this.tag);

  /// The folder the type's sheets are in (Java getPath).
  final String path;
  final String textKey;

  /// The OUTPUTSHEET:DEFAULT.<tag> key (Java getTag).
  final String tag;

  /// Java toString: the name shown in the type box.
  String get label => tr(textKey);

  /// Java accept: the sheet's folder is the type's (any case), and the name
  /// does not end in `~`.
  bool accepts(String file) =>
      p.basename(p.dirname(file)).toLowerCase() == path && !file.endsWith('~');
}

/// The sheet lists (Java ExportUtilities.getAllTemplates, getValidFiles,
/// getOutputExtension), for the sheets this app can write.
class ExportSheets {
  ExportSheets._();

  /// Java Constants.CHARACTER_TEMPLATE_PREFIX.
  static const String characterPrefix = 'csheet';

  /// The game mode's output sheet folder: `<outputsheets>/<OUTPUTSHEET:DIRECTORY>`,
  /// or `<outputsheets>` when the game mode names none or its folder is
  /// missing (Java getAllTemplates); null when there is none at all.
  static String? baseDir() {
    final root = ConfigurationSettings.getOutputSheetsDir();
    final dir = SettingsHandler.getGameAsProperty().getAllOutputSheets()['DIRECTORY'];
    final own = dir == null ? root : p.join(root, dir);
    if (Directory(own).existsSync()) return own;
    return Directory(root).existsSync() ? root : null;
  }

  /// True when this app can write [file]: a FreeMarker sheet. Java's other
  /// sheets need the token engine, not ported (FP-210).
  static bool exports(String file) => file.toLowerCase().endsWith('.ftl');

  /// FP-210 R1 (N2): true when [file], written from a sheet whose output
  /// extension is [ext], may be opened with the system's program: its own
  /// extension is the sheet's output type (htm/html, xml or txt). A name the
  /// user typed otherwise (`Jo.bat`) is written but never opened (run).
  static bool openable(String file, String ext) {
    final own = p.extension(file).toLowerCase().replaceFirst('.', '');
    const html = {'htm', 'html'};
    final allowed = html.contains(ext.toLowerCase()) ? html : {ext.toLowerCase()};
    return const {'htm', 'html', 'xml', 'txt'}.contains(own) && allowed.contains(own);
  }

  /// FP-210 R1 (N5): the app's own data folder ([DataManager.baseDir]: the
  /// tested data, the latest copy, downloads, custom sources) holding [file],
  /// else null. Only the app's data downloads write there.
  static Future<String?> appDataFolderFor(String file) async {
    final base = (await DataManager.baseDir).path;
    final a = p.normalize(p.absolute(file)), b = p.normalize(p.absolute(base));
    return p.equals(a, b) || p.isWithin(b, a) ? base : null;
  }

  /// The character sheets of [filter] under [base] that this app can write,
  /// as paths relative to `<base>/<filter.path>`, sorted as Java sorts the
  /// files (java.io.File: ignoring case on Windows, [ignoreCase]).
  static List<String> templates(String base, SheetFilter filter, {bool? ignoreCase}) {
    final fold = ignoreCase ?? Platform.isWindows;
    final dir = Directory(base);
    if (!dir.existsSync()) return const [];
    final files = [
      for (final f in dir.listSync(recursive: true).whereType<File>())
        if (p.basename(f.path).startsWith(characterPrefix) && filter.accepts(f.path) && exports(f.path)) f.path,
    ]..sort(fold ? (a, b) => a.toLowerCase().compareTo(b.toLowerCase()) : null);
    final top = p.join(base, filter.path);
    return [for (final f in files) p.relative(f, from: top).replaceAll(r'\', '/')];
  }

  /// Java getOutputExtension (not PDF): the name less `.ftl`, then what
  /// follows the last `.`, or else the last `-` (base-xml.ftl -> xml).
  static String outputExtension(String template) {
    var name = p.basename(template);
    if (name.endsWith('.ftl')) name = name.substring(0, name.length - 4);
    final dot = name.lastIndexOf('.');
    if (dot >= 0) return name.substring(dot + 1);
    final dash = name.lastIndexOf('-');
    return dash >= 0 ? name.substring(dash + 1) : '';
  }
}

/// Where the export goes: null when the user cancels. [suggestedName] is the
/// character's name with the sheet's extension.
typedef ExportFileChooser = Future<String?> Function(
    {required String title, required String initialDirectory, required String suggestedName, required String extension});

/// Opens the written file (Java Desktop.open).
typedef ExportFileOpener = Future<bool> Function(String path);

Future<String?> _chooseFile(
    {required String title, required String initialDirectory, required String suggestedName, required String extension}) async {
  final loc = await fs.getSaveLocation(
    confirmButtonText: tr('in_mnuFileExport'),
    initialDirectory: Directory(initialDirectory).existsSync() ? initialDirectory : null,
    suggestedName: suggestedName,
    acceptedTypeGroups: [
      if (extension.isNotEmpty) fs.XTypeGroup(label: tr('fp_fileTypeLabel', ['.$extension']), extensions: [extension]),
    ],
  );
  return loc?.path;
}

Future<bool> _openFile(String path) => launchUrl(Uri.file(path));

class ExportDialog extends StatefulWidget {
  const ExportDialog({
    super.key,
    required this.characters,
    this.selected,
    this.baseDir,
    this.chooseFile = _chooseFile,
    this.openFile = _openFile,
  });

  /// The open characters (Java CharacterManager.getCharacters).
  final List<CharacterFacade> characters;

  /// The one chosen first (the current tab's), else the first.
  final CharacterFacade? selected;

  /// The game mode's sheet folder; null: [ExportSheets.baseDir].
  final String? baseDir;
  final ExportFileChooser chooseFile;
  final ExportFileOpener openFile;

  /// Java's ExportDialog property context.
  static const String context = 'ExportDialog';

  @override
  State<ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends State<ExportDialog> {
  late final String? _base = widget.baseDir ?? ExportSheets.baseDir();
  late CharacterFacade? _character =
      widget.selected ?? (widget.characters.isEmpty ? null : widget.characters.first);
  SheetFilter? _type;
  String? _template;
  bool _busy = false;

  UIPropertyContext get _context => UIPropertyContext.createContext(ExportDialog.context);

  List<SheetFilter> get _types => [
        for (final f in SheetFilter.values)
          if (_base != null && ExportSheets.templates(_base, f).isNotEmpty) f,
      ];

  List<String> get _templates => _base == null || _type == null ? const [] : ExportSheets.templates(_base, _type!);

  @override
  void initState() {
    super.initState();
    // Java initialize: the first type, or the one used last (defaultOSType).
    final types = _types;
    final last = _context.getProperty(UIPropertyContext.defaultOsType);
    _type = types.where((t) => t.name == last).firstOrNull ?? types.firstOrNull;
  }

  void _setType(SheetFilter? t) {
    if (t == null) return;
    _context.setProperty(UIPropertyContext.defaultOsType, t.name);
    setState(() {
      _type = t;
      _template = null;
    });
  }

  String _name(CharacterFacade c) {
    final tab = c.getTabNameRef().get();
    return tab == null || tab.isEmpty ? (c.getNameRef().get() ?? '') : tab;
  }

  Future<void> _export() async {
    final c = _character, type = _type, template = _template, base = _base;
    if (c == null || type == null || template == null || base == null) return;
    final sheet = p.normalize(p.join(base, type.path, template));
    final ext = ExportSheets.outputExtension(template);
    // Java doExportSingleCharacter: the character's own folder, else the
    // characters folder.
    final file = c.getFileRef().get();
    final dir = file != null && file.isNotEmpty ? p.dirname(file) : await PCGenSettings.getPcgDir();
    final name = _name(c);
    final out = await widget.chooseFile(
      title: '${tr('in_mnuFileExport')} $name',
      initialDirectory: dir,
      suggestedName: ext.isEmpty ? name : '$name.$ext',
      extension: ext,
    );
    if (out == null || !mounted) return;
    setState(() => _busy = true);
    String? error;
    try {
      // FP-203: never into a Java install or a PCGen checkout.
      ConfigurationSettings.checkWritable(out);
      // FP-210 R1 (N5): nor into the app's own data folder.
      final own = await ExportSheets.appDataFolderFor(out);
      if (own != null) throw _InAppData(tr('fp_exportInAppData', [p.basename(out), own]));
      final text = CharacterExportAction(c as CharacterFacadeImpl, dataset: dataSetFor(c)).executeFromTemplate(sheet);
      await File(out).writeAsString(text);
      // Java CharacterFacadeImpl.setDefaultOutputSheet(false, sheet).
      UIPropertyContext.getInstance().setProperty(UIPropertyContext.defaultHtmlOutputSheet, sheet);
    } on ReadOnlyInstallException catch (e) {
      error = e.message;
    } on _InAppData catch (e) {
      error = e.message;
    } catch (e) {
      // ignore: avoid_print
      print('PCGen: export of $name with $sheet to $out failed: $e');
      error = tr('fp_exportFailed');
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text(appDisplayName),
          content: Text(error!),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(buttonText('in_ok')))],
        ),
      );
      return;
    }
    if (!ExportSheets.openable(out, ext)) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(tr('fp_exportNotOpened', [p.basename(out)]))));
      return;
    }
    if (await _askOpen(out) && mounted) {
      final ok = await widget.openFile(out).catchError((_) => false);
      if (!ok && mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(tr('fp_exportOpenFailed', [p.basename(out)]))));
      }
    }
  }

  /// Java promptUserToOpenFile: yes at once when alwaysOpenExportFile is set.
  Future<bool> _askOpen(String file) async {
    if (UIPropertyContext.getInstance().getProperty(UIPropertyContext.alwaysOpenExportFile) == 'true') return true;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const ValueKey('exportOpenAsk'),
        content: Text(tr('fp_exportOpenAsk', [p.basename(file)])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(buttonText('in_cancel'))),
          TextButton(key: const ValueKey('exportOpenYes'), onPressed: () => Navigator.pop(ctx, true), child: Text(buttonText('in_ok'))),
        ],
      ),
    );
    return yes ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final types = _types;
    final templates = _templates;
    final none = types.isEmpty;
    return AlertDialog(
      key: const ValueKey('exportDialog'),
      title: Text(tr('in_mnuFileExport')),
      content: SizedBox(
        width: 640,
        height: 420,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(tr('in_exportSelectCharacter')),
                DropdownButton<CharacterFacade>(
                  key: const ValueKey('exportCharacter'),
                  value: _character,
                  items: [for (final c in widget.characters) DropdownMenuItem(value: c, child: Text(_name(c)))],
                  onChanged: (c) => setState(() => _character = c),
                ),
                if (!none) ...[
                  Text(tr('in_exportTo')),
                  DropdownButton<SheetFilter>(
                    key: const ValueKey('exportType'),
                    value: _type,
                    items: [for (final t in types) DropdownMenuItem(value: t, child: Text(t.label))],
                    onChanged: _setType,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Text(tr('in_templates'), style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 4),
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(border: Border.all(color: Theme.of(context).dividerColor)),
                child: none
                    ? Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(tr('fp_exportNoSheets', [_base ?? ConfigurationSettings.getOutputSheetsDir()]),
                            key: const ValueKey('exportNoSheets')),
                      )
                    : ListView(
                        children: [
                          for (final t in templates)
                            ListTile(
                              key: ValueKey('exportSheet:$t'),
                              dense: true,
                              title: Text(t),
                              selected: t == _template,
                              onTap: () => setState(() => _template = t),
                            ),
                        ],
                      ),
              ),
            ),
            if (_busy) const LinearProgressIndicator(),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('exportDo'),
          onPressed: _template == null || _character == null || _busy ? null : _export,
          child: Text(tr('in_mnuFileExport')),
        ),
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('in_mnuClose'))),
      ],
    );
  }
}

/// FP-210 R1 (N5): the chosen file is in the app's own data folder.
class _InAppData implements Exception {
  _InAppData(this.message);
  final String message;
}
