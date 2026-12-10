// Copyright 2001 (C) Greg Bingleman <byngl@hotmail.com>
// Copyright 2008 (C) Tom Parker <thpr@users.sourceforge.net>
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

// Translation of pcgen.persistence.lst.KitLoader, with the kit sub-line
// dispatch of pcgen.rules.persistence.CDOMKitLoader / CDOMSubLineLoader and
// the token parsers of plugin.lsttokens.kit (FP-18).

import 'package:flutter/foundation.dart' show kDebugMode, visibleForTesting;
import 'package:flutter_pcgen/src/base/logging/pcgen_logging.dart';
import 'package:flutter_pcgen/src/cdom/base/basic_class_identity.dart';
import 'package:flutter_pcgen/src/cdom/base/cdom_reference.dart';
import 'package:flutter_pcgen/src/cdom/base/formula_factory.dart';
import 'package:flutter_pcgen/src/cdom/base/loadable.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/kit_apply.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/reference/cdom_simple_single_ref.dart';
import 'package:flutter_pcgen/src/cdom/reference/cdom_single_ref.dart';
import 'package:flutter_pcgen/src/cdom/reference/cdom_type_ref.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/deity.dart';
import 'package:flutter_pcgen/src/core/domain.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/core/equipment_modifier.dart';
import 'package:flutter_pcgen/src/core/kit.dart';
import 'package:flutter_pcgen/src/core/kitdata/kit_task_data.dart';
import 'package:flutter_pcgen/src/core/language.dart';
import 'package:flutter_pcgen/src/core/pc_alignment.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/pc_stat.dart';
import 'package:flutter_pcgen/src/core/pc_template.dart';
import 'package:flutter_pcgen/src/core/race.dart';
import 'package:flutter_pcgen/src/core/size_adjustment.dart';
import 'package:flutter_pcgen/src/core/skill.dart';
import 'package:flutter_pcgen/src/core/spell/spell.dart';
import 'package:flutter_pcgen/src/core/sub_class.dart';
import 'package:flutter_pcgen/src/core/weapon_prof.dart';
import 'package:flutter_pcgen/src/persistence/lst/generic_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/load_drop_report.dart';
import 'package:flutter_pcgen/src/persistence/lst/lst_object_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/source_entry.dart';
import 'package:flutter_pcgen/src/rules/context/load_context.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_pcgen/src/util/enumeration/visibility.dart';

/// Result of one kit token: null is success, [kitTokenUnhandled] means no
/// parser for this token on this kind of line, anything else is Java's error
/// text.
const String kitTokenUnhandled = '\u0000unhandled';

/// Loads Kit objects from LST files.
///
/// A `STARTPACK:` line starts a kit; a `REGION:` line sets the PREREGION
/// that the following kits get; every other line is a kit task (`SKILL:`,
/// `GEAR:`, ...) added to the current kit's KIT_TASKS, as Java.
class KitLoader extends LstObjectFileLoader<Kit> {
  /// STARTPACK tokens that are not kit tokens (TYPE, SOURCEPAGE, PRExxx, ...)
  /// are global tokens, parsed as for any other object.
  final GenericLoader<Kit> _global = GenericLoader<Kit>(Kit.new);

  /// Java's stateful tokens from the last REGION line, added to each kit
  /// that follows in the same file.
  final List<String> _stateful = [];
  String? _statefulUri;

  /// Token names already reported as not handled (one STUB print each).
  static final Set<String> _reportedTokens = {};

  /// Java CDOMKitLoader's line loaders: line prefix to kit task.
  static final Map<String, KitTaskData Function()> _lineTypes = {
    'ALIGN': KitAlignmentData.new,
    'RACE': KitRaceData.new,
    'SKILL': KitSkillData.new,
    'GEAR': KitGearData.new,
    'SPELLS': KitSpellsData.new,
    'STAT': KitStatData.new,
    'PROF': KitProfData.new,
    'FEAT': KitAbilitiesData.new,
    'ABILITY': KitAbilitiesData.new,
    'NAME': KitBioData.new,
    'LEVELABILITY': KitLevelAbilityData.new,
    'CLASS': KitClassData.new,
    'TEMPLATE': KitTemplateData.new,
    'DEITY': KitDeityData.new,
    'KIT': KitKitData.new,
    'TABLE': KitTableData.new,
    'SELECT': KitSelectData.new,
    'GENDER': KitBioData.new,
    'FUNDS': KitFundsData.new,
    'LANGBONUS': KitLangBonusData.new,
    'AGE': KitBioData.new,
  };

