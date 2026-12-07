//
// Copyright 2008-10 (C) Tom Parker <thpr@users.sourceforge.net>
// Copyright 2001 (C) Bryan McRoberts <merton_monk@yahoo.com>
//
// This library is free software; you can redistribute it and/or
// modify it under the terms of the GNU Lesser General Public
// License as published by the Free Software Foundation; either
// version 2.1 of the License, or (at your option) any later version.
//
// This library is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
// Lesser General Public License for more details.
//
// You should have received a copy of the GNU Lesser General Public
// License along with this library; if not, write to the Free Software
// Foundation, Inc., 59 Temple Place, Suite 330, Boston, MA 02111-1307 USA
//
// Translation of pcgen.persistence.lst.GenericLoader
import 'package:flutter_pcgen/src/core/eq_mod_equipment.dart';
import 'package:flutter_pcgen/src/core/qualified_domain.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_pcgen/src/core/size_adjustment.dart';
import 'package:flutter_pcgen/src/core/special_ability.dart';
import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/integer_key.dart';
import 'package:flutter_pcgen/src/core/pc_stat.dart'; // FP-153
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/sub_class.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/map_key.dart';
import 'package:flutter_pcgen/src/core/pc_template.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/skill.dart';
import 'package:flutter_pcgen/src/base/logging/pcgen_logging.dart';
import 'package:flutter_pcgen/src/cdom/base/basic_class_identity.dart';
import 'package:flutter_pcgen/src/cdom/base/formula_factory.dart';
import 'package:flutter_pcgen/src/cdom/helper/follower_limit.dart';
import 'package:flutter_pcgen/src/cdom/list/companion_list.dart';
import 'package:flutter_pcgen/src/cdom/reference/cdom_simple_single_ref.dart';
import 'package:flutter_pcgen/src/persistence/lst/ability_token.dart';
import 'package:flutter_pcgen/src/core/spell/spell.dart';
import 'package:flutter_pcgen/src/persistence/lst/load_drop_report.dart';
import 'package:flutter_pcgen/src/persistence/lst/lst_utils.dart';
import 'package:flutter_pcgen/src/rules/context/load_context.dart';
import 'package:flutter_pcgen/src/persistence/lst/lst_object_file_loader.dart';
import 'package:flutter_pcgen/src/persistence/lst/source_entry.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_pcgen/src/rules/parsed_choose.dart';

// Generic loader for CDOMObjects — creates an instance via [factory] then applies LST tokens.
/// FP-147: Java's EqmodToken / AlteqmodToken.parseTokenWithSeparator. The
/// value is split into modifiers at '.', and a modifier into its key and
/// arguments at '|'. NONE is skipped; _WEIGHTADD|w puts the item's weight
/// change (WEIGHT_MOD) and _DAMAGE|d its damage override (DAMAGE_OVERRIDE).
/// Any other modifier is added: its key to EQMOD_KEYS and the modifier
/// with its arguments ("key" or "key|arg|arg", each argument as written,
/// "=" read as "|" when applied) to EQMOD_INFO; ALT_ for the secondary head.
void _addEqMods(dynamic obj, String value, {required bool alt}) {
  final pre = alt ? 'ALT_' : '';
  for (final modInfo in value.split('.')) {
    if (modInfo.isEmpty || modInfo.toUpperCase() == 'NONE') continue;
    final parts = modInfo.split('|').where((t) => t.isNotEmpty).toList();
    if (parts.isEmpty) continue;
    final key = parts.first;
    try {
      if (key == '_WEIGHTADD') {
        final w = parts.length > 1 ? double.tryParse(parts[1].replaceAll(',', '.')) : null;
        if (w != null) obj.putObject(CDOMObjectKey.getConstant<double>('WEIGHT_MOD'), w);
        continue;
      }
      if (key == '_DAMAGE') {
        if (parts.length > 1) obj.putObject(CDOMObjectKey.getConstant<String>('DAMAGE_OVERRIDE'), parts[1]);
        continue;
      }
      obj.addToListFor(ListKey.getConstant<String>('${pre}EQMOD_KEYS'), key);
      obj.addToListFor(ListKey.getConstant<String>('${pre}EQMOD_INFO'), parts.join('|'));
    } catch (_) {}
  }
}

class GenericLoader<T extends CDOMObject> extends LstObjectFileLoader<T> {
  final T Function() factory;
  final List<Function(LoadContext, T, String, SourceEntry)> _tokenHandlers = [];

  GenericLoader(this.factory);

  void addTokenHandler(Function(LoadContext, T, String, SourceEntry) handler) {
    _tokenHandlers.add(handler);
  }

  @override
  T? parseLine(LoadContext context, T? object, String lstLine, SourceEntry source) {
    final bool isNew = object == null;
    final T po = isNew ? factory() : object;

    final fields = lstLine.split('\t');
    if (fields.isEmpty) return null;

    po.setName(fields[0]);
    po.putObject(CDOMObjectKey.sourceCampaign, source.getCampaign());
    po.setSourceURI(source.getURI());

    if (isNew) {
      addStatefulInformation(po); // Java: the file's SOURCE information
      context.getReferenceContext().register(po);
    }

    for (int i = 1; i < fields.length; i++) {
      processToken(context, po, source, fields[i]);
    }

    completeObject(context, source, po);
    return null; // one line per object
  }

