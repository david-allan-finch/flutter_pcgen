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

// FP-192e: the licence and maturity dialogs shown after sources load, as
// Java's PCGenFrame.showLicenses (PCGenFrame.java:1895-1918), showLicenseDialog
// (1928-1943) and showMatureDialog (1945-1962), which use
// RememberingChoiceDialog (gui3/dialog/RememberingChoiceDialog.java:55-73):
// an information alert with a title, a header, the HTML text and a
// check box bound to a boolean option ("Show on source load").

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_pcgen/src/gui2/ui_text.dart';
import 'package:flutter_pcgen/src/persistence/source_file_loader.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';
import 'package:flutter_pcgen/src/system/language_bundle.dart';
import 'package:flutter_pcgen/src/system/p_c_gen_settings.dart';
import 'package:flutter_pcgen/src/system/property_context.dart';

/// One dialog to show: Java RememberingChoiceDialog.create's arguments.
class LicenseNotice {
  final String title;
  final String header;
  final String html;
  final String checkboxKey;
  final String option;
  const LicenseNotice(this.title, this.header, this.html, this.checkboxKey, this.option);
}

/// Java's OGL text with the loaded sources' Section 15 entries (PCGenFrame
/// 1852-1855): a space, system/opengaminglicense.10a.txt, then
/// [SourceFileLoader.getOGL]. An unreadable file gives in_licNoInfo
/// (PCGenFrame.readTextFromFile 1990-2000).
String section15Text(SourceFileLoader loader) {
  String ogl;
  try {
    ogl = File('${ConfigurationSettings.getSystemsDir()}${Platform.pathSeparator}opengaminglicense.10a.txt')
        .readAsStringSync();
  } on FileSystemException {
    ogl = LanguageBundle.getString('in_licNoInfo');
  }
  return ' $ogl${loader.getOGL()}';
}

/// The dialogs Java shows after [loader] has run, in Java's order
/// (PCGenFrame.showLicenses 1895-1918): when the showLicense option is on
/// (initBoolean, default true), the OGL with [section15] for an OGL source,
/// then the special licences of licensed sources and each licence file;
/// then the maturity warning, under its own option.
Future<List<LicenseNotice>> licenseNotices(SourceFileLoader loader, String section15) async {
  final context = PCGenSettings.optionsContext;
  final out = <LicenseNotice>[];
  if (context.initBoolean(PCGenSettings.optionShowLicense, true)) {
    if (loader.hasOGLCampaign()) {
      out.add(LicenseNotice(LanguageBundle.getString('in_oglTitle'), '', section15, 'in_licShowOnLoad',
          PCGenSettings.optionShowLicense));
    }
    if (loader.hasLicensedCampaign()) {
      final licenses = loader.getLicenses();
      if (licenses.trim().isNotEmpty) {
        out.add(LicenseNotice(LanguageBundle.getString('in_specialLicenses'), '', licenses, 'in_licShowOnLoad',
            PCGenSettings.optionShowLicense));
      }
      for (final license in await loader.getOtherLicenses()) {
        out.add(LicenseNotice(LanguageBundle.getString('in_specialLicenses'), '', license, 'in_licShowOnLoad',
            PCGenSettings.optionShowLicense));
      }
    }
  }
  if (loader.hasMatureCampaign() && context.initBoolean(PCGenSettings.optionShowMatureOnLoad, true)) {
    out.add(LicenseNotice(
        LanguageBundle.getString('in_matureTitle'),
        '${LanguageBundle.getString('in_matureWarningLine1')}\n${LanguageBundle.getString('in_matureWarningLine2')}',
        loader.getMatureInfo(),
        'in_Prefs_displayMature',
        PCGenSettings.optionShowMatureOnLoad));
  }
  return out;
}

/// Shows [notices] one after the other, each waiting for the last to close.
Future<void> showLicenseNotices(BuildContext context, List<LicenseNotice> notices) async {
  for (final n in notices) {
    if (!context.mounted) return;
    await showDialog<void>(context: context, builder: (_) => LicenseDialog(notice: n));
  }
}

/// Java RememberingChoiceDialog: the text, and a check box that sets the
/// option at once. The port also saves options.ini then (Java saves it at
/// exit, Main 398), so a "don't show again" holds even if the app is killed.
class LicenseDialog extends StatefulWidget {
  final LicenseNotice notice;
  final PropertyContext? context;

  /// FP-192d: the port's own use before a data set's first download: no
  /// "show on load" box, and Cancel / Accept (the dialog returns true on
  /// Accept). Java shows licences only after sources load.
  final bool accept;
  const LicenseDialog({super.key, required this.notice, this.context, this.accept = false});

  @override
  State<LicenseDialog> createState() => _LicenseDialogState();
}

class _LicenseDialogState extends State<LicenseDialog> {
  PropertyContext get _options => widget.context ?? PCGenSettings.optionsContext;
  late bool _show = _options.getBoolean(widget.notice.option);

