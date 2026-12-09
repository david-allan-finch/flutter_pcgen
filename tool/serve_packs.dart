// FP-192c (development only): serves a folder of data set zips (the output
// of tool/pack_data.dart) on this computer, so the app's downloader can be
// tried without hosting. It listens on 127.0.0.1 only and supports HTTP
// Range, as a real host does.
//
//   dart run tool/serve_packs.dart <folder> [--port 8765]
//
// Then set the app's download address (Data Packs › Download address) to
// http://127.0.0.1:8765/ . The app accepts plain http only for 127.0.0.1 and
// localhost.

import 'dart:io';

import 'package:path/path.dart' as p;

Future<void> main(List<String> args) async {
  if (args.isEmpty) {
    stderr.writeln('usage: dart run tool/serve_packs.dart <folder> [--port 8765]');
    exitCode = 64;
    return;
  }
  final folder = p.absolute(args.first);
  final i = args.indexOf('--port');
  final port = i >= 0 && i + 1 < args.length ? int.parse(args[i + 1]) : 8765;
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  stdout.writeln('serving $folder on http://127.0.0.1:${server.port}/');
  await for (final req in server) {
    final name = req.uri.pathSegments.isEmpty ? '' : req.uri.pathSegments.last;
    final file = File(p.join(folder, name));
    // Only plain file names in the folder: no paths, no listing.
    if (name.isEmpty || name.contains('..') || name != p.basename(name) || !file.existsSync()) {
      req.response.statusCode = HttpStatus.notFound;
      await req.response.close();
      stdout.writeln('404 ${req.uri}');
      continue;
    }
    final length = file.lengthSync();
    var from = 0;
    final m = RegExp(r'^bytes=(\d+)-$').firstMatch(req.headers.value('range') ?? '');
    if (m != null) {
      from = int.parse(m.group(1)!);
      if (from >= length) {
        req.response.statusCode = HttpStatus.requestedRangeNotSatisfiable;
        await req.response.close();
        continue;
      }
      req.response.statusCode = HttpStatus.partialContent;
      req.response.headers.set('content-range', 'bytes $from-${length - 1}/$length');
    }
    req.response.contentLength = length - from;
    await req.response.addStream(file.openRead(from));
    await req.response.close();
    stdout.writeln('${req.response.statusCode} $name from $from');
  }
}