  @override
  Kit? parseLine(LoadContext context, Kit? kit, String lstLine, SourceEntry source) {
    final uri = source.getURI();
    if (_statefulUri != uri) {
      _stateful.clear();
      _statefulUri = uri;
    }
    if (lstLine.startsWith('STARTPACK:')) {
      if (kit != null) completeObject(context, source, kit);
      return _parseStartpack(context, lstLine, source);
    }
    if (lstLine.startsWith('REGION:')) {
      _parseRegion(lstLine.substring(7), lstLine, uri);
      return kit;
    }
    _parseSubLine(context, kit, lstLine, uri);
    return kit;
  }

  Kit _parseStartpack(LoadContext context, String line, SourceEntry source) {
    final fields = line.split('\t');
    final first = fields[0];
    final kit = Kit();
    kit.setName(first.substring(first.indexOf(':') + 1));
    kit.putObject(CDOMObjectKey.sourceCampaign, source.getCampaign());
    kit.setSourceURI(source.getURI());
    addStatefulInformation(kit); // Java: the file's SOURCE information
    context.getReferenceContext().register(kit);
    for (final token in _stateful) {
      _startpackToken(context, kit, token, line, source);
    }
    for (int i = 1; i < fields.length; i++) {
      final token = fields[i].trim();
      if (token.isEmpty) continue;
      final cLoc = token.indexOf(':');
      if (cLoc == -1) {
        PCGenLogging.errorPrint("Invalid Token - does not contain a colon: '$token' on line :$line in ${source.getURI()}");
        continue;
      } else if (cLoc == 0) {
        PCGenLogging.errorPrint("Invalid Token - starts with a colon: '$token' on line :$line in ${source.getURI()}");
        continue;
      }
      _startpackToken(context, kit, token, line, source);
    }
    return kit;
  }

  /// The kit tokens of plugin.lsttokens.kit.startpack; any other token is a
  /// global token.
  void _startpackToken(LoadContext context, Kit kit, String token, String line, SourceEntry source) {
    final cLoc = token.indexOf(':');
    final key = token.substring(0, cLoc);
    final value = token.substring(cLoc + 1);
    String? r;
    switch (key) {
      case 'EQUIPBUY':
        r = _qualifiedFormula(key, value, (q) => kit.equipBuy = q);
      case 'TOTALCOST':
        r = _qualifiedFormula(key, value, (q) => kit.totalCost = q);
      case 'APPLY':
        final mode = KitApply.values.where((m) => m.name.toUpperCase() == value).firstOrNull;
        if (mode == null) {
          r = '$key encountered unexpected application type: $value';
        } else {
          kit.applyMode = mode;
        }
      case 'VISIBLE':
        final vis = switch (value) {
          'QUALIFY' => Visibility.qualify,
          'NO' => Visibility.hidden,
          'YES' => Visibility.defaultVisibility,
          _ => null,
        };
        if (vis == null) {
          r = "Can't understand Visibility: $value";
        } else {
          kit.visibility = vis;
        }
      case 'STARTPACK':
        r = null;
      default:
        _global.processToken(context, kit, source, token);
        return;
    }
    if (r != null) PCGenLogging.errorPrint('$r on line :$line in ${source.getURI()}');
  }

  /// EQUIPBUY / TOTALCOST: `formula[|PRExxx...]`.
  static String? _qualifiedFormula(String key, String value, void Function(KitQualifiedFormula) set) {
    if (value.isEmpty) return '$key may not have empty argument';
    final parts = _splitGrouped(value, '|');
    if (_looksLikePrereq(parts.first)) return 'Cannot have only PRExxx subtoken in $key';
    final prereqs = <ParsedPrereq>[];
    for (final p in parts.skip(1)) {
      final pre = _looksLikePrereq(p) ? ParsedPrereq.parse(p) : null;
      if (pre == null) {
        return key == 'EQUIPBUY'
            ? '   (Did you put feats after the PRExxx tags in $key:?)'
            : '   (Did you put total costs after the PRExxx tags in $key:?)';
      }
      prereqs.add(pre);
    }
    set(KitQualifiedFormula(FormulaFactory.getFormulaFor(parts.first), prereqs));
    return null;
  }

