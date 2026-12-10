// Copyright 2001 (C) Bryan McRoberts <merton_monk@yahoo.com>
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
// Translation of pcgen.persistence.lst.PCClassLoader

import 'package:flutter_pcgen/src/core/qualified_domain.dart';
import 'package:flutter_pcgen/src/core/special_ability.dart';
import 'package:flutter_pcgen/src/base/logging/pcgen_logging.dart';
import 'package:flutter_pcgen/src/cdom/base/constants.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/integer_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/cdom/inst/pc_class_level.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/sub_class.dart';
import 'package:flutter_pcgen/src/core/substitution_class.dart';
import 'package:flutter_pcgen/src/persistence/lst/lst_utils.dart';
import 'package:flutter_pcgen/src/persistence/lst/ability_token.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/rules/context/load_context.dart';
import 'package:flutter_pcgen/src/persistence/lst/source_entry.dart';
import 'package:flutter_pcgen/src/persistence/lst/utils/deferred_line.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';

/// Loads PCClass (and SubClass / SubstitutionClass) objects from LST files.
///
/// In Java, PCClassLoader extends LstObjectFileLoader<PCClass>. The first
/// column of each line is "ClassName" for a new class, "ClassName.SUBCLASS"
/// for a sub-class header, "ClassName  <level>" for a class level definition,
/// etc. This Dart version provides the outer parse loop and dispatches to
/// helpers for the complex class-level logic.
class PCClassLoader extends GenericLoader<PCClass> {
  PCClassLoader() : super(() => PCClass());

  // Tracks the class being built across multiple LST lines for the same class.
  // The loader calls parseLine sequentially; level lines (numbers) returned null
  // which lost track of the current class. We keep it here instead.
  PCClass? _currentClass;

  @override
  PCClass? parseLine(
      LoadContext context, PCClass? target, String lstLine, SourceEntry source) {
    final fields = lstLine.split('\t');
    if (fields.isEmpty) return target;

    final firstToken = fields[0].trim();
    if (firstToken.isEmpty) return target;

    final restOfLine = fields.sublist(1).join('\t');

    // Java PCClassLoader.parseLine: SUBCLASS:<name> makes a SubClass of the
    // current class; SUBCLASSLEVEL:<level line> is kept for the last one and
    // read in loadSubLines, after all classes are loaded.
    if (lstLine.startsWith('SUBCLASS:') || lstLine.startsWith('SUBCLASSLEVEL:')) {
      final cls = target ?? _currentClass;
      if (cls == null) {
        PCGenLogging.errorPrint('Ignoring line: $lstLine as SUBCLASS* type line appeared before CLASS: line');
        return null;
      }
      if (lstLine.startsWith('SUBCLASS:')) {
        final tabLoc = lstLine.indexOf('\t');
        if (tabLoc == -1) {
          PCGenLogging.errorPrint('Expected SUBCLASS to have additional Tags in ${source.getURI()} '
              '(e.g. COST is a required Tag in a SUBCLASS)');
        }
        final n = tabLoc == -1 ? lstLine.substring(9) : lstLine.substring(9, tabLoc);
        var subClass = cls.getSubClassKeyed(n);
        if (subClass == null) {
          subClass = SubClass()
            ..setName(n)
            ..putObject(CDOMObjectKey.sourceCampaign, source.getCampaign())
            ..setSourceURI(source.getURI().toString());
          cls.addSubClass(subClass);
        }
        if (tabLoc != -1) _parseLineIntoClass(context, subClass, source, lstLine.substring(tabLoc + 1));
      } else {
        final list = cls.getListFor<SubClass>(ListKey.getConstant<SubClass>('SUB_CLASS'));
        if (list != null && list.isNotEmpty) {
          list.last.addToListFor(ListKey.getConstant<DeferredLine>('SUB_CLASS_LEVEL'),
              DeferredLine(source, lstLine.substring(14)));
        }
      }
      return cls;
    }

    // SUBSTITUTIONCLASS:<name> and SUBSTITUTIONLEVEL:<level line> likewise.
    if (lstLine.startsWith('SUBSTITUTIONCLASS:') || lstLine.startsWith('SUBSTITUTIONLEVEL:')) {
      final cls = target ?? _currentClass;
      if (cls == null) {
        PCGenLogging.errorPrint(
            'Ignoring line: $lstLine as SUBSTITUTIONCLASS* type line appeared before CLASS: line');
        return null;
      }
      if (lstLine.startsWith('SUBSTITUTIONCLASS:')) {
        final tabLoc = lstLine.indexOf('\t');
        final name = tabLoc > 0 ? lstLine.substring(18, tabLoc) : lstLine.substring(18);
        var sc = cls.getSubstitutionClassKeyed(name);
        if (sc == null) {
          sc = SubstitutionClass()
            ..setName(name)
            ..putObject(CDOMObjectKey.sourceCampaign, source.getCampaign())
            ..setSourceURI(source.getURI().toString());
          cls.addSubstitutionClass(sc);
        }
        if (tabLoc > 0) _parseLineIntoClass(context, sc, source, lstLine.substring(tabLoc + 1));
      } else {
        if (!lstLine.contains('\t')) {
          PCGenLogging.errorPrint('Ignoring line: $lstLine as SUBSTITUTIONLEVEL line was empty');
          return null;
        }
        final list = cls.getListFor<SubstitutionClass>(
            ListKey.getConstant<SubstitutionClass>('SUBSTITUTION_CLASS'));
        if (list != null && list.isNotEmpty && lstLine.length > 18) {
          list.last.addToListFor(ListKey.getConstant<DeferredLine>('SUB_CLASS_LEVEL'),
              DeferredLine(source, lstLine.substring(18)));
        }
      }
      return cls;
    }

    // Class level line: the first field is a level number, or
    // N:REPEATLEVEL:M (Java parseFullClassLevelLine).
    final rlLoc = firstToken.indexOf(':REPEATLEVEL:');
    final levelNum = int.tryParse(rlLoc == -1 ? firstToken : firstToken.substring(0, rlLoc));
    if (levelNum != null) {
      final cls = target ?? _currentClass;
      if (cls != null) {
        _parseFullClassLevelLine(context, source, cls, firstToken, fields.sublist(1));
      }
      return _currentClass; // keep current class as target for subsequent level lines
    }

    // New class (or .MOD of existing) — first field is class name.
    // The LST format uses "CLASS:Bard" as the first token; strip the prefix.
    final isMod = firstToken.toUpperCase().endsWith('.MOD');
    String className = isMod
        ? firstToken.substring(0, firstToken.length - 4)
        : firstToken;
    if (className.toUpperCase().startsWith('CLASS:')) {
      className = className.substring(6).trim();
    }

    // Java parseClassLine: a CLASS: line makes a new class, unless its name
    // is the key of the class being read (a continuation line). The class
    // being read is completed first (stored under its KEY, or forgotten if
    // excluded or a duplicate). A `.MOD` line (from performMod) works on the
    // class it names. Before FP-54 a line was merged into any class already
    // registered under its name, and only the last class of a file was
    // completed.
    PCClass pcClass;
    if (isMod) {
      final found = getObjectKeyed(context, className);
      if (found == null) return target;
      pcClass = found;
    } else if (target != null && className == target.getKeyName()) {
      pcClass = target;
    } else {
      if (target != null) completeObject(context, source, target);
      pcClass = PCClass()
        ..setName(className)
        ..setSourceURI(source.getURI().toString())
        ..putObject(CDOMObjectKey.sourceCampaign, source.getCampaign());
      addStatefulInformation(pcClass); // Java: the file's SOURCE information
      context.getReferenceContext().register(pcClass);
    }

    _currentClass = pcClass;
    _parseLineIntoClass(context, pcClass, source, restOfLine);
    return pcClass;
  }

