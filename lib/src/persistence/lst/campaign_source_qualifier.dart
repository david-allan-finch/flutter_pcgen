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

// Java SourceFileLoader.addQualifiedSources (pcgen-java 798dca368e): a
// .pcc file line is loaded only when its PRExxx parts pass, judged without
// a character against the campaigns the user chose. FP-51.
//
// - PRECAMPAIGN (plugin.pretokens.test.PreCampaignTester), with Java's list
//   form `N,item,item...`: one item is a count compared with N; several make
//   a PREMULT, where N of the items must pass. `!` inverts. An item is
//   `BOOKTYPE=x` (chosen campaigns of that book type), `INCLUDESBOOKTYPE=x`
//   (also their sub-campaigns), `INCLUDES=name` (the campaign in a chosen
//   one's tree) or `name` (the campaign chosen itself).
// - PRERULE (PreRuleTester.passes 798: 50-64): Globals.checkRule (798:
//   531) in the game mode being loaded: false when its rules.lst has no
//   such rule, else the user's house-rule choice, else the rule's DEFAULT.
//   FP-183: before, a rule the user had not set passed in any mode. In the
//   data only Ultimate Magic uses it (4 WORDSOFPOWER lines; Pathfinder and
//   Pathfinder_PFS, its modes, define it DEFAULT:YES); the APG's 4
//   HEROPOINTS lines are commented out.
// - Any other kind needs a character: Java logs an LST error and the line
//   passes (PrereqHandler.passes with no character).

import 'package:flutter_pcgen/src/base/logging/pcgen_logging.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';

class CampaignSourceQualifier {
  CampaignSourceQualifier._();

  /// Whether [cse] is loaded when [chosen] are the campaigns picked, in
  /// game [mode] (the one being loaded; null: [Globals.gameMode]).
  static bool passes(CampaignSourceEntry cse, List<Campaign> chosen, [GameMode? mode]) {
    for (final pre in cse.getPrereqStrings()) {
      if (!passesOne(pre, chosen, cse, mode)) return false;
    }
    return true;
  }

  /// One PRExxx part of a file line.
  static bool passesOne(String pre, List<Campaign> chosen, [CampaignSourceEntry? cse, GameMode? mode]) {
    final invert = pre.startsWith('!');
    final body = invert ? pre.substring(1) : pre;
    final colon = body.indexOf(':');
    if (colon < 0) return true;
    final kind = body.substring(0, colon).toUpperCase();
    final value = body.substring(colon + 1);
    bool result;
    switch (kind) {
      case 'PRECAMPAIGN':
        result = _preCampaign(value, chosen, cse);
      case 'PRERULE':
        // FP-200 (FP-183 N1): Java's parse (AbstractPrerequisiteListParser
        // 798: 150-163) throws on a count that is no integer, or a count
        // alone, and CampaignSourceEntry (215-229) then drops the whole
        // line: no file, inverted or not.
        if (!_preRuleParses(value)) {
          PCGenLogging.lstError("Found invalid prerequisite in Campaign Source: '$pre' in ${cse?.getURI()}");
          return false;
        }
        result = _preRule(value, mode);
      default:
        PCGenLogging.lstError("Prereq '${kind.substring(3)}' is not supported in PCC files. "
            "Prereq was '$pre' in ${cse?.getURI()}. Prereq will be ignored.");
        return true;
    }
    return invert ? !result : result;
  }

  static bool _preCampaign(String value, List<Campaign> chosen, CampaignSourceEntry? cse) {
    final parts = value.split(',');
    final n = int.tryParse(parts.first.trim());
    final items = n == null ? parts : parts.skip(1).toList();
    final target = n ?? 1;
    if (items.length == 1) return _count(items.single.trim(), chosen, cse) >= target;
    // PREMULT: each item is its own PRECAMPAIGN:1,item.
    var passing = 0;
    for (final item in items) {
      if (_count(item.trim(), chosen, cse) >= 1) passing++;
    }
    return passing >= target;
  }

  static int _count(String key, List<Campaign> chosen, CampaignSourceEntry? cse) {
    final up = key.toUpperCase();
    if (up.startsWith('BOOKTYPE=')) return _byBookType(key.substring(9), chosen, false);
    if (up.startsWith('INCLUDESBOOKTYPE=')) return _byBookType(key.substring(17), chosen, true);
    if (up.startsWith('INCLUDES=')) return _byName(key.substring(9), chosen, true, cse);
    return _byName(key, chosen, false, cse);
  }

  static int _byBookType(String bookType, List<Campaign> chosen, bool withSubs) {
    final matching = <Campaign>{};
    final lower = bookType.toLowerCase();
    for (final c in chosen) {
      for (final camp in withSubs ? fullCampaignList(c) : [c]) {
        final types = camp.getSafeListFor<String>(ListKey.getConstant<String>('BOOK_TYPE'));
        if (types.any((t) => t.toLowerCase() == lower)) matching.add(camp);
      }
    }
    return matching.length;
  }

  static int _byName(String key, List<Campaign> chosen, bool withSubs, CampaignSourceEntry? cse) {
    final lower = key.toLowerCase();
    Campaign? toFind;
    for (final c in Globals.getCampaignList()) {
      if (c.getKeyName().toLowerCase() == lower) {
        toFind = c;
        break;
      }
    }
    if (toFind == null) {
      PCGenLogging.errorPrint('Unable to find campaign $key used in prereq for source '
          '${cse?.getCampaign().getDisplayName()} at ${cse?.getURI()}');
      return 0;
    }
    var total = 0;
    for (final c in chosen) {
      if (withSubs) {
        total += fullCampaignList(c).where((x) => identical(x, toFind)).length;
      } else if (identical(c, toFind)) {
        total++;
      }
    }
    return total;
  }

  /// Java PreCampaignTester.getFullCampaignList: [c] and its sub-campaigns
  /// (PCC: lines), recursively. A loop is followed once.
  static List<Campaign> fullCampaignList(Campaign c, [Set<Campaign>? seen]) {
    seen ??= <Campaign>{};
    if (!seen.add(c)) return const [];
    final out = <Campaign>[c];
    for (final e in c.getSafeListFor<CampaignSourceEntry>(ListKey.getConstant<CampaignSourceEntry>('FILE_PCC'))) {
      final uri = Uri.tryParse(e.getURI());
      if (uri == null) continue;
      final sub = Globals.getCampaignByUri(uri);
      if (sub != null) out.addAll(fullCampaignList(sub, seen));
    }
    return out;
  }

  /// `PRERULE:n,rule[,rule...]`: the rules [Globals.checkRule] passes, at
  /// least n (several rules are Java's PREMULT of one PRERULE each). Call
  /// [_preRuleParses] first.
  static bool _preRule(String value, GameMode? mode) {
    final parts = value.split(',');
    final n = int.parse(parts.first);
    var passing = 0;
    for (final r in parts.skip(1)) {
      if (Globals.checkRule(r, mode)) passing++;
    }
    return passing >= n;
  }

  /// FP-200: Java Integer.parseInt of the first part (no spaces), and more
  /// than the count.
  static bool _preRuleParses(String value) {
    final parts = value.split(',');
    return parts.length > 1 && RegExp(r'^[+-]?[0-9]+$').hasMatch(parts.first);
  }
}
