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
// - PRERULE (PreRuleTester): Globals.checkRule. The port does not load the
//   game mode's rules.lst, so a rule the user has not set passes (the only
//   rule used on file lines, WORDSOFPOWER, defaults to YES in Pathfinder).
// - Any other kind needs a character: Java logs an LST error and the line
//   passes (PrereqHandler.passes with no character).

import 'package:flutter_pcgen/src/base/logging/pcgen_logging.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/core/settings_handler.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';

class CampaignSourceQualifier {
  CampaignSourceQualifier._();

  /// Whether [cse] is loaded when [chosen] are the campaigns picked.
  static bool passes(CampaignSourceEntry cse, List<Campaign> chosen) {
    for (final pre in cse.getPrereqStrings()) {
      if (!passesOne(pre, chosen, cse)) return false;
    }
    return true;
  }

  /// One PRExxx part of a file line.
  static bool passesOne(String pre, List<Campaign> chosen, [CampaignSourceEntry? cse]) {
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
        result = _preRule(value);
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

  static bool _preRule(String value) {
    final parts = value.split(',');
    final key = (parts.length > 1 ? parts[1] : parts[0]).trim();
    return SettingsHandler.hasRuleCheck(key) ? SettingsHandler.getRuleCheck(key) : true;
  }
}