  /// Java parseFullClassLevelLine: [lineIdentifier] is `N` or
  /// `N:REPEATLEVEL:<repeat>`. Level 0 lines are class lines (PCGen 5.14).
  void _parseFullClassLevelLine(LoadContext context, SourceEntry source, PCClass pcClass,
      String lineIdentifier, List<String> fields) {
    final rlLoc = lineIdentifier.indexOf(':REPEATLEVEL:');
    final thisLevel = rlLoc == -1 ? lineIdentifier : lineIdentifier.substring(0, rlLoc);
    final repeatTag = rlLoc == -1 ? null : lineIdentifier.substring(rlLoc + 13);
    final iLevel = int.tryParse(thisLevel);
    if (iLevel == null) {
      PCGenLogging.errorPrint("Expected a level value, but got '$lineIdentifier' instead (as a level line in "
          '${pcClass.getKeyName()}) in source ${source.getURI()}');
      return;
    }
    if (iLevel == 0) {
      _parseLineIntoClass(context, pcClass, source, fields.join('\t'));
    } else if (iLevel > 0) {
      _parseLevelLine(context, source, pcClass, iLevel, fields);
      if (repeatTag != null) _parseRepeatClassLevel(context, source, pcClass, iLevel, repeatTag, fields);
    } else {
      PCGenLogging.errorPrint('Invalid Level Identifier: $thisLevel for ${pcClass.getDisplayName()}. '
          'Value must be greater than zero');
    }
  }

