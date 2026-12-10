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

/// Structured representation of a BONUS: token parsed from an LST file.
///
/// A BONUS line looks like:
///   BONUS:COMBAT|AC|DEX|TYPE=Ability
///   BONUS:SAVE|BASE.Fortitude|CL/2+2|TYPE=Base.REPLACE
///   BONUS:STAT|STR,CON|-2|PRETYPE:1,Undead
///
/// Structure: BONUS:<type>|<targets>|<formula>[|TYPE=<bonusType>][|PRE...]
library;

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_pcgen/src/rules/formula_evaluator.dart';
import 'package:flutter_pcgen/src/core/globals.dart';
import 'package:flutter_pcgen/src/rules/parsed_choose.dart' show ChooseType;

// ---------------------------------------------------------------------------
// ParsedPrereq
// ---------------------------------------------------------------------------

enum PrereqOp {
  eq,   // PREVAREQ
  neq,  // PREVARNE
  gteq, // PREVARGTEQ
  gt,   // PREVARGTEQ (strict)
  lteq, // PREVARLT
  lt,   // PREVARLT (strict)
}

/// A single prerequisite condition attached to a BONUS or ability entry.
class ParsedPrereq {
  final String type;    // 'PREVAREQ', 'PREABILITY', 'PRETYPE', 'PREALIGN', etc.
  final String raw;     // raw value string for complex cases
  final bool negated;   // true if prefixed with '!'

  const ParsedPrereq({
    required this.type,
    required this.raw,
    this.negated = false,
  });

  /// FP-158 (app check F1): the text Java's info panes show for this PRE
  /// (the tester's toHtmlString). Only PRETOTALAB is worded as Java's
  /// ("Base Attack at least 8", PreTotalABTester: PreAttack.toHtml); any
  /// other shows its token, `TYPE:value`, not the bare value.
  String displayText() {
    final t = switch (type) {
      'PRETOTALAB' => 'Base Attack ${negated ? 'less than' : 'at least'} ${int.tryParse(raw.trim()) ?? 1}',
      _ => '${negated ? '!' : ''}$type:$raw',
    };
    return t;
  }

  /// Parse a single PRE token like 'PREVAREQ:SomeVar,0' or '!PRETYPE:1,Undead'.
  static ParsedPrereq? parse(String token) {
    var t = token.trim();
    final neg = t.startsWith('!');
    if (neg) t = t.substring(1);

    final colon = t.indexOf(':');
    if (colon < 0) return null;
    final type = t.substring(0, colon).toUpperCase();
    final raw  = t.substring(colon + 1);

    if (!type.startsWith('PRE')) return null;
    return ParsedPrereq(type: type, raw: raw, negated: neg);
  }

  /// Evaluate whether this prerequisite is satisfied by the given character state.
  bool evaluate(PrereqContext ctx) {
    bool result;
    switch (type) {
      case 'PREVAREQ':        result = _evalVarOp(ctx, (a, b) => a == b); break;
      case 'PREVARNE':        result = _evalVarOp(ctx, (a, b) => a != b); break;
      // FP-107: Java's VARNEQ (PreVariableParser) and plain PREVAR (>=).
      case 'PREVARNEQ':       result = _evalVarOp(ctx, (a, b) => a != b); break;
      case 'PREVAR':          result = _evalVarOp(ctx, (a, b) => a >= b); break;
      case 'PREVARGTEQ':      result = _evalVarOp(ctx, (a, b) => a >= b); break;
      case 'PREVARGT':        result = _evalVarOp(ctx, (a, b) => a > b);  break;
      case 'PREVARLTEQ':      result = _evalVarOp(ctx, (a, b) => a <= b); break;
      case 'PREVARLT':        result = _evalVarOp(ctx, (a, b) => a < b);  break;
      case 'PREALIGN':        result = _evalAlign(ctx);    break;
      case 'PRERACE':         result = _evalRace(ctx);     break;
      case 'PRETYPE':         result = _evalType(ctx);     break;
      case 'PREABILITY':
      case 'PREFEAT':         result = _evalAbility(ctx);  break;
      case 'PRECSKILL':       result = _evalCSkill(ctx);   break;
      case 'PRESKILL':        result = _evalSkill(ctx);    break;
      case 'PREPCLEVEL':      result = _evalPcLevel(ctx);  break;
      case 'PREMULT':         result = _evalMult(ctx);     break;
      case 'PRETOTALAB':      result = _evalTotalAb(ctx);  break;
      case 'PRECLASS':        result = _evalPreClass(ctx); break;
      case 'PRESTAT':         result = _evalPreStat(ctx);  break;
      case 'PREDEITY':        result = _evalPreDeity(ctx); break;
      case 'PREDOMAIN':       result = _evalPreDomain(ctx); break;
      case 'PRELANG':         result = _evalPreLang(ctx);  break;
      case 'PREVISION':       result = _evalPreVision(ctx); break;
      case 'PRETEMPLATE':     result = _evalPreTemplate(ctx); break;
      case 'PREWEAPONPROF':   result = _evalPreWeaponProf(ctx); break;
      // FP-68 point 8: EQ and NEQ by size order too, so PRESIZEEQ:Medium
      // matches M (they compared the raw strings).
      case 'PRESIZEEQ':       result = _evalPreSize(ctx, (a, b) => _sizeOrdinal(a) == _sizeOrdinal(b)); break;
      case 'PRESIZEGT':       result = _evalPreSize(ctx, (a, b) => _sizeOrdinal(a) >  _sizeOrdinal(b)); break;
      case 'PRESIZEGTEQ':     result = _evalPreSize(ctx, (a, b) => _sizeOrdinal(a) >= _sizeOrdinal(b)); break;
      case 'PRESIZELT':       result = _evalPreSize(ctx, (a, b) => _sizeOrdinal(a) <  _sizeOrdinal(b)); break;
      case 'PRESIZELTEQ':     result = _evalPreSize(ctx, (a, b) => _sizeOrdinal(a) <= _sizeOrdinal(b)); break;
      case 'PRESIZENEQ':      result = _evalPreSize(ctx, (a, b) => _sizeOrdinal(a) != _sizeOrdinal(b)); break;
      case 'PRERACETYPE':     result = _evalPreRaceType(ctx); break;
      case 'PRECHECK':
      case 'PRECHECKBASE':    result = _evalPreCheck(ctx); break;
      // FP-64: base size as Java's PreBaseSizeTester (the race's size).
      // FP-105: PRELEGSx:N, the character's legs against N (Java
      // PreLegsTester; LegsFacet), read from the pass's LEGS term.
      case 'PRELEGSEQ':       result = _evalPreLegs(ctx, (a, b) => a == b); break;
      case 'PRELEGSNEQ':      result = _evalPreLegs(ctx, (a, b) => a != b); break;
      case 'PRELEGSGT':       result = _evalPreLegs(ctx, (a, b) => a > b);  break;
      case 'PRELEGSGTEQ':     result = _evalPreLegs(ctx, (a, b) => a >= b); break;
      case 'PRELEGSLT':       result = _evalPreLegs(ctx, (a, b) => a < b);  break;
      case 'PRELEGSLTEQ':     result = _evalPreLegs(ctx, (a, b) => a <= b); break;
      case 'PREBASESIZEEQ':   result = _evalPreBaseSize(ctx, (a, b) => a == b); break;
      case 'PREBASESIZENEQ':  result = _evalPreBaseSize(ctx, (a, b) => a != b); break;
      case 'PREBASESIZELT':   result = _evalPreBaseSize(ctx, (a, b) => a < b);  break;
      case 'PREBASESIZELTEQ': result = _evalPreBaseSize(ctx, (a, b) => a <= b); break;
      case 'PREBASESIZEGT':   result = _evalPreBaseSize(ctx, (a, b) => a > b);  break;
      case 'PREBASESIZEGTEQ': result = _evalPreBaseSize(ctx, (a, b) => a >= b); break;
      // FP-64: age set as Java's PreAgeSetTester (PREAGESET is GTEQ).
      case 'PREAGESET':
      case 'PREAGESETGTEQ':   result = _evalPreAgeSet(ctx, (a, b) => a >= b); break;
      case 'PREAGESETEQ':     result = _evalPreAgeSet(ctx, (a, b) => a == b); break;
      case 'PREAGESETNEQ':    result = _evalPreAgeSet(ctx, (a, b) => a != b); break;
      case 'PREAGESETGT':     result = _evalPreAgeSet(ctx, (a, b) => a > b);  break;
      case 'PREAGESETLT':     result = _evalPreAgeSet(ctx, (a, b) => a < b);  break;
      case 'PREAGESETLTEQ':   result = _evalPreAgeSet(ctx, (a, b) => a <= b); break;
      case 'PRERULE':         result = _evalPreRule(ctx); break;
      case 'PREHD':           result = _evalPreHD(ctx);          break;
      case 'PREHP':           result = _evalPreHP(ctx);          break;
      case 'PREMOVE':         result = _evalPreMove(ctx);        break;
      case 'PREDR':           result = _evalPreDR(ctx);          break;
      case 'PRESRGTEQ':       result = _evalPreSR(ctx, true);    break;
      case 'PRESRLT':         result = _evalPreSR(ctx, false);   break;
      case 'PRESPELLTYPE':    result = _evalPreSpellType(ctx);   break;
      case 'PRESPELLCAST':    result = _evalPreSpellCast(ctx);   break;
      case 'PRELEVEL':        result = _evalPreLevel(ctx, false); break;
      case 'PRELEVELMAX':     result = _evalPreLevel(ctx, true);  break;
      // FP-168: Java's PreHandsTester (PreHandsParser: PREHANDS alone is GTEQ).
      // Before, PREHANDSEQ/GTEQ/LT fell through into PRESPELL's test.
      case 'PREHANDS':
      case 'PREHANDSGTEQ':    result = _evalPreHands(ctx, (a, b) => a >= b); break;
      case 'PREHANDSEQ':      result = _evalPreHands(ctx, (a, b) => a == b); break;
      case 'PREHANDSNEQ':     result = _evalPreHands(ctx, (a, b) => a != b); break;
      case 'PREHANDSGT':      result = _evalPreHands(ctx, (a, b) => a > b);  break;
      case 'PREHANDSLT':      result = _evalPreHands(ctx, (a, b) => a < b);  break;
      case 'PREHANDSLTEQ':    result = _evalPreHands(ctx, (a, b) => a <= b); break;
      case 'PRESPELL':          result = _evalPreSpell(ctx);            break;
      case 'PRESPELLSCHOOL':    result = _evalPreSpellSchool(ctx);      break;
      case 'PRESPELLSCHOOLSUB': result = _evalPreSpellSchoolSub(ctx);   break;
      case 'PRESPELLDESCRIPTOR':result = _evalPreSpellDescriptor(ctx);  break;
      case 'PRECHARACTERTYPE': result = _evalPreCharacterType(ctx); break;
      case 'PREFACT':          result = _evalPreFact(ctx);          break;
      // FP-168: these fell through into PREEQUIPPRIMARY's test (since FP-87).
      // Each is now its own Java tester or an explicit pass.
      case 'PREGENDER':       result = _evalPreGender(ctx); break;
      case 'PREDEITYALIGN':   result = _evalPreDeityAlign(ctx); break;
      case 'PRESPELLBOOK':    result = _evalPreSpellBook(ctx); break;
      // Not supported: passes both ways (FP-168 R1: returned before the
      // negation, so !PRECAMPAIGN passes too, even when the book is loaded).
      // PRECAMPAIGN needs the loaded campaigns in the context (Java
      // PreCampaignTester); FP-179.
      case 'PRECAMPAIGN':     return true;
      // Not supported: no Java tester or parser handles these kinds (Java
      // has only PREAGESET), and no data uses them.
      case 'PREAGEGTEQ':
      case 'PREAGERANGE':     return true; // both ways, as PRECAMPAIGN
      // FP-87: Java's PreEquippedTester for the weapon locations.
      case 'PREEQUIPPRIMARY':   result = _evalPreEquipAt(ctx, 'PRIMARY'); break;
      case 'PREEQUIPSECONDARY': result = _evalPreEquipAt(ctx, 'SECONDARY'); break;
      case 'PREEQUIPBOTH':      result = _evalPreEquipAt(ctx, 'BOTH'); break;
      case 'PREEQUIPTWOWEAPON': result = _evalPreEquipAt(ctx, 'TWO_HANDS'); break;
      case 'PREEQUIP':          result = _evalPreEquipAt(ctx, 'ANY'); break; // FP-151 G11
      case 'PREPROFWITHARMOR':  result = _evalPreProfWith(ctx, shield: false); break; // FP-158
      case 'PREPROFWITHSHIELD': result = _evalPreProfWith(ctx, shield: true); break;
      case 'PREWIELD':        result = _evalWield(ctx); break;
      case 'PREITEM':
      case 'PREARMORTYPE':
      case 'PRESREQ':
      case 'PREREGION':
      case 'PRESUBCLASS':
      // Not judged: pass both ways (FP-168 R1), so a negated one does not
      // always fail.
      case 'PRETEXT':         return true;
      default:                return true;
    }
    return negated ? !result : result;
  }

