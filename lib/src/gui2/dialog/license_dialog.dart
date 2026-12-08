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
  const LicenseDialog({super.key, required this.notice, this.context});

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
            CheckboxListTile(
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
      actions: [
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
      if (e.startsWith('#x')) return String.fromCharCode(int.parse(e.substring(2), radix: 16));
      if (e.startsWith('#')) return String.fromCharCode(int.parse(e.substring(1)));
      return const {'amp': '&', 'lt': '<', 'gt': '>', 'quot': '"', 'apos': "'", 'nbsp': '\u00a0', 'copy': '\u00a9'}[e] ??
          m.group(0)!;
    });