  /// Java parseRepeatClassLevel: `REPEATLEVEL:increment[|[SKIP=]consecutive][|[MAX=]max]`.
  /// The line applies again every `increment` levels up to the max level
  /// (MAXLEVEL, else 100); with `consecutive` = n, every (n+1)th time is
  /// skipped.
  void _parseRepeatClassLevel(
      LoadContext context, SourceEntry source, PCClass pcClass, int iLevel, String colString, List<String> fields) {
    final parts = colString.split('|').where((p) => p.isNotEmpty).toList();
    final tokenCount = parts.length;
    var lvlIncrement = 1000;
    var consecutive = 0;
    var maxLevel = 100;
    final limit = pcClass.getInt(IntegerKey.levelLimit);
    if (limit != null && limit != Constants.noLevelLimit) maxLevel = limit;
    var i = 0;
    if (tokenCount > 0) {
      final v = int.tryParse(parts[i++]);
      if (v == null) {
        PCGenLogging.errorPrint("Non-Numeric Level Increment info '$colString' in ${source.getURI()}");
      } else {
        lvlIncrement = v;
      }
    }
    var oldSyntax = false;
    if (tokenCount > 1) {
      var consumed = false;
      var tokenTwo = parts[i++];
      if (tokenTwo.startsWith('SKIP=')) {
        tokenTwo = tokenTwo.substring(5);
      } else if (tokenTwo.startsWith('MAX=')) {
        if (tokenCount > 2) {
          PCGenLogging.errorPrint(
              'MAX= cannot be followed by another item in REPEATLEVEL.  SKIP= must appear before MAX=');
        }
        final v = int.tryParse(tokenTwo.substring(4));
        if (v == null) {
          PCGenLogging.errorPrint("Non-Numeric Max Level info MAX='$maxLevel' in ${source.getURI()}");
        } else {
          maxLevel = v;
        }
        consumed = true;
      } else {
        oldSyntax = true;
      }
      if (!consumed) {
        final v = int.tryParse(tokenTwo);
        if (v == null) {
          PCGenLogging.errorPrint("Non-Numeric Consecutive Level info '$colString' in ${source.getURI()}");
        } else {
          consecutive = v;
        }
      }
    }
    if (tokenCount > 2) {
      final tokenThree = parts[i];
      final maxString = !oldSyntax && tokenThree.startsWith('MAX=') ? tokenThree.substring(4) : tokenThree;
      final v = int.tryParse(maxString);
      if (v == null) {
        PCGenLogging.errorPrint("Non-Numeric Max Level info '$colString' in ${source.getURI()}");
      } else {
        maxLevel = v;
      }
    }
    if (lvlIncrement <= 0) return; // Java would loop for ever
    var count = consecutive - 1; // the first one is already applied
    for (var lvl = iLevel + lvlIncrement; lvl <= maxLevel; lvl += lvlIncrement) {
      if (consecutive == 0 || count != 0) _parseLevelLine(context, source, pcClass, lvl, fields);
      if (consecutive != 0) {
        if (count == 0) {
          count = consecutive;
        } else {
          --count;
        }
      }
    }
  }

  /// Java loadSubLines, called once all classes (and everything after them)
  /// are loaded: each SubClass takes a copy of its class's levels, then its
  /// own SUBCLASSLEVEL lines; each SubstitutionClass reads its
  /// SUBSTITUTIONLEVEL lines.
  void loadSubLines(LoadContext context) {
    final all = context.getReferenceContext().getAllConstructed<PCClass>(PCClass);
    for (final cl in all) {
      final subClasses = cl.getListFor<SubClass>(ListKey.getConstant<SubClass>('SUB_CLASS'));
      if (subClasses != null) {
        for (final sc in subClasses) {
          sc.copyLevelsFrom(cl);
          _processSubLevelLines(context, sc);
        }
      }
      final substClasses =
          cl.getListFor<SubstitutionClass>(ListKey.getConstant<SubstitutionClass>('SUBSTITUTION_CLASS'));
      if (substClasses != null) {
        for (final sc in substClasses) {
          _processSubLevelLines(context, sc);
        }
      }
    }
  }

  void _processSubLevelLines(LoadContext context, PCClass sc) {
    for (final dl in sc.getSafeListFor<DeferredLine>(ListKey.getConstant<DeferredLine>('SUB_CLASS_LEVEL'))) {
      context.setSourceURI(dl.source.getURI());
      final fields = dl.lstLine.split('\t');
      _parseFullClassLevelLine(context, dl.source, sc, fields.first.trim(), fields.sublist(1));
    }
  }