  // ---- Evaluators ----------------------------------------------------------

  /// FP-96: Java PreWieldTester, `n,wield,wield...`: at least n of the
  /// names are the item's WIELD (case ignored). With no item, it passes.
  bool _evalWield(PrereqContext ctx) {
    if (ctx is! WieldSource) return true;
    final wield = (ctx as WieldSource).wieldName;
    final parts = raw.split(',');
    final needed = int.tryParse(parts.first.trim()) ?? 1;
    var matched = 0;
    for (final w in parts.skip(1)) {
      if (w.trim().toLowerCase() == wield.toLowerCase()) matched++;
    }
    return matched >= needed;
  }

  /// FP-87: Java's PreEquippedTester.passesPreEquipHandleTokens for the
  /// weapons equipped at [location] (PRIMARY, SECONDARY, BOTH, TWO_HANDS).
  /// `n,item,item...`: at least n items pass. An item is `TYPE=a.b` (Java:
  /// the first weapon at the location decides, all its types needed),
  /// `BASEITEM=x`, or a name (`%` ends a wildcard); case ignored. A context
  /// that doesn't know the equipment passes, as before.
  bool _evalPreEquipAt(PrereqContext ctx, String location) {
    final weapons = ctx.weaponsAt(location);
    if (weapons == null) return true;
    final parts = raw.split(',');
    final need = int.tryParse(parts.first.trim()) ?? 1;
    var count = 0;
    for (final item in parts.skip(1)) {
      final it = item.trim();
      if (it.isEmpty) continue;
      if (_equippedMatches(weapons, it, anyItem: location == 'ANY')) count++;
    }
    return count >= need;
  }

  /// FP-151 G11: for PREEQUIP ('ANY', Java PreEquipTester) any equipped
  /// item may match a TYPE; at a location (PreEquippedTester) the first
  /// item decides.
  static bool _equippedMatches(List<EquippedWeapon> weapons, String item, {bool anyItem = false}) {
    final up = item.toUpperCase();
    if (up.startsWith('WIELDCATEGORY')) return weapons.isNotEmpty; // not judged
    if (up.startsWith('TYPE=') || up.startsWith('TYPE.')) {
      if (weapons.isEmpty) return false;
      final want = up.substring(5).split('.').where((t) => t.isNotEmpty).toList();
      bool all(EquippedWeapon w) {
        final have = {for (final t in w.types) for (final p in t.split('.')) p.toUpperCase()};
        return want.isNotEmpty && want.every(have.contains);
      }
      return anyItem ? weapons.any(all) : all(weapons.first);
    }
    final byBase = up.startsWith('BASEITEM=');
    final want = byBase ? up.substring(9) : up;
    for (final w in weapons) {
      final n = (byBase ? w.baseItem : w.name).toUpperCase();
      final pct = want.indexOf('%');
      if (pct >= 0 ? n.startsWith(want.substring(0, pct)) : n == want) return true;
    }
    return false;
  }

  bool _evalVarOp(PrereqContext ctx, bool Function(double, double) op) {
    // raw: 'VarName,value[,VarName2,value2...]'. FP-64, as Java's
    // PreVariableTester: every pair must pass, and a value may be another
    // variable ('SaveBonus_vs_Poison,SaveBonus_vs_Spells'). Before, only the
    // first pair was read, and a value that was not a number counted as 0.
    // Review F3: split as Java's ParsingSeparator, keeping () and [] whole
    // (`count("ABILITIES","CATEGORY=Special Ability","NAME=X"),3` is one
    // pair). An odd count is not judged: it passes, said once.
    final parts = splitTopLevel(raw);
    if (parts.length < 2) return true;
    if (parts.length.isOdd) {
      if (_oddVarStubs.add(raw)) {
        debugPrint('PCGen STUB: $type:$raw has an odd number of parts; not judged');
      }
      return true;
    }
    for (var i = 0; i + 1 < parts.length; i += 2) {
      // FP-65 C: a number on the left is that number, as Java's
      // getVariableValue (was read as a variable name, so 0).
      final actual = _varTerm(ctx, parts[i]);
      final threshold = _varTerm(ctx, parts[i + 1]);
      if (!op(actual, threshold)) return false;
    }
    return true;
  }

  static final Set<String> _oddVarStubs = {};

  /// One side of a PREVAR pair, as Java's VariableProcessor.getVariableValue:
  /// a number; else a variable or term; else (FP-140) the export token of
  /// that name (VariableProcessor ~553, getExportVariable), such as
  /// `BONUS.COMBAT.AC.NaturalArmor` (BonusToken). The port's variables give
  /// 0 for an unknown name, so a dotted name that gives 0 asks the token.
  static double _varTerm(PrereqContext ctx, String term) {
    final n = double.tryParse(term);
    if (n != null) return n;
    final v = ctx.getVariable(term);
    if (v != 0 || !term.contains('.')) return v;
    return ctx.exportVariable(term) ?? v;
  }

  /// [raw] split at the commas outside () and [] (review F3, Java's
  /// ParsingSeparator), each part trimmed.
  static List<String> splitTopLevel(String raw) {
    final out = <String>[];
    var depth = 0, start = 0;
    for (var i = 0; i < raw.length; i++) {
      final ch = raw[i];
      if (ch == '(' || ch == '[') {
        depth++;
      } else if ((ch == ')' || ch == ']') && depth > 0) {
        depth--;
      } else if (ch == ',' && depth == 0) {
        out.add(raw.substring(start, i).trim());
        start = i + 1;
      }
    }
    out.add(raw.substring(start).trim());
    return out;
  }

  /// PREMULT's count and its parts: `N,[PRE1],[PRE2]` gives N and the PRE
  /// texts, each whole (FP-64: a part may hold commas, e.g.
  /// `[PREVARGTEQ:LowLightRange,1]`; splitting on every comma cut it up).
  static (int, List<String>) multParts(String raw) {
    final comma = raw.indexOf(',');
    final needed = int.tryParse((comma < 0 ? raw : raw.substring(0, comma)).trim()) ?? 1;
    final parts = <String>[];
    var depth = 0, start = -1;
    for (var i = 0; i < raw.length; i++) {
      final ch = raw[i];
      if (ch == '[') {
        if (depth == 0) start = i + 1;
        depth++;
      } else if (ch == ']' && depth > 0) {
        depth--;
        if (depth == 0 && start >= 0) parts.add(raw.substring(start, i).trim());
      }
    }
    return (needed, parts);
  }