  void processToken(LoadContext context, T obj, SourceEntry source, String token) {
    if (token.trim().isEmpty) return;

    final (tag, value) = LstUtils.splitToken(token);
    final tagUp = tag.toUpperCase();

    // ---- Pattern-based dispatch (handles any subtype generically) ----

    // All PRE*/!PRE* tokens → ParsedPrereq regardless of specific subtype.
    if (LstUtils.isPrereqToken(tag)) {
      final prereq = ParsedPrereq.parse('$tag:$value');
      if (prereq != null) {
        try { obj.addToListFor(ListKey.getConstant<ParsedPrereq>('PARSED_PREREQ'), prereq); } catch (_) {}
      }
      return;
    }

    // CHOOSE → ParsedChoose
    if (tagUp == 'CHOOSE') {
      final choose = ParsedChoose.parse(value);
      try { obj.putObject(CDOMObjectKey.getConstant<ParsedChoose>('PARSED_CHOOSE'), choose); } catch (_) {}
      // FP-159 phase 2: an equipment modifier keeps its CHOOSE as written
      // (Java StringKey.CHOICE_STRING), for the customiser's choice. Java's
      // ChooseLst drops a NUMCHOICES= part, then only the equipment
      // modifier CHOOSE kinds (plugin.lsttokens.equipmentmodifier.choose)
      // set CHOICE_STRING; any other kind (WEAPONPROFICIENCY, USERINPUT...)
      // goes to the general CHOOSE and leaves the modifier no choice.
      if (obj is EqModEquipment) {
        final cs = eqModChoiceString(value);
        if (cs != null) {
          try { obj.putObject(CDOMObjectKey.getConstant<String>('CHOICE_STRING'), cs); } catch (_) {}
        }
      }
      return;
    }

    // AUTO → _parseAutoToken
    if (tagUp == 'AUTO') {
      _parseAutoToken(obj, value);
      return;
    }

    // FP-74 review F1: a template's HD:, LEVEL: and REPEATLEVEL: make
    // conditional templates (Java plugin.lsttokens.template HdToken,
    // LevelToken, RepeatlevelToken). Before, HD: was read as a hit die and
    // the other two were dropped, so no template had conditional templates.
    if (obj is PCTemplate && (tagUp == 'HD' || tagUp == 'LEVEL' || tagUp == 'REPEATLEVEL') &&
        value.contains(':')) {
      _parseTemplateConditional(context, obj as PCTemplate, source, tagUp, value);
      return;
    }

    // FP-89 part 2: a spell's RANGE, COMPS, CASTTIME, DURATION, SAVEINFO and
    // SPELLRES are lists, as Java's (pipe-separated, adding up, .CLEAR). The
    // joined list also goes in the string keys the port read before.
    if (obj is Spell && Spell.listTokens.containsKey(tagUp) && value.isNotEmpty) {
      final joined = (obj as Spell).applyListToken(tagUp, value);
      final key = switch (tagUp) {
        'RANGE' => StringKey.itemcreate,
        'COMPS' => StringKey.spellComponents,
        'CASTTIME' || 'CASTINGTIME' => StringKey.duration,
        'DURATION' => StringKey.help,
        'SAVEINFO' => StringKey.convertName,
        _ => null,
      };
      if (key != null) {
        try { obj.putString(key, joined); } catch (_) {}
      }
      if (tagUp == 'SPELLRES') {
        try { obj.putObject(CDOMObjectKey.getConstant<bool>('SPELL_RES'), joined.toUpperCase().startsWith('YES')); } catch (_) {}
      }
      return;
    }

    // Token-specific dispatch.
    if (value.isNotEmpty) {
      switch (tagUp) {
        case 'TYPE':
          // TYPE:Fighter.Magic — dot-separated list of type tags.
          for (final t in value.split('.')) {
            if (t.isNotEmpty) {
              try { obj.addToListFor(ListKey.getConstant<String>('TYPE'), t); } catch (_) {}
            }
          }
          return;
        case 'DESC':
          // Java's DescLst adds each DESC to ListKey.DESCRIPTION with its
          // PRExxx, checked per character when shown. The port keeps one
          // description and cannot check a PRE at load (stopgap until the
          // DESC-list ticket, FP-48). A DESC with PREs is kept whole in
          // DESC_WITH_PRE, and the description becomes its text with the PRE
          // parts removed. Only a .MOD that would replace an existing
          // description leaves it alone (e.g. the 1,124 ability .MOD lines
          // FP-14 applies, such as Master Crafter's
          // "DESC:...|PREABILITY:1,...").
          final descParts = value.split('|');
          bool isPre(String p) => RegExp(r'^!?PRE[A-Z]+:').hasMatch(p);
          if (descParts.skip(1).any(isPre)) {
            try { obj.addToListFor(ListKey.getConstant<String>('DESC_WITH_PRE'), value); } catch (_) {}
            final hasDesc = (obj.getString(StringKey.description) ?? '').isNotEmpty;
            if (applyingMod && hasDesc) return;
            final text = [descParts.first, ...descParts.skip(1).where((p) => !isPre(p))].join('|');
            try { obj.putString(StringKey.description, text); } catch (_) {}
            return;
          }
          try { obj.putString(StringKey.description, value); } catch (_) {}
          return;
        case 'OUTPUTNAME':
          try { obj.putString(StringKey.outputName, value); } catch (_) {}
          return;
        case 'SOURCELONG':
          try { obj.putString(StringKey.sourceLong, value); } catch (_) {}
          return;
        case 'SOURCESHORT':
          try { obj.putString(StringKey.sourceShort, value); } catch (_) {}
          return;
        case 'SOURCEWEB':
          try { obj.putString(StringKey.sourceWeb, value); } catch (_) {}
          return;
        case 'SOURCEDATE':
          // Java SourcedateLst (FP-50): kept as a date, used by storeObject.
          final date = LstObjectFileLoader.parseSourceDate(value);
          if (date == null) {
            PCGenLogging.lstError('Error parsing date: $value');
          } else {
            obj.putObject(CDOMObjectKey.sourceDate, date);
          }
          return;
        case 'KEY':
          try { obj.setKeyName(value); } catch (_) {}
          return;
        case 'SORTKEY':
          try { obj.putString(StringKey.sortKey, value); } catch (_) {}
          return;
        case 'ABB':
          // Abbreviation — e.g. ABB:STR for Strength stat
          try { obj.putString(StringKey.abbKr, value); } catch (_) {}
          // FP-84: a size's ABB is also its KEY (Java plugin.lsttokens.
          // sizeadjustment.AbbToken), so "S.MOD" finds Small.
          if (obj is SizeAdjustment) {
            try { obj.setKeyName(value); } catch (_) {}
          }
          return;
        case 'STATMOD':
          // Stat modifier formula (e.g. floor(SCORE/2)-5), Java's
          // FormulaKey.STAT_MOD. FP-151 G12: kept, so a game mode with
          // another formula (Killshot's SCORE) gets its own modifier.
          try {
            obj.putObject(CDOMObjectKey.getConstant<String>('STATMOD'), value);
          } catch (_) {}
          return;
        case 'DEFINE':
          // DEFINE:VarName|formula (Java DefineLst), kept as "name|formula":
          // the name is everything before the first '|' ('=' included, as in
          // MAXLEVELSTAT=STR). FP-65: before, "name=value" split such a name.
          try {
            final pipe = value.indexOf('|');
            if (pipe > 0) {
              final varName = value.substring(0, pipe).trim();
              final formula = value.substring(pipe + 1).trim();
              if (varName.isNotEmpty) {
                obj.addToListFor(
                  ListKey.getConstant<String>('VAR_DEFINES'),
                  '$varName|$formula',
                );
              }
            }
          } catch (_) {}
          return;
        case 'BONUS':
          _parseBonusToken(obj, value);
          return;
        case 'MODIFY':
          // MODIFY:VarName|OPERATION|formula — new formula parser variable modifier.
          // Store as raw string for future evaluation; the new formula system
          // uses MODIFY instead of BONUS:VAR for the Pathfinder stat definitions.
          try {
            obj.addToListFor(
              ListKey.getConstant<String>('MODIFY_TOKENS'),
              value,
            );
          } catch (_) {}
          return;
        case 'COST':
          try { obj.putString(StringKey.cost, value); } catch (_) {}
          // FP-153: Java's subclass CostToken: IntegerKey.COST, the number
          // of prohibited schools (SubClassApplication). Before, a string
          // SubClass.getProhibitCost / COST never read.
          if (obj is SubClass) {
            final n = int.tryParse(value.trim());
            if (n != null) obj.putInt(IntegerKey.cost, n);
          }
          return;
        case 'WT':
          try {
            obj.putObject(
              CDOMObjectKey.getConstant<double>('WEIGHT'),
              double.tryParse(value) ?? 0.0,
            );
          } catch (_) {}
          return;
        case 'ACCHECK':
          // ACCHECK:-5 — armor check penalty (negative = penalty)
          try {
            obj.putObject(
              CDOMObjectKey.getConstant<int>('ACCHECK'),
              int.tryParse(value.trim()) ?? 0,
            );
          } catch (_) {}
          return;
        case 'MAXDEX':
          // MAXDEX:2 — maximum DEX bonus to AC while wearing this armor
          try {
            final v = int.tryParse(value.trim());
            if (v != null) {
              obj.putObject(CDOMObjectKey.getConstant<int>('MAXDEX'), v);
            }
          } catch (_) {}
          return;
        case 'SPELLFAILURE':
          // SPELLFAILURE:30 — arcane spell failure chance in percent
          try {
            obj.putObject(
              CDOMObjectKey.getConstant<int>('SPELLFAILURE'),
              int.tryParse(value.trim()) ?? 0,
            );
          } catch (_) {}
          return;
        case 'EQMOD':
          // FP-147: as Java's EqmodToken, '.' between modifiers, '|'
          // before a modifier's arguments (EQMOD:MWORKW.PLUS1W,
          // EQMOD:BNS_ENHC_AB|CHA=+2).
          _addEqMods(obj, value, alt: false);
          return;
        case 'PROFICIENCY':
          // PROFICIENCY:WEAPON|SwordLong — store weapon proficiency name
          try {
            final idx = value.indexOf('|');
            if (idx > 0) {
              obj.putString(StringKey.targetArea, value.substring(idx + 1));
            }
          } catch (_) {}
          return;
        case 'WIELD':
          // WIELD:TwoHanded|OneHanded|Light etc.
          try { obj.putString(StringKey.nameText, value); } catch (_) {}
          return;
        case 'DAMAGE':
          try { obj.putString(StringKey.damage, value); } catch (_) {}
          return;
        case 'RANGE':
          // Weapon range in feet. FP-117: as Java's IntegerKey.RANGE (read
          // by Equipment.getRange and the RANGE term); still in itemcreate too.
          try { obj.putString(StringKey.itemcreate, value); } catch (_) {}
          final feet = int.tryParse(value.trim());
          if (feet != null) {
            try { obj.putInt(IntegerKey.range, feet); } catch (_) {}
          }
          return;
        case 'SCHOOL':
          // Spell school (Evocation, Conjuration, etc.)
          try { obj.putString(StringKey.genre, value); } catch (_) {}
          return;
        case 'SUBSCHOOL':
          try { obj.putString(StringKey.setting, value); } catch (_) {}
          return;
        case 'DESCRIPTOR':
          try { obj.putString(StringKey.dataFormat, value); } catch (_) {}
          return;
        case 'CLASSES':
          // FP-26: CLASSES:Bard,Cleric=1|Wizard=2[PRE...], read as Java's
          // spell ClassesToken into the spell's own list (Spell.getClassLevels).
          if (obj is Spell) {
            final err = obj.applyClassesToken(value);
            if (err != null) {
              LoadDropReport.drop('Spell CLASSES', '${obj.getKeyName()}: $err');
            }
          } else {
            // FP-107: a skill's CLASSES:ALL / CLASSES:Bard|!Wizard (Java
            // skill ClassesToken): the classes it is a class skill for.
            for (final c in value.split('|')) {
              if (c.trim().isNotEmpty) {
                try { obj.addToListFor(ListKey.getConstant<String>('SKILL_CLASSES'), c.trim()); } catch (_) {}
              }
            }
          }
          return;
        case 'CASTTIME':
        case 'CASTINGTIME':
          // Spell casting time
          try { obj.putString(StringKey.duration, value); } catch (_) {}
          return;
        case 'DURATION':
          // Spell duration (e.g. "1 round/level")
          try { obj.putString(StringKey.help, value); } catch (_) {}
          return;
        case 'COMPS':
          // Spell components (V, S, M, etc.)
          try { obj.putString(StringKey.spellComponents, value); } catch (_) {}
          return;
        case 'SAVEINFO':
          // Saving throw info for spell
          try { obj.putString(StringKey.convertName, value); } catch (_) {}
          return;
        case 'SPELLRANGE':
          try { obj.putString(StringKey.spellRange, value); } catch (_) {}
          return;
        case 'STAT':
          // STAT:CL (for spell level checks)
          break;
        case 'MULT':
          // MULT:YES — feat/ability can be taken multiple times (once per CHOOSE selection)
          try {
            obj.putObject(CDOMObjectKey.getConstant<bool>('MULT_OK'),
                value.toUpperCase() == 'YES');
          } catch (_) {}
          return;
        case 'STACK':
          // STACK:YES/NO — whether multiple instances of the same bonus stack
          try {
            obj.putObject(CDOMObjectKey.getConstant<bool>('STACK_OK'),
                value.toUpperCase() == 'YES');
          } catch (_) {}
          return;
        case 'SELECT':
          // SELECT:N — number of choices to make (default 1)
          return;
        case 'SPELLLEVEL':
          // SPELLLEVEL:DOMAIN|Fire=1|Burning Hands|Fire=2|Produce Flame|...
          // SPELLLEVEL:Wizard=3|Sorcerer=3 (on spell objects — stored differently)
          _parseSpellLevel(obj, value);
          return;
        case 'CRITMULT':
          // CRITMULT:x2 — critical hit multiplier
          try { obj.putString(StringKey.critMult, value.trim()); } catch (_) {}
          return;
        case 'CRITRANGE':
          // CRITRANGE:1 means 20 (1 die face), 3 means 18-20
          try {
            obj.putObject(CDOMObjectKey.getConstant<int>('CRITRANGE'),
                int.tryParse(value.trim()) ?? 1);
          } catch (_) {}
          return;
        case 'FUMBLERANGE':
        case 'BONUSSPELLLEVEL':
        case 'STATRANGE':
          // FP-153: Java's stat StatrangeToken: STATRANGE:min|max, the stat's
          // MIN_VALUE and MAX_VALUE (0 and 1000 without it), for setting a
          // base score and rolling. Before, dropped.
          if (obj is PCStat) {
            final parts = value.split('|');
            final lo = parts.length == 2 ? int.tryParse(parts[0].trim()) : null;
            final hi = parts.length == 2 ? int.tryParse(parts[1].trim()) : null;
            if (lo != null && hi != null) {
              obj.putInt(IntegerKey.minValue, lo);
              obj.putInt(IntegerKey.maxValue, hi);
            }
          }
          return;
        case 'ROLLED':
          // FP-153: Java's stat RolledToken (YES / NO): a stat not rolled is
          // left out of rolling and of the purchase pool.
          if (obj is PCStat) {
            obj.putObject(CDOMObjectKey.getConstant<bool>('ROLLED'), !value.trim().toUpperCase().startsWith('N'));
          }
          return;
        case 'BASESTATSCORE':
        case 'MAXLEVEL':
        case 'MAXHD':
          return;
        case 'KEYSTAT':
        case 'KEY_STAT':
          // Skill key ability stat abbreviation (e.g. KEYSTAT:INT).
          try {
            obj.putObject(
              CDOMObjectKey.getConstant<dynamic>('KEY_STAT'),
              KeyStatRef(value),
            );
          } catch (_) {}
          return;
        case 'VISION':
          // VISION:Darkvision (60')|Low-Light Vision
          for (final v in value.split('|')) {
            final vt = v.trim();
            if (vt.isNotEmpty) {
              try { obj.addToListFor(ListKey.getConstant<String>('VISION_TYPES'), vt); } catch (_) {}
            }
          }
          return;
        case 'NATURALATTACKS':
          // NATURALATTACKS:Bite,Weapon.Natural.Melee.Bludgeoning,*1,1d6|Claw,...,*2,1d4
          for (final attack in value.split('|')) {
            final parts = attack.split(',');
            if (parts.length >= 4) {
              final name   = parts[0].trim();
              final count  = parts[2].trim().replaceAll('*', '');
              final damage = parts[3].trim();
              try {
                obj.addToListFor(
                  ListKey.getConstant<String>('NATURAL_ATTACKS'),
                  '$name:$count:$damage',
                );
                // FP-116: the whole definition (types, a '*' fixed count),
                // for the weapon rows.
                obj.addToListFor(ListKey.getConstant<String>('NATURAL_ATTACK_DEFS'), attack.trim());
              } catch (_) {}
            }
          }
          return;
        case 'ACHECK':
          // ACHECK:YES/NO/WEIGHT — does armor check penalty apply to this skill?
          try {
            obj.putObject(
              CDOMObjectKey.getConstant<bool>('ACHECK'),
              value.toUpperCase() == 'YES' || value.toUpperCase() == 'WEIGHT',
            );
            // FP-84: the kind itself (Java SkillArmorCheck: NONE, YES,
            // NONPROF, DOUBLE, WEIGHT); 3.5e's Swim is DOUBLE.
            obj.putObject(CDOMObjectKey.getConstant<String>('ACHECK_KIND'), value.toUpperCase());
          } catch (_) {}
          return;
        case 'USE_UNTRAINED':
        case 'USEUNTRAINED':   // LST files use this form (no underscore)
          try {
            obj.putObject(
              CDOMObjectKey.getConstant<bool>('USE_UNTRAINED', defaultValue: true),
              value.toUpperCase() != 'NO',
            );
          } catch (_) {}
          return;
        case 'EXCLUSIVE':
          try {
            obj.putObject(
              CDOMObjectKey.getConstant<bool>('EXCLUSIVE', defaultValue: false),
              value.toUpperCase() == 'YES',
            );
          } catch (_) {}
          return;
        case 'LANGBONUS':
          // LANGBONUS:Goblin,Orc,Giant — bonus language choices offered to character
          for (final lang in value.split(',')) {
            final l = lang.trim();
            if (l.isNotEmpty) {
              try {
                obj.addToListFor(ListKey.getConstant<String>('LANG_BONUS'), l);
              } catch (_) {}
            }
          }
          return;
        case 'STARTFEATS':
          try {
            obj.putObject(CDOMObjectKey.getConstant<int>('START_FEATS'),
                int.tryParse(value) ?? 0);
          } catch (_) {}
          return;
        case 'UNENCUMBEREDMOVE':
          // UNENCUMBEREDMOVE:HeavyLoad|HeavyArmor (FP-68): the loads and
          // armour that do not slow this character (a Dwarf).
          for (final v in value.split('|')) {
            if (v.trim().isNotEmpty) {
              try { obj.addToListFor(ListKey.getConstant<String>('UNENCUMBERED_MOVE'), v.trim()); } catch (_) {}
            }
          }
          return;
        case 'FACT':
          // FACT:FieldName|Value — e.g. FACT:BaseSize|M, FACT:ClassType|PC
          {
            final pipeIdx = value.indexOf('|');
            if (pipeIdx > 0) {
              final factName = value.substring(0, pipeIdx).toUpperCase();
              final factVal  = value.substring(pipeIdx + 1).trim();
              // FP-21: every FACT as "<FIELD>|<value>", for PREFACT.
              try {
                obj.addToListFor(ListKey.getConstant<String>('FACT_PAIRS'), '$factName|$factVal');
              } catch (_) {}
              switch (factName) {
                case 'BASESIZE':
                  try { obj.putString(StringKey.sizeformula, factVal); } catch (_) {}
                  break;
                case 'CLASSTYPE':
                  try { obj.putString(StringKey.classType, factVal); } catch (_) {}
                  break;
                case 'ABB':
                  try { obj.putString(StringKey.abbKr, factVal); } catch (_) {}
                  break;
                case 'SPELLTYPE':
                  break; // used by class loader
                default:
                  break;
              }
            }
          }
          return;
        case 'ROLE':
          // ROLE:Combat.Skill — class combat role; store as a type list for display/filtering
          try {
            for (final r in value.split('.')) {
              if (r.isNotEmpty) obj.addToListFor(ListKey.getConstant<String>('ROLE'), r.trim());
            }
          } catch (_) {}
          return;
        case 'GROUP':
          // GROUP:UNSELECTED etc. — ignore for now
          return;
        case 'BONUSSKILLPOINTS':
          // FP-84: a template's skill points per class level (Java
          // BonusskillpointsToken, BONUS_CLASS_SKILL_POINTS).
          try {
            obj.putObject(CDOMObjectKey.getConstant<int>('BONUS_CLASS_SKILL_POINTS'), int.tryParse(value.trim()) ?? 0);
          } catch (_) {}
          return;
        case 'XTRASKILLPTSPERLVL':
          // Extra skill points per level (bonus, e.g. Human gets +1).
          // FP-91 (FP-84 review R2): a formula, as Java's FormulaKey
          // SKILL_POINTS_PER_LEVEL (`ExtraSkillPoint`, `SkillPointBonus`);
          // kept as text when not a number, and worked out per character.
          try {
            final n = int.tryParse(value.trim());
            obj.putObject(CDOMObjectKey.getConstant<int>('XTRA_SKILL_PTS'), n ?? 0);
            if (n == null) obj.putObject(CDOMObjectKey.getConstant<String>('XTRA_SKILL_PTS_FORMULA'), value.trim());
          } catch (_) {}
          return;
        case 'CR':
          try { obj.putString(StringKey.subregion, value); } catch (_) {}
          return;
        case 'RACETYPE':
          try { obj.addToListFor(ListKey.getConstant<String>('TYPE'), 'RACETYPE:$value'); } catch (_) {}
          return;
        case 'RACESUBTYPE':
          try { obj.addToListFor(ListKey.getConstant<String>('TYPE'), 'RACESUBTYPE:$value'); } catch (_) {}
          return;
        case 'ABILITY':
          // ABILITY:<category>|<nature>|<item>|...[|PRExxx...] (Java
          // AbilityLst, ability_token.dart). Every item is stored
          // (ABILITY_TOKEN_ENTRIES, FP-50). As Java, every key of an
          // AUTOMATIC token is granted (FP-21), and the PREs at its end are
          // the condition of each of those grants: AUTO_ABILITIES,
          // AUTO_ABILITY_REFS ("<category>|<key>", DataSet.autoGrantedAbilities)
          // and AUTO_ABILITY_REF_PRES ("<category>|<key>" then each PRE,
          // tab-separated; one entry per grant, also with no PREs, so a key
          // granted twice under different PREs keeps both, FP-21 F2).
          final abTok = parseAbilityToken(value);
          if (abTok == null) return;
          for (final e in abilityTokenEntries(abTok)) {
            obj.addToListFor(ListKey.getConstant<String>('ABILITY_TOKEN_ENTRIES'), e);
          }
          for (final key in automaticKeys(abTok)) {
            final ref = '${abTok.category}|$key';
            obj.addToListFor(ListKey.getConstant<String>('AUTO_ABILITIES'), key);
            obj.addToListFor(ListKey.getConstant<String>('AUTO_ABILITY_REFS'), ref);
            obj.addToListFor(ListKey.getConstant<String>('AUTO_ABILITY_REF_PRES'), [ref, ...abTok.prereqs].join('\t'));
          }
          // FP-130: a VIRTUAL token grants as an AUTOMATIC one (Java
          // AbilityLst puts both in the object's AbilityList of that nature,
          // and every nature's abilities apply: CNAbility bonuses), kept in
          // lists of its own (VIRTUAL_ABILITY_REFS, _PRES) for the nature.
          if (abTok.nature == 'VIRTUAL') {
            for (final i in abTok.items) {
              if (i == '%LIST' || i.startsWith('.CLEAR')) continue;
              final ref = '${abTok.category}|$i';
              obj.addToListFor(ListKey.getConstant<String>('VIRTUAL_ABILITY_REFS'), ref);
              obj.addToListFor(ListKey.getConstant<String>('VIRTUAL_ABILITY_REF_PRES'), [ref, ...abTok.prereqs].join('\t'));
            }
          }
          // FP-68: an AUTOMATIC `TYPE=a.b` item grants every ability of the
          // category with those TYPEs (DataSet.autoGrantedAbilities expands
          // it); it is a grant reference, not a key.
          if (abTok.nature == 'AUTOMATIC') {
            for (final i in abTok.items) {
              if (!i.toUpperCase().startsWith('TYPE=')) continue;
              final ref = '${abTok.category}|$i';
              obj.addToListFor(ListKey.getConstant<String>('AUTO_ABILITY_REFS'), ref);
              obj.addToListFor(ListKey.getConstant<String>('AUTO_ABILITY_REF_PRES'), [ref, ...abTok.prereqs].join('\t'));
            }
          }
          return;

        // ---- Race / creature tokens ----------------------------------------
        case 'MOVE':
          // MOVE:Walk,30  or  MOVE:Walk,30,Swim,20
          try {
            final parts = value.split(',');
            for (int i = 0; i + 1 < parts.length; i += 2) {
              final type = parts[i].trim();
              final speed = int.tryParse(parts[i + 1].trim()) ?? 0;
              if (type.isNotEmpty) {
                obj.addToListFor(
                  ListKey.getConstant<String>('MOVE_SPEEDS'), '$type:$speed');
              }
            }
          } catch (_) {}
          return;
        case 'SIZE':
          try { obj.putObject(CDOMObjectKey.getConstant<String>('RACE_SIZE'), value.trim()); } catch (_) {}
          return;
        case 'FAVCLASS':
          try { obj.putString(StringKey.abbreviation, value); } catch (_) {}
          return;
        case 'LEGS':
          // FP-105: Java IntegerKey.LEGS, for PRELEGS (the size lines'
          // quadruped LOADMULT, PRELEGSGTEQ:4) and LegsFacet.
          try {
            final n = int.tryParse(value.trim());
            if (n != null) obj.putObject(CDOMObjectKey.getConstant<int>('LEGS'), n);
          } catch (_) {}
          return;
        case 'FACE':
        case 'HANDS':
        case 'ARMS':
        case 'TAIL':
          return; // cosmetic — ignore
        case 'REACH':
          try { obj.putObject(CDOMObjectKey.getConstant<int>('REACH'), int.tryParse(value.trim()) ?? 5); } catch (_) {}
          return;
        case 'SR':
          try { obj.putObject(CDOMObjectKey.getConstant<String>('SR_FORMULA'), value.trim()); } catch (_) {}
          return;
        case 'DR':
          try { obj.addToListFor(ListKey.getConstant<String>('DR_LIST'), value.trim()); } catch (_) {}
          return;
        case 'TEMPLATE': {
          // Java TemplateLst: TEMPLATE:CHOOSE:a|b and TEMPLATE:ADDCHOICE:a|b
          // are a choice (kept whole in TEMPLATE_CHOICES); otherwise each
          // name is granted, but `x.REMOVE` removes and `%LIST` is a choice.
          // FP-74: before, only the CHOOSE part's first name was skipped, so
          // the other choices were granted.
          final up = value.toUpperCase();
          if (up.startsWith('CHOOSE:') || up.startsWith('ADDCHOICE:')) {
            try { obj.addToListFor(ListKey.getConstant<String>('TEMPLATE_CHOICES'), value); } catch (_) {}
            return;
          }
          for (final t in value.split('|')) {
            final name = t.trim();
            if (name.isEmpty || name == '%LIST') continue;
            if (name.endsWith('.REMOVE')) {
              try {
                obj.addToListFor(ListKey.getConstant<String>('REMOVE_TEMPLATES'), name.substring(0, name.length - 7));
              } catch (_) {}
              continue;
            }
            try { obj.addToListFor(ListKey.getConstant<String>('AUTO_TEMPLATES'), name); } catch (_) {}
          }
          return;
        }
        case 'SPELLS':
          // SPELLS:Innate|TIMES=1|SpellName,DC — store raw for innate spell use
          try { obj.addToListFor(ListKey.getConstant<String>('INNATE_SPELLS'), value); } catch (_) {}
          return;
        case 'UDAM':
          // UDAM:1d3 — unarmed damage (store in damage field if not already set)
          try { obj.putString(StringKey.damage, value); } catch (_) {}
          return;

        // ---- Equipment tokens -----------------------------------------------
        case 'VISIBLE':
          try {
            obj.putObject(CDOMObjectKey.getConstant<String>('VISIBLE'),
                value.trim().toUpperCase());
          } catch (_) {}
          return;
        case 'BASEITEM':
          try { obj.putString(StringKey.altName, value.trim()); } catch (_) {}
          return;
        case 'SLOTS':
          try { obj.putObject(CDOMObjectKey.getConstant<int>('EQUIP_SLOTS'), int.tryParse(value.trim()) ?? 1); } catch (_) {}
          return;
        case 'PLUS':
          // PLUS:N — enhancement bonus (magic weapon/armor). Stored on the
          // equipment object; applied as BONUS:COMBAT|TOHIT/DAMAGE|N or
          // BONUS:COMBAT|AC|N (with type ENHANCEMENT/ARMORENHANCEMENT) when
          // the item is equipped in CharacterFacadeImpl._buildEquipBonuses().
          try { obj.putObject(CDOMObjectKey.getConstant<int>('PLUS'), int.tryParse(value.trim()) ?? 0); } catch (_) {}
          return;
        case 'ARMORTYPE':
          // ARMORTYPE:LIGHT/MEDIUM/HEAVY — armour category for proficiency checks.
          try { obj.putObject(CDOMObjectKey.getConstant<dynamic>('ARMOR_TYPE'), value.trim().toUpperCase()); } catch (_) {}
          // FP-136: on an EQMOD, `ARMORTYPE:<from>|<to>` changes the item's
          // armour type (Java ChangeArmorType, ListKey.ARMORTYPE; the 3.5e
          // mithral mods: Medium|Light, Heavy|Medium). Every token is kept.
          if (value.contains('|')) {
            obj.addToListFor(ListKey.getConstant<String>('ARMORTYPE_CHANGES'), value.trim());
          }
          return;
        case 'QUALITY':
          // FP-147: as Java's QualityToken, QUALITY:name|value puts name to
          // value in MapKey QUALITY (a repeated name replaces its value).
          // FP-121: it wrote StringKey.nameText, where WIELD is kept, so a
          // Starfinder weapon's QUALITY:Bulk|2 replaced WIELD:TwoHanded.
          final q = value.indexOf('|');
          if (q > 0 && q == value.lastIndexOf('|') && q < value.length - 1) {
            obj.addToMapFor(MapKey.named<String, String>('QUALITY'), value.substring(0, q), value.substring(q + 1));
          }
          return;
        case 'CHARGES':
          // CHARGES:min|max — item charge limits (e.g. a wand)
          {
            final parts2 = value.split('|');
            final max = int.tryParse(parts2.last.trim()) ?? 0;
            try { obj.putObject(CDOMObjectKey.getConstant<int>('CHARGES'), max); } catch (_) {}
            // FP-159 phase 2b: Java ChargesToken's MIN_CHARGES (the
            // customiser asks for charges when it is above 0).
            if (parts2.length > 1) {
              final min = int.tryParse(parts2.first.trim());
              if (min != null) {
                try { obj.putObject(CDOMObjectKey.getConstant<int>('MIN_CHARGES'), min); } catch (_) {}
              }
            }
          }
          return;
        case 'ITYPE':
          // ITYPE:TYPE1.TYPE2 — additional item types
          for (final t in value.split('.')) {
            final tp = t.trim();
            if (tp.isNotEmpty) {
              try { obj.addToListFor(ListKey.getConstant<String>('ITYPE_LIST'), tp.toUpperCase()); } catch (_) {}
            }
          }
          return;
        case 'MODS':
          // MODS:YES/NO/REQUIRED — whether equipment mods can be applied;
          // FP-96: REQUIRED items are bought only customised (Java
          // EqModControl.getModifiersRequired).
          try { obj.putObject(CDOMObjectKey.getConstant<String>('MOD_CONTROL'), value.trim().toUpperCase()); } catch (_) {}
          return;
        case 'VARIANTS':
          // VARIANTS:name1|name2 — alternate equipment names (cosmetic)
          return;
        case 'QUALITY':
          return;
        // ---- Special ability text ----
        case 'SAB': {
          // FP-74: as Java's SabLst, one special ability per token (its
          // text, variables and PREs together); SAB_LIST keeps the texts
          // alone for the race and abilities tabs.
          final sab = SpecialAbility.parseSab(value);
          if (sab.error != null) return;
          try {
            if (sab.clear) {
              obj.removeListFor(ListKey.getConstant<SpecialAbility>('SAB'));
              obj.removeListFor(ListKey.getConstant<String>('SAB_LIST'));
            }
            final sa = sab.sa;
            if (sa != null) {
              obj.addToListFor(ListKey.getConstant<SpecialAbility>('SAB'), sa);
              obj.addToListFor(ListKey.getConstant<String>('SAB_LIST'), sa.getKeyName().split('|').first);
            }
          } catch (_) {}
          return;
        }

        case 'SPROP':
          // Special property for equipment — store for display
          try { obj.addToListFor(ListKey.getConstant<String>('SPROP_LIST'), value.trim()); } catch (_) {}
          return;

        // ---- Class skill lists ----
        case 'CSKILL':
          for (final s in value.split('|')) {
            final skill = s.trim();
            if (skill.isNotEmpty) {
              try { obj.addToListFor(ListKey.getConstant<String>('CLASS_SKILLS'), skill); } catch (_) {}
            }
          }
          return;
        case 'CCSKILL':
          for (final s in value.split('|')) {
            final skill = s.trim();
            if (skill.isNotEmpty) {
              try { obj.addToListFor(ListKey.getConstant<String>('CROSS_CLASS_SKILLS'), skill); } catch (_) {}
            }
          }
          return;
        case 'MONCSKILL':
          for (final s in value.split('|')) {
            final skill = s.trim();
            if (skill.isNotEmpty) {
              try { obj.addToListFor(ListKey.getConstant<String>('MON_CLASS_SKILLS'), skill); } catch (_) {}
            }
          }
          return;

        // ---- Auto-granted languages ----
        case 'LANGAUTO':
          for (final lang in value.split(',')) {
            final l = lang.trim();
            if (l.isNotEmpty && !l.startsWith('%')) {
              try { obj.addToListFor(ListKey.getConstant<String>('AUTO_LANG'), l); } catch (_) {}
            }
          }
          return;

        // ---- Class / creature stats ----
        case 'HD':
          // HD:N — hit dice sides (e.g. HD:8 on a monster race means d8 HD)
          try { obj.putObject(CDOMObjectKey.getConstant<int>('HIT_DIE'), int.tryParse(value.trim()) ?? 8); } catch (_) {}
          return;
        case 'FAVOREDCLASS':
          // FAVOREDCLASS:Wizard|Any — favoured class(es) for this race
          try { obj.putString(StringKey.abbreviation, value.split('|').first.trim()); } catch (_) {}
          return;
        case 'WEAPONBONUS':
          // WEAPONBONUS:TOHIT|N — bonus to attack with a specific weapon type
          // Store as a BONUS entry for weapon type
          try {
            final wp = value.split('|');
            if (wp.length >= 2) {
              obj.addToListFor(ListKey.getConstant<String>('WEAPON_BONUS_LIST'), value);
            }
          } catch (_) {}
          return;
        case 'SPELLKNOWN':
          // FP-89 5c: SPELLKNOWN:CLASS|Wizard=1|Spell,Spell|... (Java's
          // global SpellknownLst): the spells are known in that class while
          // the character has the object. Other forms stay as before.
          if (value.toUpperCase().startsWith('CLASS|')) {
            _addObjectSpellEntries(obj, 'SPELLKNOWN_CLASS', value.split('|').sublist(1));
          }
          return; // handled by class loader; ignore extra entries
        case 'SPELLLIST':
          // SPELLLIST:1|CLASS.ClassName — extra spell lists
          return; // class-level handling; ignore in generic loader
        case 'ADDSPELLLEVEL':
          // ADDSPELLLEVEL:N — adds N levels to effective spell casting level
          // (used by some prestige class abilities)
          return; // complex prerequisite handling; ignore for now
        case 'SITUATION':
          // SITUATION:Name|Formula — situational bonus (not always applied)
          try { obj.addToListFor(ListKey.getConstant<String>('SITUATION_LIST'), value); } catch (_) {}
          return;
        case 'TEMPDESC':
          // TEMPDESC:Description — description for a temporary bonus
          try { obj.putString(StringKey.tempvalue, value.trim()); } catch (_) {}
          return;
        case 'TEMPVALUE':
          // TEMPVALUE:N — default value for a temporary bonus
          return; // stored on TEMPBONUS
        case 'HITDIE':
          try { obj.putString(StringKey.hdFormula, value.trim()); } catch (_) {}
          return;
        case 'STARTSKILLPTS':
          try { obj.putObject(CDOMObjectKey.getConstant<int>('START_SKILL_PTS'), int.tryParse(value.trim()) ?? 2); } catch (_) {}
          return;
        case 'LEVELSPERFEAT':
          // Java LevelsperfeatToken: LEVELSPERFEAT:<n>[|LEVELTYPE=<type>]
          // (FP-153: before, the |LEVELTYPE= form was read as 3).
          {
            final parts = value.trim().split('|');
            final n = int.tryParse(parts.first.trim());
            if (n != null) {
              obj.putObject(CDOMObjectKey.getConstant<int>('LEVELS_PER_FEAT'), n);
              if (parts.length > 1 && parts[1].startsWith('LEVELTYPE=')) {
                obj.putString(StringKey.levelType, parts[1].substring(10));
              }
            }
          }
          return;
        case 'LEVELADJUSTMENT':
          try { obj.putObject(CDOMObjectKey.getConstant<int>('LEVEL_ADJUSTMENT'), int.tryParse(value.trim()) ?? 0); } catch (_) {}
          return;
        case 'SKILLMULT':
          try { obj.putObject(CDOMObjectKey.getConstant<int>('SKILL_MULT'), int.tryParse(value.trim()) ?? 1); } catch (_) {}
          return;
        case 'KEYSTAT':
          try { obj.putString(StringKey.keystatFormula, value.trim()); } catch (_) {}
          return;

        // ---- ADD token ----
        case 'ADD':
          _parseAddToken(obj, value);
          return;

        // ---- Temporary bonuses ----
        case 'TEMPBONUS':
          try { obj.addToListFor(ListKey.getConstant<String>('TEMP_BONUS'), value); } catch (_) {}
          return;

        // ---- Feat/ability detail text ----
        case 'BENEFIT':
          try { obj.putString(StringKey.benefit, value); } catch (_) {}
          return;
        case 'ASPECT':
          try { obj.addToListFor(ListKey.getConstant<String>('ASPECT_LIST'), value); } catch (_) {}
          return;
        case 'INFO':
          // Java InfoLst: INFO:name|pattern (MapKey.INFO; a later one with
          // the same name replaces it). FP-74 point 5.
          final p = value.indexOf('|');
          if (p > 0 && p < value.length - 1) {
            try { obj.addToListFor(ListKey.getConstant<String>('INFO_LIST'), value); } catch (_) {}
          }
          return;

        // ---- Monster info ----
        case 'MONSTERCLASS':
          try { obj.putString(StringKey.monsterClass, value); } catch (_) {}
          return;
        case 'HITDICEADVANCEMENT':
          // FP-90: as Java's HitdiceadvancementToken, the list of hit dice
          // ("4,7,*"), a closing "*" as Integer.MAX_VALUE, for the size
          // steps of SizeFacet.sizesToAdvance. Was a temp string nothing read.
          try {
            final hd = <int>[];
            for (final t in value.split(',')) {
              final s = t.trim();
              final n = s == '*' ? 0x7fffffff : int.tryParse(s);
              if (n == null) { hd.clear(); break; }
              hd.add(n);
            }
            final key = ListKey.getConstant<int>('HITDICE_ADVANCEMENT');
            obj.removeListFor(key);
            for (final n in hd) { obj.addToListFor(key, n); }
          } catch (_) {}
          return;

        // ---- Starting kits ----
        case 'KIT':
          try { obj.addToListFor(ListKey.getConstant<String>('KIT_LIST'), value); } catch (_) {}
          return;

        // ---- Replacement and removal ----
        case 'REPLACES':
          for (final r in value.split('|')) {
            final t = r.trim();
            if (t.isNotEmpty) {
              try { obj.addToListFor(ListKey.getConstant<String>('REPLACES_LIST'), t); } catch (_) {}
            }
          }
          return;
        case 'REMOVE':
          try { obj.addToListFor(ListKey.getConstant<String>('REMOVE_LIST'), value); } catch (_) {}
          return;
        case 'QUALIFY':
          try { obj.addToListFor(ListKey.getConstant<String>('QUALIFY_LIST'), value); } catch (_) {}
          return;
        case 'SERVESAS':
          try { obj.addToListFor(ListKey.getConstant<String>('SERVES_AS'), value); } catch (_) {}
          return;

        // ---- Spell detail tokens ----
        case 'SPELLRES':
          try { obj.putObject(CDOMObjectKey.getConstant<bool>('SPELL_RES'), value.trim().toUpperCase() == 'YES'); } catch (_) {}
          return;
        case 'XPCOST':
          try { obj.putObject(CDOMObjectKey.getConstant<int>('XP_COST'), int.tryParse(value.trim()) ?? 0); } catch (_) {}
          return;

        case 'DEITYWEAP':
          // Deity's favoured weapon — store for auto-proficiency grant.
          try { obj.putString(StringKey.nameText, value.trim()); } catch (_) {}
          return;

        // ---- Pure metadata — no rules value, discard ----
        case 'SOURCEPAGE':
          // Java SourcepageLst (FP-74 point 5: ability SOURCE gives the page).
          try { obj.putString(StringKey.sourcePage, value); } catch (_) {}
          return;
        case 'SOURCEWEB2':
        case 'SOURCELONG2':
        case 'SOURCESHORT2':
        case 'COMMENT':
        case 'NAMEISPI':
        case 'DESCISIP':
          return;
        case 'NAMEOPT':
          // FP-143 part 3: Java NameoptToken: ObjectKey.NAME_OPT (one of
          // EqModNameOpt, case ignored), and for TEXT=x StringKey.NAME_TEXT
          // (here EQMOD_NAME_TEXT: StringKey.nameText holds WIELD). The last
          // wins; a bad option is refused. Before, dropped.
          var opt = value;
          if (opt.startsWith('TEXT')) {
            if (opt.length < 6 || opt[4] != '=') return;
            opt = 'TEXT';
            obj.putObject(CDOMObjectKey.getConstant<String>('EQMOD_NAME_TEXT'), value.substring(5));
          }
          const nameOpts = {'NORMAL', 'NOLIST', 'NONAME', 'NOTHING', 'SPELL', 'TEXT'};
          if (nameOpts.contains(opt.toUpperCase())) {
            obj.putObject(CDOMObjectKey.getConstant<String>('NAME_OPT'), opt.toUpperCase());
          }
          return;
        case 'FORMATCAT':
          // FP-143 part 3: Java FormatcatToken: ObjectKey.FORMAT, one of
          // FRONT, MIDDLE, PARENS (EqModFormatCat.valueOf, case as written);
          // the last wins, anything else is refused. Before, dropped.
          if (const {'FRONT', 'MIDDLE', 'PARENS'}.contains(value)) {
            obj.putObject(CDOMObjectKey.getConstant<String>('FORMAT'), value);
          }
          return;

        // ---- Race/deity domain grants ----
        case 'DOMAINS':
          // FP-89: on a spell, its domain spell lists (DOMAINS:Good,Luck=2);
          // it was read as a deity's domains ("Luck=2").
          if (obj is Spell) {
            final err = obj.applyDomainsToken(value);
            if (err != null) LoadDropReport.drop('Spell DOMAINS', '${obj.getKeyName()}: $err');
            return;
          }
          // FP-146: a deity's domains as Java's deity DomainsToken (names,
          // ALL, .CLEAR, .CLEAR.x, PREs), offered in the Domain tab. Before,
          // each comma part (with any PRE text) went to a list nothing read.
          applyDeityDomainsToken(obj, value);
          return;

        // ---- Alignment restrictions ----
        case 'ALIGN':
          // ALIGN:LG|LN|LE — allowed alignments for class/deity/feat
          for (final a in value.split(RegExp(r'[|,]'))) {
            final al = a.trim();
            if (al.isNotEmpty) {
              try { obj.addToListFor(ListKey.getConstant<String>('ALIGN_ALLOWED'), al); } catch (_) {}
            }
          }
          return;

        // ---- Proficiency changes ----
        case 'CHANGEPROF':
          // CHANGEPROF:TYPE.Exotic|PREWEAPONPROF:1,Bastard Sword
          try { obj.addToListFor(ListKey.getConstant<String>('CHANGEPROF_LIST'), value); } catch (_) {}
          return;

        // ---- Custom stat definitions ----
        case 'DEFINESTAT':
          // DEFINESTAT:STAT|ABB:x|... — defines a custom stat (game mode)
          try { obj.addToListFor(ListKey.getConstant<String>('DEFINESTAT_LIST'), value); } catch (_) {}
          return;

        // ---- Sub-race variants ----
        case 'SUBRACE':
          // SUBRACE:Wood Elf|High Elf — sub-race options for this race
          for (final sr in value.split('|')) {
            final s = sr.trim();
            if (s.isNotEmpty) {
              try { obj.addToListFor(ListKey.getConstant<String>('SUBRACE_LIST'), s); } catch (_) {}
            }
          }
          return;

        // ---- Gender lock ----
        case 'GENDERLOCK':
          // GENDERLOCK:Male — forces character gender
          try { obj.addToListFor(ListKey.getConstant<String>('GENDER_LOCK'), value.trim()); } catch (_) {}
          return;

        // ---- Class options ----
        case 'ALLOWBASECLASS':
          // ALLOWBASECLASS:YES/NO — whether prestige class allows base class levels
          try { obj.putObject(CDOMObjectKey.getConstant<bool>('ALLOW_BASE_CLASS'),
              value.trim().toUpperCase() == 'YES'); } catch (_) {}
          return;

        case 'DEITY':
          // FP-153: Java's class DeityToken: DEITY:x|y, the deities a member
          // may follow (LegalDeityFacet). Before, dropped.
          if (obj is PCClass) {
            for (final d in value.split('|')) {
              if (d.trim().isNotEmpty) obj.addToListFor(ListKey.getConstant<String>('DEITY'), d.trim());
            }
          }
          return;
        case 'EXCLASS':
          // EXCLASS:Wizard — class an ex-member cannot re-take
          for (final c in value.split('|')) {
            final cl = c.trim();
            if (cl.isNotEmpty) {
              try { obj.addToListFor(ListKey.getConstant<String>('EX_CLASS_LIST'), cl); } catch (_) {}
            }
          }
          return;

        case 'EXCHANGELEVEL':
          // EXCHANGELEVEL:ClassName|N — swap N levels with another class (epic prestige)
          try { obj.addToListFor(ListKey.getConstant<String>('EXCHANGE_LEVEL'), value); } catch (_) {}
          return;

        // ---- FACTSET — multi-value facts ----
        case 'FACTSET':
          // FACTSET:FieldName|Value1|Value2
          {
            final pipeIdx = value.indexOf('|');
            if (pipeIdx > 0) {
              final factName = value.substring(0, pipeIdx).trim().toUpperCase();
              for (final fv in value.substring(pipeIdx + 1).split('|')) {
                final fvt = fv.trim();
                if (fvt.isNotEmpty) {
                  try { obj.addToListFor(ListKey.getConstant<String>('FACTSET_$factName'), fvt); } catch (_) {}
                }
              }
            }
          }
          return;

        // ---- Companions / followers ----
        case 'FOLLOWERS':
          // FP-63 N5: as Java's FollowersLst: FOLLOWERS:<list>|<formula>, split
          // on '|' outside () and [], is one FollowerLimit (a CompanionList
          // and a formula) on ListKey FOLLOWERS. Before, the two parts were
          // two loose strings that nothing read.
          final err = followersToken(obj, value);
          if (err != null) PCGenLogging.lstError(err);
          return;

        case 'COMPANIONLIST':
          // COMPANIONLIST:CompanionType|Race1|Race2|... — allowed companion races
          try { obj.addToListFor(ListKey.getConstant<String>('COMPANION_LIST'), value); } catch (_) {}
          return;

        // ---- Additional choice (alias for CHOOSE in some LST contexts) ----
        case 'CHOICE':
          try { obj.addToListFor(ListKey.getConstant<String>('CHOICE_LIST'), value); } catch (_) {}
          return;

        // ---- Container capacity ----
        case 'CONTAINS':
          // CONTAINS:Weight|AMOUNT=N — how much a container holds
          try { obj.addToListFor(ListKey.getConstant<String>('CONTAINS_LIST'), value); } catch (_) {}
          return;

        // ---- Effective caster level addition ----
        case 'ADDLEVEL':
          // ADDLEVEL:N — adds N to effective caster level check
          {
            final n = int.tryParse(value.trim());
            if (n != null) {
              try { obj.putObject(CDOMObjectKey.getConstant<int>('ADD_LEVEL'), n); } catch (_) {}
            }
          }
          return;

        // ---- Double-weapon / secondary head stats ----
        case 'ALTCRITMULT':
          // ALTCRITMULT:x3 — secondary head critical multiplier
          try { obj.putString(StringKey.altText, value.trim()); } catch (_) {}
          return;

        case 'ALTCRITRANGE':
          // ALTCRITRANGE:2 — secondary head crit range
          try { obj.putObject(CDOMObjectKey.getConstant<int>('ALT_CRITRANGE'),
              int.tryParse(value.trim()) ?? 1); } catch (_) {}
          return;

        case 'ALTDAMAGE':
          // ALTDAMAGE:1d6 — secondary head damage dice
          try { obj.putString(StringKey.damageOverride, value.trim()); } catch (_) {}
          return;

        case 'ALTEQMOD':
          // FP-147: the secondary head's modifiers, split as EQMOD
          // (Java AlteqmodToken).
          _addEqMods(obj, value, alt: true);
          return;

        case 'ALTTYPE':
          // ALTTYPE:Sword.Short — alternate type for equipment display
          for (final t in value.split('.')) {
            final tp = t.trim();
            if (tp.isNotEmpty) {
              try { obj.addToListFor(ListKey.getConstant<String>('ALT_TYPE_LIST'), tp); } catch (_) {}
            }
          }
          return;

        // ---- Movement clone ----
        case 'MOVECLONE':
          // MOVECLONE:Walk,* — clone a move type (with optional multiplier)
          try { obj.addToListFor(ListKey.getConstant<String>('MOVE_CLONE'), value); } catch (_) {}
          return;

        // ---- Equipment options ----
        case 'REMOVABLE':
          // REMOVABLE:YES/NO — whether equipment can be removed
          try { obj.putObject(CDOMObjectKey.getConstant<bool>('REMOVABLE'),
              value.trim().toUpperCase() != 'NO'); } catch (_) {}
          return;

        case 'REACHMULT':
          // REACHMULT:2 — multiplier for natural reach
          try {
            final r = double.tryParse(value.trim());
            if (r != null) { obj.putObject(CDOMObjectKey.getConstant<double>('REACH_MULT'), r); }
          } catch (_) {}
          return;

        case 'BASEQTY':
          // BASEQTY:N — base stack quantity for equipment
          try { obj.putObject(CDOMObjectKey.getConstant<int>('BASE_QTY'),
              int.tryParse(value.trim()) ?? 1); } catch (_) {}
          return;

        case 'ASSIGNTOALL':
          // ASSIGNTOALL:YES — applies bonus/ability to all attacks/heads
          try { obj.putObject(CDOMObjectKey.getConstant<bool>('ASSIGN_TO_ALL'),
              value.trim().toUpperCase() == 'YES'); } catch (_) {}
          return;

        // ---- Spell prohibition ----
        case 'PROHIBITSPELL':
          // PROHIBITSPELL:ALIGNMENT.Evil — prohibited spell school/alignment
          try { obj.addToListFor(ListKey.getConstant<String>('PROHIBIT_SPELLS'), value); } catch (_) {}
          return;

        case 'PROHIBITCOST':
          // PROHIBITCOST:N — XP cost to override a prohibited spell restriction
          try { obj.putObject(CDOMObjectKey.getConstant<int>('PROHIBIT_COST'),
              int.tryParse(value.trim()) ?? 0); } catch (_) {}
          // FP-153: on a subclass, Java's IntegerKey.PROHIBIT_COST, which
          // SubClass.getProhibitCost reads.
          if (obj is SubClass) {
            final n = int.tryParse(value.trim());
            if (n != null) obj.putInt(IntegerKey.prohibitCost, n);
          }
          return;

        // ---- Item creation feats ----
        case 'ITEM':
          // ITEM:ARMOR|WEAPON — item types this feat can create
          for (final t in value.split('|')) {
            final tp = t.trim();
            if (tp.isNotEmpty) {
              try { obj.addToListFor(ListKey.getConstant<String>('ITEM_TYPES'), tp); } catch (_) {}
            }
          }
          return;

        case 'ITEMCREATE':
          // ITEMCREATE:ItemType — item creation target formula
          try { obj.putString(StringKey.itemcreate, value); } catch (_) {}
          return;

        // ---- Spellbook pages ----
        case 'NUMPAGES':
          // NUMPAGES:N — total pages in this spellbook
          try { obj.putObject(CDOMObjectKey.getConstant<int>('NUM_PAGES'),
              int.tryParse(value.trim()) ?? 100); } catch (_) {}
          return;

        case 'PAGEUSAGE':
          // PAGEUSAGE:N — pages consumed per spell level
          try { obj.putString(StringKey.pageUsage, value.trim()); } catch (_) {}
          return;

        // ---- Unarmed multiplier ----
        case 'UMULT':
          // UMULT:TYPE=*N — unarmed damage multiplier by attack type
          try { obj.addToListFor(ListKey.getConstant<String>('UMULT_LIST'), value); } catch (_) {}
          return;

        // ---- Deity/follower validity ----
        case 'VALIDFORDEITY':
          // VALIDFORDEITY:Deity1|Deity2 — deities this domain/spell is valid for
          for (final d in value.split('|')) {
            final dv = d.trim();
            if (dv.isNotEmpty) {
              try { obj.addToListFor(ListKey.getConstant<String>('VALID_DEITIES'), dv); } catch (_) {}
            }
          }
          return;

        case 'VALIDFORFOLLOWER':
          // VALIDFORFOLLOWER:ClassName=N — allowed follower classes and min level
          for (final f in value.split('|')) {
            final fv = f.trim();
            if (fv.isNotEmpty) {
              try { obj.addToListFor(ListKey.getConstant<String>('VALID_FOLLOWERS'), fv); } catch (_) {}
            }
          }
          return;

        // ---- Spell target area ----
        case 'TARGETAREA':
          // TARGETAREA:Personal|Close|Medium — spell target area description
          try { obj.putString(StringKey.targetArea, value.trim()); } catch (_) {}
          return;

        // ---- Pure metadata — discard ----
        case 'SOURCELINK':
          return;

        // ---- Everything else: store generically so nothing is silently lost ----
        default:
          _storeExtraToken(obj, tag, value);
          return;
      }
    }

    // Registered token handlers (added via addTokenHandler).
    for (final handler in _tokenHandlers) {
      handler(context, obj, token, source);
    }
  }

