// Copyright 2006 (C) Andriy Sen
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
// Translation of pcgen.io.filters.PatternFilter

// Java pcgen.io.filters.PatternFilter (pcgen-java 798dca368e), the output
// filter of an export: FileAccess.setCurrentOutputFilter picks it from the
// template's name, and ExportHandler writes each encoded token's value through
// it (FileAccess.encodeWrite). For base-xml.ftl the FreeMarker export uses
// "base-xml" (the name less its last 4 characters), so the filter is
// system/outputFilters/rexml.lst: & " ' < > and the characters 128-255 as
// entities, and a few layout rules. FP-70; before, the port escaped nothing.
//
// (The port's io/filters/pattern_filter.dart is a different thing: a filter of
// characters by name, not this export filter.)

import 'dart:io';

class ExportPatternFilter {
  final List<RegExp> _match;
  final List<String> _replace;

  ExportPatternFilter._(this._match, this._replace);

  /// No filtering.
  static final ExportPatternFilter none = ExportPatternFilter._(const [], const []);

  /// Java PatternFilter(templateFileName): the part after the last '.' (else
  /// after the last '-'), lower case, gives `<systemsDir>/outputFilters/re<it>.lst`.
  /// A missing file filters nothing, as Java.
  factory ExportPatternFilter.forTemplate(String templateFileName, String systemsDir) {
    var idx = templateFileName.lastIndexOf('.');
    if (idx < 0) idx = templateFileName.lastIndexOf('-');
    final name = (idx >= 0 ? templateFileName.substring(idx + 1) : templateFileName).toLowerCase();
    final file = File('$systemsDir${Platform.pathSeparator}outputFilters${Platform.pathSeparator}re$name.lst');
    if (!file.existsSync()) return none;
    return ExportPatternFilter.parse(file.readAsStringSync());
  }

  /// The name Java's FreeMarker export hands to the filter: the template's
  /// file name less its last 4 characters (FreeMarkerExportHandler).
  static String freeMarkerName(String templatePath) {
    final name = File(templatePath).uri.pathSegments.last;
    return name.length > 4 ? name.substring(0, name.length - 4) : name;
  }

  /// A filter file's text, read as Java does: blank and '#' lines skipped, a
  /// "\t#" ends the line, the rest split on tabs (trimmed, trailing empties
  /// dropped, as Java String.split); one part means "replace with nothing".
  factory ExportPatternFilter.parse(String text) {
    final match = <RegExp>[], replace = <String>[];
    for (var line in text.split(RegExp(r'\r\n|\r|\n'))) {
      if (line.isEmpty || line.startsWith('#')) continue;
      final c = line.indexOf('\t#');
      if (c > 0) line = line.substring(0, c);
      if (line.trim().isEmpty) continue;
      final parts = line.split('\t').map((s) => s.trim()).toList();
      while (parts.isNotEmpty && parts.last.isEmpty) {
        parts.removeLast();
      }
      if (parts.length != 1 && parts.length != 2) continue; // Java: "Incorrect line format"
      final RegExp re;
      try {
        re = RegExp(javaRegex(parts[0]));
      } catch (_) {
        continue;
      }
      match.add(re);
      replace.add(parts.length == 2 ? parts[1].replaceAll(r'\n', '\n').replaceAll(r'\t', '\t') : '');
    }
    return ExportPatternFilter._(match, replace);
  }

  /// Java regex octal escapes (\0n, \0nn, \0mnn), which Dart lacks, as \uXXXX.
  static String javaRegex(String s) => s.replaceAllMapped(
      RegExp(r'\\0([0-3][0-7]{2}|[0-7]{1,2})'),
      (m) => '\\u${int.parse(m[1]!, radix: 8).toRadixString(16).padLeft(4, '0')}');

  bool get isEmpty => _match.isEmpty;

  /// Java filterString: each rule's replaceAll in turn.
  String filterString(String s) {
    var out = s;
    for (var i = 0; i < _match.length; i++) {
      out = out.replaceAllMapped(_match[i], (m) => _expand(_replace[i], m));
    }
    return out;
  }

  /// Java Matcher replacement: $n is group n, \x is x.
  static String _expand(String replacement, Match m) {
    if (!replacement.contains(r'$') && !replacement.contains(r'\')) return replacement;
    final b = StringBuffer();
    for (var i = 0; i < replacement.length; i++) {
      final ch = replacement[i];
      if (ch == r'\' && i + 1 < replacement.length) {
        b.write(replacement[++i]);
      } else if (ch == r'$' && i + 1 < replacement.length && _isDigit(replacement.codeUnitAt(i + 1))) {
        final g = replacement.codeUnitAt(++i) - 48;
        b.write(g <= m.groupCount ? (m[g] ?? '') : '');
      } else {
        b.write(ch);
      }
    }
    return b.toString();
  }

  static bool _isDigit(int c) => c >= 48 && c <= 57;
}
