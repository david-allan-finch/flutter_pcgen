// FP-192f criterion 2: a release build carries no PCGen data (data/,
// system/, preview/, output sheets): the data is downloaded (FP-192c) or
// read from a Java install (FP-192a), never shipped inside the app.
//
// The check reads a build's file list: a folder (Windows runner/Release,
// the Linux bundle, a macOS .app) or an archive read as a zip (.apk, .aab,
// .ipa). Flutter's own files are allowed, including Windows/Linux
// `<exe>/data` (flutter_assets, icudtl.dat, app.so).

/// The kinds of PCGen file a release must not carry.
const Set<String> pcgenExtensions = {'.pcc', '.lst', '.ftl', '.pcg', '.pcgft', '.pcglst'};

/// PCGen's own top folders. A build carries none of them, whatever the files
/// in them are (FP-192f review F1: preview/ and system/ hold .htm, .css,
/// .png, .txt and more): not directly under `flutter_assets/`, not at the top
/// of a desktop bundle, and not in a macOS app's `Contents/Resources/`.
const Set<String> pcgenFolders = {'data', 'system', 'preview', 'outputsheets'};

/// What Flutter itself puts under a desktop bundle's top `data/` folder.
const Set<String> flutterDataEntries = {'flutter_assets', 'icudtl.dat', 'app.so'};

/// The paths in [paths] (relative, any separator) that are PCGen data.
/// [bundled] allows the interim Android "bundled" flavor's packs folder.
List<String> pcgenDataIn(Iterable<String> paths, {bool bundled = false}) {
  final bad = <String>[];
  for (final raw in paths) {
    final path = raw.replaceAll(r'\', '/');
    final segs = path.toLowerCase().split('/').where((s) => s.isNotEmpty).toList();
    if (segs.isEmpty) continue;
    final name = segs.last;
    final dot = name.lastIndexOf('.');
    final ext = dot < 0 ? '' : name.substring(dot);
    bool seq(String a, String b) {
      for (var i = 0; i + 1 < segs.length; i++) {
        if (segs[i] == a && segs[i + 1] == b) return true;
      }
      return false;
    }

    // A PCGen folder where an asset or bundle root starts.
    bool pcgenFolderAt(int i) => i < segs.length - 1 && pcgenFolders.contains(segs[i]);
    var inFolder = segs.first != 'data' && pcgenFolderAt(0); // desktop top (data/ below)
    for (var i = 0; i + 1 < segs.length && !inFolder; i++) {
      if (segs[i] == 'flutter_assets') inFolder = pcgenFolderAt(i + 1);
      if (segs[i] == 'contents' && segs[i + 1] == 'resources') inFolder = pcgenFolderAt(i + 2);
    }

    final packs = segs.contains('bundled_packs');
    if (packs && bundled) continue;
    if (packs ||
        inFolder ||
        pcgenExtensions.contains(ext) || // a second net
        seq('system', 'gamemodes') ||
        segs.contains('outputsheets') ||
        (segs.first == 'data' && (segs.length < 2 || !flutterDataEntries.contains(segs[1])))) {
      bad.add(path);
    }
  }
  bad.sort();
  return bad;
}