  /// Parse SPELLLEVEL: token.
  ///
  /// On domain objects: SPELLLEVEL:DOMAIN|DomainName=Level|SpellName|...
  ///   → stores 'Level:SpellName' in DOMAIN_SPELLS list
  /// On spell objects: SPELLLEVEL:Wizard=3|Cleric=5|...
  ///   → stores 'ClassName=Level' pairs in SPELL_CLASS_LEVELS list (for class spell lists)
  /// A derivative template with [tok] applied to it (Java processToken on
  /// the derivative).
  PCTemplate _templateDerivative(LoadContext context, SourceEntry source, String tok,
      {bool hidden = true}) {
    final d = PCTemplate();
    if (hidden) d.putObject(CDOMObjectKey.getConstant<String>('VISIBLE'), 'NO');
    GenericLoader<PCTemplate>(() => d).processToken(context, d, source, tok);
    return d;
  }

  /// Java HdToken / LevelToken / RepeatlevelToken. HD and LEVEL split the
  /// value on ':' as a StringTokenizer does (the third part ends at the next
  /// ':'); REPEATLEVEL keeps everything after its third ':'. A malformed
  /// value is dropped, as Java fails the token.
  void _parseTemplateConditional(
      LoadContext context, PCTemplate t, SourceEntry source, String tag, String value) {
    if (tag == 'REPEATLEVEL') {
      final endRepeat = value.indexOf(':');
      final endLevel = value.indexOf(':', endRepeat + 1);
      final endType = endLevel < 0 ? -1 : value.indexOf(':', endLevel + 1);
      if (endRepeat < 0 || endLevel < 0 || endType < 0) return;
      final rep = value.substring(0, endRepeat).split('|');
      if (rep.length != 3) return;
      final inc = int.tryParse(rep[0]), consecutive = int.tryParse(rep[1]), max = int.tryParse(rep[2]);
      var lvl = int.tryParse(value.substring(endRepeat + 1, endLevel));
      if (inc == null || inc <= 0 || consecutive == null || consecutive < 0 ||
          max == null || max <= 0 || lvl == null || lvl <= 0 || lvl > max) {
        return;
      }
      final tok = '${value.substring(endLevel + 1, endType)}:${value.substring(endType + 1)}';
      final consolidator = PCTemplate()
        ..putInt(IntegerKey.consecutive, consecutive)
        ..putInt(IntegerKey.startLevel, lvl);
      // Java gives each derivative LEVEL = count (the countdown of the skip
      // interval), not the level it repeats at; kept as Java has it.
      for (var count = consecutive; lvl! <= max; lvl += inc) {
        if (consecutive == 0 || count != 0) {
          final d = _templateDerivative(context, source, tok, hidden: false)..putInt(IntegerKey.level, count);
          consolidator.addToListFor(ListKey.getConstant<PCTemplate>('LEVEL_TEMPLATES'), d);
        }
        if (consecutive != 0) count = count == 0 ? consecutive : count - 1;
      }
      t.addToListFor(ListKey.getConstant<PCTemplate>('REPEATLEVEL_TEMPLATES'), consolidator);
      return;
    }
    final parts = value.split(':').where((p) => p.isNotEmpty).toList();
    if (parts.length < 3) return;
    final tok = '${parts[1]}:${parts[2]}';
    if (tag == 'LEVEL') {
      final lvl = parts[0].startsWith('+') ? null : int.tryParse(parts[0]);
      if (lvl == null || lvl <= 0) return;
      t.addToListFor(ListKey.getConstant<PCTemplate>('LEVEL_TEMPLATES'),
          _templateDerivative(context, source, tok)..putInt(IntegerKey.level, lvl));
      return;
    }
    final hd = parts[0];
    int? min, max;
    final minus = hd.indexOf('-');
    if (minus < 0) {
      if (hd.startsWith('+')) return;
      if (hd.endsWith('+')) {
        min = int.tryParse(hd.substring(0, hd.length - 1));
        max = 0x7fffffff;
      } else {
        min = max = int.tryParse(hd);
      }
    } else {
      min = int.tryParse(hd.substring(0, minus));
      max = int.tryParse(hd.substring(minus + 1));
    }
    if (min == null || max == null || max < min) return;
    t.addToListFor(ListKey.getConstant<PCTemplate>('HD_TEMPLATES'),
        _templateDerivative(context, source, tok)
          ..putInt(IntegerKey.hdMin, min)
          ..putInt(IntegerKey.hdMax, max));
  }

