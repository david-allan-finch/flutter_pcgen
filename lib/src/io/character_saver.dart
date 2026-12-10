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
// FP-30: every save writes [CharacterSaver.saveExtension] (.pcgft), never a
// Java .pcg: Save of a character opened from foo.pcg writes foo.pcgft beside
// it (asking first if that file exists), and the .pcg is left as it was.
//
// The chooser and the questions are behind [SaveUi], so the logic is tested
// with temp folders and never touches a real characters folder.

import 'package:flutter_pcgen/src/system/configuration_settings.dart';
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

  /// Tells the user something worth knowing that is not an error (FP-30 R2).
  void showInfo(String message);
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

  /// The extension every character save writes (FP-30, David 2026-12-03:
  /// "save only as say pcgft for now", until the port reads, writes and edits
  /// Java's files completely). The content is the same PCG text. A Java .pcg
  /// is read but never written, renamed or backed up over. Going back to .pcg
  /// is this one line.
  static const String saveExtension = 'pcgft';

  /// Extensions the port opens as characters (Java's .pcg and its own).
  static const Set<String> characterExtensions = {'pcg', 'pcgft'};

  /// Whether [path] is a character file the port can open (.pcg, .pcgft).
  static bool isCharacterFile(String path) =>
      characterExtensions.contains(_ext(path));

  /// Where a character from [path] is saved: [path] itself when it already
  /// has the save extension, else the same name with it, beside it
  /// (foo.pcg -> foo.pcgft).
  static String savePathFor(String path) =>
      _ext(path) == saveExtension ? path : p.setExtension(path, '.$saveExtension');

  static String _ext(String path) {
    final e = p.extension(path).toLowerCase();
    return e.isEmpty ? '' : e.substring(1);
  }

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
    final own = c.filePath;
    if (!filenameValid(own)) return saveAs(c);
    // FP-30: a character opened from foo.pcg is saved as foo.pcgft beside it.
    final path = savePathFor(own!);
    if (path != own) {
      if (!filenameValid(path)) return saveAs(c);
      if (File(path).existsSync() && !await ui.confirmOverwrite(path)) {
        return saveAs(c);
      }
    }
    final r = await _write(c, path);
    if (r == _WriteResult.written) {
      c.filePath = path;
      return path;
    }
    // The text could not be built (or the write was refused): a chooser would
    // fail the same way. FP-204: a folder in a Java install was refused (and
    // said so): the chooser lets the user pick another.
    if (r != _WriteResult.writeFailed && r != _WriteResult.readOnly) return null;
    return saveAs(c);
  }

  /// Save As: always through the chooser.
  Future<String?> saveAs(SaveTarget c, {String extension = saveExtension}) async {
    final own = c.filePath;
    // FP-204 R1 (review N1): after a refusal, and for a file in a Java
    // install, the chooser opens on the last or default folder instead.
    var refused = false;
    while (true) {
      final hasOwn = own != null && p.basename(own).isNotEmpty;
      final ownDir = hasOwn && !refused && !ConfigurationSettings.isReadOnlyPath(p.dirname(own))
          ? p.dirname(own)
          : null;
      final chosen = await ui.chooseSaveFile(
        initialDirectory: ownDir ?? (lastDirectory ?? await defaultDirectory()),
        suggestedName: hasOwn
            ? '${p.basenameWithoutExtension(own)}.$extension'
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
        if (extension == saveExtension) c.filePath = path;
        lastDirectory = p.dirname(path);
        // FP-30 R2: a PCGen .pcg name was given; say where the save went.
        if (path != chosen && _ext(chosen) == 'pcg') {
          ui.showInfo(File(chosen).existsSync()
              ? 'Saved as ${p.basename(path)}. The PCGen file '
                  '${p.basename(chosen)} was not changed.'
              : 'Saved as ${p.basename(path)}: the port saves '
                  '.$saveExtension files, never .pcg.');
        }
        return path;
      }
      // The text could not be built (already reported): asking for another
      // file would fail the same way.
      if (r == _WriteResult.readOnly) {
        refused = true;
        continue; // said why; choose again
      }
      if (r != _WriteResult.writeFailed) return null;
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
    var path = p.join(dir, '$base.$saveExtension');
    for (var n = 2; File(path).existsSync(); n++) {
      path = p.join(dir, '${base}_$n.$saveExtension');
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
    // FP-30: never write (or back up over) a Java .pcg while the port saves
    // .pcgft. Every path here already has another extension; this is the
    // last guard.
    if (saveExtension != 'pcg' && _ext(path) == 'pcg') {
      ui.showError('$path is a PCGen (Java) file; the port saves .$saveExtension '
          'files and never writes .pcg.');
      return _WriteResult.refused;
    }
    final String text;
    try {
      text = c.content();
    } catch (e) {
      ui.showError('Could not prepare the character for saving: $e');
      return _WriteResult.contentFailed;
    }
    try {
      final file = File(path);
      // FP-192a: never into a Java install's folders the app reads.
      ConfigurationSettings.checkWritable(file.path);
      if (createBackup) backupFor(file);
      await file.parent.create(recursive: true);
      await file.writeAsString(text, flush: true);
      return _WriteResult.written;
    } on ReadOnlyInstallException catch (e) {
      ui.showError(e.message); // FP-204: names the folder and where to pick another
      return _WriteResult.readOnly;
    } on FileSystemException {
      return _WriteResult.writeFailed;
    }
  }

  /// Java IOHandler.createBackupForFile: when [file] exists and is not
  /// empty, it becomes <name>.bak in the same folder, replacing an older one.
  /// Returns the .bak path, or null when no copy was needed.
  ///
  /// FP-30: a Java .pcg is never renamed to .bak while the port saves
  /// [saveExtension] files; that throws a [StateError] and touches nothing.
  static String? backupFor(File file) {
    if (saveExtension != 'pcg' && _ext(file.path) == 'pcg') {
      throw StateError('${file.path} is a PCGen (Java) file; the port never '
          'backs up over or writes a .pcg (FP-30).');
    }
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

  /// [path] with the extension [ext]: kept when it has it, replaced when it
  /// has another character extension (a typed "foo.pcg" becomes "foo.pcgft"),
  /// else added.
  static String _withExtension(String path, String ext) {
    final e = _ext(path);
    if (e == ext) return path;
    if (characterExtensions.contains(e)) return p.setExtension(path, '.$ext');
    return '$path.$ext';
  }

  static bool _samePath(String a, String? b) =>
      b != null && p.equals(p.normalize(p.absolute(a)), p.normalize(p.absolute(b)));
}

enum _WriteResult { written, contentFailed, writeFailed, refused, readOnly }
