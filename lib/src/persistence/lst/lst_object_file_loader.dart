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
// Translation of pcgen.persistence.lst.LstObjectFileLoader

import 'package:flutter_pcgen/src/base/logging/pcgen_logging.dart';
import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/base/loadable.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/rules/context/load_context.dart' hide Campaign, CampaignSourceEntry;
import 'package:flutter_pcgen/src/persistence/persistence_layer_exception.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/load_drop_report.dart';
import 'package:flutter_pcgen/src/persistence/lst/lst_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/source_entry.dart';
import 'package:flutter_pcgen/src/rules/context/runtime_reference_context.dart' show RuntimeReferenceContext, registryKeyOf;

// Abstract base loader for CDOMObjects from LST files.
// Handles .MOD / .COPY / .FORGET processing around a parseLine hook.
abstract class LstObjectFileLoader<T extends CDOMObject> {
  static const String fieldSeparator = '\t';
  static const String copySuffix = '.COPY';
  static const String modSuffix = '.MOD';
  static const String forgetSuffix = '.FORGET';

  final List<_ModEntry<T>> _copyLineList = [];
  final List<String> _forgetLineList = [];
  final List<List<_ModEntry<T>>> _modEntryList = [];
  bool _processComplete = true;

  /// True while a `.MOD` line is parsed onto its target (FP-14: a DESC with
  /// PREs on a .MOD does not replace the target's description).
  bool get applyingMod => _applyingMod;
  bool _applyingMod = false;
  final List<String> _excludedObjects = [];

  /// Parse a single LST line into [target], returning the (possibly new) object.
  T? parseLine(LoadContext context, T? target, String lstLine, SourceEntry source);

  /// Look up an existing object by key.
  /// Java's loaders (silentlyGetConstructedCDOMObject): the active object
  /// of this type under [key], letter case ignored, as Java's KeyMap. Only
  /// the ability loader has its own form (`CATEGORY=<cat>|<key>`).
  /// The SOURCEDATE of the file's SOURCE line(s) (Java: the load context's
  /// stateful information, which SourceLoader fills). The port's stateful
  /// token support is a stub, so the loader keeps the date itself.
  DateTime? _statefulSourceDate;

  /// FP-197 R1 (review F1): and its SOURCELONG, SOURCESHORT and SOURCEWEB,
  /// which Java's SourceFormat shows before the campaign's (172-230).
  final Map<StringKey, String> _statefulSource = {};

  /// Java context.addStatefulInformation: a new object takes the file's
  /// SOURCE information (SOURCEDATE, SOURCELONG, SOURCESHORT, SOURCEWEB).
  void addStatefulInformation(CDOMObject obj) {
    final d = _statefulSourceDate;
    if (d != null) obj.putObject(CDOMObjectKey.sourceDate, d);
    _statefulSource.forEach(obj.putString);
  }

  /// Java context.clearStatefulInformation (a new file; a kit REGION line).
  void clearStatefulInformation() {
    _statefulSourceDate = null;
    _statefulSource.clear();
  }

  /// Java SourcedateLst.getDate: the first format, `yyyy-MM`, parsed
  /// leniently as SimpleDateFormat does (`2005-3` is March 2005, `05-2009`
  /// is year 5 + 2009 months, text after the month is ignored). Null if the
  /// value does not start with numbers. Java's two fallbacks (the locale's
  /// date and `E MMM dd HH:mm:ss Z yyyy`) are not used by the data.
  static DateTime? parseSourceDate(String value) {
    final m = RegExp(r'^\s*([+-]?\d+)-(\d+)').firstMatch(value);
    if (m == null) return null;
    return DateTime(int.parse(m.group(1)!), int.parse(m.group(2)!));
  }

  /// Java SourceLoader.parseLine for the tokens the port keeps: SOURCEDATE,
  /// and (FP-197 R1) SOURCELONG, SOURCESHORT and SOURCEWEB.
  void _parseSourceLine(String line, String uri) {
    const texts = {'SOURCELONG:': StringKey.sourceLong, 'SOURCESHORT:': StringKey.sourceShort, 'SOURCEWEB:': StringKey.sourceWeb};
    for (final col in line.split(fieldSeparator)) {
      final t = col.trim();
      final text = texts.entries.where((e) => t.startsWith(e.key)).firstOrNull;
      if (text != null) {
        _statefulSource[text.value] = t.substring(text.key.length);
        continue;
      }
      if (!t.startsWith('SOURCEDATE:')) continue;
      final d = parseSourceDate(t.substring(11));
      if (d == null) {
        PCGenLogging.lstError('Error parsing date: ${t.substring(11)} in $uri');
      } else {
        _statefulSourceDate = d;
      }
    }
  }

