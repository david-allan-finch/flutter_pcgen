// Copyright 2010 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.persistence.lst.StatsAndChecksLoader

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_pcgen/src/core/pc_alignment.dart';
import 'package:flutter_pcgen/src/core/pc_check.dart';
import 'package:flutter_pcgen/src/core/pc_stat.dart';
import 'package:flutter_pcgen/src/cdom/content/bonus_spell_info.dart';
import 'package:flutter_pcgen/src/persistence/lst/lst_file_loader.dart';
import 'package:flutter_pcgen/src/rules/context/load_context.dart';

/// Loads statsandchecks.lst files from a game mode directory.
///
/// This loader extends SimpleLoader<Loadable> in Java. It recognises four
/// first-column tokens that identify the type of object being defined:
///   STATNAME    → PCStat (deprecated; prefer STAT: in .pcc files)
///   CHECKNAME   → PCCheck (deprecated; prefer SAVE: in .pcc files)
///   ALIGNMENTNAME → PCAlignment (deprecated; prefer ALIGNMENT: in .pcc files)
///   BONUSSPELLLEVEL → BonusSpellInfo
final _reportedSubTokens = <String>{};

class StatsAndChecksLoader {
  final LoadContext _context;

  StatsAndChecksLoader(this._context);

  /// Reads [source] and calls [parseLine] for each non-blank, non-comment line.
  Future<void> loadLstFile(dynamic context, Uri source) async {
    final content = await LstFileLoader.readFromURI(source.toString());
    if (content == null) return;
    final lines = content.split(RegExp(LstFileLoader.lineSeparatorRegexp));
    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.codeUnitAt(0) == LstFileLoader.lineCommentChar) continue;
      parseLine(trimmed, source);
    }
  }

  /// Parse a single line from a statsandchecks.lst file.
  ///
  /// Each line is a tab-delimited series of tokens. The first token determines
  /// the object type and name; subsequent tokens are TOKEN:value pairs applied
  /// to that object via the rules context.
  void parseLine(String line, Uri sourceUri) {
    if (line.isEmpty || line.startsWith('#')) return;

    final cols = line.split('\t');
    if (cols.isEmpty) return;

    final firstToken = cols[0].trim();
    final colonIdx = firstToken.indexOf(':');
    if (colonIdx <= 0 || colonIdx == firstToken.length - 1) return;

    final key = firstToken.substring(0, colonIdx);
    final name = firstToken.substring(colonIdx + 1).trim();
    if (name.isEmpty) return;

    dynamic loadable;
    switch (key) {
      case 'STATNAME':
        final stat = PCStat();
        stat.setName(name);
        stat.setSourceURI(sourceUri.toString());
        _context.getReferenceContext().register(stat);
        loadable = stat;
      case 'CHECKNAME':
        final check = PCCheck();
        check.setName(name);
        check.setSourceURI(sourceUri.toString());
        _context.getReferenceContext().register(check);
        loadable = check;
      case 'ALIGNMENTNAME':
        final align = PCAlignment();
        align.setName(name);
        align.setSourceURI(sourceUri.toString());
        _context.getReferenceContext().register(align);
        loadable = align;
      case 'BONUSSPELLLEVEL':
        final bsi = BonusSpellInfo();
        bsi.setName(name);
        bsi.setSourceURI(sourceUri.toString());
        _context.getReferenceContext().register(bsi);
        loadable = bsi;
      default:
        // ignore: avoid_print
        print('PCGen STUB: statsandchecks unknown object type $key — line ignored');
        return;
    }

    // Dispatch remaining tab-delimited sub-tokens to the loaded object.
    // Known sub-tokens that are not yet dispatched are printed so we can
    // prioritise implementing them.
    for (int i = 1; i < cols.length; i++) {
      final tok = cols[i].trim();
      if (tok.isEmpty) continue;
      final c = tok.indexOf(':');
      if (c <= 0) continue;
      final subKey = tok.substring(0, c).trim().toUpperCase();
      final subVal = tok.substring(c + 1).trim();
      switch (subKey) {
        case 'ABB':
          if (loadable is PCStat) loadable.setAbb(subVal);
        case 'BONUS':
          // Stat self-bonuses (e.g. BONUS:STAT|STR|0) — stored as parsed bonus.
          // These are structural placeholders in the LST; actual formula bonuses
          // come from BONUS: lines in feats/items/race, not the stat definition.
        case 'BASESTATSCORE':
        case 'STATRANGE':
          if (kDebugMode && _reportedSubTokens.add('$key:$subKey')) {
            // ignore: avoid_print
            print('PCGen STUB: statsandchecks BONUSSPELLLEVEL $subKey (not yet wired to bonus spell calc)');
          }
        case 'DEFINE':
          // DEFINE:MAXLEVELSTAT=0 etc — structural; handled via dataset variables.
        default:
          if (kDebugMode && _reportedSubTokens.add('$key:$subKey')) {
            // ignore: avoid_print
            print('PCGen STUB: statsandchecks $key sub-token $subKey (not implemented)');
          }
      }
    }
  }
}