  /// FP-89 5c: `Name=level|Spell,Spell|Name=level|...` pairs as
  /// `Name|level|Spell` entries of [listKey]; a trailing PRE is left out.
  void _addObjectSpellEntries(T obj, String listKey, List<String> parts) {
    for (var i = 0; i + 1 < parts.length; i += 2) {
      final lp = parts[i].trim();
      final eq = lp.indexOf('=');
      if (eq <= 0 || RegExp(r'^!?PRE[A-Z]+:').hasMatch(lp)) break;
      final level = int.tryParse(lp.substring(eq + 1).trim());
      if (level == null) continue;
      for (final sp in parts[i + 1].split(',')) {
        if (sp.trim().isEmpty) continue;
        try {
          obj.addToListFor(ListKey.getConstant<String>(listKey), '${lp.substring(0, eq).trim()}|$level|${sp.trim()}');
        } catch (_) {}
      }
    }
  }

  void _parseSpellLevel(T obj, String value) {
    final parts = value.split('|');
    if (parts.isEmpty) return;

    // FP-89 5c: SPELLLEVEL:CLASS|Wizard=3|Spell,Spell|... (Java's global
    // SpelllevelLst) puts the spells on the class's list while the
    // character has the object (35e_Alice's feat ALICE ~ SPELLLEVEL Test).
    if (parts[0].toUpperCase() == 'CLASS') {
      _addObjectSpellEntries(obj, 'SPELLLEVEL_CLASS', parts.sublist(1));
    }
    if (parts[0].toUpperCase() == 'DOMAIN') {
      // Domain spell list: alternating DomainName=Level, SpellName pairs
      // e.g.: DOMAIN|Fire=1|Burning Hands|Fire=2|Produce Flame
      int i = 1;
      while (i + 1 < parts.length) {
        final levelPart = parts[i].trim();   // e.g. "Fire=1"
        final spellName = parts[i + 1].trim();
        final eq = levelPart.indexOf('=');
        if (eq > 0 && spellName.isNotEmpty) {
          final level = int.tryParse(levelPart.substring(eq + 1));
          if (level != null) {
            try {
              obj.addToListFor(
                ListKey.getConstant<String>('DOMAIN_SPELLS'),
                '$level:$spellName',
              );
              // FP-89 5c: with the list's domain, which Java's SPELLLEVEL
              // puts the spell on while the character has [obj].
              obj.addToListFor(
                ListKey.getConstant<String>('SPELLLEVEL_DOMAIN'),
                '${levelPart.substring(0, eq).trim()}|$level|$spellName',
              );
            } catch (_) {}
          }
        }
        i += 2;
      }
    } else {
      // Spell object class list: e.g. Wizard=3|Sorcerer=3|Cleric=5
      // Store the raw class=level pairs for spell lookup by class
      final classLevels = <String>[];
      for (final p in parts) {
        final eq = p.indexOf('=');
        if (eq > 0) {
          final cls   = p.substring(0, eq).trim();
          final level = int.tryParse(p.substring(eq + 1).trim());
          if (cls.isNotEmpty && level != null) {
            classLevels.add('$cls=$level');
            // FP-26: no longer copied into campaignSetting (CLASSES has its
            // own list on the spell, Spell.getClassLevels).
          }
        }
      }
      for (final cl in classLevels) {
        try {
          obj.addToListFor(
            ListKey.getConstant<String>('SPELL_CLASS_LEVELS'), cl);
        } catch (_) {}
      }
    }
  }