  bool _evalAlign(PrereqContext ctx) {
    // raw: 'LG,NG,CG' — alignment abbreviation list
    final allowed = raw.split(',').map((s) => s.trim().toUpperCase()).toList();
    return allowed.contains(ctx.alignmentKey.toUpperCase());
  }

  bool _evalRace(PrereqContext ctx) {
    // raw: 'N,Race1,Race2'. FP-64: each entry as Java's PreRaceTester: a key
    // (exact, case ignored), `Name%` (key starts with Name), `%` (any race),
    // RACETYPE=x, RACESUBTYPE=x, TYPE=a.b (all of the race's TYPEs). The
    // 3.5e Default grants `Creature Type` on PRERACE:1,%, and that grants
    // each creature type's traits (Darkvision...) on PRERACE:1,RACETYPE=x.
    final parts = raw.split(',');
    if (parts.isEmpty) return false;
    final needed = int.tryParse(parts[0].trim()) ?? 1;
    final key = ctx.raceKey.trim().toLowerCase();
    final selected = key.isNotEmpty && key != 'none' && key != '<none selected>';
    final types = ctx.raceTypes;
    String? tagged(String tag) {
      for (final t in types) {
        if (t.toUpperCase().startsWith('$tag:')) return t.substring(tag.length + 1).trim().toLowerCase();
      }
      return null;
    }
    int matched = 0;
    for (int i = 1; i < parts.length; i++) {
      final req = parts[i].trim();
      final up = req.toUpperCase();
      bool ok;
      if (up.startsWith('TYPE=') || up.startsWith('TYPE.')) {
        final plain = {for (final t in types) if (!t.contains(':')) t.toLowerCase()};
        ok = req.substring(5).split('.').where((t) => t.isNotEmpty)
            .every((t) => plain.contains(t.toLowerCase()));
      } else if (up.startsWith('RACETYPE=') || up.startsWith('RACETYPE.')) {
        ok = (tagged('RACETYPE') ?? 'none') == req.substring(9).trim().toLowerCase();
      } else if (up.startsWith('RACESUBTYPE=') || up.startsWith('RACESUBTYPE.')) {
        final want = req.substring(12).trim().toLowerCase();
        ok = types.any((t) => t.toUpperCase().startsWith('RACESUBTYPE:') &&
            t.substring(12).trim().toLowerCase() == want);
      } else {
        final wild = req.indexOf('%');
        if (wild == 0) {
          ok = selected;
        } else if (wild > 0) {
          ok = selected && key.startsWith(req.substring(0, wild).toLowerCase());
        } else {
          ok = selected && key == req.toLowerCase();
        }
      }
      if (ok) matched++;
    }
    return matched >= needed;
  }

  bool _evalType(PrereqContext ctx) {
    // raw: 'N,Type1,Type2'
    final parts = raw.split(',');
    if (parts.isEmpty) return false;
    final needed = int.tryParse(parts[0].trim()) ?? 1;
    int matched = 0;
    for (int i = 1; i < parts.length; i++) {
      final typeName = parts[i].trim();
      if (ctx.objectTypes.any((t) => t.equalsIgnoreCase(typeName))) matched++;
    }
    return matched >= needed;
  }

  bool _evalAbility(PrereqContext ctx) {
    // FP-184: PREABILITY / PREFEAT as Java 798dca368e.
    //
    // Parse (AbstractPrerequisiteListParser 150-280, PreAbilityParser):
    // raw is `N,entry,entry...`. CHECKMULT anywhere sets countMultiples and
    // is not an entry (170-174). More than one entry is a group (a PREMULT,
    // 180): each entry is a child with operand 1 and countMultiples true
    // (197), and the children's counts are added up (PreMultTester). One
    // entry is the test itself, its count compared with N, countMultiples
    // only with CHECKMULT. CATEGORY=x is an entry too, so
    // `PREABILITY:1,CATEGORY=FEAT,Name` is a group whose one child counts
    // multiples; extractCategory then takes the CATEGORY entry out, and a
    // lone CATEGORY= becomes the key ANY (131). PREFEAT is category FEAT
    // (setCategory). No CATEGORY, or CATEGORY=ANY, leaves the category ""
    // (invalid: buildAbilityList 438-442 finds nothing, so nothing counts).
    final parts = raw.split(',');
    if (parts.isEmpty) return false;
    final needed = int.tryParse(parts[0].trim()) ?? 1;
    final checkMult = parts.skip(1).any((p) => p.trim().toUpperCase() == 'CHECKMULT');
    var entries = [for (final p in parts.skip(1)) if (p.trim().toUpperCase() != 'CHECKMULT') p.trim()];
    final group = entries.length > 1;
    String category;
    if (type == 'PREFEAT') {
      category = 'FEAT';
    } else {
      category = '';
      final keep = <String>[];
      for (final e in entries) {
        final up = e.toUpperCase();
        if (up.startsWith('CATEGORY=') || up.startsWith('CATEGORY.')) {
          final c = e.substring(9);
          category = c.trim().toUpperCase() == 'ANY' ? '' : c;
        } else {
          keep.add(e);
        }
      }
      if (keep.isEmpty && !group && entries.isNotEmpty) keep.add('ANY');
      entries = keep;
    }
    if (category.isEmpty) return 0 >= needed;
    final held = _heldAbilities(ctx, category);
    if (!group) {
      return _abilityCount(ctx, entries.isEmpty ? '' : entries.single, held, category, checkMult) >= needed;
    }
    var total = 0;
    for (final e in entries) {
      final c = _abilityCount(ctx, e, held, category, true);
      if (c >= 1) total += c;
    }
    return total >= needed;
  }

  /// FP-184: Java buildAbilityList (798: 430-460): the character's
  /// abilities of [category], each once (an identity set; the port holds
  /// one entry per key and choice, so the entries of one key are one
  /// ability, with all their choices), then every ability a held ability
  /// SERVESAS, whatever the category asked (450-457).
  List<_HeldAbility> _heldAbilities(PrereqContext ctx, String category) {
    final byKey = <String, _HeldAbility>{};
    for (final stored in ctx.selectedAbilityKeys(category)) {
      final sep = stored.indexOf('|');
      final key = sep < 0 ? stored : stored.substring(0, sep);
      final h = byKey.putIfAbsent(key.toLowerCase(), () => _HeldAbility(key, category));
      h.entries++;
      if (sep >= 0) {
        for (final c in stored.substring(sep + 1).split(',')) {
          if (c.trim().isNotEmpty) h.choices.add(c.trim());
        }
      }
    }
    for (final k in ctx.servesAsAbilityKeys()) {
      byKey.putIfAbsent(k.toLowerCase(), () => _HeldAbility(k, null)..servesAsOnly = true);
    }
    return byKey.values.toList();
  }

  /// FP-184: Java PrerequisiteUtilities.passesAbilityTest (798: 173-258)
  /// for one key: how many of [held] match [entry].
  int _abilityCount(PrereqContext ctx, String entry, List<_HeldAbility> held, String category, bool countMults) {
    // AbstractPrerequisiteListParser.convertKeysToSubKeys: "Name (choice)"
    // is the key Name with the choice as its subkey.
    var key = entry;
    String? subKey;
    final open = entry.indexOf('(');
    if (open > 0 && entry.endsWith(')') && !entry.toUpperCase().startsWith('TYPE')) {
      key = entry.substring(0, open).trim();
      subKey = entry.substring(open + 1, entry.length - 1).trim();
    }
    final keyIsAny = key.toUpperCase() == 'ANY';
    final keyIsType = _isTypeTest(key);
    final stripped = keyIsType ? key.substring(5) : key;
    final wantTypes = keyIsType ? [for (final t in stripped.toLowerCase().split('.')) if (t.isNotEmpty) t] : const <String>[];
    var total = 0;
    for (final a in held) {
      final matches = keyIsAny ||
          (!keyIsType && a.key.toLowerCase() == stripped.toLowerCase()) ||
          (keyIsType && wantTypes.isNotEmpty && () {
            final have = ctx.abilityTypes(a.key, a.category).map((t) => t.toLowerCase()).toSet();
            return wantTypes.every(have.contains);
          }());
      if (matches) {
        if (subKey != null) {
          total += _dealWithSubKey(ctx, a, stripped, subKey, countMults);
        } else {
          total++;
          final info = ctx.abilityChoiceInfo(a.key, a.category);
          if (countMults && info != null && info.mult && !a.servesAsOnly) {
            // (assocs / SELECT) - 1 more, never less (213-221). The port
            // keeps a MULT ability with no choice as one entry per time.
            final assocs = a.choices.isNotEmpty ? a.choices.length : a.entries;
            final more = assocs ~/ (info.select < 1 ? 1 : info.select) - 1;
            if (more > 0) total += more;
          }
        }
      } else if (subKey != null) {
        // 226-246: an ability keyed "Name (choice)" or "Name(choice)".
        final sub = _isTypeTest(subKey) ? subKey.substring(5) : subKey;
        final lk = a.key.toLowerCase();
        if (lk == '${stripped.toLowerCase()} (${sub.toLowerCase()})' || lk == '${stripped.toLowerCase()}(${sub.toLowerCase()})') {
          total++;
          if (!countMults) break;
        }
      }
    }
    return total;
  }

