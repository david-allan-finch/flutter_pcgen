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

// Decoding of LST/PCC file bytes that are not valid UTF-8 (FP-5).
//
// Java PCGen reads LST files as UTF-8 only. A file that is not valid UTF-8 is
// either refused (6.09.08: Files.readString, MalformedInputException) or read
// with U+FFFD for each bad byte (6.09.07 and before: new String(bytes, UTF_8)).
// The fallback below reads every valid UTF-8 sequence exactly as UTF-8 and
// each byte that is not part of one as Windows-1252, the usual encoding of
// such files; the five bytes Windows-1252 leaves undefined are read as
// Latin-1 (David, Q12: "load it as a latin or windows file"). A valid UTF-8
// file decodes exactly as with utf8.decode.

/// Windows-1252 for 0x80-0x9F. The five bytes it leaves undefined (0x81, 0x8D,
/// 0x8F, 0x90, 0x9D) are read as Latin-1, that is the same code point (a C1
/// control character), not U+FFFD: David chose "latin or windows" (Q12).
const List<int> _cp1252High = [
  0x20AC, 0x0081, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021, // 80-87
  0x02C6, 0x2030, 0x0160, 0x2039, 0x0152, 0x008D, 0x017D, 0x008F, // 88-8F
  0x0090, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014, // 90-97
  0x02DC, 0x2122, 0x0161, 0x203A, 0x0153, 0x009D, 0x017E, 0x0178, // 98-9F
];

/// The character Windows-1252 gives for [byte] (Latin-1 for the five bytes
/// Windows-1252 leaves undefined).
int windows1252CodePoint(int byte) =>
    (byte >= 0x80 && byte <= 0x9F) ? _cp1252High[byte - 0x80] : byte;

/// Decodes [bytes] as UTF-8, taking each byte that does not start a valid UTF-8
/// sequence (or is cut off, overlong, a surrogate or above U+10FFFF) as one
/// Windows-1252 character, then going on with the next byte.
String decodeUtf8WithWindows1252Fallback(List<int> bytes) {
  final out = StringBuffer();
  final n = bytes.length;
  var i = 0;
  while (i < n) {
    final b0 = bytes[i];
    if (b0 < 0x80) {
      out.writeCharCode(b0);
      i++;
      continue;
    }
    final cp = _validSequenceAt(bytes, i);
    if (cp != null) {
      out.writeCharCode(cp.$1);
      i += cp.$2;
    } else {
      out.writeCharCode(windows1252CodePoint(b0));
      i++;
    }
  }
  return out.toString();
}

/// The code point and length of a valid multi-byte UTF-8 sequence starting at
/// [i], or null. Follows the Unicode table of well-formed byte sequences.
(int, int)? _validSequenceAt(List<int> b, int i) {
  final n = b.length;
  bool cont(int k, [int lo = 0x80, int hi = 0xBF]) =>
      i + k < n && b[i + k] >= lo && b[i + k] <= hi;
  final b0 = b[i];
  if (b0 >= 0xC2 && b0 <= 0xDF) {
    if (!cont(1)) return null;
    return (((b0 & 0x1F) << 6) | (b[i + 1] & 0x3F), 2);
  }
  if (b0 >= 0xE0 && b0 <= 0xEF) {
    final lo = b0 == 0xE0 ? 0xA0 : 0x80; // no overlong forms
    final hi = b0 == 0xED ? 0x9F : 0xBF; // no surrogates
    if (!cont(1, lo, hi) || !cont(2)) return null;
    return (
      ((b0 & 0x0F) << 12) | ((b[i + 1] & 0x3F) << 6) | (b[i + 2] & 0x3F),
      3
    );
  }
  if (b0 >= 0xF0 && b0 <= 0xF4) {
    final lo = b0 == 0xF0 ? 0x90 : 0x80; // no overlong forms
    final hi = b0 == 0xF4 ? 0x8F : 0xBF; // not above U+10FFFF
    if (!cont(1, lo, hi) || !cont(2) || !cont(3)) return null;
    return (
      ((b0 & 0x07) << 18) |
          ((b[i + 1] & 0x3F) << 12) |
          ((b[i + 2] & 0x3F) << 6) |
          (b[i + 3] & 0x3F),
      4
    );
  }
  return null;
}