  void _parseAutoToken(T obj, String value) {
    final pipeIdx = value.indexOf('|');
    final autoType = pipeIdx > 0
        ? value.substring(0, pipeIdx).toUpperCase()
        : value.toUpperCase();
    final autoValue = pipeIdx > 0 ? value.substring(pipeIdx + 1) : '';

    switch (autoType) {
      case 'LANG':
        for (final lang in autoValue.split('|')) {
          final l = lang.trim();
          if (l.isNotEmpty && !l.startsWith('%')) {
            try { obj.addToListFor(ListKey.getConstant<String>('AUTO_LANG'), l); } catch (_) {}
          }
        }
        break;
      case 'WEAPONPROF':
        // FP-85: TYPE=, ALL, %LIST and DEITYWEAPONS kept (the character
        // works them out); before, TYPE= and %LIST were dropped. A PRE part
        // is not a proficiency (its condition is not judged).
        for (final prof in autoValue.split('|')) {
          final p = prof.trim();
          // FP-116: TYPE=x kept; the facade makes it the profs of type x.
          if (p.isNotEmpty && !_isPrePart(p)) {
            try { obj.addToListFor(ListKey.getConstant<String>('AUTO_WEAPONPROF'), p); } catch (_) {}
          }
        }
        break;
      case 'FEAT':
        for (final feat in autoValue.split('|')) {
          final f = feat.trim();
          if (f.isNotEmpty && !f.startsWith('%') && !f.startsWith('PRE')) {
            try { obj.addToListFor(ListKey.getConstant<String>('AUTO_FEATS'), f); } catch (_) {}
          }
        }
        break;
      case 'ARMORPROF':
        for (final prof in autoValue.split('|')) {
          final p = prof.trim();
          if (p.isNotEmpty && !_isPrePart(p)) { // FP-85: %LIST kept
            try { obj.addToListFor(ListKey.getConstant<String>('AUTO_ARMORPROF'), p); } catch (_) {}
          }
        }
        break;
      case 'SHIELDPROF':
        for (final prof in autoValue.split('|')) {
          final p = prof.trim();
          if (p.isNotEmpty && !_isPrePart(p)) { // FP-85: %LIST kept
            try { obj.addToListFor(ListKey.getConstant<String>('AUTO_SHIELDPROF'), p); } catch (_) {}
          }
        }
        break;
      case 'EQUIP':
        // AUTO:EQUIP|ItemName|ItemName2 — race/class auto-equips these items.
        // Store item names so rebuildBonuses() can include their bonuses.
        for (final item in autoValue.split('|')) {
          final i = item.trim();
          if (i.isNotEmpty && !i.startsWith('%')) {
            try { obj.addToListFor(ListKey.getConstant<String>('AUTO_EQUIP'), i); } catch (_) {}
          }
        }
        break;
      default:
        // ignore: avoid_print
        print('PCGen STUB: AUTO token type: $autoType');
        break;
    }
  }