  /// Parse a numbered class-level line (e.g. "1\tCAST:0,1\tKNOWN:4,2\tABILITY:...").
  /// FP-39 (Java parseClassLevelLine): every token of a level line goes onto
  /// that level's object ([PCClass.getOriginalClassLevel], Java's
  /// PCClassLevel) through the normal token path, as on any other object;
  /// the level-only tokens (CAST, KNOWN, SPECIALTYKNOWN, DONOTADD) are kept
  /// by the class. The class-wide copies below stay for what reads them
  /// today; FP-40 moves the readers onto the levels.
  void _parseLevelLine(LoadContext context, SourceEntry source, PCClass pcClass, int level, List<String> fields) {
    final levelObj = pcClass.getOriginalClassLevel(level);
    for (final field in fields) {
      final tok = field.trim();
      if (tok.isEmpty) continue;
      final (tag, value) = LstUtils.splitToken(tok);
      if (tag.toUpperCase() == 'WEAPONBONUS') {
        // FP-167a: WEAPONBONUS is a class token (Java pcclass
        // WeaponbonusToken). On a level line Java's ClassWrappedToken puts it
        // on the class when the level is 1 and fails it on any other level,
        // so the class has the bonus weapon choice its PCG lines restore
        // (3e Bard). Before, it went on the level object.
        // Each item is its own entry, refused as GenericLoader's (FP-143).
        final wp = value.split('|');
        if (level == 1 && !wp.any((t) => t.isEmpty) && !(wp.contains('ALL') && wp.length > 1)) {
          for (final t in wp) {
            pcClass.addToListFor(ListKey.getConstant<String>('WEAPON_BONUS_LIST'), t);
          }
        }
        continue;
      }
      if (!_levelOnlyTokens.contains(tag.toUpperCase())) {
        _levelLoader.processToken(context, levelObj, source, tok);
      }
      switch (tag.toUpperCase()) {
        case 'SAB': {
          // FP-74: a level line's SAB counts from that level on (Java keeps
          // it on the PCClassLevel). Before, it went on the class itself.
          final sab = SpecialAbility.parseSab(value);
          if (sab.error != null) break;
          final key = ListKey.getConstant<SpecialAbility>('LEVEL_SAB');
          if (sab.clear) {
            final keep = pcClass.getSafeListFor(key).where((s) => s.classLevel != level).toList();
            pcClass.removeListFor(key);
            for (final s in keep) {
              pcClass.addToListFor(key, s);
            }
          }
          final sa = sab.sa;
          if (sa != null) pcClass.addToListFor(key, sa..classLevel = level);
          break;
        }
        case 'CAST':
          // CAST:0,2,1 — slots per spell level (SL0, SL1, SL2…) at this class level
          final slots = value.split(',').map((s) => int.tryParse(s.trim()) ?? 0).toList();
          pcClass.setCastSlots(level, slots);
          break;
        case 'KNOWN':
          // KNOWN:4,2 — spells known per spell level at this class level
          final known = value.split(',').map((s) => int.tryParse(s.trim()) ?? 0).toList();
          pcClass.setKnownSlots(level, known);
          break;
        case 'ABILITY':
          // ABILITY:<category>|<nature>|<item>|...[|PRExxx...] (Java
          // AbilityLst): every item is stored with its level (FP-50: before,
          // only the first key of an AUTOMATIC token was kept). The AUTOMATIC
          // keys are level abilities; class levels do not judge the token's
          // PRExxx yet, so with PRExxx only the first key is granted, as before.
          final abTok = parseAbilityToken(value);
          if (abTok == null) break;
          // FP-143 part 2 review N2: `.CLEAR` / `.CLEAR.<item>` as Java
          // AbilityLst on this level's object (Java's PCClassLevel): the
          // entries of the category and nature this level has so far (a .MOD
          // of the class included), not another level's. Before, they were
          // kept as ability keys and cleared nothing.
          if (!abilityClearsValid(abTok)) break;
          final levelKey = ListKey.getConstant<String>('LEVEL_ABILITY_TOKEN_ENTRIES');
          for (final i in abTok.items) {
            if (i == '.CLEAR' || i.startsWith('.CLEAR.')) {
              final item = i == '.CLEAR' ? null : i.substring(7);
              bool drop(String e) {
                final f = e.split('|');
                return f.length >= 4 && f[0] == '$level' && f[1] == abTok.category && f[2] == abTok.nature &&
                    (item == null || f[3] == item);
              }
              final all = [...pcClass.getSafeListFor(levelKey)];
              if (all.any(drop)) {
                pcClass.removeListFor(levelKey);
                for (final e in all) {
                  if (!drop(e)) pcClass.addToListFor(levelKey, e);
                }
              }
              continue;
            }
            pcClass.addToListFor(levelKey, '$level|${[abTok.category, abTok.nature, i, ...abTok.prereqs].join('|')}');
          }
          // FP-39: the first-key store (addLevelAbility, FP-50 N2) is gone;
          // nothing read it since FP-79's walk reads every entry above.
          break;
        case 'ADD': {
          final vUp = value.toUpperCase();
          if (vUp.startsWith('SPELLCASTER|') || vUp == 'SPELLCASTER') {
            final pipeIdx = value.indexOf('|');
            final type = pipeIdx >= 0 ? value.substring(pipeIdx + 1).trim() : 'ANY';
            pcClass.addSpellcasterAdvancement(level, type);
          } else if (vUp.startsWith('ABILITY|')) {
            // ADD:ABILITY|Category|Type|Name — grants an ability at this level
            // Store as a level ability so rebuildBonuses can pick it up
            final parts = value.split('|');
            if (parts.length >= 3) {
              final abilityType = parts[1].trim().toUpperCase();
              if (abilityType == 'FEAT') {
                // Virtual/automatic feat grants — store like ABILITY:FEAT|AUTOMATIC|Name
                final nameIdx = parts.indexWhere((p) => !p.toUpperCase().startsWith('TYPE=') && p.toUpperCase() != 'FEAT' && p.toUpperCase() != 'VIRTUAL' && p.toUpperCase() != 'AUTOMATIC');
                if (nameIdx >= 0) pcClass.addLevelAbility(level, parts[nameIdx].trim(), 'FEAT');
              } else {
                try { pcClass.addToListFor(ListKey.getConstant<String>('ADD_ABILITIES'), value); } catch (_) {}
              }
            }
          } else if (vUp.startsWith('CLASSSKILLS|') || vUp.startsWith('LANGUAGE|')) {
            // Skill point grants and language choices — no sheet impact
          }
          // FP-39: every other ADD is on the level object (the generic ADD).
          break;
        }
        case 'BONUS':
          // FP-40: only on the level object (above); the character counts it
          // from this level (PCClass.listUpTo). Before, it was also on the
          // class, so it counted from level 1.
          break;
        case 'DEFINE':
          // FP-65: a level line's DEFINE counts from that level (Java puts it
          // on the PCClassLevel); before, it counted from level 1.
          final pipeIdx = value.indexOf('|');
          if (pipeIdx > 0) {
            try {
              pcClass.addToListFor(ListKey.getConstant<String>('LEVEL_VAR_DEFINES'),
                  '$level|${value.substring(0, pipeIdx).trim()}|${value.substring(pipeIdx + 1).trim()}');
            } catch (_) {}
          }
          break;
        case 'AUTO':
          // FP-40: only on the level object (the generic AUTO), so the
          // character has it from this level (PCClass.levelsUpTo). Before,
          // it was also copied onto the class and counted from level 1.
          break;
        case 'DONOTADD':
          // FP-170a: Java DonotaddToken (pcclass/level): HITDIE and
          // SKILLPOINTS, separated by '|' (its separator(); case as written),
          // put DONTADD_HITDIE / DONTADD_SKILLPOINTS on the level object. Any
          // other value (an empty one too, so a leading, trailing or doubled
          // '|', as AbstractTokenWithSeparator) fails the whole token. Before,
          // dropped.
          {
            final parts = value.split('|');
            if (parts.any((s) => s != 'HITDIE' && s != 'SKILLPOINTS')) break;
            for (final s in parts) {
              levelObj.putObject(CDOMObjectKey.getConstant<dynamic>(s == 'HITDIE' ? 'DONTADD_HITDIE' : 'DONTADD_SKILLPOINTS'), true);
            }
          }
          break;
        // FP-165b: SPELLLEVEL is Java's global SpelllevelLst on this level's
        // object (above, through the generic token path); the facade reads it
        // from that level on. The raw class-wide copy SPELL_LEVEL_ADDS was
        // read nowhere and is gone.
        // FP-166: SPELLKNOWN likewise (Java SpellknownLst on the level's
        // object, above); the raw copy SPELL_KNOWN_ADDS was read nowhere.
        case 'SPELLLIST':
          // SPELLLIST:N|ClassName|DOMAIN.X — composite spell list references.
          try { pcClass.addToListFor(ListKey.getConstant<String>('SPELL_LIST_REFS'), value); } catch (_) {}
          break;
        case 'SPECIALTYKNOWN':
          // SPECIALTYKNOWN:N,N,... — specialty spells known per spell level.
          // FP-143 part 4: Java SpecialtyknownToken: on this class level only
          // (before: class-wide), the token replaces the level's list; parts
          // split at commas outside (); a whole number below 0 fails the
          // token, as does a bad comma (an empty part).
          {
            final parts = <String>[];
            var depth = 0, start = 0;
            for (var i = 0; i < value.length; i++) {
              final ch = value[i];
              if (ch == '(') depth++;
              if (ch == ')' && depth > 0) depth--;
              if (ch == ',' && depth == 0) {
                parts.add(value.substring(start, i));
                start = i + 1;
              }
            }
            parts.add(value.substring(start));
            if (parts.any((t) => t.isEmpty || (int.tryParse(t) ?? 0) < 0)) break;
            pcClass.setSpecialtyKnown(level, parts);
          }
          break;
        case 'DOMAIN':
          // FP-146: Java DomainToken on the class level: granted at that
          // level (DomainApplication.addDomainsUpToLevel), with its PREs.
          applyClassDomainToken(pcClass, value, level);
          break;
        case 'PREPCLEVEL':
          // PREPCLEVEL:MIN=N — class features at this level require minimum total level N.
          // Store as a level prerequisite so we can filter features for epic characters.
          try { pcClass.addToListFor(ListKey.getConstant<String>('LEVEL_PREREQS'), '$level:$value'); } catch (_) {}
          break;
        case 'VISION':
          // VISION:Blindsight (N') — class level grants special sight. Store for future display.
          try { pcClass.addToListFor(ListKey.getConstant<String>('LEVEL_VISION'), '$level:$value'); } catch (_) {}
          break;
        case 'TEMPLATE':
          // TEMPLATE:Name — class level applies a template to the character.
          try { pcClass.addToListFor(ListKey.getConstant<String>('LEVEL_TEMPLATES'), '$level:$value'); } catch (_) {}
          break;
        case 'UDAM':
          // UDAM:1d4,1d6,... — unarmed damage progression table by size category.
          // FP-143 part 4: Java UdamLst on a PCClassLevel: .CLEAR removes the
          // class's and every level's UNARMED_DAMAGE.
          if (value == '.CLEAR') {
            pcClass.removeString(StringKey.damage);
            pcClass.removeListFor(ListKey.getConstant<String>('UDAM_TABLE'));
            break;
          }
          try { pcClass.addToListFor(ListKey.getConstant<String>('UDAM_TABLE'), value); } catch (_) {}
          break;
        case 'PROHIBITSPELL':
          // PROHIBITSPELL:ALIGNMENT.X|PREALIGN:... — alignment-based spell prohibition.
          try { pcClass.addToListFor(ListKey.getConstant<String>('PROHIBIT_SPELLS'), value); } catch (_) {}
          break;
        case 'UMULT':
        case 'EXCHANGELEVEL':
        case 'PRECAMPAIGN':
          // Minor/epic gating tokens — store generically; no sheet impact for non-epic
          try { pcClass.addToListFor(ListKey.getConstant<String>('EXTRA_LEVEL_TOKENS'), '$tag:$value'); } catch (_) {}
          break;
        case 'ADDDOMAINS':
          // FP-146: Java AdddomainsToken: widens the Domain tab's choice list.
          applyAddDomainsToken(pcClass, value, level);
          break;
        case 'SPELLS':
        case 'DR':
          // FP-39: on the level object (the generic SPELLS / DR), as they are
          // on any other object; what they do is FP-3 item 14. Before, kept
          // raw here and reported as "stored raw, not used".
          break;
        default:
          // FP-39: the token is on the level object (the normal token path),
          // so it is no longer dropped (SAB, SR, MOVE, CSKILL, KIT, ...).
          break;
      }
    }
  }

