// FP-175a: converts Java PCGen's LanguageBundle*.properties into the port's
// assets/lang/<code>.json files (one flat key -> text map per language).
//
//   dart run tool/lang_convert.dart <java lang folder> [out folder]
//
// <java lang folder> is Java's code/src/resources/pcgen/lang (at 798dca368e:
// LanguageBundle.properties and the _de, _es, _fr, _it, _ja and _pt files).
// [out folder] defaults to assets/lang. The base file becomes en.json.
//
// Each file is read as Java's PropertyResourceBundle reads it: UTF-8, or
// ISO-8859-1 when the bytes are not valid UTF-8; then parsed as
// java.util.Properties.load ([parseJavaProperties]). Keys and the {0}
// placeholders are kept as they are.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_pcgen/src/system/java_properties.dart';

/// The language code of a Java bundle file name, or null when [fileName] is
/// not one (`LanguageBundle.properties` is English).
String? languageCodeOf(String fileName) {
  final m = RegExp(r'^LanguageBundle(?:_([A-Za-z]{2,3}))?\.properties$').firstMatch(fileName);
  if (m == null) return null;
  return (m.group(1) ?? 'en').toLowerCase();
}

/// The text of a properties file's [bytes], as Java's PropertyResourceBundle
/// decodes them.
String decodePropertiesBytes(List<int> bytes) {
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return latin1.decode(bytes);
  }
}

/// The JSON text written for [map]: one key a line, in the file's order.
String bundleJson(Map<String, String> map) => '${const JsonEncoder.withIndent('  ').convert(map)}\n';

/// Converts every bundle file in [javaDir] into [outDir]; returns the code ->
/// key count of each file written.
Map<String, int> convertBundles(Directory javaDir, Directory outDir) {
  outDir.createSync(recursive: true);
  final counts = <String, int>{};
  final files = javaDir.listSync().whereType<File>().toList()..sort((a, b) => a.path.compareTo(b.path));
  for (final f in files) {
    final code = languageCodeOf(f.uri.pathSegments.last);
    if (code == null) continue;
    final map = parseJavaProperties(decodePropertiesBytes(f.readAsBytesSync()));
    File('${outDir.path}/$code.json').writeAsStringSync(bundleJson(map));
    counts[code] = map.length;
  }
  return counts;
}

void main(List<String> args) {
  if (args.isEmpty) {
    stderr.writeln('usage: dart run tool/lang_convert.dart <java lang folder> [out folder]');
    exitCode = 64;
    return;
  }
  final counts = convertBundles(Directory(args[0]), Directory(args.length > 1 ? args[1] : 'assets/lang'));
  for (final e in counts.entries) {
    stdout.writeln('${e.key}.json: ${e.value} keys');
  }
}
