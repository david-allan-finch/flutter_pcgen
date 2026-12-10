// Copyright 2012 (C) Tom Parker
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

// Translation of pcgen.persistence.lst.CompanionModLoader, with the token
// parsers of plugin.lsttokens.companionmod (FP-19).

import 'package:flutter/foundation.dart' show kDebugMode, visibleForTesting;
import 'package:flutter_pcgen/src/base/logging/pcgen_logging.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/integer_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/character/companion_mod.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/persistence/lst/campaign_source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/load_drop_report.dart';
import 'package:flutter_pcgen/src/persistence/lst/simple_loader.dart';
import 'package:flutter_pcgen/src/rules/context/load_context.dart' show LoadContext;

/// Loads CompanionMod objects from LST files.
///
/// As Java: the line's `TYPE:` names the companion list (Familiar, Animal
/// Companion, ...) and makes a CompanionMod with a unique name
/// (`COMPANIONMOD_<n>`); then every token of the line, FOLLOWER and TYPE
/// included, is processed on it: the COMPANIONMOD tokens here, any other
/// token as a global token (BONUS, DEFINE, ABILITY, ...), as on other objects.
class CompanionModLoader extends SimpleLoader<CompanionMod> {
  CompanionModLoader() : super(CompanionMod);

  /// Java COMPANION_MOD_ID: unique names for the mods.
  static int _companionModId = 1;

  /// Token names already reported as not handled (one STUB print each).
  static final Set<String> _reportedTokens = {};

  final GenericLoader<CompanionMod> _global = GenericLoader<CompanionMod>(CompanionMod.new);

  @override
  void parseLine(dynamic context, String lstLine, Uri sourceUri) {
    final tokens = lstLine.split('\t').where((t) => t.isNotEmpty).toList();
    // Java: without a TYPE: the tokens go to a dummy object that is not kept.
    var mod = CompanionMod();
    var foundType = false;
    for (final token in tokens) {
      if (token.startsWith('TYPE:')) {
        if (foundType) {
          PCGenLogging.errorPrint('Ignoring line: Found TYPE: twice: $lstLine');
          return;
        }
        foundType = true;
        mod = CompanionMod()
          ..setName('COMPANIONMOD_${_companionModId++}')
          ..setSourceURI(sourceUri.toString())
          ..putObject(CompanionMod.modCategoryKey, token.substring(5));
        if (context is LoadContext) context.getReferenceContext().register(mod); // Java importObject (a stub in the port)
      }
    }
    // Java gives SOURCE lines (SOURCELONG, ...) to parseLine too; with no TYPE
    // they go to the dummy object, which loses nothing. Any other line
    // without a TYPE is lost (silently in Java), so it is reported here.
    if (!foundType && tokens.isNotEmpty && !tokens.first.startsWith('SOURCE')) {
      LoadDropReport.drop('COMPANIONMOD line without TYPE', dropTokenName(tokens.first));
    }
    final source = CampaignSourceEntry(Campaign(), sourceUri.toString());
    for (final token in tokens) {
      final colon = token.indexOf(':');
      if (colon <= 0) {
        PCGenLogging.errorPrint('Invalid Token - does not contain a colon: $token in $sourceUri');
        continue;
      }
      final key = token.substring(0, colon);
      final value = token.substring(colon + 1);
      final r = companionModToken(context is LoadContext ? context : null, mod, key, value);
      if (r == _unhandled) {
        if (context is LoadContext) {
          _global.processToken(context, mod, source, token);
        } else {
          LoadDropReport.drop('COMPANIONMOD token', key);
          if (kDebugMode && _reportedTokens.add(key)) {
            // ignore: avoid_print
            print('PCGen STUB: COMPANIONMOD token: $key (no load context)');
          }
        }
      } else if (r != null) {
        PCGenLogging.errorPrint('$r in $sourceUri');
      }
    }
  }

  static const String _unhandled = '\u0000unhandled';

