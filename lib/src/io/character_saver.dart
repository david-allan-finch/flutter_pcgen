// Saving a character the way Java PCGen does (FP-7).
//
// Java: PCGenFrame.saveCharacter / showSaveCharacterChooser,
// CharacterManager.characterFilenameValid, PCGIOHandler.write and
// IOHandler.createBackupForFile (pcgen-java 798dca368e).
//
// - Save writes back to the file the character came from. A character with no
//   usable file goes to Save As.
// - Save As always asks for a file (a chooser). Choosing an existing file that
//   is not the character's own asks before overwriting; "no" asks again.
// - Before a file is overwritten its old content is kept as <name>.bak beside
//   it (Java: renamed to <file name>.bak; an older .bak is replaced).
//
// The chooser and the questions are behind [SaveUi], so the logic is tested
// with temp folders and never touches a real characters folder.

import 'dart:io';

import 'package:path/path.dart' as p;

/// The questions a save may need to ask the user.
abstract interface class SaveUi {
  /// Asks for the file to save to. Null when the user cancels.
  Future<String?> chooseSaveFile({
    required String initialDirectory,
    required String suggestedName,
    required String extension,
  });

  /// Asks whether the existing [path] may be replaced.
  Future<bool> confirmOverwrite(String path);

  /// Tells the user something went wrong.
  void showError(String message);
}

/// What the saver needs from a character.
abstract interface class SaveTarget {
  /// The file the character was opened from or last saved to, or null.
  String? get filePath;
  set filePath(String? path);

  /// The character's name, for the suggested file name.
  String get name;

  /// The file content (PCG text). Built before anything is written, so a
  /// failure here leaves the disk untouched, as in Java.
  String content();
}

class CharacterSaver {
  CharacterSaver({
    required this.ui,
    required this.defaultDirectory,
    this.createBackup = true,
  });

  final SaveUi ui;

  /// Where the chooser opens for a character that has no file yet (Java:
  /// PCG_SAVE_PATH, Documents/PCGen/characters). Resolved only when needed.
  final Future<String> Function() defaultDirectory;

  /// Java's createPcgBackup option, default true.
  final bool createBackup;

  /// The folder the chooser last saved into (Java: lastCharacterPath).
  String? lastDirectory;

  static const String pcgExtension = 'pcg';

  /// Java CharacterManager.characterFilenameValid.
  static bool filenameValid(String? path) {
    if (path == null || p.basename(path).trim().isEmpty) return false;
    if (FileSystemEntity.isDirectorySync(path)) return false;
    final f = File(path);
    if (!f.existsSync()) return true;
    return _canWrite(f);
  }

  static bool _canWrite(File f) {
    try {
      f.openSync(mode: FileMode.append).closeSync();
      return true;
    } on FileSystemException {
      return false;
    }
  }

  /// Save: back to the character's own file, else Save As.
  /// Returns the path written, or null when nothing was saved.
  Future<String?> save(SaveTarget c) async {
    final path = c.filePath;
    if (!filenameValid(path)) return saveAs(c);
    final r = await _write(c, path!);
    if (r == _WriteResult.written) return path;
    // The text could not be built: a chooser would fail the same way.
    if (r == _WriteResult.contentFailed) return null;
    return saveAs(c);
  }

  /// Save As: always through the chooser.
  Future<String?> saveAs(SaveTarget c, {String extension = pcgExtension}) async {
    final own = c.filePath;
    while (true) {
      final hasOwn = own != null && p.basename(own).isNotEmpty;
      final chosen = await ui.chooseSaveFile(
        initialDirectory: hasOwn
            ? p.dirname(own)
            : (lastDirectory ?? await defaultDirectory()),
        suggestedName: hasOwn && p.extension(own) == '.$extension'
            ? p.basename(own)
            : '${safeFileName(c.name)}.$extension',
        extension: extension,
      );
      if (chosen == null) return null;
      final path = _withExtension(chosen, extension);
      if (FileSystemEntity.isDirectorySync(path)) {
        ui.showError('$path is a folder. Choose a file name.');
        continue;
      }
      // Java asks only when the name differs from the character's own file;
      // here any existing file other than its own, in any folder, asks.
      if (File(path).existsSync() && !_samePath(path, own) &&
          !await ui.confirmOverwrite(path)) {
        continue;
      }
      final r = await _write(c, path);
      if (r == _WriteResult.written) {
        // Only a written file becomes the character's file.
        if (extension == pcgExtension) c.filePath = path;
        lastDirectory = p.dirname(path);
        return path;
      }
      // The text could not be built (already reported): asking for another
      // file would fail the same way.
      if (r == _WriteResult.contentFailed) return null;
      ui.showError('Could not save to $path.');
    }
  }

  /// Save New Version (the port's own action; Java has none): a new file
  /// named [versionName] in the folder of the character's file, never over an
  /// existing one (_2, _3, ... are added). A character with no file goes
  /// through the chooser instead. The character then points at the new file.
  Future<String?> saveNewVersion(SaveTarget c, String versionName) async {
    final own = c.filePath;
    if (own == null || p.basename(own).isEmpty) return saveAs(c);
    final dir = p.dirname(own);
    final base = safeFileName(versionName);
    var path = p.join(dir, '$base.$pcgExtension');
    for (var n = 2; File(path).existsSync(); n++) {
      path = p.join(dir, '${base}_$n.$pcgExtension');
    }
    final r = await _write(c, path);
    if (r == _WriteResult.written) {
      c.filePath = path;
      return path;
    }
    if (r == _WriteResult.writeFailed) ui.showError('Could not save to $path.');
    return null;
  }

  /// Writes [c] to [path]: content first, then the .bak, then the file.
  Future<_WriteResult> _write(SaveTarget c, String path) async {
    final String text;
    try {
      text = c.content();
    } catch (e) {
      ui.showError('Could not prepare the character for saving: $e');
      return _WriteResult.contentFailed;
    }
    try {
      final file = File(path);
      if (createBackup) backupFor(file);
      await file.parent.create(recursive: true);
      await file.writeAsString(text, flush: true);
      return _WriteResult.written;
    } on FileSystemException {
      return _WriteResult.writeFailed;
    }
  }

  /// Java IOHandler.createBackupForFile: when [file] exists and is not
  /// empty, it becomes <name>.bak in the same folder, replacing an older one.
  /// Returns the .bak path, or null when no copy was needed.
  static String? backupFor(File file) {
    if (!file.existsSync() || file.lengthSync() == 0) return null;
    final bak = File('${file.path}.bak');
    if (bak.existsSync()) bak.deleteSync();
    file.renameSync(bak.path);
    return bak.path;
  }

  /// A file name from a character name, as the port named files before.
  static String safeFileName(String name) {
    final n = name.trim().isEmpty ? 'unnamed' : name.trim();
    return n.replaceAll(RegExp(r'[^\w\s\-]'), '_');
  }

  static String _withExtension(String path, String ext) =>
      p.extension(path).toLowerCase() == '.$ext' ? path : '$path.$ext';

  static bool _samePath(String a, String? b) =>
      b != null && p.equals(p.normalize(p.absolute(a)), p.normalize(p.absolute(b)));
}

enum _WriteResult { written, contentFailed, writeFailed }