  void _parseAddToken(T obj, String value) {
    final pipeIdx = value.indexOf('|');
    final addType = pipeIdx > 0
        ? value.substring(0, pipeIdx).toUpperCase()
        : value.toUpperCase();
    final addValue = pipeIdx > 0 ? value.substring(pipeIdx + 1) : '';

    switch (addType) {
      case 'CLASSSKILLS':
        for (final s in addValue.split('|')) {
          final skill = s.trim();
          if (skill.isNotEmpty) {
            try { obj.addToListFor(ListKey.getConstant<String>('ADD_CLASS_SKILLS'), skill); } catch (_) {}
          }
        }
        break;
      case 'FEAT':
        if (addValue.isNotEmpty) {
          try { obj.addToListFor(ListKey.getConstant<String>('ADD_FEATS'), addValue); } catch (_) {}
        }
        break;
      case 'ABILITY':
        if (addValue.isNotEmpty) {
          try { obj.addToListFor(ListKey.getConstant<String>('ADD_ABILITIES'), addValue); } catch (_) {}
        }
        break;
      case 'LANGUAGE':
        for (final lang in addValue.split('|')) {
          final l = lang.trim();
          if (l.isNotEmpty) {
            try { obj.addToListFor(ListKey.getConstant<String>('LANG_BONUS'), l); } catch (_) {}
          }
        }
        break;
      case 'SPELLCASTER':
        // ADD:SPELLCASTER|TYPE on a feat/ability marks it as granting a spellcaster
        // type qualification (or advancing spellcasting). Store the type for future use.
        if (addValue.isNotEmpty) {
          try { obj.addToListFor(ListKey.getConstant<String>('SPELLCASTER_TYPE'), addValue); } catch (_) {}
        }
        break;
      default:
        // ignore: avoid_print
        print('PCGen STUB: ADD token type: $addType');
        break;
    }
  }

