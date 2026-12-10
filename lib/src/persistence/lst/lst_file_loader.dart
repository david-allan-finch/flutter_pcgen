// Copyright 2003 (C) David Hibbs <sage_sam@users.sourceforge.net>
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
// Translation of pcgen.persistence.lst.LstFileLoader

import 'dart:convert';
import 'dart:io';
import 'package:flutter_pcgen/src/base/logging/pcgen_logging.dart';
import 'package:flutter_pcgen/src/persistence/lst/lst_text_decoder.dart';
import 'package:flutter_pcgen/src/persistence/persistence_layer_exception.dart';

/// What the loader does with a file that is not valid UTF-8 (FP-5). Every
/// mode logs the file as a load problem, so it is never dropped in silence.
enum NonUtf8Mode {
  /// Read valid UTF-8 as UTF-8 and every other byte as Windows-1252 (Latin-1
  /// for the five bytes Windows-1252 leaves undefined), with a warning.
  /// Goes beyond Java PCGen, which refuses such files. The default: David,
  /// 2026-12-03 (Q12), "load it as a latin or windows file, if it can, with a
  /// warning".
  windows1252Fallback,

  /// Do not load the file, as Java PCGen 6.09.08 does
  /// (`Files.readString`, MalformedInputException).
  skip,

  /// Load it with U+FFFD for each bad byte, as Java PCGen 6.09.07 did
  /// (`new String(bytes, UTF_8)`).
  replaceInvalid,
}

// Utility class for reading LST file content from disk.
class LstFileLoader {
  LstFileLoader._(); // utility class

  static const int lineCommentChar = 0x23; // '#'
  static const String lineSeparatorRegexp = r'(\r\n?|\n)';
  /// The handling of files that are not valid UTF-8 (FP-5). Windows-1252
  /// fallback, as David chose (Q12, 2026-12-03).
  static NonUtf8Mode nonUtf8Mode = NonUtf8Mode.windows1252Fallback;

  /// Read the content of a file at [uri] (file path string) and return it.
  /// Returns null on error; the error is logged as a load problem.
  static Future<String?> readFromURI(String? uri) async {
    if (uri == null) {
      throw PersistenceLayerException('readFromURI() received a null URI parameter!');
    }
    try {
      final parsed = Uri.parse(uri);
      if (parsed.scheme == 'file' || parsed.scheme == '') {
        String path = parsed.scheme == 'file' ? parsed.toFilePath() : uri;
        return decode(await File(path).readAsBytes(), uri);
      }
      // Remote URIs not supported by default
      return null;
    } on IOException catch (e) {
      // Log but don't throw — a missing file shouldn't halt all loading
      _logReadError(uri, e);
      return null;
    }
  }

  /// Synchronous version for contexts where async is not available.
  static String? readFromURISync(String? uri) {
    if (uri == null) return null;
    try {
      final parsed = Uri.parse(uri);
      final path = parsed.scheme == 'file' ? parsed.toFilePath() : uri;
      return decode(File(path).readAsBytesSync(), uri);
    } catch (e) {
      _logReadError(uri, e);
      return null;
    }
  }

  /// Turns the bytes of the file at [uri] into its text, as Java's
  /// `readFromURI` does: UTF-8, a leading BOM removed with a warning. A file
  /// that is not valid UTF-8 is handled as [nonUtf8Mode] says, and logged.
  /// Returns null when the file is not loaded.
  static String? decode(List<int> bytes, String uri) {
    // Checked on the bytes: utf8.decode drops a leading BOM by itself.
    if (bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF) {
      PCGenLogging.warningPrint(
          'The file $uri uses UTF-8-BOM encoding. LST files must be UTF-8');
      bytes = bytes.sublist(3);
    }
    String result;
    try {
      result = utf8.decode(bytes);
    } on FormatException {
      switch (nonUtf8Mode) {
        case NonUtf8Mode.skip:
          PCGenLogging.errorPrint('ERROR: file $uri\n'
              'The file does not use UTF-8 encoding. LST files must be UTF-8');
          return null;
        case NonUtf8Mode.windows1252Fallback:
          result = decodeUtf8WithWindows1252Fallback(bytes);
          PCGenLogging.warningPrint('WARNING: file $uri\n'
              'The file does not use UTF-8 encoding. LST files must be UTF-8. '
              'It was loaded with its non-UTF-8 bytes read as Windows-1252 '
              '(Latin-1 where Windows-1252 has no character).');
        case NonUtf8Mode.replaceInvalid:
          result = utf8.decode(bytes, allowMalformed: true);
          PCGenLogging.warningPrint('WARNING: file $uri\n'
              'The file does not use UTF-8 encoding. LST files must be UTF-8. '
              'It was loaded with its invalid bytes replaced by U+FFFD.');
      }
    }
    return result;
  }

  static void _logReadError(String uri, Object e) {
    PCGenLogging.errorPrint('ERROR: $uri\n'
        'Exception type: ${e.runtimeType}\n'
        'Message: $e');
  }
}