  Future<void> _set(bool v) async {
    setState(() => _show = v);
    _options.setBoolean(widget.notice.option, v);
    try {
      await PCGenSettings.save();
    } catch (e) {
      // ignore: avoid_print
      print('PCGen: the settings file ${PCGenSettings.fileName} could not be written ($e)');
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.notice;
    final html = n.html.isEmpty ? LanguageBundle.getString('in_licNoInfo') : n.html;
    return AlertDialog(
      key: const ValueKey('licenseDialog'),
      title: Text(n.title),
      content: SizedBox(
        width: 640,
        height: 440,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (n.header.isNotEmpty) ...[Text(n.header), const SizedBox(height: 8)],
            Expanded(child: SingleChildScrollView(child: SelectableText.rich(TextSpan(children: htmlSpans(html))))),
            if (!widget.accept) CheckboxListTile(
              key: const ValueKey('licenseShowOnLoad'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(LanguageBundle.getString(n.checkboxKey)),
              value: _show,
              onChanged: (v) => _set(v ?? false),
            ),
          ],
        ),
      ),
      actions: widget.accept
          ? [
              TextButton(onPressed: () => Navigator.pop(context, false), child: Text(buttonText('in_cancel'))),
              TextButton(key: const ValueKey('licenseAccept'), onPressed: () => Navigator.pop(context, true),
                  child: Text(tr('fp_licenceAccept'))),
            ]
          : [
              TextButton(onPressed: () => Navigator.pop(context), child: Text(buttonText('in_ok'))),
            ],
    );
  }
}

/// The licence HTML as text, as a browser lays it out (Java shows it in a
/// WebView): runs of white space are one space; `<br>` and `<p>` break the
/// line; `<b>` is bold; other tags are dropped; the common entities decoded.
List<InlineSpan> htmlSpans(String html) {
  final out = <InlineSpan>[];
  final buf = StringBuffer();
  var bold = 0;
  void flush() {
    if (buf.isEmpty) return;
    out.add(TextSpan(text: buf.toString(), style: bold > 0 ? const TextStyle(fontWeight: FontWeight.bold) : null));
    buf.clear();
  }

  var atLineStart = true;
  void text(String t) {
    t = t.replaceAll(RegExp(r'\s+'), ' ');
    if (atLineStart) t = t.trimLeft();
    if (t.isEmpty) return;
    buf.write(_decodeEntities(t));
    atLineStart = t.endsWith(' ');
  }

  void lineBreak() {
    final s = buf.toString();
    if (s.endsWith(' ')) {
      buf
        ..clear()
        ..write(s.substring(0, s.length - 1));
    }
    buf.write('\n');
    atLineStart = true;
  }

  final tag = RegExp(r'<(/?)([A-Za-z0-9]+)[^>]*>');
  var i = 0;
  for (final m in tag.allMatches(html)) {
    text(html.substring(i, m.start));
    i = m.end;
    final close = m.group(1) == '/';
    switch (m.group(2)!.toLowerCase()) {
      case 'br':
        lineBreak();
      case 'p':
      case 'div':
        if (!atLineStart || !close) lineBreak();
      case 'b':
      case 'strong':
        flush();
        bold += close ? (bold > 0 ? -1 : 0) : 1;
    }
  }
  text(html.substring(i));
  flush();
  return out;
}

String _decodeEntities(String s) => s.replaceAllMapped(RegExp(r'&(#\d+|#x[0-9A-Fa-f]+|[A-Za-z]+);'), (m) {
      final e = m.group(1)!;
      if (e.startsWith('#x')) return _numericEntity(e.substring(2), 16);
      if (e.startsWith('#')) return _numericEntity(e.substring(1), 10);
      return const {'amp': '&', 'lt': '<', 'gt': '>', 'quot': '"', 'apos': "'", 'nbsp': '\u00a0', 'copy': '\u00a9'}[e] ??
          m.group(0)!;
    });

/// FP-192e R1 N1: a numeric character reference as Java's dialog shows it.
/// Java renders the licence in a JavaFX WebView (RememberingChoiceDialog
/// .java:67-68), which follows the HTML rules for a numeric reference
/// (HTML Living Standard, "numeric character reference end state"): 0, a
/// surrogate or a value above U+10FFFF (an overlong one included) gives
/// U+FFFD; 0x80-0x9F are read as Windows-1252. Bad data never throws.
String _numericEntity(String digits, int radix) {
  final t = digits.replaceFirst(RegExp('^0+'), '');
  final v = t.isEmpty ? 0 : t.length > 8 ? null : int.tryParse(t, radix: radix);
  if (v == null || v == 0 || v > 0x10FFFF || (v >= 0xD800 && v <= 0xDFFF)) return '�';
  return String.fromCharCode(_windows1252[v] ?? v);
}

const Map<int, int> _windows1252 = {
  0x80: 0x20AC, 0x82: 0x201A, 0x83: 0x0192, 0x84: 0x201E, 0x85: 0x2026, 0x86: 0x2020, 0x87: 0x2021,
  0x88: 0x02C6, 0x89: 0x2030, 0x8A: 0x0160, 0x8B: 0x2039, 0x8C: 0x0152, 0x8E: 0x017D, 0x91: 0x2018,
  0x92: 0x2019, 0x93: 0x201C, 0x94: 0x201D, 0x95: 0x2022, 0x96: 0x2013, 0x97: 0x2014, 0x98: 0x02DC,
  0x99: 0x2122, 0x9A: 0x0161, 0x9B: 0x203A, 0x9C: 0x0153, 0x9E: 0x017E, 0x9F: 0x0178,
};