  // ---- Generic token storage -------------------------------------------------
  //
  // Any token not explicitly handled is stored in EXTRA_TOKENS_MAP so it is
  // never silently lost.  The map is keyed by TAG_NAME (upper-case) and each
  // value is the list of raw values seen for that tag.
  //
  // Retrieve with [getExtraTokenValues].

  /// FP-85: a PRExxx part of an AUTO: value (a condition, not an entry).
  static bool _isPrePart(String p) => RegExp(r'^!?PRE[A-Z]+:').hasMatch(p.toUpperCase());

  static void _storeExtraToken(CDOMObject obj, String tag, String value) {
    final key = tag.trim().toUpperCase();
    if (key.isEmpty) return;
    try {
      final mapKey = CDOMObjectKey.getConstant<Map<String, List<String>>>('EXTRA_TOKENS_MAP');
      final existing = obj.getSafeObject(mapKey) as Map<String, List<String>>?
          ?? <String, List<String>>{};
      (existing[key] ??= []).add(value);
      obj.putObject(mapKey, existing);
    } catch (_) {}
    // Debug: log tokens we haven't explicitly coded so we can prioritise them.
    if (kDebugMode) {
      _unknownTags.add(key);
    }
  }

  /// Returns the stored values for [tag] on [obj], or an empty list.
  static List<String> getExtraTokenValues(CDOMObject obj, String tag) {
    try {
      final mapKey = CDOMObjectKey.getConstant<Map<String, List<String>>>('EXTRA_TOKENS_MAP');
      final m = obj.getSafeObject(mapKey) as Map<String, List<String>>?;
      return m?[tag.trim().toUpperCase()] ?? const [];
    } catch (_) { return const []; }
  }