  /// FP-184: Java dealWithSubKey (798: 282-322) for ability [a], matched
  /// on [key] already.
  int _dealWithSubKey(PrereqContext ctx, _HeldAbility a, String key, String subKey, bool countMults) {
    // The port keeps no choices for an ability granted (only its key): it
    // counts once, as before FP-184, where Java would read its choices.
    if (a.choices.isEmpty && !a.servesAsOnly) return 1;
    final info = ctx.abilityChoiceInfo(a.key, a.category);
    if (_isTypeTest(subKey)) {
      // countSubKeyType (396-420): the choices of a CHOOSE:SKILL or
      // WEAPONPROFICIENCY (or DOMAIN, SPELL) ability that are of the type.
      final type = subKey.substring(5);
      var n = 0;
      for (final c in a.choices) {
        final isType = info == null ? null : ctx.choiceIsType(info.choose, c, type);
        if (isType == null) return 1; // not known here: once, as before
        if (isType) {
          n++;
          if (!countMults) break;
        }
      }
      return n;
    }
    final wild = subKey.indexOf('%');
    if (a.key.toLowerCase() == key.toLowerCase() && a.choices.any((c) => _assocIs(c, subKey))) {
      if (countMults && info != null && info.mult) {
        final m = a.choices.where((c) => _assocIs(c, subKey)).length;
        return m ~/ (info.select < 1 ? 1 : info.select);
      }
      return 1;
    }
    if (wild > -1) {
      // countSubKeyWildcardMatch (374-394): choices starting with the text
      // before '%'.
      final pre = subKey.substring(0, wild).toUpperCase();
      var n = 0;
      for (final c in a.choices) {
        if (pre.isEmpty || c.toUpperCase().startsWith(pre)) {
          n++;
          if (!countMults) break;
        }
      }
      return n;
    }
    return 0;
  }

  /// Java countSubkeyMatches / hasAssoc (324-352).
  static bool _assocIs(String assoc, String subKey) =>
      assoc.toLowerCase() == subKey.toLowerCase() || assoc.toLowerCase().endsWith('|${subKey.toLowerCase()}');

  /// Java isTypeTest (354-357): TYPE= or TYPE. (case as written).
  static bool _isTypeTest(String key) => key.startsWith('TYPE=') || key.startsWith('TYPE.');

  bool _evalCSkill(PrereqContext ctx) {
    // PRECSKILL:1,SkillName — skill must be a class skill
    final parts = raw.split(',');
    if (parts.length < 2) return false;
    final skillName = parts.skip(1).join(',').trim().toLowerCase();
    return ctx.classSkillNames.any((s) => s.toLowerCase() == skillName);
  }

  bool _evalSkill(PrereqContext ctx) {
    // PRESKILL:N,SkillName=ranks,... (Java PreSkillTester): at least N of the
    // skills listed have those ranks. FP-115: N counted, as Java; before,
    // every skill listed had to.
    final parts = raw.split(',');
    if (parts.length < 2) return true;
    final n = int.tryParse(parts[0].trim()) ?? 1;
    var listed = 0, met = 0;
    for (int i = 1; i < parts.length; i++) {
      final eq = parts[i].indexOf('=');
      if (eq < 0) continue;
      listed++;
      final skillName = parts[i].substring(0, eq).trim().toLowerCase();
      final needed = double.tryParse(parts[i].substring(eq + 1).trim()) ?? 0;
      if (ctx.getSkillRanks(skillName) >= needed) met++;
    }
    return listed == 0 || met >= n;
  }

  bool _evalPcLevel(PrereqContext ctx) {
    // FP-151 G4: Java's PrePCLevelParser. PREPCLEVEL:MIN=x, MAX=y or
    // MIN=x,MAX=y (MIN is >=, MAX is <=, both must pass); a bare N is >= N.
    // Before, int.tryParse('MIN=6') gave 0 and every MIN= passed.
    // Review N1: Java's totalNonMonsterLevels.
    final lvl = ctx.totalLevel - (ctx.monsterLevels < 0 ? 0 : ctx.monsterLevels);
    final r = raw.trim().toUpperCase();
    if (!r.contains('MIN') && !r.contains('MAX')) {
      return lvl >= (int.tryParse(r) ?? 0);
    }
    for (final part in r.split(',')) {
      final kv = part.split('=');
      if (kv.length != 2) continue;
      final n = int.tryParse(kv[1].trim());
      if (n == null) continue;
      if (kv[0].trim() == 'MIN' && lvl < n) return false;
      if (kv[0].trim() == 'MAX' && lvl > n) return false;
    }
    return true;
  }

  bool _evalPreLevel(PrereqContext ctx, bool isMax) {
    // PRELEVEL:MIN=6  or  PRELEVEL:6  or  PRELEVELMAX:MAX=20
    // Extract the numeric value from raw (handles MIN=N, MAX=N, or bare N).
    final r = raw.trim().toUpperCase();
    int n = 0;
    if (r.startsWith('MIN=') || r.startsWith('MAX=')) {
      n = int.tryParse(r.substring(4)) ?? 0;
    } else {
      n = int.tryParse(r) ?? 0;
    }
    return isMax ? ctx.totalLevel <= n : ctx.totalLevel >= n;
  }

  /// PRETOTALAB:n as Java's PreTotalABTester (FP-140): the base attack
  /// bonus plus BONUS:COMBAT|EPICAB, at least n. The data writes only
  /// `PRETOTALAB:n` (Java's parser makes n the operand). Before, a value
  /// with no comma passed, so every PRETOTALAB in the data passed.
  bool _evalTotalAb(PrereqContext ctx) {
    // Java PreTotalABParser: the whole value is the operand; a bad one
    // (also "1,8": Integer.parseInt fails) is taken as 1 (FP-158 review).
    final n = int.tryParse(raw.trim()) ?? 1;
    final att = ctx.baseAttackTotal() ?? ctx.getVariable('BAB').truncate();
    return att >= n;
  }

  bool _evalPreClass(PrereqContext ctx) {
    // PRECLASS:N,ClassName=minLevel[,ClassName2=minLevel2]
    // Class levels are exposed as CL.<classKey> and CL.<displayName> variables.
    final parts = raw.split(',');
    if (parts.isEmpty) return true;
    final needed = int.tryParse(parts[0].trim()) ?? 1;
    // FP-68: no optimistic pass for a character with no levels; as Java's
    // PreClassTester, it has none of the levels asked for (Touch Attack
    // (Ray) showed for every PF Dwarf).
    int met = 0;
    for (int i = 1; i < parts.length; i++) {
      final eq = parts[i].indexOf('=');
      if (eq < 0) continue;
      final className = parts[i].substring(0, eq).trim();
      final minLvl = double.tryParse(parts[i].substring(eq + 1).trim()) ?? 1;
      final actual = ctx.getVariable('CL.$className');
      if (actual >= minLvl) met++;
    }
    return met >= needed;
  }

  bool _evalMult(PrereqContext ctx) {
    // PREMULT:N,[prereq1],[prereq2] — N of the sub-prereqs must pass
    final (needed, parts) = multParts(raw);
    if (parts.isEmpty) return true;
    int passed = 0;
    for (final t in parts) {
      final sub = ParsedPrereq.parse(t);
      if (sub != null && sub.evaluate(ctx)) passed++;
    }
    return passed >= needed;
  }

  bool _evalPreStat(PrereqContext ctx) {
    // PRESTAT:N,STR=13,DEX=15 — N stats must meet their minimums
    final parts = raw.split(',');
    if (parts.isEmpty) return true;
    final needed = int.tryParse(parts[0].trim()) ?? 1;
    int met = 0;
    for (int i = 1; i < parts.length; i++) {
      final eq = parts[i].indexOf('=');
      if (eq < 0) continue;
      final statAbb = parts[i].substring(0, eq).trim().toUpperCase();
      final minVal  = int.tryParse(parts[i].substring(eq + 1).trim()) ?? 0;
      if (ctx.getStatScore(statAbb) >= minVal) met++;
    }
    return met >= needed;
  }

  bool _evalPreDeity(PrereqContext ctx) {
    final parts = raw.split(',');
    if (parts.length < 2) return true;
    final needed = int.tryParse(parts[0].trim()) ?? 1;
    int met = 0;
    for (int i = 1; i < parts.length; i++) {
      if (ctx.deityKey.toLowerCase() == parts[i].trim().toLowerCase()) met++;
    }
    return met >= needed;
  }

  bool _evalPreDomain(PrereqContext ctx) {
    final parts = raw.split(',');
    if (parts.length < 2) return true;
    final needed = int.tryParse(parts[0].trim()) ?? 1;
    int met = 0;
    final domains = ctx.domainKeys.map((d) => d.toLowerCase()).toList();
    for (int i = 1; i < parts.length; i++) {
      if (domains.contains(parts[i].trim().toLowerCase())) met++;
    }
    return met >= needed;
  }

  bool _evalPreLang(PrereqContext ctx) {
    final parts = raw.split(',');
    if (parts.length < 2) return true;
    final needed = int.tryParse(parts[0].trim()) ?? 1;
    int met = 0;
    final langs = ctx.languageNames.map((l) => l.toLowerCase()).toList();
    for (int i = 1; i < parts.length; i++) {
      if (langs.contains(parts[i].trim().toLowerCase())) met++;
    }
    return met >= needed;
  }