  void _parseRegion(String value, String line, String uri) {
    _stateful.clear();
    clearStatefulInformation(); // Java: REGION clears the file's SOURCE information too
    final parts = value.split('\t').where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return;
    if (parts.first.toUpperCase() != 'NONE') _stateful.add('PREREGION:${parts.first}');
    for (final gt in parts.skip(1)) {
      if (gt.indexOf(':') <= 0) {
        PCGenLogging.errorPrint("Invalid Stateful Token: '$gt' on line :$line in $uri");
      } else {
        _stateful.add(gt);
      }
    }
  }

  void _parseSubLine(LoadContext context, Kit? kit, String line, String uri) {
    final sepLoc = line.indexOf('\t');
    final firstToken = sepLoc == -1 ? line : line.substring(0, sepLoc);
    final colonLoc = firstToken.indexOf(':');
    if (colonLoc == -1) {
      PCGenLogging.errorPrint('Unsure what to do with line without a colon in first token: $line in file: $uri');
      LoadDropReport.drop('KIT line', dropTokenName(firstToken));
      return;
    }
    final prefix = firstToken.substring(0, colonLoc);
    final make = _lineTypes[prefix];
    if (make == null) {
      PCGenLogging.errorPrint('Unsure what to do with line with prefix: $prefix.  Line was: $line in file: $uri');
      LoadDropReport.drop('KIT line', prefix);
      return;
    }
    if (kit == null) {
      PCGenLogging.errorPrint('Ignoring line: $line as it appeared before any STARTPACK: line in $uri');
      LoadDropReport.drop('KIT line before STARTPACK', prefix);
      return;
    }
    final task = make();
    task.setSourceURI(uri);
    var added = false;
    final tokens = line.split('\t');
    for (int i = 0; i < tokens.length; i++) {
      final token = tokens[i].trim();
      if (token.isEmpty) continue;
      final cLoc = token.indexOf(':');
      if (cLoc == -1) {
        PCGenLogging.errorPrint('Invalid Token - does not contain a colon: $token');
        continue;
      } else if (cLoc == 0) {
        PCGenLogging.errorPrint('Invalid Token - starts with a colon: $token');
        continue;
      }
      final key = token.substring(0, cLoc);
      final value = token.substring(cLoc + 1);
      if (value.isEmpty) {
        PCGenLogging.errorPrint('Invalid token - key or value missing: $token in line $line');
        continue;
      }
      final r = subToken(context, task, key, value);
      if (r == null) {
        // Java adds the task to the kit, then commits it with the first
        // token that parses; a task whose first token fails is rolled back.
        if (i == 0) {
          kit.addToListFor(ListKey.getConstant<dynamic>('KIT_TASKS'), task);
          added = true;
        }
      } else if (r == kitTokenUnhandled) {
        LoadDropReport.drop('KIT token', key);
        if (kDebugMode && _reportedTokens.add(key)) {
          // ignore: avoid_print
          print('PCGen STUB: KIT token: $key (not implemented)');
        }
      } else {
        PCGenLogging.errorPrint('$r in $uri');
      }
    }
    if (!added) LoadDropReport.drop('KIT line not parsed', prefix);
  }