  // In debug mode: accumulate unseen tag names and print a summary once.
  static final Set<String> _unknownTags = {};
  static bool _debugFlushed = false;

  static void flushUnknownTagReport() {
    if (!kDebugMode || _debugFlushed || _unknownTags.isEmpty) return;
    _debugFlushed = true;
    // ignore: avoid_print
    print('[GenericLoader] Tokens stored generically (not explicitly handled): '
        '${_unknownTags.toList()..sort()}');
  }

  /// Parse a BONUS: token and store as a [ParsedBonus] on the object.
  ///
  /// All bonus categories are stored uniformly so the rules engine can
  /// evaluate them at runtime against the current character state.
  /// Additionally, STAT and CHECKS bonuses are stored in the legacy
  /// STAT_BONUS / masterCheckFormula fields for backward compatibility.
  void _parseBonusToken(T obj, String value) {
    final bonus = ParsedBonus.parse(value);
    if (bonus == null) return;

    // FP-75: a bonus with %CHOICE is also kept as text, so an equipment
    // modifier's bonus can be made again per chosen value (Java
    // EquipmentModifier.getBonusList replaces %CHOICE in the bonus text).
    if (value.contains('%CHOICE')) {
      try {
        obj.addToListFor(ListKey.getConstant<String>('CHOICE_BONUS_TEXT'), value);
      } catch (_) {}
    }

    // Store as structured ParsedBonus for the rules engine.
    try {
      obj.addToListFor(
        ListKey.getConstant<ParsedBonus>('PARSED_BONUS'),
        bonus,
      );
    } catch (_) {}

    // ---- Legacy compatibility: STAT and CHECKS ----

    if (bonus.category == 'STAT') {
      // Only for simple integer formulas (no prerequisite) — the BFS racial
      // bonus chain still uses STAT_BONUS strings.
      final intVal = int.tryParse(bonus.formula);
      if (intVal != null && bonus.prereqs.isEmpty) {
        for (final tgt in bonus.targets) {
          final s = tgt.toUpperCase();
          if (s.isNotEmpty) {
            try {
              obj.addToListFor(
                ListKey.getConstant<String>('STAT_BONUS'),
                '$s:$intVal',
              );
            } catch (_) {}
          }
        }
      }
    }

    if (bonus.category == 'CHECKS' || bonus.category == 'SAVE') {
      // Derive Good/Poor save for PCClass.isSaveGood() fallback.
      final formula   = bonus.formula.toLowerCase();
      // FP-68: every save the bonus names, not only the first.
      for (final saveKey in saveKeysOf(bonus.targets.join(','))) {
        final isGood = formula.contains('/2') || formula.contains('*.5') ||
            formula.contains('*0.5') || formula.contains('+2') || formula.contains('cl');
        final type = isGood ? 'Good' : 'Poor';
        try {
          final existing = obj.getString(StringKey.masterCheckFormula) ?? '';
          if (!existing.contains(saveKey)) {
            final updated = existing.isEmpty ? '$saveKey:$type' : '$existing,$saveKey:$type';
            obj.putString(StringKey.masterCheckFormula, updated);
          }
        } catch (_) {}
      }
    }
  }

  /// Java RuntimeReferenceContext.performCopy: clone, then setName and
  /// KEY_NAME to the copy's name. The clone is registered when the copy is
  /// completed.
  @override
  T? copyObject(T base, String copyName) {
    final copy = factory();
    base.cloneTo(copy);
    copy.setName(copyName);
    copy.putString(StringKey.keyName, copyName);
    return copy;
  }

}

/// FP-63 N5: Java's FollowersLst.parseToken: [value] is
/// `<follower type>|<formula>`, split on '|' outside () and [] (Java's
/// ParsingSeparator with those grouping pairs). Adds one [FollowerLimit] to
/// [obj]'s ListKey FOLLOWERS, or returns Java's error and adds nothing.
String? followersToken(dynamic obj, String value) {
  if (value.isEmpty) return 'Argument in FOLLOWERS cannot be empty';
  final parts = <String>[];
  var depth = 0;
  var start = 0;
  for (var i = 0; i < value.length; i++) {
    final ch = value[i];
    if (ch == '(' || ch == '[') depth++;
    if (ch == ')' || ch == ']') depth--;
    if (ch == '|' && depth == 0) {
      parts.add(value.substring(start, i));
      start = i + 1;
    }
  }
  parts.add(value.substring(start));
  if (parts[0].isEmpty) return 'Follower Type in FOLLOWERS cannot be empty';
  if (parts.length < 2) {
    return 'FOLLOWERS has no PIPE character: Must be of the form <follower type>|<formula>';
  }
  if (parts.length > 2) {
    return 'FOLLOWERS has too many PIPE characters: Must be of the form <follower type>|<formula';
  }
  if (parts[1].isEmpty) return 'Follower Count in FOLLOWERS cannot be empty';
  final num = FormulaFactory.getFormulaFor(parts[1]);
  if (!num.isValid()) return 'Number of Followers in FOLLOWERS was not valid: $num';
  final list = CompanionList()..setName(parts[0]);
  final ref = CDOMSimpleSingleRef<CompanionList>(
      BasicClassIdentity<CompanionList>(CompanionList, 'COMPANIONLIST', () => CompanionList()), parts[0])
    ..addResolution(list);
  obj.addToListFor(ListKey.getConstant<FollowerLimit>('FOLLOWERS'), FollowerLimit(ref, num));
  return null;
}

/// FP-159 phase 2b: the CHOICE_STRING Java keeps for an equipment
/// modifier's CHOOSE [value] (ChooseLst then the equipmentmodifier choose
/// tokens): without a NUMCHOICES= part, and only for ABILITY, FEAT,
/// EQUIPMENT, EQBUILDER.SPELL, EQBUILDER.EQTYPE, NOCHOICE, NUMBER, STRING,
/// STATBONUS, SKILL and SKILLBONUS. Null for any other kind.
String? eqModChoiceString(String value) {
  var v = value;
  if (v.startsWith('NUMCHOICES=')) {
    final bar = v.indexOf('|');
    if (bar < 0) return null;
    v = v.substring(bar + 1);
  }
  final bar = v.indexOf('|');
  final kind = bar < 0 ? v : v.substring(0, bar);
  const kinds = {
    'ABILITY', 'FEAT', 'EQUIPMENT', 'EQBUILDER.SPELL', 'EQBUILDER.EQTYPE', 'NOCHOICE',
    'NUMBER', 'STRING', 'STATBONUS', 'SKILL', 'SKILLBONUS',
  };
  return kinds.contains(kind) ? v : null;
}