  bool _evalPreVision(PrereqContext ctx) {
    final parts = raw.split(',');
    if (parts.length < 2) return true;
    final needed = int.tryParse(parts[0].trim()) ?? 1;
    int met = 0;
    // FP-65 D2 review F1, as Java's PreVisionTester: each entry is
    // `Type=Range`; the character's vision of that type (name, case ignored)
    // passes for ANY, or when its range is at least Range. The context gives
    // "Type" or "Type (N')".
    final have = <String, int>{};
    for (final v in ctx.visionTypes) {
      final m = RegExp(r"^(.*?)\s*\((\d+)").firstMatch(v);
      final type = (m == null ? v : m.group(1)!).trim().toLowerCase();
      final dist = m == null ? 0 : int.parse(m.group(2)!);
      have[type] = (have[type] ?? 0) > dist ? have[type]! : dist;
    }
    for (int i = 1; i < parts.length; i++) {
      final entry = parts[i].trim();
      final eq = entry.indexOf('=');
      final vt = (eq < 0 ? entry : entry.substring(0, eq)).trim().toLowerCase();
      final range = eq < 0 ? 'ANY' : entry.substring(eq + 1).trim().toUpperCase();
      final dist = have[vt];
      if (dist == null) continue;
      if (range == 'ANY' || dist >= (int.tryParse(range) ?? 0)) met++;
    }
    return met >= needed;
  }

  bool _evalPreTemplate(PrereqContext ctx) {
    final parts = raw.split(',');
    if (parts.length < 2) return true;
    final needed = int.tryParse(parts[0].trim()) ?? 1;
    int met = 0;
    final tpls = ctx.templateKeys.map((t) => t.toLowerCase()).toList();
    for (int i = 1; i < parts.length; i++) {
      if (tpls.contains(parts[i].trim().toLowerCase())) met++;
    }
    return met >= needed;
  }

  /// PREWEAPONPROF:n,x,... as Java's PreWeaponProfTester (FP-140): `TYPE.x`
  /// (or `TYPE=x`) counts the character's proficiencies of that type
  /// (`wp.isType`, or the item of that name), a name counts when the
  /// character has it. One key: its count against n; more keys (Java's
  /// PREMULT of one-each tests): the keys met against n. Before, every
  /// TYPE part was met and an empty proficiency list passed.
  bool _evalPreWeaponProf(PrereqContext ctx) {
    final parts = raw.split(',');
    if (parts.length < 2) return true;
    final needed = int.tryParse(parts[0].trim()) ?? 1;
    final profs = ctx.weaponProficiencies;
    final lower = {for (final p in profs) p.toLowerCase()};
    int count(String key) {
      final k = key.trim();
      final u = k.toUpperCase();
      // Review F1: DEITYWEAPON with a deity: 1 when the character has one
      // of the deity's DEITYWEAPON proficiencies (Java ~85). Without a
      // deity Java looks for a proficiency named DEITYWEAPON: none.
      if (u == 'DEITYWEAPON') {
        final dw = ctx.deityWeapons();
        if (dw != null) return dw.any((w) => lower.contains(w.toLowerCase())) ? 1 : 0;
      }
      if (u.startsWith('TYPE.') || u.startsWith('TYPE=')) {
        final type = k.substring(5);
        return profs.where((p) => ctx.weaponProfIsType(p, type)).length;
      }
      return lower.contains(k.toLowerCase()) ? 1 : 0;
    }

    if (parts.length == 2) return count(parts[1]) >= needed;
    var met = 0;
    for (var i = 1; i < parts.length; i++) {
      if (count(parts[i]) >= 1) met++;
    }
    return met >= needed;
  }

  static const _sizeOrder = ['F', 'D', 'T', 'S', 'M', 'L', 'H', 'G', 'C'];
  static int _sizeOrdinal(String s) {
    // Review N1: a size name ("Medium", "Large") as well as its letter; the
    // names start with the letter (Fine, Diminutive, Tiny, Small, Medium,
    // Large, Huge, Gargantuan, Colossal).
    final u = s.trim().toUpperCase();
    var idx = _sizeOrder.indexOf(u);
    if (idx < 0 && u.length > 1) idx = _sizeOrder.indexOf(u.substring(0, 1));
    return idx < 0 ? 4 : idx; // default to M=4
  }

  bool _evalPreSize(PrereqContext ctx, bool Function(String, String) op) =>
      op(ctx.sizeKey, raw.trim());

  /// PREBASESIZEx:S (FP-64): the character's base size against S, by size
  /// order (Java PreBaseSizeTester).
  bool _evalPreBaseSize(PrereqContext ctx, bool Function(int, int) op) =>
      op(_sizeOrdinal(ctx.baseSizeKey), _sizeOrdinal(raw.trim()));

  /// PRELEGSx:N (FP-105, Java PreLegsTester): the LEGS term against N.
  bool _evalPreLegs(PrereqContext ctx, bool Function(int, int) op) {
    final n = int.tryParse(raw.trim());
    if (n == null) return false; // Java: PrerequisiteException
    return op(ctx.getVariable('LEGS').toInt(), n);
  }

  /// FP-168: PREHANDSx:N as Java's PreHandsTester: the character's hands
  /// (HandsFacet: the race's HANDS, 2 when it does not say, a template's in
  /// its place) against N. A context that does not know the hands passes,
  /// as before.
  bool _evalPreHands(PrereqContext ctx, bool Function(int, int) op) {
    final n = int.tryParse(raw.trim());
    if (n == null) return false; // Java: PrerequisiteException
    final hands = ctx.hands;
    return hands == null || op(hands, n);
  }

  /// FP-168: PREGENDER:x as Java's PreGenderTester: the character's gender
  /// (Gender.toString: Male, Female, Neuter...; Male when none is set,
  /// GenderFacet's default) starts with x, case kept ("PREGENDER:F" is
  /// Female; Java's "PREGENDER:1,Female" never passes). A context that does
  /// not know the gender passes, as before.
  bool _evalPreGender(PrereqContext ctx) {
    final g = ctx.gender;
    return g == null || g.startsWith(raw);
  }

  /// FP-168: PREDEITYALIGN:a,b,... as Java's PreDeityAlignParser (one test
  /// per alignment, any one passes) and PreDeityAlignTester: the deity's
  /// alignment is one of them; with no deity, or a deity with no
  /// alignment, it fails; a game mode with no alignment passes. A context
  /// that does not know the deity passes, as before.
  bool _evalPreDeityAlign(PrereqContext ctx) {
    final a = ctx.deityAlignment;
    if (a == null) return true;
    if (a.isEmpty) return false;
    return raw.split(',').any((s) => s.trim().toUpperCase() == a.toUpperCase());
  }

  /// FP-168: PRESPELLBOOK:x as Java's PreSpellBookParser (simple: key x,
  /// operator EQ, operand 1) and PreSpellBookTester: the number of the
  /// character's classes whose SPELLBOOK is x (x starting with Y: YES)
  /// equals 1. A context that does not know the classes passes, as before.
  bool _evalPreSpellBook(PrereqContext ctx) {
    final n = ctx.spellBookClassCount(raw.trim().toUpperCase().startsWith('Y'));
    return n == null || n == 1;
  }

  /// PREAGESETx:N,Name (FP-64, Java PreAgeSetTester): the character's age
  /// set index against the named set's index. A name the bio set does not
  /// know fails, as Java's PrerequisiteException does.
  bool _evalPreAgeSet(PrereqContext ctx, bool Function(int, int) op) {
    final parts = raw.split(',');
    final key = (parts.length >= 2 ? parts.sublist(1).join(',') : raw).trim();
    final want = int.tryParse(key) ?? ctx.ageSetNamed(key);
    if (want < 0) return false;
    return op(ctx.ageSetIndex, want);
  }

  /// FP-153 app check A3: Java's class token PRERACETYPE:x (PreracetypeToken:
  /// one key, operand 1) and PreRaceTypeTester: the key matches the race
  /// type (RACETYPE, any case) or is one of the critter types (the race's
  /// joined TYPE, "Humanoid" with no race, each template's; exact). Before,
  /// a value with no count ("PRERACETYPE:Aberration", every monster class)
  /// passed, so 28 monster classes counted as qualified.
  bool _evalPreRaceType(PrereqContext ctx) {
    final parts = raw.split(',');
    final counted = parts.length > 1 && int.tryParse(parts[0].trim()) != null;
    final needed = counted ? int.parse(parts[0].trim()) : 1;
    final keys = counted ? parts.sublist(1) : [raw];
    final raceTypes = [
      for (final t in ctx.objectTypes)
        if (t.toUpperCase().startsWith('RACETYPE:')) t.substring(9).trim().toLowerCase()
    ];
    final critterTypes = [
      for (final t in ctx.objectTypes)
        if (!t.toUpperCase().startsWith('RACETYPE:')) t
    ];
    int met = 0;
    for (final k in keys.map((k) => k.trim())) {
      if (raceTypes.contains(k.toLowerCase()) || critterTypes.contains(k)) met++;
    }
    return met >= needed;
  }

  bool _evalPreCheck(PrereqContext ctx) => true; // optimistic

