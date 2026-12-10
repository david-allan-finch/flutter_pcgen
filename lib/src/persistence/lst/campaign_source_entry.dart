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
// Translation of pcgen.persistence.lst.CampaignSourceEntry

import 'package:flutter_pcgen/src/base/logging/pcgen_logging.dart';
import 'package:flutter_pcgen/src/cdom/prereq/prerequisite.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/persistence/lst/source_entry.dart';
import 'package:flutter_pcgen/src/system/configuration_settings.dart';

// Associates a Campaign with an LST source file URI, with optional include/exclude/prereq filters.
class CampaignSourceEntry implements SourceEntry {
  final Campaign _campaign;
  final String _uri;
  List<String> _includeItems = [];
  List<String> _excludeItems = [];
  final List<Prerequisite> _prerequisites = [];
  final List<String> _prereqStrings = [];

  CampaignSourceEntry(this._campaign, this._uri);

  @override
  Campaign getCampaign() => _campaign;

  @override
  String getURI() => _uri;

  @override
  List<String> getIncludeItems() => _includeItems;

  @override
  List<String> getExcludeItems() => _excludeItems;

  @override
  List<Prerequisite> getPrerequisites() => _prerequisites;

  /// The line's PRExxx parts (e.g. `PRECAMPAIGN:1,INCLUDES=Advanced Player's
  /// Guide`), as written; judged by CampaignSourceQualifier when the sources
  /// load (Java SourceFileLoader.addQualifiedSources). FP-51.
  List<String> getPrereqStrings() => List.unmodifiable(_prereqStrings);

  String getLSTformat([bool useAny = false]) {
    final sb = StringBuffer(_uri);
    if (_includeItems.isNotEmpty) {
      sb.write('|(INCLUDE:${_includeItems.join('|')})');
    } else if (_excludeItems.isNotEmpty) {
      sb.write('|(EXCLUDE:${_excludeItems.join('|')})');
    }
    return sb.toString();
  }

  /// Parse a CSE from a pipe-delimited value like "path/file.lst|(INCLUDE:Item1|Item2)".
  static CampaignSourceEntry? getNewCSE(Campaign campaign, String sourceUri, String value) {
    if (value.isEmpty) return null;

    final pipePos = value.indexOf('|');
    final CampaignSourceEntry cse;

    if (pipePos == -1) {
      final resolvedUri = _resolveUri(sourceUri, value);
      cse = CampaignSourceEntry(campaign, resolvedUri);
    } else {
      final fileUri = _resolveUri(sourceUri, value.substring(0, pipePos));
      cse = CampaignSourceEntry(campaign, fileUri);
      final suffix = value.substring(pipePos + 1);
      final tags = _parseSuffix(suffix);
      if (tags == null) return null;
      for (final tag in tags) {
        if (tag.startsWith('(INCLUDE:') || tag.startsWith('(EXCLUDE:')) {
          final items = splitInExString(tag.substring(9, tag.length - 1));
          if (items == null) {
            PCGenLogging.lstError('Invalid ${tag.substring(1, 8)} value on $fileUri. '
                'Abilities must always have categories (e.g. ${tag.substring(1, 9)}'
                'CATEGORY=cat1,key1,key2|CATEGORY=cat2,key1 ) and other file types '
                'should never have categories (e.g. ${tag.substring(1, 9)}key1|key2 ).');
            return null;
          }
          if (tag.startsWith('(INCLUDE:')) {
            cse._includeItems = items;
          } else {
            cse._excludeItems = items;
          }
        } else if (tag.startsWith('PRE') || tag.startsWith('!PRE')) {
          // Java: PreParserFactory.isPreReqString, kept as a prerequisite.
          cse._prereqStrings.add(tag);
        }
      }
    }
    return cse;
  }

  /// Java CampaignSourceEntry.splitInExString: the items of an INCLUDE or
  /// EXCLUDE. `CATEGORY=cat,key1,key2` becomes `cat,key1` and `cat,key2`,
  /// the form AbilityLoader.includeObject matches. Null (an LST error in
  /// Java) when category items and plain keys are mixed.
  static List<String>? splitInExString(String target) {
    var hasCategory = false, hasKeyOnly = false;
    final out = <String>[];
    for (final key in target.split('|')) {
      if (key.startsWith('CATEGORY=')) {
        hasCategory = true;
        final parts = key.substring(9).split(',');
        for (final k in parts.skip(1)) {
          out.add('${parts.first},$k');
        }
      } else {
        hasKeyOnly = true;
        out.add(key);
      }
    }
    if (hasKeyOnly && hasCategory) return null;
    return out;
  }

  static String _resolveUri(String baseUri, String relative) {
    try {
      // '@' and '*' are PCGen data-root tokens — expand to the configured data dir.
      // '*' appears as the first path segment in paths like '*/_universal/races.lst'
      // and means the same thing as '@': the absolute data directory root.
      String expanded = relative;
      if (relative.startsWith('@') || relative.startsWith('*')) {
        final dataRoot = Uri.file(ConfigurationSettings.getPccFilesDir())
            .toString()
            .replaceAll(RegExp(r'/$'), '');
        expanded = dataRoot + relative.substring(1);
      }
      final base = Uri.parse(baseUri);
      return base.resolve(expanded).toString();
    } catch (_) {
      return relative;
    }
  }

  static List<String>? _parseSuffix(String suffix) {
    final tags = <String>[];
    final current = StringBuffer();
    int bracketLevel = 0;
    for (int i = 0; i < suffix.length; i++) {
      final c = suffix[i];
      if (c == '(') {
        bracketLevel++;
        current.write(c);
      } else if (c == ')') {
        if (bracketLevel > 0) bracketLevel--;
        current.write(c);
      } else if (c == '|' && bracketLevel == 0) {
        if (current.isNotEmpty) {
          tags.add(current.toString());
          current.clear();
        }
      } else {
        current.write(c);
      }
    }
    if (current.isNotEmpty) tags.add(current.toString());
    if (bracketLevel > 0) return null; // mismatched parens
    return tags;
  }

  CampaignSourceEntry getRelatedTarget(String fileName) {
    return CampaignSourceEntry(_campaign, _resolveUri(_uri, fileName));
  }

  /// Java CampaignSourceEntry.equals: the same URI and the same INCLUDE and
  /// EXCLUDE items (by content, in order), so a file listed twice is read
  /// once (LstObjectFileLoader.loadLstFiles). Before FP-51 the lists were
  /// compared by identity, so no two entries were ever equal.
  @override
  bool operator ==(Object other) =>
      other is CampaignSourceEntry &&
      _uri == other._uri &&
      _listEquals(_includeItems, other._includeItems) &&
      _listEquals(_excludeItems, other._excludeItems);

  static bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => _uri.hashCode;

  @override
  String toString() => 'Campaign: ${_campaign.getDisplayName()}; SourceFile: $_uri';
}