  /// The tokens of plugin.lsttokens.companionmod. Returns null on success,
  /// the error text, or an internal marker for any other (global) token.
  /// Visible for tests.
  @visibleForTesting
  static String? companionModToken(LoadContext? context, CompanionMod mod, String key, String value) {
    if (value.isEmpty && key != 'FOLLOWER') return '$key may not have empty argument';
    switch (key) {
      case 'FOLLOWER':
        // FOLLOWER:<class or variable>[,<class>...]=<level>
        if (value.isEmpty) return 'FOLLOWER may not have empty argument';
        final eq = value.indexOf('=');
        if (eq == -1) return 'No = in token.';
        if (eq != value.lastIndexOf('=')) return 'Too many = in token.';
        // FP-63 N1: as Java's AbstractTokenWithSeparator, the separator is
        // '|' (not at the start or end, not doubled); the class list is
        // split on ',' by a StringTokenizer, which skips empty parts.
        // Before, the port failed on an empty ',' part and allowed '|'.
        if (value.startsWith('|')) return 'FOLLOWER arguments may not start with | : $value';
        if (value.endsWith('|')) return 'FOLLOWER arguments may not end with | : $value';
        if (value.contains('||')) return 'FOLLOWER arguments uses double separator || : $value';
        final classString = value.substring(0, eq);
        // FP-63 N2: Java's Integer.valueOf: an optional sign and digits only,
        // else a NumberFormatException, which TokenSupport reports as
        // "Token processing failed", with nothing stored.
        final levelString = value.substring(eq + 1);
        final lvl = RegExp(r'^[+-]?[0-9]+$').hasMatch(levelString) ? int.tryParse(levelString) : null;
        if (lvl == null) return 'Token processing failed';
        mod.putInt(IntegerKey.level, lvl);
        for (final classKey in classString.split(',').where((k) => k.isNotEmpty)) {
          final isClass = context != null &&
              context.getReferenceContext().getAllConstructed<PCClass>(PCClass)
                  .any((c) => c.getKeyName().toLowerCase() == classKey.toLowerCase());
          // Java: a constructed class is an APPLIED_CLASS, else a variable.
          mod.addToMapFor(isClass ? CompanionMod.appliedClassKey : CompanionMod.appliedVariableKey, classKey, lvl);
        }
        return null;
      case 'TYPE':
        // Java TypeToken: the whole value is one type.
        mod.addToListFor(ListKey.getConstant<String>('TYPE'), value);
        return null;
      case 'COPYMASTERBAB':
        mod.putString(StringKey.masterBabFormula, value);
        return null;
      case 'COPYMASTERCHECK':
        mod.putString(StringKey.masterCheckFormula, value);
        return null;
      case 'COPYMASTERHP':
        mod.putString(StringKey.masterHpFormula, value);
        return null;
      case 'HD':
        final n = int.tryParse(value);
        if (n == null) return 'HD expected an integer.  Tag must be of the form: HD:<int>';
        if (n < 1) return 'HD must be an integer >= 1';
        mod.putInt(IntegerKey.hitDie, n);
        return null;
      case 'MASTERBONUSRACE':
        if (value.startsWith('|') || value.endsWith('|') || value.contains('||')) {
          return 'MASTERBONUSRACE arguments uses an invalid | separator: $value';
        }
        for (final race in value.split('|')) {
          mod.addToListFor(CompanionMod.appliedRaceKey, race);
        }
        return null;
      case 'RACETYPE':
        mod.putObject(CompanionMod.raceTypeKey, value);
        return null;
      case 'USEMASTERSKILL':
        final up = value.toUpperCase();
        final c = up[0];
        if ((c == 'Y' && up.length > 1 && up != 'YES') || (c == 'N' && up.length > 1 && up != 'NO')) {
          return "You should use 'YES' or 'NO' as the USEMASTERSKILL: $value";
        }
        if (c != 'Y' && c != 'N') return "You should use 'YES' or 'NO' as the USEMASTERSKILL: $value";
        mod.putObject(CompanionMod.useMasterSkillKey, c == 'Y');
        return null;
    }
    return _unhandled;
  }
}