  /// FP-158: Java PreArmorProfTester / PreShieldProfTester:
  /// `PREPROFWITHARMOR:n,TYPE.Light` (or ARMORTYPE=x, or a proficiency
  /// key): the character's proficiency grants that provide it (a TYPE grant
  /// when all its types are the armour's, ProfProvider.providesEquipmentType;
  /// a named grant by name), at least n. Several keys: n of them provided.
  /// Before, it always passed, so 3.5e's Armor Proficiency (Medium) and
  /// (Heavy) were offered to a character with no armour proficiency.
  bool _evalPreProfWith(PrereqContext ctx, {required bool shield}) {
    final grants = ctx is ProfGrantsContext ? (ctx as ProfGrantsContext).profGrants(shield: shield) : null;
    if (grants == null) return true;
    final parts = raw.split(',');
    final counted = parts.length > 1 && int.tryParse(parts[0].trim()) != null;
    final needed = counted ? int.parse(parts[0].trim()) : 1;
    final keys = [for (final k in counted ? parts.sublist(1) : parts) if (k.trim().isNotEmpty) k.trim().toUpperCase()];
    final base = shield ? 'SHIELD' : 'ARMOR';
    final typeGrant = RegExp(r'^(?:ARMOR|SHIELD)?TYPE[=.](.*)$');
    // Java PreArmorProfTester / PreShieldProfTester: for each grant, count
    // it when the item keyed [key] exists and the grant provides its
    // proficiency or its type (providesEquipmentType: every type of the
    // grant is the item's), else when [key] is TYPE= / ARMORTYPE= and the
    // grant provides that type. A grant merely named [key] counts only
    // through an item of that key (FP-158 review N1).
    int providers(String key) {
      final m = RegExp(r'^(?:ARMOR|SHIELD)?TYPE[=.](.+)$').firstMatch(key);
      final want = m == null ? null : {base, ...m.group(1)!.split('.').where((t) => t.isNotEmpty)};
      final item = (ctx as ProfGrantsContext).equipmentForPre(key, shield: shield);
      var n = 0;
      for (final g in grants) {
        final gm = typeGrant.firstMatch(g);
        final types = gm == null
            ? null
            : {if (g.startsWith('$base' 'TYPE')) base, ...gm.group(1)!.split('.').where((t) => t.isNotEmpty)};
        if (item != null && types == null && g == item.prof) {
          n++;
        } else if (item != null && types != null && item.types.containsAll(types)) {
          n++;
        } else if (want != null && types != null && want.containsAll(types)) {
          n++;
        }
      }
      return n;
    }
    if (keys.length == 1) return providers(keys.first) >= needed;
    return keys.where((k) => providers(k) > 0).length >= needed;
  }

  bool _evalPreHD(PrereqContext ctx) {
    // PREHD:N — character must have N or more total hit dice (approximated by total level)
    final needed = int.tryParse(raw.trim()) ?? 0;
    return ctx.totalLevel >= needed;
  }

  bool _evalPreHP(PrereqContext ctx) {
    // PREHP:N — requires at least N HP; not feasible without live HP data, pass optimistically
    return true;
  }

  bool _evalPreMove(PrereqContext ctx) {
    // PREMOVE:N,Kind=speed,... (Java PreMoveTester): passes when at least N
    // kinds are at that speed or more. FP-84: judged where the context knows
    // the speeds ([PrereqContext.moveOf]); elsewhere it passes as before.
    final parts = raw.split(',');
    final needed = int.tryParse(parts.first.trim()) ?? 1;
    var count = 0;
    for (final p in parts.skip(1)) {
      final eq = p.indexOf('=');
      if (eq <= 0) continue;
      final speed = ctx.moveOf(p.substring(0, eq).trim());
      if (speed == null) return true;
      if (speed >= (int.tryParse(p.substring(eq + 1).trim()) ?? 0)) count++;
    }
    return count >= needed;
  }

  bool _evalPreDR(PrereqContext ctx) {
    // PREDR:N/type — damage reduction check; pass optimistically
    return true;
  }

  bool _evalPreSR(PrereqContext ctx, bool gteq) {
    // PRESRGTEQ:N / PRESRLT:N — spell resistance check; pass optimistically
    return true;
  }

  bool _evalPreCharacterType(PrereqContext ctx) {
    // PRECHARACTERTYPE:N,Type1,Type2 — N of the listed types must match character type.
    final parts = raw.split(',');
    if (parts.isEmpty) return true;
    final needed = int.tryParse(parts[0].trim()) ?? 1;
    final charType = ctx.characterType.toLowerCase();
    int matched = 0;
    for (int i = 1; i < parts.length; i++) {
      if (parts[i].trim().toLowerCase() == charType) matched++;
    }
    return matched >= needed;
  }

  bool _evalPreFact(PrereqContext ctx) {
    // FP-21: Java's form, PREFACT:N,ABILITIES,Field=value[,Field=value]: at
    // least N of the character's abilities have one of those FACTs
    // (e.g. !PREFACT:1,ABILITIES,Elf_ReplaceAbilityScores=true on a racial
    // trait: no alternate trait replaces it).
    final cs = raw.split(',');
    if (cs.length >= 3 && int.tryParse(cs[0].trim()) != null &&
        cs[1].trim().toUpperCase() == 'ABILITIES') {
      // As Java's PreFactParser: one Field=value counts the abilities that
      // have it; several make a group, and N of the fields must each be had
      // by at least one ability (each subprerequisite is ">= 1").
      final needed = int.parse(cs[0].trim());
      final facts = <(String, String)>[];
      for (final f in cs.skip(2)) {
        final eq = f.indexOf('=');
        if (eq <= 0) continue;
        facts.add((f.substring(0, eq).trim(), f.substring(eq + 1).trim()));
      }
      if (facts.length == 1) {
        return ctx.countAbilitiesWithFact(facts.single.$1, facts.single.$2) >= needed;
      }
      var fields = 0;
      for (final (field, value) in facts) {
        if (ctx.countAbilitiesWithFact(field, value) >= 1) fields++;
      }
      return fields >= needed;
    }
    // PREFACT:ObjectType|FactField|RequiredValue — checks a FACT field value.
    // Format: ABILITY|IsPC|TRUE  or  CLASS|ClassType|PC
    final parts = raw.split('|');
    if (parts.length < 3) return true;
    final objectType = parts[0].trim();
    final fieldName  = parts[1].trim();
    final expected   = parts[2].trim().toLowerCase();
    final actual = ctx.getFact(objectType, fieldName);
    if (actual == null) return true; // unknown — pass optimistically
    return actual.toLowerCase() == expected;
  }

  bool _evalPreRule(PrereqContext ctx) {
    // PRERULE:N,RuleKey1,RuleKey2 — passes if N of the listed rules are enabled.
    // Java PreRuleTester: Globals.checkRule (the mode default, or the user choice).
    final parts = raw.split(',');
    if (parts.isEmpty) return true;
    final needed = int.tryParse(parts[0].trim()) ?? 1;
    int matched = 0;
    for (int i = 1; i < parts.length; i++) {
      final ruleKey = parts[i].trim();
      if (ruleKey.isNotEmpty && ctx.ruleCheck(ruleKey)) matched++; // FP-151 G3
    }
    return matched >= needed;
  }

  bool _evalPreSpell(PrereqContext ctx) {
    // PRESPELL:N,SpellName1,SpellName2 — character must know N of the listed spells.
    final parts = raw.split(',');
    if (parts.length < 2) return true;
    final needed = int.tryParse(parts[0].trim()) ?? 1;
    int matched = 0;
    for (int i = 1; i < parts.length; i++) {
      final name = parts[i].trim().toLowerCase();
      if (name.isNotEmpty && ctx.knownSpellNamesLower.contains(name)) matched++;
    }
    return matched >= needed;
  }

  bool _evalPreSpellSchool(PrereqContext ctx) {
    // PRESPELLSCHOOL:N,School1,School2 — knows N spells belonging to the listed school(s).
    final parts = raw.split(',');
    if (parts.length < 2) return true;
    final needed = int.tryParse(parts[0].trim()) ?? 1;
    final schools = parts.skip(1).map((s) => s.trim().toLowerCase()).toSet();
    int matched = 0;
    for (final spellName in ctx.knownSpellNamesLower) {
      final school = ctx.spellSchoolFor(spellName).toLowerCase();
      if (school.isNotEmpty && schools.contains(school)) matched++;
    }
    return matched >= needed;
  }

  bool _evalPreSpellSchoolSub(PrereqContext ctx) {
    // PRESPELLSCHOOLSUB:N,SubSchool — knows N spells of the given subschool.
    final parts = raw.split(',');
    if (parts.length < 2) return true;
    final needed = int.tryParse(parts[0].trim()) ?? 1;
    final subs = parts.skip(1).map((s) => s.trim().toLowerCase()).toSet();
    int matched = 0;
    for (final spellName in ctx.knownSpellNamesLower) {
      final sub = ctx.spellSubSchoolFor(spellName).toLowerCase();
      if (sub.isNotEmpty && subs.contains(sub)) matched++;
    }
    return matched >= needed;
  }

  bool _evalPreSpellDescriptor(PrereqContext ctx) {
    // PRESPELLDESCRIPTOR:N,Descriptor — knows N spells with the given descriptor.
    final parts = raw.split(',');
    if (parts.length < 2) return true;
    final needed = int.tryParse(parts[0].trim()) ?? 1;
    final descs = parts.skip(1).map((s) => s.trim().toLowerCase()).toSet();
    int matched = 0;
    for (final spellName in ctx.knownSpellNamesLower) {
      final descStr = ctx.spellDescriptorFor(spellName).toLowerCase();
      final spellDescs = descStr.split(RegExp(r'[,;]')).map((d) => d.trim()).toSet();
      if (spellDescs.any((d) => descs.contains(d))) matched++;
    }
    return matched >= needed;
  }