  T? getObjectKeyed(LoadContext context, String key) =>
      context.getReferenceContext().getConstructed<T>(T, key);

  /// Load a list of LST files and apply MOD/COPY/FORGET directives.
  Future<void> loadLstFiles(LoadContext context, List<CampaignSourceEntry> fileList) async {
    _processComplete = true;
    final loaded = <CampaignSourceEntry>{};
    for (final sourceEntry in fileList) {
      if (!loaded.contains(sourceEntry)) {
        await _loadLstFile(context, sourceEntry);
        loaded.add(sourceEntry);
      }
    }
    _processCopies(context);
    _processComplete = false;
    _processMods(context);
    _processForgets(context);
  }

  Future<void> _loadLstFile(LoadContext context, CampaignSourceEntry sourceEntry) async {
    final uri = sourceEntry.getURI();
    final content = await LstFileLoader.readFromURI(uri);
    if (content == null) return;

    context.setSourceURI(uri);
    clearStatefulInformation(); // Java: setSourceURI clears it
    T? target;
    List<_ModEntry<T>>? classModLines;

    final lines = content.split(RegExp(LstFileLoader.lineSeparatorRegexp));
    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.trim().isEmpty || line.codeUnitAt(0) == LstFileLoader.lineCommentChar) continue;

      final sepLoc = line.indexOf(fieldSeparator);
      final firstToken = sepLoc == -1 ? line : line.substring(0, sepLoc);

      if (classModLines != null) {
        if (firstToken.startsWith('CLASS:')) {
          _modEntryList.add(classModLines);
          classModLines = null;
        } else {
          classModLines.add(_ModEntry(sourceEntry, line, i + 1));
          continue;
        }
      }

