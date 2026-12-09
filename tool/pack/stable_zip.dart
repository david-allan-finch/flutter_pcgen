// FP-192b: a zip writer whose bytes depend only on its input (FP-192b item 4).
//
// The archive package's ZipEncoder writes DOS times in the machine's local
// time zone (zip_encoder.dart:123-127, `toLocal()`), so the same files would
// give different bytes on another machine. This writer:
//  - writes the entries sorted by path, '/' separators, UTF-8 names (flag 11);
//  - gives every entry one fixed time (the pin's commit time, as UTC fields);
//  - writes no extra fields, no directory entries, no unix modes
//    ("made by" MS-DOS, external attributes 0);
//  - deflates with the archive package's pure-Dart Deflate at level 6 (so the
//    bytes depend on the pinned package version, not the machine's zlib), and
//    stores a file when deflate would not make it smaller.

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart' show Deflate, getCrc32;

class StableZip {
  StableZip(this.time);

  /// The time every entry carries.
  final DateTime time;

  final Map<String, Uint8List> _files = {};

  int get length => _files.length;
  Iterable<String> get paths => _files.keys;

  void add(String path, Uint8List bytes) {
    if (path.isEmpty || path.startsWith('/') || path.contains(r'\') || path.split('/').contains('..')) {
      throw ArgumentError('Bad zip path: $path');
    }
    _files[path] = bytes;
  }

  Uint8List encode() {
    final names = _files.keys.toList()..sort();
    if (names.length > 0xffff) throw StateError('Too many files for a zip without zip64: ${names.length}');
    final t = time.toUtc();
    if (t.year < 1980 || t.year > 2107) throw ArgumentError('Time outside the zip range: $t');
    final dosTime = (t.hour << 11) | (t.minute << 5) | (t.second ~/ 2);
    final dosDate = ((t.year - 1980) << 9) | (t.month << 5) | t.day;
    final out = BytesBuilder(copy: false);
    final central = BytesBuilder(copy: false);
    var offset = 0;
    for (final name in names) {
      final data = _files[name]!;
      final nameBytes = Uint8List.fromList(utf8.encode(name));
      final crc = getCrc32(data);
      final deflated = Deflate(data, level: 6).getBytes();
      final stored = deflated.length >= data.length;
      final body = stored ? data : deflated;
      final method = stored ? 0 : 8;
      if (offset > 0xffffffff || body.length > 0xffffffff) throw StateError('Zip too large without zip64');
      final local = ByteData(30)
        ..setUint32(0, 0x04034b50, Endian.little)
        ..setUint16(4, 20, Endian.little) // version needed
        ..setUint16(6, 0x0800, Endian.little) // UTF-8 names
        ..setUint16(8, method, Endian.little)
        ..setUint16(10, dosTime, Endian.little)
        ..setUint16(12, dosDate, Endian.little)
        ..setUint32(14, crc, Endian.little)
        ..setUint32(18, body.length, Endian.little)
        ..setUint32(22, data.length, Endian.little)
        ..setUint16(26, nameBytes.length, Endian.little)
        ..setUint16(28, 0, Endian.little);
      final head = ByteData(46)
        ..setUint32(0, 0x02014b50, Endian.little)
        ..setUint16(4, 20, Endian.little) // made by: MS-DOS, 2.0
        ..setUint16(6, 20, Endian.little)
        ..setUint16(8, 0x0800, Endian.little)
        ..setUint16(10, method, Endian.little)
        ..setUint16(12, dosTime, Endian.little)
        ..setUint16(14, dosDate, Endian.little)
        ..setUint32(16, crc, Endian.little)
        ..setUint32(20, body.length, Endian.little)
        ..setUint32(24, data.length, Endian.little)
        ..setUint16(28, nameBytes.length, Endian.little)
        ..setUint16(30, 0, Endian.little) // extra
        ..setUint16(32, 0, Endian.little) // comment
        ..setUint16(34, 0, Endian.little) // disk
        ..setUint16(36, 0, Endian.little) // internal attributes
        ..setUint32(38, 0, Endian.little) // external attributes
        ..setUint32(42, offset, Endian.little);
      out
        ..add(local.buffer.asUint8List())
        ..add(nameBytes)
        ..add(body);
      central
        ..add(head.buffer.asUint8List())
        ..add(nameBytes);
      offset += 30 + nameBytes.length + body.length;
    }
    final dir = central.takeBytes();
    final end = ByteData(22)
      ..setUint32(0, 0x06054b50, Endian.little)
      ..setUint16(4, 0, Endian.little)
      ..setUint16(6, 0, Endian.little)
      ..setUint16(8, names.length, Endian.little)
      ..setUint16(10, names.length, Endian.little)
      ..setUint32(12, dir.length, Endian.little)
      ..setUint32(16, offset, Endian.little)
      ..setUint16(20, 0, Endian.little);
    out
      ..add(dir)
      ..add(end.buffer.asUint8List());
    return out.takeBytes();
  }
}