  bool _evalPreSpellType(PrereqContext ctx) {
    // PRESPELLTYPE:Arcane=1 or PRESPELLTYPE:1,Arcane — checks spellcasting ability.
    // Use class keys as a proxy: arcane casters have Bard/Sorcerer/Wizard etc. class levels.
    final parts = raw.split(',');
    // Format: N,SpellType or SpellType=N
    String spellType = '';
    int needed = 1;
    if (parts.length >= 2) {
      needed = int.tryParse(parts[0].trim()) ?? 1;
      spellType = parts[1].trim().toUpperCase();
    } else {
      final eq = raw.indexOf('=');
      if (eq > 0) {
        spellType = raw.substring(0, eq).trim().toUpperCase();
        needed = int.tryParse(raw.substring(eq + 1).trim()) ?? 1;
      } else {
        spellType = raw.trim().toUpperCase();
      }
    }
    // Arcane casters: Bard, Sorcerer, Wizard, Witch, Arcanist, Magus, etc.
    // Divine casters: Cleric, Druid, Paladin, Ranger, Oracle, etc.
    const arcaneCasters = {'BARD', 'SORCERER', 'WIZARD', 'WITCH', 'ARCANIST', 'MAGUS', 'SUMMONER', 'ALCHEMIST'};
    const divineCasters = {'CLERIC', 'DRUID', 'PALADIN', 'RANGER', 'ORACLE', 'INQUISITOR', 'WARPRIEST', 'SHAMAN'};
    final classKeys = <String>[];
    for (final k in ctx.selectedAbilityKeys()) {
      final ck = k.split('|').first.toUpperCase();
      classKeys.add(ck);
    }
    // Check via totalLevel proxy — if character has levels they might be a caster
    if (spellType == 'ARCANE') {
      return arcaneCasters.any((c) => ctx.getVariable('CL.$c') >= needed);
    } else if (spellType == 'DIVINE') {
      return divineCasters.any((c) => ctx.getVariable('CL.$c') >= needed);
    }
    return true; // unknown spell type — pass optimistically
  }

  bool _evalPreSpellCast(PrereqContext ctx) {
    // PRESPELLCAST:MEMORIZE=YES or PRESPELLCAST:PREPARE=YES — checks casting type
    // Approximate: if character has any spellcasting class, pass
    return ctx.totalLevel > 0;
  }
}

extension on String {
  bool equalsIgnoreCase(String other) => toLowerCase() == other.toLowerCase();
}

// ---------------------------------------------------------------------------
// PrereqContext — what the prereq evaluator can query
// ---------------------------------------------------------------------------

/// FP-87: a weapon the character has equipped, for the PREEQUIP kinds.
typedef EquippedWeapon = ({String name, String baseItem, List<String> types});

/// FP-158: a [PrereqContext] that knows the character's armour (or, with
/// shield, shield) proficiency grants, upper case, as AUTO:ARMORPROF holds
/// them (`ARMORTYPE=LIGHT`, `TYPE=x`, a proficiency key): Java's
/// getArmorProfList / getShieldProfList. A context without it, or a null
/// answer, lets PREPROFWITHARMOR/SHIELD pass, as before.
abstract interface class ProfGrantsContext {
  Set<String>? profGrants({required bool shield});

  /// FP-158 review N1: the item of equipment keyed [key] (Java
  /// silentlyGetConstructedCDOMObject(Equipment, key)), as its armour or
  /// shield proficiency's key and its types, upper case; null if none.
  ({String prof, Set<String> types})? equipmentForPre(String key, {required bool shield});
}

/// FP-140: the character facts that some PRE kinds read through the facade,
/// given to each rule context (grants, bonus pass, Abilities tab) so all
/// judge the same: the weapon proficiencies (lazily: they come from the
/// grants), their types, and the export-token fallback of PREVAR.
class PrereqCharacterHooks {
  final List<String> Function() weaponProfs;
  final bool Function(String prof, String type) weaponProfIsType;
  final double? Function(String term) exportVariable;
  final int Function()? baseAttackTotal;
  final List<String>? Function()? deityWeapons;

  /// FP-168: PREGENDER's gender (Java's Gender name, Male by default).
  final String Function()? gender;

  /// FP-168: PREHANDS's hands (HandsFacet).
  final int Function()? hands;

  /// FP-168: PREDEITYALIGN's deity alignment key: '' with no deity or none
  /// set, null when the game mode has no alignment (the PRE passes).
  final String? Function()? deityAlignment;

  /// FP-168: PRESPELLBOOK's count of classes whose SPELLBOOK is [usesBook].
  final int Function(bool usesBook)? spellBookClassCount;

  const PrereqCharacterHooks({
    this.deityWeapons,
    this.gender,
    this.hands,
    this.deityAlignment,
    this.spellBookClassCount,
    required this.weaponProfs,
    required this.weaponProfIsType,
    required this.exportVariable,
    this.baseAttackTotal,
  });
}

/// FP-96: a prerequisite context that judges an item's bonus: the item's
/// WIELD, for PREWIELD (Java PreWieldTester). Any other context passes
/// PREWIELD, as before.
abstract interface class WieldSource {
  String get wieldName;
}

abstract class PrereqContext {
  /// FP-87: the weapons equipped at [location] (PRIMARY, SECONDARY, BOTH,
  /// TWO_HANDS: Java's EquipmentLocation), for PREEQUIPPRIMARY and the
  /// others; null when this context does not know the equipment (they then
  /// pass, as before).
  List<EquippedWeapon>? weaponsAt(String location) => null;

  String get alignmentKey;
  String get raceKey;
  int get totalLevel;
  List<String> get objectTypes; // for PRETYPE — types of the current item/object
  List<String> get classSkillNames;
  List<String> selectedAbilityKeys([String? category]);
  double getVariable(String name);
  double getSkillRanks(String skillName);
  int getStatScore(String statAbb);
  String get deityKey;
  List<String> get domainKeys;
  List<String> get languageNames;
  List<String> get visionTypes;
  List<String> get templateKeys;
  List<String> get weaponProficiencies;
  /// FP-140: whether the proficiency [prof] is of [type] (Java
  /// PreWeaponProfTester: `wp.isType`, or the item of that name).
  bool weaponProfIsType(String prof, String type) => false;
  /// FP-140: Java's export-token fallback for a PREVAR name that is no
  /// variable (VariableProcessor ~553); null when not known.
  double? exportVariable(String term) => null;
  /// FP-140: Java's baseAttackBonus() plus BONUS:COMBAT|EPICAB, for
  /// PRETOTALAB; null when not known (then the BAB variable).
  int? baseAttackTotal() => null;
  /// FP-140 review F1: the deity's DEITYWEAPON proficiencies, for
  /// PREWEAPONPROF:n,DEITYWEAPON; null when the character has no deity.
  List<String>? deityWeapons() => null;
  String get sizeKey; // e.g. 'M', 'S', 'L'
  /// The base size (the race's, before size bonuses), for PREBASESIZE*.
  String get baseSizeKey;
  /// The race's TYPEs, with `RACETYPE:x` and `RACESUBTYPE:x` entries (as the
  /// loader stores them; a template's RACETYPE replaces the race's), for
  /// PRERACE's TYPE=, RACETYPE= and RACESUBTYPE= (FP-64).
  List<String> get raceTypes;
  /// The index of the character's age set, for PREAGESET (Java
  /// AgeSetFacet.getAgeSetIndex); 0 when the bio set does not say.
  int get ageSetIndex;
  /// The index of the age set called [name], or -1 if unknown.
  int ageSetNamed(String name);

  /// The TYPEs of ability [key] (in [category] if given), for PREABILITY's
  /// TYPE.x entries (FP-21). Empty when unknown.
  List<String> abilityTypes(String key, [String? category]) => const [];

  /// How many of the character's abilities have FACT [field] = [value]
  /// (case ignored), for PREFACT:N,ABILITIES,... (FP-21). 0 when unknown.
  int countAbilitiesWithFact(String field, String value) => 0;

  /// FP-184: for PREABILITY's counting (Java passesAbilityTest): whether
  /// ability [key] (in [category], else any) is MULT:YES, its SELECT and
  /// its CHOOSE kind; null when not known here.
  ({bool mult, int select, ChooseType? choose})? abilityChoiceInfo(String key, [String? category]) => null;

  /// FP-184: the keys of the abilities the character's abilities serve as
  /// (SERVESAS:ABILITY=cat|key..., Java buildAbilityList 450-457); empty
  /// when not known here.
  List<String> servesAsAbilityKeys() => const [];

  /// FP-184: whether [choice], chosen for a CHOOSE of [kind], is of [type]
  /// (Java subKeySkill, subKeyWeaponProf); false for another kind (Java
  /// countSubKeyType gives 0), null when not known here.
  bool? choiceIsType(ChooseType? kind, String choice, String type) => null;

  /// The character's speed of movement [kind] (Walk, Swim, ...; 0 when it
  /// has none), for PREMOVE (FP-84); null when this context does not know
  /// the speeds, and PREMOVE passes as before.
  int? moveOf(String kind) => null;

  /// FP-168: the character's gender for PREGENDER (Java's Gender name);
  /// null when not known here (PREGENDER passes, as before).
  String? get gender => null;

  /// FP-168: the character's hands for PREHANDS; null when not known here.
  int? get hands => null;

  /// FP-168: the deity's alignment key for PREDEITYALIGN ('' with no deity
  /// or none set); null when not known here or the game mode has no
  /// alignment (PREDEITYALIGN passes).
  String? get deityAlignment => null;

  /// FP-168: how many of the character's classes have SPELLBOOK [usesBook],
  /// for PRESPELLBOOK; null when not known here.
  int? spellBookClassCount(bool usesBook) => null;

  /// FP-151 G3: whether rule [key] is on for PRERULE, in the character's own
  /// game mode (Java Globals.checkRule). With no mode here: see Globals.checkRule.
  bool ruleCheck(String key) => Globals.checkRule(key);

  /// FP-151 review N1: the monster class levels (Java's HD), for PREPCLEVEL's
  /// non-monster levels. 0 where not known.
  int get monsterLevels => 0;

  /// Character type for PRECHARACTERTYPE evaluation (e.g. 'PC', 'NPC', 'Monster').
  String get characterType => 'PC';

  /// FACT field lookup for PREFACT evaluation. Returns null if the field is not known.
  String? getFact(String objectType, String fieldName) => null;