      if (line.startsWith('SOURCE')) {
        // Java SourceLoader.parseLine: the tokens go to the stateful
        // information that each new object of the file takes.
        _parseSourceLine(line, uri.toString());
      } else if (firstToken.contains(copySuffix)) {
        _copyLineList.add(_ModEntry(sourceEntry, line, i + 1));
      } else if (firstToken.contains(modSuffix)) {
        if (firstToken.startsWith('CLASS:')) {
          classModLines = [_ModEntry(sourceEntry, line, i + 1)];
        } else {
          _modEntryList.add([_ModEntry(sourceEntry, line, i + 1)]);
        }
      } else if (firstToken.contains(forgetSuffix)) {
        _forgetLineList.add(line);
      } else {
        try {
          target = parseLine(context, target, line, sourceEntry);
        } catch (e) {
          stderr.writeln('ERROR parsing $uri line ${i+1}: $e');
        }
      }
    }
    if (classModLines != null) _modEntryList.add(classModLines);
    if (target != null) completeObject(context, sourceEntry, target);
  }

  void completeObject(LoadContext context, SourceEntry source, T obj) {
    if (!_processComplete || obj == null) return;
    if (includeObject(source, obj)) {
      _storeObject(context, obj);
    } else {
      // Java: excludedObjects.add(key) and context.getReferenceContext()
      // .forget(obj). The port's loaders register an object before this
      // check, so without the forget an excluded object stayed loaded.
      _excludedObjects.add(obj.getKeyName());
      final ref = context.getReferenceContext();
      if (ref is RuntimeReferenceContext) ref.forgetLoadable(obj);
    }
  }

  bool includeObject(SourceEntry source, CDOMObject cdo) {
    final display = cdo.getDisplayName();
    final key = cdo.getKeyName();
    if (display == null || display.trim().isEmpty || key.trim().isEmpty) return false;
    final inc = source.getIncludeItems();
    if (inc.isNotEmpty) return inc.contains(key);
    final exc = source.getExcludeItems();
    if (exc.isNotEmpty) return !exc.contains(key);
    return true;
  }

  /// Java storeObject's test: [obj] has a SOURCEDATE, and [current] has
  /// none or an earlier one.
  static bool isNewerSource(Object obj, Object current) {
    final d = obj is CDOMObject ? obj.getObject(CDOMObjectKey.sourceDate) : null;
    if (d is! DateTime) return false;
    final c = current is CDOMObject ? current.getObject(CDOMObjectKey.sourceDate) : null;
    return c is! DateTime || d.isAfter(c);
  }

  void _storeObject(LoadContext context, T obj) {
    final ref = context.getReferenceContext();
    if (ref is RuntimeReferenceContext) {
      // Under its KEY, as Java (it was registered by name before its tokens).
      ref.reassociateKey(obj);
      // Java storeObject: with another object already active under the same
      // key (PObject.equals compares keys, case ignored), the new one is
      // forgotten and the first stays, unless the new one has a SOURCEDATE
      // and the first has none or an earlier one: then the first is
      // forgotten (performForget) and the new one is active (FP-50).
      final current = ref.getConstructed<Loadable>(obj.runtimeType, registryKeyOf(obj));
      if (current != null && !identical(current, obj)) {
        if (isNewerSource(obj, current)) {
          ref.forgetLoadable(current); // Java performForget
          LoadDropReport.made('Duplicate key forgotten (later SOURCEDATE kept)', '${obj.runtimeType}');
        } else {
          ref.forgetLoadable(obj);
          LoadDropReport.made('Duplicate key forgotten', '${obj.runtimeType}');
        }
      }
      return;
    }
    final current = getMatchingObject(context, obj);
    if (current == null || current != obj) ref.register(obj);
  }

  T? getMatchingObject(LoadContext context, CDOMObject key) =>
      getObjectKeyed(context, key.getKeyName());

  void _processCopies(LoadContext context) {
    for (final me in _copyLineList) {
      _performCopy(context, me);
    }
    _copyLineList.clear();
  }

  /// Java LstObjectFileLoader.performCopy: `Base.COPY=New<tab>tokens`. The
  /// copy is made from the base, the rest of the line is parsed onto it, and
  /// it is completed (so INCLUDE/EXCLUDE apply to it).
  void _performCopy(LoadContext context, _ModEntry<T> me) {
    final lstLine = me.lstLine;
    final sepLoc = lstLine.indexOf(fieldSeparator);
    final name = sepLoc == -1 ? lstLine : lstLine.substring(0, sepLoc);
    final nameEnd = name.indexOf(copySuffix);
    final baseName = name.substring(0, nameEnd);
    final copyName = name.substring(nameEnd + copySuffix.length + 1); // Java: + 6, past ".COPY="
    final copy = _getCopy(context, baseName, copyName, me.source);
    if (copy == null) return;
    LoadDropReport.made('.COPY made', baseName);
    context.setSourceURI(me.source.getURI());
    if (sepLoc != -1) {
      // Java: the line from the copy's name on ("New<tab>tokens").
      final restOfLine = lstLine.substring(nameEnd + copySuffix.length + 1);
      try {
        parseLine(context, copy, restOfLine, me.source);
      } catch (e) {
        stderr.writeln('ERROR in .COPY of $baseName: $e');
      }
    }
    completeObject(context, me.source, copy);
  }

  /// Java getCopy: the base by getObjectKeyed (so an ability needs the
  /// CATEGORY= form), then the copy. A missing base is logged unless the
  /// copy is left out by INCLUDE/EXCLUDE.
  T? _getCopy(LoadContext context, String baseName, String copyName, SourceEntry source) {
    final base = getObjectKeyed(context, baseName);
    if (base == null) {
      LoadDropReport.drop('.COPY base not found', baseName);
      final includeItems = source.getIncludeItems();
      if (includeItems.isNotEmpty && !includeItems.contains(copyName)) return null;
      if (source.getExcludeItems().contains(copyName)) return null;
      // Errors.LstFileLoader.CopyObjectNotFound
      PCGenLogging.errorPrint('PObject $baseName not found; .COPY skipped.');
      return null;
    }
    final copy = copyObject(base, copyName);
    if (copy == null) {
      // Errors.LstFileLoader.CopyNotSupported
      PCGenLogging.errorPrint('${base.runtimeType} clone error; .COPY of $baseName to $copyName skipped.');
      LoadDropReport.drop('.COPY not supported', '${base.runtimeType}');
    }
    return copy;
  }

  /// Java AbstractReferenceContext.performCopy: a clone of [base] named
  /// [copyName] (display name and KEY). Null for a type the loader cannot
  /// copy. GenericLoader and AbilityLoader make it.
  T? copyObject(T base, String copyName) => null;

  void _processMods(LoadContext context) {
    for (final entryList in _modEntryList) {
      _performMod(context, entryList);
    }
    _modEntryList.clear();
  }

  void _performMod(LoadContext context, List<_ModEntry<T>> entryList) {
    if (entryList.isEmpty) return;
    final entry = entryList[0];
    int nameEnd = entry.lstLine.indexOf(modSuffix);
    String key = entry.lstLine.substring(0, nameEnd);
    final nameStart = key.indexOf(':');
    if (nameStart > 0) key = key.substring(nameStart + 1);

    T? object = getObjectKeyed(context, key);
    if (object == null) {
      for (final _ in entryList) {
        LoadDropReport.drop('.MOD target not found', key);
      }
      // Java's LstObjectFileLoader.performMod: no message when the source
      // includes other items only, or the target was excluded.
      final includeItems = entry.source.getIncludeItems();
      if (includeItems.isNotEmpty && !includeItems.contains(key)) return;
      if (_excludedObjects.contains(key)) return;
      // Errors.LstFileLoader.ModObjectNotFound
      PCGenLogging.lstError('${entry.source.getURI()} (${entry.lineNumber}): '
          'PObject $key not found; .MOD skipped.');
      return;
    }

    for (final modEntry in entryList) {
      context.setSourceURI(modEntry.source.getURI());
      _applyingMod = true;
      try {
        final o = object;
        final origPage = o.getString(StringKey.sourcePage);
        parseLine(context, object, modEntry.lstLine, modEntry.source);
        // FP-197 R1 (review F1): as Java's performMod (798: 563-575), when
        // the line set SOURCEPAGE the object takes the MOD's campaign's
        // SOURCE_SHORT, SOURCE_LONG, SOURCE_DATE and SOURCE_WEB too.
        final setsPage = modEntry.lstLine.split(fieldSeparator).skip(1).any((f) => f.trim().startsWith('SOURCEPAGE:'));
        if (setsPage || origPage != o.getString(StringKey.sourcePage)) {
          final c = modEntry.source.getCampaign();
          o.putObject(CDOMObjectKey.sourceCampaign, c);
          for (final k in const [StringKey.sourceShort, StringKey.sourceLong, StringKey.sourceWeb]) {
            final v = c.getString(k);
            v == null ? o.removeString(k) : o.putString(k, v);
          }
          final date = c.getObject(CDOMObjectKey.sourceDate);
          date == null ? o.removeObject(CDOMObjectKey.sourceDate) : o.putObject(CDOMObjectKey.sourceDate, date);
          o.setSourceURI(modEntry.source.getURI());
        }
      } catch (e) {
        stderr.writeln('ERROR in .MOD of $key: $e');
      } finally {
        _applyingMod = false;
      }
    }
    completeObject(context, entry.source, object!);
  }

  /// Java processForgets: `Key.FORGET` (an ability as
  /// `CATEGORY=<cat>|<key>.FORGET`) removes the object from the reference
  /// context after all copies and .MODs. An excluded key is skipped; a key
  /// that finds nothing is skipped without a message, as in Java.
  void _processForgets(LoadContext context) {
    for (String key in _forgetLineList) {
      key = key.substring(0, key.indexOf(forgetSuffix));
      if (_excludedObjects.contains(key)) continue;
      final obj = getObjectKeyed(context, key);
      if (obj != null) performForget(context, obj);
    }
    _forgetLineList.clear();
  }

  /// Java performForget: context.getReferenceContext().forget(obj).
  void performForget(LoadContext context, T obj) {
    LoadDropReport.made('.FORGET made', obj.getKeyName());
    final ref = context.getReferenceContext();
    if (ref is RuntimeReferenceContext) ref.forgetLoadable(obj);
  }
}

class _ModEntry<T> {
  final SourceEntry source;
  final String lstLine;
  final int lineNumber;
  _ModEntry(this.source, this.lstLine, this.lineNumber);
}

// ignore: avoid_print
final stderr = _Stderr();
class _Stderr {
  void writeln(Object? msg) { print(msg); }
}