  /// One token on a kit task: Java's context.processToken on a KitTaskData.
  /// Returns null on success, [kitTokenUnhandled], or Java's error text.
  @visibleForTesting
  static String? subToken(LoadContext context, KitTaskData task, String key, String value) {
    if (_looksLikePrereq(key)) {
      final pre = ParsedPrereq.parse('$key:$value');
      if (pre == null) return kitTokenUnhandled;
      task.addParsedPrereq(pre);
      return null;
    }
    if (key == 'OPTION') return _option(task, value);
    CDOMSingleRef<T> ref<T extends Loadable>(Type t, String k) => _single<T>(t, k);

    switch (task) {
      case KitSkillData s:
        switch (key) {
          case 'SKILL':
            return _eachOf(key, value, '|', (t) {
              final r = _typeOrPrimitive<Skill>(context, Skill, 'Skill', Skill.new, t);
              if (r == null) return 'Invalid skill reference in $key: $value';
              s.addSkill(r);
              return null;
            });
          case 'RANK':
            final d = double.tryParse(value);
            if (d == null) return '$key expected a number: $value';
            if (d < 0) return '$key must be a positive number: $value';
            s.setRank(d);
            return null;
          case 'FREE':
            return _yesNo(key, value, s.setFree);
          case 'COUNT':
            return _positiveInt(key, value, s.setCount);
          case 'SELECTION':
            return _eachOf(key, value, ',', (t) {
              s.addSelection(ref<Language>(Language, t));
              return null;
            });
          case 'CLASS':
            s.setPcclass(ref<PCClass>(PCClass, value));
            return null;
        }
      case KitAbilitiesData a:
        switch (key) {
          case 'ABILITY':
            return _ability(context, a, value);
          case 'FREE':
            return _yesNo(key, value, a.setFree);
          case 'COUNT':
            return _positiveInt(key, value, a.setCount);
        }
      case KitGearData g:
        return _gearToken(context, g, key, value);
      case KitRaceData r:
        if (key == 'RACE') {
          r.setRace(ref<Race>(Race, value));
          return null;
        }
      case KitAlignmentData al:
        if (key == 'ALIGN') {
          return _eachOf(key, value, '|', (t) {
            al.addAlignment(ref<PCAlignment>(PCAlignment, t));
            return null;
          });
        }
      case KitBioData b:
        switch (key) {
          case 'NAME':
            b.setCharacterName(value);
            return null;
          case 'AGE':
            final n = int.tryParse(value);
            if (n == null) return 'Illegal value for AGE: $value';
            b.setCharacterAge(n);
            return null;
          case 'GENDER':
            return _eachOf(key, value, '|', (t) {
              b.addGender(t);
              return null;
            });
        }
      case KitStatData st:
        if (key == 'STAT') {
          return _eachOf(key, value, '|', (t) {
            final eq = t.indexOf('=');
            if (eq == -1) return 'Illegal $key did not have Stat=X format: $value';
            if (eq != t.lastIndexOf('=')) return 'Illegal $key had two equal signs, is not Stat=X format: $value';
            if (eq == 0) return 'Illegal $key had no stat, is not Stat=X format: $value';
            final f = t.substring(eq + 1);
            if (f.isEmpty) return 'Unable to find STAT value: $value';
            st.addStat(ref<PCStat>(PCStat, t.substring(0, eq)), FormulaFactory.getFormulaFor(f));
            return null;
          });
        }
      case KitSpellsData sp:
        switch (key) {
          case 'SPELLS':
            return _spells(context, sp, value);
          case 'COUNT':
            sp.setCount(FormulaFactory.getFormulaFor(value));
            return null;
        }
      case KitProfData p:
        switch (key) {
          case 'PROF':
            return _eachOf(key, value, '|', (t) {
              p.addProficiency(ref<WeaponProf>(WeaponProf, t));
              return null;
            });
          case 'RACIAL':
            return _yesNo(key, value, p.setRacialProf);
          case 'COUNT':
            return _positiveInt(key, value, p.setCount);
        }
      case KitLevelAbilityData la:
        switch (key) {
          case 'LEVELABILITY':
            final eq = value.indexOf('=');
            if (eq == -1) return '$key requires an =: $value';
            if (eq != value.lastIndexOf('=')) return '$key requires a single =: $value';
            if (eq == 0) return '$key requires a class name before =: $value';
            final lvl = int.tryParse(value.substring(eq + 1));
            if (lvl == null) return '$key expected an integer.  Tag must be of the form: $key:<int>';
            if (lvl <= 0) return '$key expected an integer > 0';
            la.setLevel(lvl);
            la.setClass(ref<PCClass>(PCClass, value.substring(0, eq)));
            return null;
          case 'ABILITY':
            if (!value.startsWith('PROMPT:')) return 'Expected $key to start with PROMPT: $value';
            final parts = value.split('|');
            la.setAdd(parts.first);
            for (final c in parts.skip(1)) {
              if (!c.startsWith('CHOICE:')) return 'Expected $key choice string to start with CHOICE: $value';
              la.addChoice(c.substring(7));
            }
            return null;
        }
      case KitClassData c:
        switch (key) {
          case 'CLASS':
            c.setPcclass(ref<PCClass>(PCClass, value));
            return null;
          case 'LEVEL':
            c.setLevel(FormulaFactory.getFormulaFor(value));
            return null;
          case 'SUBCLASS':
            if (c.pcClass == null) return '$key requires a CLASS before it: $value';
            c.setSubClass(ref<SubClass>(SubClass, value));
            return null;
        }
      case KitTemplateData tp:
        if (key == 'TEMPLATE') return _template(context, tp, value);
      case KitDeityData d:
        switch (key) {
          case 'DEITY':
            d.setDeity(ref<Deity>(Deity, value));
            return null;
          case 'DOMAIN':
            return _eachOf(key, value, '|', (t) {
              d.addDomain(ref<Domain>(Domain, t));
              return null;
            });
          case 'COUNT':
            d.setCount(FormulaFactory.getFormulaFor(value));
            return null;
        }
      case KitKitData k:
        if (key == 'KIT') {
          return _eachOf(key, value, '|', (t) {
            k.addKit(ref<Kit>(Kit, t));
            return null;
          });
        }
      case KitTableData tb:
        switch (key) {
          case 'TABLE':
            tb.setTableName(value);
            return null;
          case 'VALUES':
            return _values(context, tb, value);
        }
      case KitSelectData se:
        if (key == 'SELECT') {
          se.setFormula(FormulaFactory.getFormulaFor(value));
          return null;
        }
      case KitFundsData f:
        switch (key) {
          case 'FUNDS':
            f.setName(value);
            return null;
          case 'QTY':
            f.setQuantity(FormulaFactory.getFormulaFor(value));
            return null;
        }
      case KitLangBonusData lb:
        if (key == 'LANGBONUS') {
          return _eachOf(key, value, '|', (t) {
            lb.addLanguage(ref<Language>(Language, t));
            return null;
          });
        }
    }
    return kitTokenUnhandled;
  }