  // ---- Spell knowledge (for PRESPELL / PRESPELLSCHOOL evaluators) ----
  /// Lowercase spell names the character knows (spellbook, known list, domain).
  Set<String> get knownSpellNamesLower;
  /// Returns the school (e.g. 'Evocation') for [spellName], or ''.
  String spellSchoolFor(String spellName);
  /// Returns the subschool for [spellName], or ''.
  String spellSubSchoolFor(String spellName);
  /// Returns the descriptor string (e.g. 'Fire,Force') for [spellName], or ''.
  String spellDescriptorFor(String spellName);
}

// ---------------------------------------------------------------------------
// ParsedBonus
// ---------------------------------------------------------------------------

/// A stacking type for BONUS values.
enum BonusStack {
  normal,  // same TYPE doesn't stack (only highest applies)
  stack,   // explicitly stacks (TYPE=xxx.STACK)
  replace, // highest replaces (TYPE=xxx.REPLACE)
}

class ParsedBonus {
  /// BONUS category: COMBAT, SAVE, SKILL, STAT, VAR, HP, ABILITYPOOL, etc.
  final String category;

  /// Target sub-keys within the category, e.g. ['AC'], ['Fortitude'], ['STR','CON']
  final List<String> targets;

  /// Formula string to evaluate.
  final String formula;

  /// Bonus type tag (e.g. 'Armor', 'Enhancement', 'Racial', 'Base').
  /// Empty string = untyped (always stacks).
  final String bonusType;

  final BonusStack stack;

  /// Prerequisite conditions that must all pass for this bonus to apply.
  final List<ParsedPrereq> prereqs;

  const ParsedBonus({
    required this.category,
    required this.targets,
    required this.formula,
    this.bonusType = '',
    this.stack = BonusStack.normal,
    this.prereqs = const [],
  });

  /// FP-126: the categories whose `TYPE=x` targets Java stores as `TYPE.x`
  /// (every '=' made '.'): each MultiTagBonusObj token (MultiTagBonusObj.
  /// parseToken) and the BonusObj tokens that do it themselves (CasterLevel,
  /// Concentration, ItemCapacity, ItemCost, ItemWeight, MoveAdd, MoveMult,
  /// PCLevel, PostMoveAdd, Skill, SkillRank). The others (VAR, STAT, SAVE,
  /// DC, ...) keep the target as written.
  static const Set<String> typeDotCategories = {
    'COMBAT', 'DOMAIN', 'EQM', 'EQMARMOR', 'EQMWEAPON', 'HD', 'HP', 'LANG',
    'LANGUAGES', 'LOADMULT', 'MINCLASSSKILLPOINTS', 'MISC', 'MODSKILLPOINTS',
    'MONNONSKILLHD', 'MONSKILLPTS', 'POSTRANGEADD', 'RANGEADD', 'RANGEMULT',
    'SIZEMOD', 'SKILLPOINTS', 'SLOTS', 'SPELL', 'VISION', 'WEAPON',
    'WIELDCATEGORY',
    'CASTERLEVEL', 'CONCENTRATION', 'ITEMCAPACITY', 'ITEMCOST', 'ITEMWEIGHT',
    'MOVEADD', 'MOVEMULT', 'PCLEVEL', 'POSTMOVEADD', 'SKILLRANK',
  };

  /// FP-126: [target] of a [category] bonus as Java stores it (the
  /// lookups ask for that form: SKILL|TYPE.Craft, SKILLRANK|TYPE.x,
  /// PCLEVEL|TYPE.Arcane, ...). Before, `TYPE=x` was kept as written and
  /// never found: the hill dwarf's BONUS:SKILL|TYPE=Craft... As Java:
  /// - a `TYPE=` target in [typeDotCategories] and WEAPONPROF=x (a MultiTag
  ///   token);
  /// - SKILLPOOL's targets starting CLASS or LEVEL (SkillPool.parseToken);
  /// - not LOADMULT's own tags TYPE.SIZE and TYPE=SIZE (MultiTagBonusObj
  ///   keeps a tag as the tag).
  /// Java (Bonus.newBonus) upper-cases the target first, so Pathfinder's
  /// LOADMULT|TYPE=Size is the tag. SKILL is FP-149's (in [parse]).
  static String javaTarget(String category, String target) {
    final t = target.toUpperCase();
    if (category == 'LOADMULT' && (t == 'TYPE.SIZE' || t == 'TYPE=SIZE')) return target;
    if (typeDotCategories.contains(category) || category.startsWith('WEAPONPROF=')) {
      if (t.startsWith('TYPE=')) {
        return target.replaceAll('=', '.');
      }
    }
    if (category == 'SKILLPOOL' && (t.startsWith('CLASS') || t.startsWith('LEVEL'))) {
      return target.replaceAll('=', '.');
    }
    return target;
  }

  /// Parse a BONUS: token value (everything after 'BONUS:').
  ///
  /// Format: category|targets|formula[|TYPE=bonusType][|PRExxx:...]
  static ParsedBonus? parse(String value) {
    final parts = value.split('|');
    if (parts.length < 3) return null;

    // BONUS:ANYPC|<category>|<targets>|<formula>  and
    // BONUS:PC|<category>|<targets>|<formula>
    // mean "apply to PC only" — normalize to the inner category.
    final first = parts[0].trim().toUpperCase();
    final int baseOffset;
    if ((first == 'ANYPC' || first == 'PC') && parts.length >= 4) {
      baseOffset = 1; // shift category/targets/formula one slot to the right
    } else {
      baseOffset = 0;
    }
    if (parts.length < baseOffset + 3) return null;

    final category = parts[baseOffset].trim().toUpperCase();
    var targets  = parts[baseOffset + 1].split(',').map((s) => s.trim()).toList();
    // FP-149: Java's BONUS:SKILL token (plugin.bonustokens.Skill) stores a
    // TYPE= or STAT= target with '.' for '=' (TYPE.Knowledge), the form
    // every skill bonus lookup asks for. Kept as written, Pathfinder's
    // Bardic Knowledge (SKILL|TYPE=Knowledge) reached no skill.
    // FP-157 / FP-126: the other plugin.bonustokens that do the same (the
    // MultiTag tokens, CasterLevel ... SkillRank, SkillPool's CLASS and
    // LEVEL: CLASS=Animal;LEVEL=1 is CLASS.Animal;LEVEL.1, the form
    // PCLevelInfo asks for). Before, a monster race's SKILLPOOL bonus
    // reached no level, and MOVEADD|TYPE=Walk no getMovementBonuses.
    if (category == 'SKILL') {
      // FP-157: exact case, as Java (Skill.requiresRealCaseTarget: the
      // target is not upper-cased, and startsWith is case-sensitive).
      targets = [
        for (final t in targets)
          t.startsWith('TYPE=') || t.startsWith('STAT=') ? t.replaceAll('=', '.') : t,
      ];
    } else {
      // FP-126: every other category as Java (see [javaTarget]): upper-cased
      // first (Bonus.newBonus), so any case converts.
      targets = [for (final t in targets) javaTarget(category, t)];
    }
    final formula  = parts[baseOffset + 2].trim();

    String bonusType = '';
    BonusStack stack = BonusStack.normal;
    final prereqs = <ParsedPrereq>[];

    for (int i = baseOffset + 3; i < parts.length; i++) {
      final p = parts[i].trim();
      if (p.toUpperCase().startsWith('TYPE=')) {
        final tv = p.substring(5);
        if (tv.toUpperCase().endsWith('.STACK')) {
          bonusType = tv.substring(0, tv.length - 6);
          stack = BonusStack.stack;
        } else if (tv.toUpperCase().endsWith('.REPLACE')) {
          bonusType = tv.substring(0, tv.length - 8);
          stack = BonusStack.replace;
        } else {
          bonusType = tv;
        }
      } else if (p.toUpperCase().startsWith('PRE') || p.startsWith('!PRE')) {
        final prereq = ParsedPrereq.parse(p);
        if (prereq != null) prereqs.add(prereq);
      }
    }

    return ParsedBonus(
      category: category,
      targets: targets,
      formula: formula,
      bonusType: bonusType,
      stack: stack,
      prereqs: prereqs,
    );
  }

  /// Evaluate the bonus value given a [FormulaContext].
  double evaluate(FormulaContext ctx) =>
      FormulaEvaluator.evaluate(formula, ctx);

  /// Check all prerequisites against the given context.
  bool checkPrereqs(PrereqContext ctx) =>
      prereqs.every((p) => p.evaluate(ctx));

  @override
  String toString() =>
      'ParsedBonus($category|${targets.join(",")}|$formula'
      '${bonusType.isNotEmpty ? "|TYPE=$bonusType" : ""})';
}

/// The saves a BONUS:SAVE or BONUS:CHECKS target list names (FP-68), in the
/// order named: `BASE.Fortitude,BASE.Will` gives Fortitude and Will.
List<String> saveKeysOf(String targets) {
  final out = <String>[];
  for (final t in targets.split(',')) {
    final u = t.toUpperCase();
    final key = u.contains('FORT')
        ? 'Fortitude'
        : u.contains('REF')
            ? 'Reflex'
            : u.contains('WIL')
                ? 'Will'
                : '';
    if (key.isNotEmpty && !out.contains(key)) out.add(key);
  }
  return out;
}
/// FP-184: one ability of the character for PREABILITY (Java's identity
/// set entry), with the choices of all its port entries.
class _HeldAbility {
  _HeldAbility(this.key, this.category);
  final String key;
  /// The category it was found in; null for a SERVESAS target.
  final String? category;
  final List<String> choices = [];
  int entries = 0;
  bool servesAsOnly = false;
}
