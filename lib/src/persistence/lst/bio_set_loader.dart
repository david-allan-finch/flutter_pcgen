// Copyright 2002 (C) Bryan McRoberts <merton_monk@yahoo.com>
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
// Translation of pcgen.persistence.lst.BioSetLoader

import 'package:flutter_pcgen/src/core/age_set.dart';
import 'package:flutter_pcgen/src/core/bio_set.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/lst_file_loader.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';

/// Loads biosettings .lst files into a [BioSet] (Java BioSetLoader).
///
/// The file format has three types of leading keywords:
///  - REGION:<name>   — sets the current region context
///  - AGESET:<n>|<name>[<tab-delimited tokens...>] — defines an age bracket
///  - RACENAME:<name>[<tab-delimited tag:value tokens>] — race bio overrides
///
/// FP-128: the game mode's file (GameModeFileLoader) and the data's
/// FILE_BIO_SET files (SourceFileLoader) both load with it. As Java:
/// - each file starts at age set 0; the region is kept from the file before
///   (Java clears it only in clear(), which nothing calls);
/// - an AGESET line's BONUS tokens are kept on the age set (KIT is not read:
///   FP-34); the first set for a region and index stays;
/// - a RACENAME line's PRE tokens are put, as `[PRE...]`, after each value
///   that follows them.
class BioSetLoader {
  int _currentAgeSetIndex = 0;
  String? _region; // null = no region (Optional.empty() in Java)
  BioSet bioSet;

  BioSetLoader(this.bioSet);

  /// Reads [source] and calls [parseLine] for each line. A file: URI is
  /// read before the first await, so a caller that does not await it (the
  /// game mode loader) still has the whole file loaded.
  Future<void> loadLstFile(dynamic context, Uri source) async {
    final content = source.scheme == 'file' || source.scheme == ''
        ? LstFileLoader.readFromURISync(source.toString())
        : await LstFileLoader.readFromURI(source.toString());
    if (content == null) return;
    loadText(content, source);
  }

  /// FILE_BIO_SET: each entry of the sources, in order.
  Future<void> loadLstFiles(dynamic context, List<CampaignSourceEntry> entries) async {
    for (final e in entries) {
      await loadLstFile(context, Uri.parse(e.getURI()));
    }
  }

  /// One file's text (Java loadLstFile: the age set index starts at 0).
  void loadText(String content, Uri source) {
    _currentAgeSetIndex = 0;
    final lines = content.split(RegExp(LstFileLoader.lineSeparatorRegexp));
    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.codeUnitAt(0) == LstFileLoader.lineCommentChar) continue;
      parseLine(trimmed, source);
    }
  }

  /// Parses one line from a biosettings .lst file.
  void parseLine(String lstLine, Uri sourceUri) {
    if (lstLine.isEmpty || lstLine.startsWith('#')) return;
    if (lstLine.startsWith('AGESET:')) {
      _parseAgeSet(lstLine.substring(7), sourceUri);
    } else if (lstLine.startsWith('REGION:')) {
      // Java: Optional.of(Region.getConstant(name)), "None" included.
      _region = lstLine.substring(7);
    } else if (lstLine.startsWith('RACENAME:')) {
      _parseRaceName(lstLine.substring(9));
    }
    // Java logs any other line; nothing is kept.
  }

  void _parseAgeSet(String body, Uri sourceUri) {
    final pipeIdx = body.indexOf('|');
    if (pipeIdx < 0) return; // invalid line
    final ageIndex = int.tryParse(body.substring(0, pipeIdx));
    if (ageIndex != null) _currentAgeSetIndex = ageIndex; // Java logs a bad index
    final cols = body.substring(pipeIdx + 1).split('\t').where((c) => c.isNotEmpty).toList();
    if (cols.isEmpty) return;
    var ageSet = AgeSet()
      ..setSourceURI(sourceUri.toString())
      ..setAgeIndex(_currentAgeSetIndex)
      ..setName(cols[0]);
    for (final tok in cols.skip(1)) {
      final t = tok.trim();
      if (t.startsWith('BONUS:')) {
        final b = ParsedBonus.parse(t.substring(6));
        if (b != null) ageSet.parsedBonuses.add(b);
      }
    }
    ageSet = bioSet.addToAgeMap(_region, ageSet);
    bioSet.addToNameMap(ageSet);
  }

  void _parseRaceName(String body) {
    final cols = body.split('\t').where((c) => c.isNotEmpty).toList();
    if (cols.isEmpty) return;
    final raceName = cols[0];
    List<String>? preReqs;
    for (final col in cols.skip(1)) {
      if (col.startsWith('PRE') || col.startsWith('!PRE')) {
        (preReqs ??= []).add(col);
        continue;
      }
      final value = preReqs == null ? col : col + preReqs.map((p) => '[$p]').join();
      bioSet.addToUserMap(_region, raceName, value, _currentAgeSetIndex);
    }
  }
}