  static String? _gearToken(LoadContext context, KitGearData g, String key, String value) {
    switch (key) {
      case 'GEAR':
        final r = _typeOrPrimitive<Equipment>(context, Equipment, 'Equipment', Equipment.new, value);
        if (r == null) return 'Invalid equipment reference in $key: $value';
        g.setEquipment(r);
        return null;
      case 'QTY':
        g.setQuantity(FormulaFactory.getFormulaFor(value));
        return null;
      case 'SIZE':
        if (value == 'PC') {
          g.setSizeToPC(true);
        } else {
          g.setSize(_single<SizeAdjustment>(SizeAdjustment, value));
        }
        return null;
      case 'LOCATION':
        g.setLocation(value);
        return null;
      case 'MAXCOST':
        return _positiveInt(key, value, g.setMaxCost);
      case 'LOOKUP':
        final parts = _splitGrouped(value, ',');
        if (parts.length < 2) return "Token must contain separator ','";
        if (parts.length > 2) return "Token cannot have more than one separator ','";
        g.loadLookup(parts[0], FormulaFactory.getFormulaFor(parts[1]));
        return null;
      case 'EQMOD':
        for (final name in value.split('.').where((s) => s.isNotEmpty)) {
          if (name.toUpperCase() == 'NONE') return 'Embedded NONE is prohibited in $key';
          final pipeErr = _separatorError(key, name, '|');
          if (pipeErr != null) return pipeErr;
          final parts = name.split('|');
          final modRef = KitEqModRef(_single<EquipmentModifier>(EquipmentModifier, parts.first));
          for (final assoc in parts.skip(1)) {
            if (assoc.contains(']')) {
              if (assoc.contains('[]')) return 'Found empty assocation in $key: $value';
              for (final a in assoc.split(']').where((s) => s.isNotEmpty)) {
                final open = a.indexOf('[');
                if (open == -1) return 'Found close bracket without open bracket in assocation in $key: $value';
                if (open != a.lastIndexOf('[')) {
                  return 'Found open bracket without close bracket in assocation in $key: $value';
                }
              }
            }
            modRef.addChoice(assoc);
          }
          g.addModRef(modRef);
        }
        return null;
    }
    return kitTokenUnhandled;
  }

  /// `OPTION:min[,max][|min[,max]...]` on any kit task.
  static String? _option(KitTaskData task, String value) {
    for (final sub in _splitGrouped(value, '|')) {
      if (sub.isEmpty) return 'OPTION arguments has invalid pipe separator: $value';
      final sepErr = _separatorError('OPTION', sub, ',');
      if (sepErr != null) return sepErr;
      final mm = _splitGrouped(sub, ',');
      if (mm.length > 2) return "Token cannot have more than one separator ','";
      task.setOptionBounds(mm[0], mm.length == 2 ? mm[1] : sub);
    }
    return null;
  }