  /// The tokens that belong to the class's own per-level tables, not to the
  /// level object (Java's pcclass/level tokens kept by this loader).
  static const _levelOnlyTokens = {'CAST', 'KNOWN', 'SPECIALTYKNOWN', 'DONOTADD'};

  /// The normal token path, for a level object (FP-39).
  static final _levelLoader = GenericLoader<PCClassLevel>(() => PCClassLevel());

  void _parseLineIntoClass(
      LoadContext context, PCClass pcClass, SourceEntry source, String restOfLine) {
    if (restOfLine.isEmpty) return;
    final tokens = restOfLine.split('\t');
    for (final token in tokens) {
      final tok = token.trim();
      if (tok.isEmpty) continue;
      if (!_parseToken(context, pcClass, source, tok)) {
        // Delegate unhandled tokens to GenericLoader (BONUS, PRE, CHOOSE, AUTO, etc.)
        processToken(context, pcClass, source, tok);
      }
    }
  }

  /// Returns true if the token was handled by PCClassLoader, false to
  /// delegate to GenericLoader.processToken (PRE, CHOOSE, AUTO, etc.).
  bool _parseToken(LoadContext context, PCClass pcClass, SourceEntry source, String token) {
    final (tag, value) = LstUtils.splitToken(token);
    if (value.isEmpty) return true; // empty value — consume silently
    switch (tag.toUpperCase()) {
      case 'HD':
        pcClass.putString(StringKey.hdFormula, value);
        return true;
      case 'TYPE':
        GenericLoader.applyTypeToken(pcClass, value); // FP-143: Java TypeLst
        return true;
      case 'DESC':
        GenericLoader.applyDescToken(pcClass, value); // FP-143: Java DescLst
        return true;
      case 'SOURCELONG':
        pcClass.putString(StringKey.sourceLong, value);
        return true;
      case 'SOURCESHORT':
        pcClass.putString(StringKey.sourceShort, value);
        return true;
      case 'SOURCEWEB':
        pcClass.putString(StringKey.sourceWeb, value);
        return true;
      case 'SOURCEPAGE':
        try { pcClass.putString(StringKey.sourcePage, value); } catch (_) {}
        return true;
      case 'STARTSKILLPTS':
        GenericLoader.applyStartSkillPts(pcClass, value); // FP-143 part 4: Java StartskillptsToken
        return true;
      case 'MONSKILL':
      case 'MONNONSKILLHD':
        // FP-143 part 4: Java pcclass MonskillToken / MonnonskillhdToken: a
        // BONUS:MONSKILLPTS|NUMBER|x (with PRELEVELMAX:1) or
        // BONUS:MONNONSKILLHD|NUMBER|x added to the class's bonuses; each
        // token adds one, so they stack. A value that makes no bonus fails
        // the token. Before, both were kept unread.
        {
          final text = tag.toUpperCase() == 'MONSKILL' ? 'MONSKILLPTS|NUMBER|$value|PRELEVELMAX:1' : 'MONNONSKILLHD|NUMBER|$value';
          final parsed = value.isEmpty ? null : ParsedBonus.parse(text);
          if (parsed != null) {
            pcClass.addToListFor(ListKey.getConstant<ParsedBonus>('PARSED_BONUS'), parsed);
          }
        }
        return true;
      case 'CSKILL':
        GenericLoader.applySkillCostToken(pcClass, 'CSKILL', 'CLASS_SKILLS', value); // FP-143: Java CskillLst
        try { pcClass.putString(StringKey.listtype, value); } catch (_) {}
        return true;
      case 'OUTPUTNAME':
        pcClass.putString(StringKey.outputName, value);
        return true;
      case 'SORTKEY':
        pcClass.putString(StringKey.sortKey, value);
        return true;
      case 'KEY':
        try { pcClass.setKeyName(value); } catch (_) {}
        return true;
      case 'FACT':
        final pipeIdx = value.indexOf('|');
        if (pipeIdx > 0) {
          final factName = value.substring(0, pipeIdx);
          final factVal  = value.substring(pipeIdx + 1);
          switch (factName.toUpperCase()) {
            case 'CLASSTYPE':
              pcClass.putString(StringKey.classType, factVal);
            case 'ABB':
              pcClass.putString(StringKey.abbKr, factVal);
            case 'SPELLTYPE':
              // Stored for spell type filtering (Arcane/Divine/Psychic)
              try { pcClass.addToListFor(ListKey.getConstant<String>('SPELL_TYPE'), factVal); } catch (_) {}
            default:
              // ignore: avoid_print
              print('PCGen STUB: class FACT $factName=$factVal (not yet stored)');
          }
        }
        return true;
      case 'ROLE':
        if (pcClass.getString(StringKey.description) == null) {
          pcClass.putString(StringKey.description, 'Role: $value');
        }
        return true;
      case 'BONUS':
        final parsed = ParsedBonus.parse(value);
        if (parsed != null) {
          try { pcClass.addToListFor(ListKey.getConstant<ParsedBonus>('PARSED_BONUS'), parsed); } catch (_) {}
        }
        // Legacy BAB / save type detection.
        final parts = value.split('|');
        if (parts.length >= 3) {
          final bonusType = parts[0].toUpperCase();
          if (bonusType == 'COMBAT' && parts[1].toUpperCase() == 'BASEAB') {
            final formula = parts[2].toLowerCase();
            String babType;
            if (!formula.contains('*') && !formula.contains('/') &&
                !formula.contains('.') && formula.contains('cl')) {
              babType = 'Full';
            } else if (formula.contains('3/4') || formula.contains('.75')) {
              babType = 'ThreeQuarters';
            } else if (formula.contains('/2') || formula.contains('.5')) {
              babType = 'Half';
            } else {
              babType = 'ThreeQuarters';
            }
            if (pcClass.getString(StringKey.masterBabFormula) == null) {
              pcClass.putString(StringKey.masterBabFormula, babType);
            }
          } else if (bonusType == 'CHECKS' || bonusType == 'SAVE') {
            final formula  = parts[2].toLowerCase();
            // FP-68: every save the bonus names. Before, only the first of
            // `BASE.Fortitude,BASE.Will` was kept, so a Cleric's Will (and a
            // Monk's Reflex and Will) showed and counted as Poor.
            for (final saveKey in saveKeysOf(parts[1])) {
              final isGood = formula.contains('/2') || formula.contains('*.5') ||
                  formula.contains('*0.5') || formula.contains('+2');
              final type = isGood ? 'Good' : 'Poor';
              final existing = pcClass.getString(StringKey.masterCheckFormula) ?? '';
              if (!existing.contains(saveKey)) {
                pcClass.putString(StringKey.masterCheckFormula,
                    existing.isEmpty ? '$saveKey:$type' : '$existing,$saveKey:$type');
              }
            }
          }
        }
        return true;
      case 'SPELLSTAT':
        try { pcClass.putString(StringKey.spellStat, value); } catch (_) {}
        return true;
      case 'MEMORIZE':
        try { pcClass.putObject(CDOMObjectKey.getConstant<bool>('MEMORIZE'), value.toUpperCase() == 'YES'); } catch (_) {}
        return true;
      case 'SPELLBOOK':
        try { pcClass.putObject(CDOMObjectKey.getConstant<bool>('SPELLBOOK'), value.toUpperCase() == 'YES'); } catch (_) {}
        return true;
      case 'LANGBONUS':
        applyLangBonus(pcClass, value);
        return true;
      case 'CAST':
      case 'KNOWN':
        return true; // level-line tokens; handled by _parseLevelLine
      case 'KNOWNSPELLS':
        // FP-89: Java's KnownspellsToken: each `|` part is a filter
        // (`LEVEL=n`, a spell, `TYPE=x` or ALL, joined by `,`); the tokens
        // add up, `.CLEARALL` first empties the list. Before, one string,
        // the last token's, that nothing read.
        final key = ListKey.getConstant<String>('KNOWN_SPELL_FILTERS');
        for (final f in value.split('|')) {
          if (f == '.CLEARALL') {
            pcClass.removeListFor(key);
          } else if (f.isNotEmpty) {
            pcClass.addToListFor(key, f);
          }
        }
        return true;
      case 'KNOWNSPELLSFROMSPECIALTY':
        // FP-89: a specialist's extra slot per spell level (the "+1" of
        // SPELLLISTCAST), as Java's IntegerKey.KNOWN_SPELLS_FROM_SPECIALTY.
        final n = int.tryParse(value.trim());
        if (n != null) pcClass.putInt(IntegerKey.knownSpellsFromSpecialty, n);
        return true;
      case 'VISIBLE':
        try { pcClass.putObject(CDOMObjectKey.getConstant<String>('VISIBLE'), value.trim().toUpperCase()); } catch (_) {}
        return true;
      // DOMAIN and ADDDOMAINS on a class line: Java reads a level 0 line
      // (`0<tab>DOMAIN:...`) as a class line; stored as the level-line cases.
      case 'DOMAIN':
        applyClassDomainToken(pcClass, value, 0); // FP-146
        return true;
      case 'ADDDOMAINS':
        applyAddDomainsToken(pcClass, value, 0); // FP-146
        return true;
      case 'ISMONSTER':
        // Java IsmonsterToken: ObjectKey.IS_MONSTER (FP-132 R2).
        if (value.isNotEmpty) pcClass.isMonsterFlag = value.toUpperCase().startsWith('Y');
        return true;
      case 'MAXLEVEL':
        // Java MaxlevelToken: LEVEL_LIMIT, NOLIMIT as NO_LEVEL_LIMIT.
        final lim = value.toUpperCase() == 'NOLIMIT' ? Constants.noLevelLimit : int.tryParse(value);
        if (lim != null && (lim > 0 || lim == Constants.noLevelLimit)) {
          pcClass.putInt(IntegerKey.levelLimit, lim);
        }
        return true;
      case 'ATTACKCYCLE':
        // ATTACKCYCLE:5|5|2 — non-standard attack progression (Monk).
        // Store as a pipe-joined string for the sheet to interpret.
        // FP-143 part 4: Java AttackcycleToken: type|cycle pairs, each put in
        // MapKey.ATTACK_CYCLE, so a type from an earlier token stays and the
        // same type is replaced. An odd count, an empty part, a type that is
        // not BAB, RAB or UAB as written (AttackType.getAttackInstance; GAB,
        // the grapple type, is refused), or a cycle that is not a whole number
        // above 0 fails the whole token.
        // Before, each token replaced the text.
        {
          // (An empty part fails as a type or a number, so a bad '|' needs no
          // check of its own.)
          final parts = value.split('|');
          if (parts.length.isOdd) return true;
          for (var i = 0; i + 1 < parts.length; i += 2) {
            if (!const {'BAB', 'RAB', 'UAB'}.contains(parts[i])) return true;
            final n = RegExp(r'^[+-]?[0-9]+$').hasMatch(parts[i + 1]) ? int.tryParse(parts[i + 1]) : null;
            if (n == null || n <= 0) return true;
          }
          final old = (pcClass.getString(StringKey.attackCycle) ?? '').split('|');
          final cycles = <String, String>{
            for (var i = 0; i + 1 < old.length; i += 2) old[i]: old[i + 1],
          };
          for (var i = 0; i + 1 < parts.length; i += 2) {
            cycles[parts[i]] = parts[i + 1];
          }
          try {
            pcClass.putString(StringKey.attackCycle, [for (final e in cycles.entries) '${e.key}|${e.value}'].join('|'));
          } catch (_) {}
        }
        return true;
      case 'BONUSSPELLSTAT':
        // Which stat governs bonus spell slots (default is primary spellcasting stat).
        try { pcClass.putString(StringKey.bonusSpellStat, value.toUpperCase()); } catch (_) {}
        return true;
      case 'MODTOSKILLS':
        // MODTOSKILLS:YES — monster classes apply stat mod to skill points.
        try { pcClass.putObject(CDOMObjectKey.getConstant<bool>('MOD_TO_SKILLS'),
            value.toUpperCase() == 'YES'); } catch (_) {}
        return true;
      case 'CASTERLEVEL':
        // CASTERLEVEL:ClassName — prestige class adds caster levels to another class.
        // Store as "CASTERLEVEL:ClassName" for use in getCasterLevel().
        try { pcClass.addToListFor(ListKey.getConstant<String>('CASTERLEVEL_GRANTS'), value); } catch (_) {}
        return true;
      case 'ADD':
        // ADD:SPELLCASTER|TYPE at the class header — marks this class as a spellcaster
        // of TYPE for prestige class qualification; store as class type annotation.
        if (value.toUpperCase().startsWith('SPELLCASTER')) {
          final pipeIdx = value.indexOf('|');
          final type = pipeIdx >= 0 ? value.substring(pipeIdx + 1).trim() : 'ANY';
          try { pcClass.addToListFor(ListKey.getConstant<String>('SPELLCASTER_TYPE'), type); } catch (_) {}
          return true;
        }
        return false; // other ADD types go to GenericLoader
      case 'EXCLASS':
      case 'INTMOD':
      case 'SUBCLASS':
      case 'SUBCLASSLEVEL':
      case 'SUBSTITUTIONLEVEL':
      case 'CHOICE':
      case 'ITEMCREATE':
      case 'UMULT':
      case 'UDAM':
      case 'PREALIGN': // handled via isPrereqToken but class-specific; fall to generic
        return false; // let GenericLoader handle PRE tokens including PREALIGN
      case 'DEFINE':
        final pipeIdx2 = value.indexOf('|');
        if (pipeIdx2 > 0) {
          try {
            pcClass.addToListFor(
              ListKey.getConstant<String>('VAR_DEFINES'),
              '${value.substring(0, pipeIdx2).trim()}|${value.substring(pipeIdx2 + 1).trim()}');
          } catch (_) {}
        }
        return true;
      case 'PROHIBITSPELL':
      case 'SPELLTYPE':
      case 'DR':
      case 'SR':
      case 'TEMPLATE':
      case 'WEAPONBONUS':
      case 'XTRASKILLPTSPERLVL':
        return false; // let GenericLoader handle these
      default:
        return false; // delegate to GenericLoader
    }
  }

  /// Java PCClassLoader.getObjectKeyed: `CLASS:` is taken off the key.
  @override
  PCClass? getObjectKeyed(LoadContext context, String key) =>
      super.getObjectKeyed(context, key.startsWith('CLASS:') ? key.substring(6) : key);
}