  /// `ABILITY:CATEGORY=cat|ability[|ability...]`.
  static String? _ability(LoadContext context, KitAbilitiesData a, String value) {
    final pipe = value.indexOf('|');
    if (pipe == -1) {
      return 'No pipe found.  ABILITY token in a Kit requires CATEGORY=<cat>|<ability>,<ability>';
    }
    final cat = value.substring(0, pipe);
    if (!cat.startsWith('CATEGORY=')) {
      return 'No CATEGORY= found.  ABILITY token in a Kit requires CATEGORY=<cat>|<abilities>';
    }
    if (cat.length < 10) return 'No category found.  ABILITY token in a Kit requires CATEGORY=<cat>|<abilities>';
    a.setCategory(_single<AbilityCategory>(AbilityCategory, cat.substring(9)));
    final rest = value.substring(pipe + 1);
    if (rest.isEmpty || _separatorError('ABILITY', rest, '|') != null) {
      return 'No abilities found.  ABILITY token in a Kit requires CATEGORY=<cat>|<abilities>';
    }
    for (final t in rest.split('|')) {
      if (t.startsWith('CATEGORY=')) return "Attempting to change the Category to '$t': $value";
      final r = _typeOrPrimitive<Ability>(context, Ability, 'Ability', Ability.new, t);
      if (r == null) return 'Invalid ability reference in ABILITY: $value';
      a.addAbility(r);
    }
    return null;
  }

  /// `TEMPLATE:name[[TEMPLATE:owned]...][|...]`.
  static String? _template(LoadContext context, KitTemplateData tp, String value) {
    return _eachOf('TEMPLATE', value, '|', (t) {
      final open = t.indexOf('[');
      final subList = <CDOMSingleRef<PCTemplate>>[];
      if (open != -1) {
        for (final sub in t.substring(open + 1).split(RegExp(r'[\[\]]')).where((s) => s.isNotEmpty)) {
          if (!sub.startsWith('TEMPLATE:')) return 'Did not understand TEMPLATE option: $sub in line: $value';
          subList.add(_single<PCTemplate>(PCTemplate, sub.substring(9)));
        }
      }
      tp.addTemplate(_single<PCTemplate>(PCTemplate, open == -1 ? t : t.substring(0, open)), subList);
      return null;
    });
  }

  /// SPELLS:[SPELLBOOK=book|][CLASS=class|]spell[[feat]...][=count]|...
  static String? _spells(LoadContext context, KitSpellsData sp, String value) {
    for (var field in value.split('|').where((s) => s.isNotEmpty)) {
      if (field.startsWith('SPELLBOOK=')) {
        if (sp.spellBook != null) return 'Cannot reset SPELLBOOK in SPELLS: $value';
        final book = field.substring(10);
        if (book.isEmpty) return 'Cannot set SPELLBOOK to empty value in SPELLS: $value';
        sp.setSpellBook(book);
      } else if (field.startsWith('CLASS=')) {
        if (sp.castingClass != null) return 'Cannot reset CLASS in SPELLS: $value';
        final className = field.substring(6);
        if (className.isEmpty) return 'Cannot set CLASS to empty value in SPELLS: $value';
        if (className.toLowerCase() == 'default') {
          PCGenLogging.errorPrint('Use of Default for CLASS= in KIT SPELLS line is unnecessary: Ignoring');
        } else {
          sp.setCastingClass(_single<PCClass>(PCClass, className));
        }
      } else {
        var count = 1;
        final eq = field.indexOf('=');
        if (eq != -1) {
          final n = int.tryParse(field.substring(eq + 1));
          if (n == null) return 'Expected an Integer COUNT, but found: ${field.substring(eq + 1)} in $value';
          count = n;
          field = field.substring(0, eq);
        }
        if (field.isEmpty) return 'Expected an Spell in SPELLS but found: $value';
        final parts = field.split(RegExp(r'[\[\]]')).where((s) => s.isNotEmpty).toList();
        final spell = _typeOrPrimitive<Spell>(context, Spell, 'Spell', Spell.new, parts.first);
        if (spell == null) return '  encountered Invalid limit in SPELLS: $value';
        final feats = [for (final f in parts.skip(1))  _single<Ability>(Ability, f)];
        sp.addSpell(spell, feats, count);
      }
    }
    // Java sets the game mode's default spell book here when none is given;
    // the port leaves that to kit apply (FP-61).
    return null;
  }

  /// VALUES:gear tokens in [..]|range|...: each pair is one table entry.
  static String? _values(LoadContext context, KitTableData tb, String value) {
    final parts = _splitGrouped(value, '|');
    for (int i = 0; i < parts.length; i += 2) {
      final thing = parts[i];
      if (thing.isEmpty) return 'VALUES arguments has invalid pipe separator: $value';
      final gear = KitGearData();
      for (final s in thing.split(RegExp(r'[\[\]]')).where((s) => s.isNotEmpty)) {
        final colon = s.indexOf(':');
        if (colon == -1) return 'Expected colon in Value item: $s within: $value';
        final key = s.substring(0, colon);
        if (subToken(context, gear, key, s.substring(colon + 1)) != null) return 'Failure in token: $key';
      }
      if (i + 1 >= parts.length) return 'Odd token count in Value: $value';
      final range = parts[i + 1];
      final mm = _splitGrouped(range, ',');
      if (range.isEmpty || _separatorError('VALUES', range, ',') != null || mm.length > 2) {
        return 'Invalid Range in Value: $range within $value';
      }
      tb.addGear(gear, FormulaFactory.getFormulaFor(mm[0]),
          FormulaFactory.getFormulaFor(mm.length == 2 ? mm[1] : range));
    }
    return null;
  }

  // ---- helpers ----

  /// A reference by key, resolved later (Java getCDOMReference).
  static CDOMSingleRef<T> _single<T extends Loadable>(Type t, String key) =>
      CDOMSimpleSingleRef<T>(BasicClassIdentity<T>(t, t.toString(),
          () => throw UnsupportedError('kit reference $key is not constructed here')), key);

  static bool _looksLikePrereq(String s) => s.startsWith('PRE') || s.startsWith('!PRE');

  /// Java TokenUtilities.getTypeOrPrimitive: TYPE=a.b (or TYPE.a.b) is a type
  /// reference, !TYPE is refused, else a reference by key.
  static CDOMReference<T>? _typeOrPrimitive<T extends Loadable>(
      LoadContext context, Type t, String name, T Function() make, String s) {
    if (s.startsWith('TYPE=') || s.startsWith('TYPE.')) {
      final types = s.substring(5).split('.');
      if (types.any((x) => x.isEmpty)) return null;
      return CDOMTypeRef<T>(BasicClassIdentity<T>(t, name, make), types);
    }
    if (s.startsWith('!TYPE')) return null;
    return _single<T>(t, s);
  }

  /// Java AbstractToken.checkForIllegalSeparator: no leading, trailing or
  /// doubled separator.
  static String? _separatorError(String key, String value, String sep) {
    if (value.startsWith(sep)) return '$key arguments may not start with $sep : $value';
    if (value.endsWith(sep)) return '$key arguments may not end with $sep : $value';
    if (value.contains('$sep$sep')) return '$key arguments uses double separator $sep$sep : $value';
    return null;
  }

  static String? _eachOf(String key, String value, String sep, String? Function(String) each) {
    final err = _separatorError(key, value, sep);
    if (err != null) return err;
    for (final t in value.split(sep)) {
      final r = each(t);
      if (r != null) return r;
    }
    return null;
  }

  static String? _positiveInt(String key, String value, void Function(int) set) {
    final n = int.tryParse(value);
    if (n == null) return '$key expected an integer.  Tag must be of the form: $key:<int>';
    if (n <= 0) return '$key expected an integer > 0';
    set(n);
    return null;
  }

  static String? _yesNo(String key, String value, void Function(bool) set) {
    final c = value[0];
    if (c == 'y' || c == 'Y') {
      if (value.length > 1 && value.toUpperCase() != 'YES') return "You should use 'YES' as the $key: $value";
      set(true);
      return null;
    }
    if (c != 'N' && c != 'n') return "You should use 'YES' or 'NO' as the $key: $value";
    if (value.length > 1 && value.toUpperCase() != 'NO') return "You should use 'YES' or 'NO' as the $key: $value";
    set(false);
    return null;
  }

  /// Java ParsingSeparator with the grouping pairs [] and (): splits on [sep]
  /// outside brackets.
  static List<String> _splitGrouped(String s, String sep) {
    final out = <String>[];
    var depth = 0, start = 0;
    for (int i = 0; i < s.length; i++) {
      final ch = s[i];
      if (ch == '[' || ch == '(') {
        depth++;
      } else if (ch == ']' || ch == ')') {
        depth--;
      } else if (depth == 0 && ch == sep) {
        out.add(s.substring(start, i));
        start = i + 1;
      }
    }
    out.add(s.substring(start));
    return out;
  }
}
