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
import 'package:flutter_pcgen/src/core/description.dart';
import 'package:flutter_pcgen/src/core/eq_mod_equipment.dart';
import 'package:flutter_pcgen/src/core/equipment_modifier.dart';
import 'package:flutter_pcgen/src/core/qualified_domain.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_pcgen/src/core/size_adjustment.dart';
import 'package:flutter_pcgen/src/core/special_ability.dart';
import 'package:flutter_pcgen/src/core/spell_prohibitor.dart';
import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/gender.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/integer_key.dart';
import 'package:flutter_pcgen/src/core/pc_stat.dart'; // FP-153
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/sub_class.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/map_key.dart';
import 'package:flutter_pcgen/src/core/pc_template.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/formula_key.dart';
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
import 'package:flutter_pcgen/src/core/analysis/spell_level_entry.dart';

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
    // FP-197h: as Java's LstObjectFileLoader.performMod (798: 563-575), a
    // .MOD (or another line on an object already made) moves the object to
    // its campaign only when it sets SOURCEPAGE; else the object keeps the
    // source it was made in. Before, every .MOD did: the APG's
    // "Detect Evil.MOD CLASSES:Inquisitor=1" made the Core Rulebook's
    // Detect Evil an APG spell (pf_Paladin's innate block).
    void takeSource() {
      po.putObject(CDOMObjectKey.sourceCampaign, source.getCampaign());
      po.setSourceURI(source.getURI());
    }

    if (isNew || fields.skip(1).any((f) => f.trim().startsWith('SOURCEPAGE:'))) takeSource();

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

    // FP-143: Java PreLst: PRE:.CLEAR empties the object's prerequisites
    // (122 data lines, .MOD lines that swap a feat's PREs); any other PRE:
    // value is refused. Before, it was kept as a PRE that passed, so the
    // old PREs stayed as well as the new.
    if (tagUp == 'PRE') {
      if (value.trim() == '.CLEAR') {
        obj.removeListFor(ListKey.getConstant<ParsedPrereq>('PARSED_PREREQ'));
      } else {
        PCGenLogging.lstError('PRE: only PRE:.CLEAR is valid: $value');
      }
      return;
    }

    // All PRE*/!PRE* tokens → ParsedPrereq regardless of specific subtype.
    if (LstUtils.isPrereqToken(tag)) {
      // FP-143 part 3: on a class, PRERACETYPE is Java's pcclass
      // PreracetypeToken: ObjectKey.PRERACETYPE, the last wins. Part 4
      // (review N5): it becomes a prerequisite only in the token's process
      // step after the load, and only for a monster class
      // ([applyClassPreRaceType]); not here.
      if (tagUp == 'PRERACETYPE' && obj is PCClass) {
        if (value.isNotEmpty) obj.putObject(CDOMObjectKey.getConstant<String>('PRERACETYPE'), value);
        return;
      }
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
          applyTypeToken(obj, value);
          return;
        case 'DESC':
          applyDescToken(obj, value);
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
          // FP-143 part 4: Java equipment ProficiencyToken: SubToken|Name with
          // one '|', a name, and WEAPON, ARMOR or SHIELD, else the token
          // fails; ObjectKey.WEAPON_PROF, ARMOR_PROF or SHIELD_PROF, one per
          // kind, the last of a kind wins. The readers still use the one
          // text (the last good token), as before.
          {
            final idx = value.indexOf('|');
            if (idx < 0 || idx != value.lastIndexOf('|')) return;
            final kind = value.substring(0, idx), prof = value.substring(idx + 1);
            if (prof.isEmpty || !const {'WEAPON', 'ARMOR', 'SHIELD'}.contains(kind)) return;
            obj.putObject(CDOMObjectKey.getConstant<String>('${kind}_PROF'), prof);
            try { obj.putString(StringKey.targetArea, prof); } catch (_) {}
          }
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
          // SELECT:N — number of choices to make (default 1).
          // FP-143: Java SelectLst, FormulaKey.SELECT, the last wins.
          // Before, dropped.
          if (value.isNotEmpty) obj.putFormula(FormulaKey.select, value);
          return;
        case 'CRFORMULA':
          // FP-143: Java pcclass CrformulaToken, FormulaKey.CR, the last
          // wins. Before, kept unread in EXTRA_TOKENS_MAP.
          if (value.isNotEmpty) obj.putFormula(FormulaKey.cr, value);
          return;
        case 'COSTPRE':
          // FP-143: Java equipment modifier CostpreToken, FormulaKey.BASECOST,
          // the last wins. Before, kept unread in EXTRA_TOKENS_MAP.
          if (value.isNotEmpty) obj.putFormula(FormulaKey.basecost, value);
          return;
        case 'COSTDOUBLE':
          // FP-143: Java CostdoubleToken (AbstractYesNoToken),
          // ObjectKey.COST_DOUBLE. Before, kept unread in EXTRA_TOKENS_MAP.
          final cd = yesNoToken(value);
          if (cd != null) obj.putObject(CDOMObjectKey.getConstant<bool>('COST_DOUBLE'), cd);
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
          // FP-143: Java StringKey.FUMBLE_RANGE, the last wins (equipment
          // and equipment modifier FumblerangeToken); on equipment .CLEAR
          // removes it, on a modifier it is a value (AbstractStringToken).
          // Before, dropped.
          if (value == '.CLEAR' && obj is! EqModEquipment) {
            obj.removeString(StringKey.fumbleRange);
          } else {
            obj.putString(StringKey.fumbleRange, value);
          }
          return;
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
          // FP-143 part 3: Java VisionLst's .CLEAR empties the object's
          // visions and .CLEAR.<vision> removes that vision (Java's
          // Vision.equals: the same type and distance, "Normal" is
          // distance 0). A clear with PRExxx is refused: nothing changes.
          final visionKey = ListKey.getConstant<String>('VISION_TYPES');
          final parts = [for (final v in value.split('|')) if (v.trim().isNotEmpty) v.trim()];
          final hasClear = parts.any((v) => v == '.CLEAR' || v.startsWith('.CLEAR.'));
          if (hasClear && parts.any((v) => v.startsWith('PRE') || v.startsWith('!PRE'))) return;
          // FP-143 part 4 (review N2): Java VisionLst returns a failure when
          // Vision.getVision throws on a .CLEAR.x text, so the whole token
          // changes nothing.
          if (parts.any((v) => v.startsWith('.CLEAR.') && !isValidVisionText(v.substring(7)))) return;
          if (hasClear) {
            final list = [...obj.getSafeListFor(visionKey)];
            for (final v in parts) {
              if (v == '.CLEAR') {
                list.clear();
              } else if (v.startsWith('.CLEAR.')) {
                final gone = visionIdentity(v.substring(7));
                list.removeWhere((e) => visionIdentity(e) == gone);
              } else {
                list.add(v);
              }
            }
            obj.removeListFor(visionKey);
            for (final v in list) {
              try { obj.addToListFor(visionKey, v); } catch (_) {}
            }
            return;
          }
          for (final vt in parts) {
            try { obj.addToListFor(visionKey, vt); } catch (_) {}
          }
          return;
        case 'CHANGEPROF':
          // FP-167a: Java ChangeprofLst: `Name,TYPE.x,Name=Type|...`, one
          // ChangeProf per source: that proficiency (or every one of TYPE x)
          // counts as of Type. Kept as `source=Type`. A part with no '=', two
          // '=', an empty side or a '.' in the Type fails the token in Java,
          // so the whole token is dropped.
          {
            final pairs = <String>[];
            for (final part in value.split('|').where((x) => x.isNotEmpty)) {
              final eq = part.indexOf('=');
              if (eq < 0 || eq != part.lastIndexOf('=')) return;
              final type = part.substring(eq + 1), src = part.substring(0, eq);
              if (type.isEmpty || src.isEmpty || type.contains('.')) return;
              for (final s in src.split(',')) {
                if (s.isNotEmpty) pairs.add('$s=$type');
              }
            }
            for (final p in pairs) {
              try { obj.addToListFor(ListKey.getConstant<String>('CHANGE_PROF'), p); } catch (_) {}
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
          applyLangBonus(obj, value);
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
              // FP-143 part 4: Java FactParser: a fact holds one value (put,
              // the last wins) and .CLEAR removes it. Before, every value was
              // kept and .CLEAR was kept as a value.
              final pairsKey = ListKey.getConstant<String>('FACT_PAIRS');
              final others = [
                for (final f in obj.getSafeListFor(pairsKey))
                  if (!f.startsWith('$factName|')) f
              ];
              obj.removeListFor(pairsKey);
              for (final f in others) {
                obj.addToListFor(pairsKey, f);
              }
              if (factVal == '.CLEAR') {
                // The fact's own stores below go with it.
                final StringKey? side = switch (factName) {
                  'BASESIZE' => StringKey.sizeformula,
                  'CLASSTYPE' => StringKey.classType,
                  'ABB' => StringKey.abbKr,
                  _ => null,
                };
                if (side != null) obj.removeString(side);
                return;
              }
              // FP-21: every FACT as "<FIELD>|<value>", for PREFACT.
              try {
                obj.addToListFor(pairsKey, '$factName|$factVal');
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
          // FP-143: as Java AbilityLst, `.CLEAR` (first item only) removes
          // what earlier ABILITY tokens of this category and nature put on
          // the object, and `.CLEAR.<item>` removes that item; neither may
          // have PRExxx. Before, both were kept as ability keys.
          if (!abilityClearsValid(abTok)) return;
          for (final i in abTok.items) {
            if (i == '.CLEAR') {
              _clearAbilityEntries(obj, abTok.category, abTok.nature, null);
            } else if (i.startsWith('.CLEAR.')) {
              _clearAbilityEntries(obj, abTok.category, abTok.nature, i.substring(7));
            } else {
              obj.addToListFor(ListKey.getConstant<String>('ABILITY_TOKEN_ENTRIES'),
                  [abTok.category, abTok.nature, i, ...abTok.prereqs].join('|'));
            }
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
        case 'FACE': {
          // FP-186: Java race/FaceToken (races and templates): x or x,y in
          // feet, "x" meaning "x,0"; neither may be negative.
          final m = RegExp(r'^\s*(\d+(?:\.\d+)?)\s*(?:,\s*(\d+(?:\.\d+)?)\s*)?$').firstMatch(value);
          if (m != null) {
            try {
              obj.putObject(CDOMObjectKey.getConstant<String>('FACE'), '${m.group(1)},${m.group(2) ?? '0'}');
            } catch (_) {}
          }
          return;
        }
        case 'HANDS':
          // FP-168: Java IntegerKey.CREATURE_HANDS (race and template
          // HandsToken), for PREHANDS (HandsFacet).
          try {
            final n = int.tryParse(value.trim());
            if (n != null) obj.putObject(CDOMObjectKey.getConstant<int>('CREATURE_HANDS'), n);
          } catch (_) {}
          return;
        case 'ARMS':
        case 'TAIL':
          return; // cosmetic — ignore
        case 'REACH':
          try { obj.putObject(CDOMObjectKey.getConstant<int>('REACH'), int.tryParse(value.trim()) ?? 5); } catch (_) {}
          return;
        case 'SR':
          // FP-143: Java SrLst: .CLEAR removes the SR; before, it was kept
          // as the formula ".CLEAR".
          if (value.trim() == '.CLEAR') {
            obj.removeObject(CDOMObjectKey.getConstant<String>('SR_FORMULA'));
          } else {
            try { obj.putObject(CDOMObjectKey.getConstant<String>('SR_FORMULA'), value.trim()); } catch (_) {}
          }
          return;
        case 'DR':
          // FP-143: Java DrLst: DR:.CLEAR removes the list at load. Before,
          // it was stored as a DR.
          if (value.trim() == '.CLEAR') {
            obj.removeListFor(ListKey.getConstant<String>('DR_LIST'));
            return;
          }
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
          // FP-143: as Java SpellsLst, SPELLS:.CLEARALL removes every spell
          // the earlier SPELLS tokens gave the object.
          if (value == '.CLEARALL') {
            obj.removeListFor(ListKey.getConstant<String>('INNATE_SPELLS'));
            return;
          }
          try { obj.addToListFor(ListKey.getConstant<String>('INNATE_SPELLS'), value); } catch (_) {}
          return;
        case 'UDAM':
          // UDAM:1d3 — unarmed damage (store in damage field if not already set)
          // FP-143 part 4: Java UdamLst: .CLEAR removes the object's
          // UNARMED_DAMAGE (on a class, also each level's); another UDAM
          // redefines it; an empty part (a leading, trailing or double comma)
          // fails the token. Before, .CLEAR was kept as the damage.
          if (value == '.CLEAR') {
            obj.removeString(StringKey.damage);
            if (obj is PCClass) obj.removeListFor(ListKey.getConstant<String>('UDAM_TABLE'));
            return;
          }
          if (value.startsWith(',') || value.endsWith(',') || value.contains(',,')) return;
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
          // FP-136: on an EQMOD, `ARMORTYPE:<from>|<to>` changes the item's
          // armour type (Java ChangeArmorType, ListKey.ARMORTYPE; the 3.5e
          // mithral mods: Medium|Light, Heavy|Medium). Every token is kept.
          // FP-143 part 4: Java eqmod ArmortypeToken: exactly one '|' with a
          // type on each side, else the token fails; it is an EQMOD token
          // only, so an EQMOD no longer also sets the one ARMOR_TYPE text.
          if (obj is EqModEquipment || obj is EquipmentModifier) {
            if (!separatorsOk(value, '|') || value.indexOf('|') != value.lastIndexOf('|') || !value.contains('|')) return;
            obj.addToListFor(ListKey.getConstant<String>('ARMORTYPE_CHANGES'), value);
            return;
          }
          // ARMORTYPE:LIGHT/MEDIUM/HEAVY — armour category for proficiency checks.
          try { obj.putObject(CDOMObjectKey.getConstant<dynamic>('ARMOR_TYPE'), value.trim().toUpperCase()); } catch (_) {}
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
          // FP-143 part 4: Java eqmod ChargesToken: exactly one '|', two
          // whole numbers (Integer.parseInt), min not below 0, max not below
          // min, else the token fails; IntegerKey.MIN_CHARGES and MAX_CHARGES,
          // the last wins. Before, only the max was kept (unread).
          {
            final pipe = value.indexOf('|');
            if (pipe < 0) return; // a second '|' leaves the max text no number
            final whole = RegExp(r'^[+-]?[0-9]+$');
            final minS = value.substring(0, pipe), maxS = value.substring(pipe + 1);
            if (!whole.hasMatch(minS) || !whole.hasMatch(maxS)) return;
            final min = int.tryParse(minS), max = int.tryParse(maxS);
            if (min == null || max == null || min < 0 || min > max) return;
            obj.putInt(IntegerKey.minCharges, min);
            obj.putInt(IntegerKey.maxCharges, max);
          }
          return;
        case 'ITYPE':
          // ITYPE:TYPE1.TYPE2 — additional item types
          // FP-143 part 4: Java eqmod ItypeToken (AbstractTokenWithSeparator):
          // each token replaces ListKey.ITEM_TYPES (the last wins); an empty
          // part or a type "double" (any case) fails the token, which then
          // changes nothing. Before, each token added to the list.
          {
            if (!separatorsOk(value, '.')) return;
            final types = value.split('.');
            if (types.any((t) => t.toLowerCase() == 'double')) return;
            final key = ListKey.getConstant<String>('ITYPE_LIST');
            obj.removeListFor(key);
            for (final t in types) {
              try { obj.addToListFor(key, t.toUpperCase()); } catch (_) {}
            }
          }
          return;
        case 'MODS':
          // MODS:YES/NO/REQUIRED — whether equipment mods can be applied;
          // FP-96: REQUIRED items are bought only customised (Java
          // EqModControl.getModifiersRequired).
          // FP-143: Java ModsToken, ObjectKey.MOD_CONTROL (EqModControl, the
          // exact name), the last wins. Before, dropped. FP-96: REQUIRED items
          // are bought only customised (Java EqModControl.getModifiersRequired).
          if (const {'YES', 'NO', 'REQUIRED'}.contains(value)) {
            obj.putObject(CDOMObjectKey.getConstant<dynamic>('MOD_CONTROL'), value);
          }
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
          // Special property for equipment — store for display.
          // FP-143: Java SpropToken (equipment and modifier): .CLEAR removes
          // the list; before, it was kept as a property.
          if (value.trim() == '.CLEAR') {
            obj.removeListFor(ListKey.getConstant<String>('SPROP_LIST'));
            return;
          }
          try { obj.addToListFor(ListKey.getConstant<String>('SPROP_LIST'), value.trim()); } catch (_) {}
          return;

        // ---- Class skill lists ----
        case 'CSKILL':
          applySkillCostToken(obj, 'CSKILL', 'CLASS_SKILLS', value);
          return;
        case 'CCSKILL':
          applySkillCostToken(obj, 'CCSKILL', 'CROSS_CLASS_SKILLS', value);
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
          // FP-143: Java WeaponbonusToken: WEAPONBONUS:<prof>|TYPE=<t>|...|ALL,
          // the weapon proficiencies offered as a bonus choice. Each item is
          // its own list entry (ListKey.WEAPONBONUS); an empty item, or ALL
          // with another item, refuses the line. Before, a line with one prof
          // was dropped and a longer one kept whole. FP-167a: a race,
          // template or class with it can restore a PCG's sourced
          // WEAPONPROF line.
          // FP-188 (FP-167 Z review N3): an item Java's getTypeOrPrimitive
          // cannot make a reference of ("TYPE=" alone, "!TYPE=x") fails the
          // line too (WeaponbonusToken 86-89).
          final wp = value.split('|');
          if (wp.any((t) => t.isEmpty || (t != 'ALL' && !typeOrPrimitiveOk(t))) ||
              (wp.contains('ALL') && wp.length > 1)) {
            return;
          }
          for (final t in wp) {
            obj.addToListFor(ListKey.getConstant<String>('WEAPON_BONUS_LIST'), t);
          }
          return;
        case 'SPELLKNOWN':
          // FP-89 5c: SPELLKNOWN:CLASS|Wizard=1|Spell,Spell|... (Java's
          // global SpellknownLst): the spells are known in that class while
          // the character has the object.
          // FP-166: parsed as Java's SpellknownLst (plugin/lsttokens/
          // SpellknownLst.java 65-125, subParse 143-205): the same parse as
          // SpelllevelLst (PREs off the end, names=level|spells pairs,
          // Integer.decode, comma checks, any error fails the whole token),
          // but CLASS only; every entry keeps the token's PREs
          // (tpr.addAllPrerequisites), which the facade judges. Before, a
          // PRE ended the parse and was dropped.
          {
            final bar = value.indexOf('|');
            final entries = bar > 0 && value.substring(0, bar).toUpperCase() == 'CLASS'
                ? spellLevelEntries(value)
                : null;
            if (entries == null) return;
            final pres = spellLevelPrereqs(value);
            for (final (name, level, spell) in entries) {
              try {
                obj.addToListFor(ListKey.getConstant<String>('SPELLKNOWN_CLASS'),
                    SpellLevelEntry(name, level, spell, pres).format());
              } catch (_) {}
            }
          }
          return;
        case 'SPELLLIST':
        case 'SKILLLIST':
          // FP-143 part 3: Java SpelllistToken / SkilllistToken on a class
          // line: "count|list|list" is one choice, put in
          // ObjectKey.SPELLLIST_CHOICE / SKILLLIST_CHOICE, so the last
          // token wins. Kept as its text (the facets that drive the choice
          // are not wired); a token Java refuses is dropped.
          if (classListChoiceValid(value)) {
            try { obj.putObject(CDOMObjectKey.getConstant<String>('${tagUp}_CHOICE_TEXT'), value); } catch (_) {}
          }
          return;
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
          applyStartSkillPts(obj, value);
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
          // FP-143 part 4: Java eqmod ReplacesToken (AbstractTokenWithSeparator,
          // ','): each token replaces ListKey.REPLACED_KEYS (the last wins)
          // with its comma-separated keys; an empty part fails the token.
          // Before, each token added, split at '|' (8 data lines list two keys
          // with a comma and were kept as one key).
          {
            if (!separatorsOk(value, ',')) return;
            final key = ListKey.getConstant<String>('REPLACES_LIST');
            obj.removeListFor(key);
            for (final r in value.split(',')) {
              try { obj.addToListFor(key, r); } catch (_) {}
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
        case 'XTRAFEATS':
          // FP-143 part 3: Java pcclass XtrafeatsToken: IntegerKey.START_FEATS,
          // a whole number not below 0 (0 only warned), the last wins.
          // Before, kept unread in EXTRA_TOKENS_MAP.
          final feats = int.tryParse(value);
          if (feats != null && feats >= 0) obj.putInt(IntegerKey.startFeats, feats);
          return;
        case 'EDR':
          // FP-143 part 3: Java equipment EdrToken (AbstractIntToken, min 1):
          // IntegerKey.EDR, the last wins. Before, kept unread in
          // EXTRA_TOKENS_MAP. Part 4 (review N3): the token fails when the
          // game mode sets the EDR code control (codeControl.lst EDR:x).
          if (edrControlled) {
            PCGenLogging.lstError('EDR is disabled when EDR control is used: $value');
            return;
          }
          final edr = int.tryParse(value);
          if (edr != null && edr >= 1) obj.putInt(IntegerKey.edr, edr);
          return;
        case 'DEITY':
          // FP-153: Java's class DeityToken: DEITY:x|y, the deities a member
          // may follow (LegalDeityFacet). FP-143 part 3: as Java, each token
          // empties ListKey.DEITY first, so the last token wins, and a value
          // with an empty part is refused.
          if (obj is! PCClass) return;
          if (value.isEmpty || value.startsWith('|') || value.endsWith('|') || value.contains('||')) return;
          final deityKey = ListKey.getConstant<String>('DEITY');
          obj.removeListFor(deityKey);
          // FP-143 part 4 (review N6): the names as written, not trimmed
          // (Java's DeityToken: "Pelor| Hextor" names " Hextor").
          for (final d in value.split('|')) {
            obj.addToListFor(deityKey, d);
          }
          return;
        case 'NAMEISPI':
        case 'DESCISPI':
          // FP-143: Java NameispiLst / DescispiLst (AbstractYesNoToken):
          // ObjectKey.NAME_PI / DESC_PI, the last wins. Before, dropped (the
          // case was spelled DESCISIP).
          final pi = yesNoToken(value);
          if (pi != null) {
            obj.putObject(CDOMObjectKey.getConstant<bool>(tagUp == 'NAMEISPI' ? 'NAME_PI' : 'DESC_PI'), pi);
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
          // FP-164: Java template GenderlockToken: ObjectKey.GENDER_LOCK,
          // Gender.valueOf (exact), the last wins; another value fails the
          // token. Before, any text, kept in a list nothing read.
          if (Gender.byJavaName(value) != null) {
            obj.putObject(CDOMObjectKey.getConstant<String>('GENDER_LOCK'), value);
          }
          return;

        // ---- Class options ----
        case 'ALLOWBASECLASS':
          // ALLOWBASECLASS:YES/NO — whether prestige class allows base class levels
          try { obj.putObject(CDOMObjectKey.getConstant<bool>('ALLOW_BASE_CLASS'),
              value.trim().toUpperCase() == 'YES'); } catch (_) {}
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
              // FP-143 part 4: Java FactSetParser: the values are a set (a
              // repeat is not added again); .CLEARALL, first only, removes the
              // set; anywhere else it fails the token. Java's own code has two
              // slips this does not copy: after .CLEARALL it also adds
              // ".CLEARALL" as a value (no continue), and its first-argument
              // test never fails (firstToken is only cleared by .CLEARALL).
              final setKey = ListKey.getConstant<String>('FACTSET_$factName');
              final values = [for (final fv in value.substring(pipeIdx + 1).split('|')) fv.trim()];
              if (values.skip(1).contains('.CLEARALL')) return;
              final set = [...obj.getSafeListFor(setKey)];
              for (final fvt in values) {
                if (fvt == '.CLEARALL') {
                  set.clear();
                } else if (fvt.isNotEmpty && !set.contains(fvt)) {
                  set.add(fvt);
                }
              }
              obj.removeListFor(setKey);
              for (final v in set) {
                try { obj.addToListFor(setKey, v); } catch (_) {}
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
          // FP-143 part 4: Java subclass ChoiceToken: TYPE|value with one '|',
          // the type SCHOOL, SUBSCHOOL or DESCRIPTOR (as written), else the
          // token fails; ObjectKey.CHOICE, one choice, the last wins. Kept as
          // the one entry of CHOICE_LIST (the facade reads its first).
          if (obj is SubClass) {
            final pipe = value.indexOf('|');
            if (!separatorsOk(value, '|') || pipe < 0 || pipe != value.lastIndexOf('|')) return;
            if (!const {'SCHOOL', 'SUBSCHOOL', 'DESCRIPTOR'}.contains(value.substring(0, pipe))) return;
            obj.removeListFor(ListKey.getConstant<String>('CHOICE_LIST'));
          }
          try { obj.addToListFor(ListKey.getConstant<String>('CHOICE_LIST'), value); } catch (_) {}
          return;

        // ---- Container capacity ----
        case 'CONTAINS':
          // CONTAINS:Weight|AMOUNT=N — how much a container holds
          // FP-143 part 4: Java equipment ContainsToken: each token removes
          // the capacity and sets it again, so the last token wins; a value
          // Java refuses ([containsValid]) changes nothing. Before, each
          // token was appended (the reader took the last one).
          if (!containsValid(value)) return;
          {
            final key = ListKey.getConstant<String>('CONTAINS_LIST');
            obj.removeListFor(key);
            try { obj.addToListFor(key, value); } catch (_) {}
          }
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
          // ALTTYPE:Sword.Short — alternate type for equipment display.
          // FP-143: as Java AlttypeToken (the alternate head's TYPE list):
          // a leading .CLEAR empties the list, REMOVE.x removes x, ADD.x
          // adds x; an empty part, a lone REMOVE/ADD, ADD.REMOVE, REMOVE.ADD
          // or a later CLEAR refuses the whole line. Before, .CLEAR and
          // REMOVE were kept as types.
          final altKey = ListKey.getConstant<String>('ALT_TYPE_LIST');
          var altRest = value;
          var altClear = false;
          if (altRest.startsWith('.CLEAR')) {
            altClear = true;
            if (altRest.length == 6) {
              altRest = '';
            } else if (altRest[6] == '.' && altRest.length > 7) {
              altRest = altRest.substring(7);
            } else {
              return;
            }
          }
          final altOps = <(bool, String)>[]; // (remove?, type)
          if (altRest.isNotEmpty) {
            final parts = altRest.split('.');
            if (parts.any((t) => t.isEmpty)) return;
            var bAdd = false, bRemove = false;
            for (final t in parts) {
              if (t == 'ADD') {
                if (bRemove) return;
                bAdd = true;
              } else if (t == 'REMOVE') {
                if (bAdd) return;
                bRemove = true;
              } else if (t == 'CLEAR') {
                return;
              } else {
                altOps.add((bRemove, t));
                bAdd = bRemove = false;
              }
            }
            if (bAdd || bRemove) return;
          }
          if (altClear) obj.removeListFor(altKey);
          for (final (remove, t) in altOps) {
            if (remove) {
              obj.removeFromListFor(altKey, t);
            } else {
              obj.addToListFor(altKey, t);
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
        case 'PROHIBITED':
          // FP-143: Java pcclass ProhibitedToken: PROHIBITED:<school>,...;
          // each value but None is a SCHOOL and a SUBSCHOOL SpellProhibitor
          // on ListKey.PROHIBITED_SPELLS (SpellProhibitorFacet reads them).
          // No .CLEAR, as Java. Before, dropped.
          for (final v in value.split(',')) {
            if (v.isEmpty || v.toLowerCase() == 'none') continue;
            for (final t in [ProhibitedSpellType.school, ProhibitedSpellType.subSchool]) {
              obj.addToListFor(ListKey.getConstant<SpellProhibitor>('PROHIBITED_SPELLS'),
                  SpellProhibitor()
                    ..type = t
                    ..addValue(v));
            }
          }
          return;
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
          // UMULT:N — the unarmed damage multiplier. FP-143: as Java UmultLst
          // (IntegerKey.UMULT, AbstractIntToken min 1): one number, the last
          // wins, .CLEAR removes it, anything else is refused. Before, a list
          // of the texts (read nowhere).
          if (value == '.CLEAR') {
            obj.removeInt(IntegerKey.umult);
          } else {
            final n = int.tryParse(value);
            if (n != null && n >= 1) obj.putInt(IntegerKey.umult, n);
          }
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

        case 'SOURCELINK':
          // FP-143: Java StringKey.SOURCE_LINK (AbstractStringToken, the
          // last wins); before, dropped. The SOURCELINK export token reads it.
          obj.putString(StringKey.sourceLink, value);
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

  /// FP-143: Java AbilityLst `.CLEAR` / `.CLEAR.<item>`: drops the ABILITY
  /// entries of [category] and [nature] ([item] null: all of them) from
  /// [obj], and the grants they made: for AUTOMATIC AUTO_ABILITY_REFS,
  /// AUTO_ABILITY_REF_PRES and AUTO_ABILITIES; for VIRTUAL (FP-143 part 2
  /// review N1) VIRTUAL_ABILITY_REFS and VIRTUAL_ABILITY_REF_PRES.
  static void _clearAbilityEntries(CDOMObject obj, String category, String nature, String? item) {
    List<String> keep(String key, bool Function(String) drop) {
      final lk = ListKey.getConstant<String>(key);
      final all = [...obj.getSafeListFor(lk)];
      final kept = [for (final e in all) if (!drop(e)) e];
      if (kept.length != all.length) {
        obj.removeListFor(lk);
        for (final e in kept) {
          obj.addToListFor(lk, e);
        }
      }
      return [for (final e in all) if (drop(e)) e];
    }

    keep('ABILITY_TOKEN_ENTRIES', (e) {
      final f = e.split('|');
      return f.length >= 3 && f[0] == category && f[1] == nature && (item == null || f[2] == item);
    });
    bool isRef(String r) => item == null ? r.startsWith('$category|') : r == '$category|$item';
    if (nature == 'VIRTUAL') {
      keep('VIRTUAL_ABILITY_REFS', isRef);
      keep('VIRTUAL_ABILITY_REF_PRES', (e) => isRef(e.split('\t').first));
      return;
    }
    if (nature != 'AUTOMATIC') return;
    final gone = keep('AUTO_ABILITY_REFS', isRef);
    keep('AUTO_ABILITY_REF_PRES', (e) => isRef(e.split('\t').first));
    final keys = [for (final r in gone) r.substring(category.length + 1)];
    keep('AUTO_ABILITIES', (k) => keys.remove(k));
  }

  /// Java AbstractYesNoToken: Y/YES is true, N/NO false (any case); else
  /// null (a parse failure).
  /// FP-143 part 4 (review N3): the loading game mode sets the EDR code
  /// control (Java ControlUtilities.hasControlToken(context, CControl.EDR));
  /// SourceFileLoader sets it for each load.
  static bool edrControlled = false;

  /// Java AbstractTokenWithSeparator.checkForIllegalSeparator: no leading,
  /// trailing or doubled [sep] (and not empty).
  static bool separatorsOk(String value, String sep) =>
      value.isNotEmpty && !value.startsWith(sep) && !value.endsWith(sep) && !value.contains('$sep$sep');

  /// FP-143 part 4: Java pcclass StartskillptsToken: FormulaKey
  /// START_SKILL_POINTS, a formula (the last wins), kept as its text in
  /// START_SKILL_PTS_FORMULA and worked out for the character by the facade.
  /// (An empty value never reaches here, as Java's parseNonEmptyToken
  /// refuses it.) The whole number START_SKILL_PTS (2 for a formula) stays
  /// for the readers that show it.
  static void applyStartSkillPts(CDOMObject obj, String value) {
    obj.putObject(CDOMObjectKey.getConstant<String>('START_SKILL_PTS_FORMULA'), value);
    try { obj.putObject(CDOMObjectKey.getConstant<int>('START_SKILL_PTS'), int.tryParse(value.trim()) ?? 2); } catch (_) {}
  }

  static bool? yesNoToken(String value) {
    final u = value.toUpperCase();
    if (u == 'Y' || u == 'YES') return true;
    if (u == 'N' || u == 'NO') return false;
    return null;
  }
  /// SPELLLEVEL as Java's SpelllevelLst: PRExxx parts come off the end,
  /// then CLASS or DOMAIN and pairs of `names=level|spells`; the names and
  /// the spells split at commas (a bad comma fails), the level is a whole
  /// number (Integer.decode). One entry per list and spell: CLASS in
  /// SPELLLEVEL_CLASS, DOMAIN in SPELLLEVEL_DOMAIN (and the domain's own
  /// DOMAIN_SPELLS, level:spell), each `name|level|spell`. Any error fails
  /// the whole token, so nothing is added. FP-143 part 4: before, a DOMAIN
  /// list kept its spells joined ("Fireball,Lightning Bolt") and one name,
  /// a CLASS token kept the good pairs of a bad one, and other first words
  /// were stored for spells (SPELL_CLASS_LEVELS, read nowhere).
  void _parseSpellLevel(T obj, String value) {
    final entries = spellLevelEntries(value);
    if (entries == null) return;
    final domain = value.substring(0, value.indexOf('|')).toUpperCase() == 'DOMAIN';
    // FP-165: every entry keeps the token's PREs (Java subParse:
    // tpr.addAllPrerequisites(prereqs)); the facade judges them.
    final pres = spellLevelPrereqs(value);
    for (final (name, level, spell) in entries) {
      final e = SpellLevelEntry(name, level, spell, pres);
      try {
        obj.addToListFor(ListKey.getConstant<String>(domain ? 'SPELLLEVEL_DOMAIN' : 'SPELLLEVEL_CLASS'), e.format());
        if (domain) obj.addToListFor(ListKey.getConstant<String>('DOMAIN_SPELLS'), e.formatLevelSpell());
      } catch (_) {}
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

  /// FP-143: Java TypeLst (plugin/lsttokens/TypeLst.java). "a.b" adds a and
  /// b, a type already there is not added again; .CLEAR empties the list
  /// first (".CLEAR.a.b" then adds); REMOVE.x removes x; ADD.x adds x.
  /// Types ignore case (Java Type.getConstant). A token Java refuses
  /// (".CLEARx", ".." or an end dot, REMOVE.ADD, ADD.REMOVE, CLEAR inside,
  /// REMOVE or ADD last) changes nothing (Java rolls the token back).
  /// Before, every part was added: TYPE:.CLEAR gave a type "CLEAR" (168
  /// data lines), REMOVE.x the types REMOVE and x, and a type twice.
  static void applyTypeToken(CDOMObject obj, String value) {
    final key = ListKey.getConstant<String>('TYPE');
    var v = value;
    var clear = false;
    void fail(String why) => PCGenLogging.lstError('TYPE: $why: $value');
    if (v.startsWith('.CLEAR')) {
      clear = true;
      if (v.length == 6) {
        obj.removeListFor(key);
        return;
      }
      if (v[6] != '.') return fail('started with .CLEAR but the next character is not .');
      v = v.substring(7);
      if (v.isEmpty) return fail('started with .CLEAR. but no type after it');
    }
    if (v.isEmpty || v.startsWith('.') || v.endsWith('.') || v.contains('..')) {
      return fail('an empty type between dots');
    }
    final ops = <(bool, String)>[]; // (remove, type)
    var remove = false, add = false;
    for (final t in v.split('.')) {
      if (t == 'ADD') {
        if (remove) return fail('REMOVE.ADD');
        add = true;
      } else if (t == 'REMOVE') {
        if (add) return fail('ADD.REMOVE');
        remove = true;
      } else if (t == 'CLEAR') {
        return fail('CLEAR inside the list');
      } else {
        ops.add((remove, t));
        remove = false;
        add = false;
      }
    }
    if (remove) return fail('ended with REMOVE');
    if (add) return fail('ended with ADD');
    if (clear) obj.removeListFor(key);
    for (final (rem, t) in ops) {
      final have = obj.getSafeListFor(key);
      final same = [for (final x in have) if (x.toLowerCase() == t.toLowerCase()) x];
      if (rem) {
        for (final x in same) {
          obj.removeFromListFor(key, x);
        }
      } else if (same.isEmpty) {
        obj.addToListFor(key, t);
      }
    }
  }

  /// FP-188: whether Java's TokenUtilities.getTypeOrPrimitive (51-62)
  /// makes a reference of [t]. "!TYPE=" and "!TYPE." are refused (55-59).
  /// "TYPE=" and "TYPE." need what getTypeReference (67-87) takes: not
  /// empty, not starting or ending with '.', and no empty part. Any other
  /// text is a primitive reference.
  static bool typeOrPrimitiveOk(String t) {
    if (t.startsWith('!TYPE=') || t.startsWith('!TYPE.')) return false;
    if (!t.startsWith('TYPE=') && !t.startsWith('TYPE.')) return true;
    final s = t.substring(5);
    return s.isNotEmpty && !s.startsWith('.') && !s.endsWith('.') && !s.split('.').any((x) => x.isEmpty);
  }

  /// FP-143: Java CskillLst / CcskillLst: the |-separated skill references
  /// in order (a name, TYPE=, ALL, LIST); .CLEAR (first only) empties the
  /// list; .CLEAR.x removes x (a name, TYPE=, ALL or LIST). ALL with a named
  /// skill, or .CLEAR not first, is refused and changes nothing. Before,
  /// ".CLEAR" and ".CLEAR.x" were kept as skill names (49 + 62 data lines).
  static void applySkillCostToken(CDOMObject obj, String token, String listKey, String value) {
    final key = ListKey.getConstant<String>(listKey);
    String norm(String s) {
      final u = s.toUpperCase();
      return u.startsWith('TYPE.') ? 'TYPE=${u.substring(5)}' : u;
    }

    final ops = <(int, String)>[]; // 0 clear, 1 remove, 2 add
    var first = true, foundAll = false, foundOther = false;
    for (final raw in value.split('|')) {
      final t = raw.trim();
      if (t.isEmpty) continue; // Java's StringTokenizer skips empty parts
      if (t == '.CLEAR') {
        if (!first) {
          PCGenLogging.lstError('$token: .CLEAR was not the first list item: $value');
          return;
        }
        ops.add((0, ''));
      } else if (t.startsWith('.CLEAR.')) {
        ops.add((1, t.substring(7)));
      } else {
        if (t == 'ALL') {
          foundAll = true;
        } else {
          foundOther = true;
        }
        ops.add((2, t));
      }
      first = false;
    }
    if (foundAll && foundOther) {
      PCGenLogging.lstError('$token: contains ALL and a specific reference: $value');
      return;
    }
    for (final (op, t) in ops) {
      if (op == 0) {
        obj.removeListFor(key);
      } else if (op == 1) {
        for (final x in [...obj.getSafeListFor(key)]) {
          if (norm(x) == norm(t)) obj.removeFromListFor(key, x);
        }
      } else {
        obj.addToListFor(key, t);
      }
    }
  }
  /// FP-143: Java DescLst (plugin/lsttokens/DescLst.java): each DESC adds
  /// a Description to ListKey.DESCRIPTION, its PREs judged per character
  /// when shown. FP-180 fold: one parser, Description.applyLstToken.
  /// Before FP-143, one description string: a .MOD's DESC replaced it (Java
  /// adds one), .CLEAR was kept as text, and the PREs were dropped (416
  /// DESC:.CLEAR lines; 7,815 .MOD lines).
  static void applyDescToken(CDOMObject obj, String value) => Description.applyLstToken(obj, value);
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

/// FP-143 part 4: whether Java's equipment ContainsToken accepts [value]:
/// `[*|r%]weight|type[=n]|...`. Refused: an empty part; two '%'; '*' with
/// '%'; a reduction that is no whole number; a weight that is not UNLIM or
/// a number of 0 or more; a type with two '='; a type amount that is not
/// UNLIM or a number above 0.
bool containsValid(String value) {
  if (!GenericLoader.separatorsOk(value, '|')) return false;
  final decimal = RegExp(r'^[+-]?([0-9]+\.?[0-9]*|\.[0-9]+)([eE][+-]?[0-9]+)?$'); // new BigDecimal(x)
  final parts = value.split('|');
  var weight = parts.first;
  final asterisk = weight.startsWith('*');
  if (asterisk) weight = weight.substring(1);
  final percent = weight.indexOf('%'); // a second '%' leaves no number after the first
  if (percent >= 0) {
    if (asterisk) return false;
    if (!RegExp(r'^[+-]?[0-9]+$').hasMatch(weight.substring(0, percent))) return false; // Integer.valueOf
    weight = weight.substring(percent + 1);
  }
  if (weight != 'UNLIM' && !(decimal.hasMatch(weight) && double.parse(weight) >= 0)) return false;
  for (final t in parts.skip(1)) {
    final eq = t.indexOf('='); // a second '=' leaves no number after the first
    if (eq < 0) continue;
    final n = t.substring(eq + 1);
    if (n != 'UNLIM' && !(decimal.hasMatch(n) && double.parse(n) > 0)) return false;
  }
  return true;
}

/// FP-143 part 4 (review N5): Java pcclass PreracetypeToken.process, after
/// the load: a class's ObjectKey.PRERACETYPE (the last token) becomes its
/// prerequisite when the class is a monster class; else Java logs "is not a
/// Monster, but used PRERACETYPE" and adds nothing.
void applyClassPreRaceType(PCClass cls, GameMode gameMode) {
  final value = cls.getObject(CDOMObjectKey.getConstant<String>('PRERACETYPE'));
  if (value is! String || value.isEmpty) return;
  if (!cls.isMonster(gameMode)) {
    PCGenLogging.lstError('PCClass ${cls.getKeyName()} is not a Monster, but used PRERACETYPE');
    return;
  }
  final prereq = ParsedPrereq.parse('PRERACETYPE:$value');
  if (prereq != null) cls.addToListFor(ListKey.getConstant<ParsedPrereq>('PARSED_PREREQ'), prereq);
}

/// Java SpelllistToken / SkilllistToken (AbstractTokenWithSeparator): no
/// empty part, a static count above 0, at least one list, no `TYPE=` (a
/// list is named), and ALL not with a named list.
///
/// FP-143 part 4 (review N4): Java's count is FormulaFactory.getFormulaFor,
/// which must be static with intValue() above 0. Only a number is static
/// (Integer.valueOf, else Double.valueOf: "2", "+2", "2.5", "1e1"); any other
/// text is a JEPFormula, whose isStatic() is false, so "1+1" is refused as
/// in Java. Before, only a whole number was taken.
bool classListChoiceValid(String value) {
  if (value.isEmpty || value.startsWith('|') || value.endsWith('|') || value.contains('||')) return false;
  final parts = value.split('|');
  if (!_staticCountAboveZero(parts.first) || parts.length < 2) return false;
  final lists = parts.skip(1).toList();
  if (lists.any((l) => l.contains('='))) return false;
  return !(lists.contains('ALL') && lists.length > 1);
}

/// Java's `count.isStatic() && count.resolveStatic().intValue() > 0` for
/// FormulaFactory.getFormulaFor([text]).
bool _staticCountAboveZero(String text) {
  final num? n = RegExp(r'^[+-]?[0-9]+$').hasMatch(text)
      ? int.tryParse(text) // Integer.valueOf (an overflow falls to Double)
      : null;
  final value = n ?? double.tryParse(text.trim()); // Double.valueOf trims
  // intValue() above 0 is a value of 1 or more (NaN gives 0; a huge or
  // infinite value clamps to Integer.MAX_VALUE).
  return value != null && value >= 1;
}

/// FP-143 part 4: Java's SpelllevelLst parse of [value]: the
/// (list name, level, spell) entries, or null when Java fails the token.
List<(String, int, String)>? spellLevelEntries(String value) {
  // (An empty part between pipes fails as a type, a names=level or a
  // spell list, so the bad '|' needs no check of its own.)
  var parts = value.split('|');
  while (parts.isNotEmpty && RegExp(r'^!?PRE[A-Z]+:').hasMatch(parts.last)) {
    parts = parts.sublist(0, parts.length - 1);
  }
  if (parts.length < 3 || parts.length.isEven) return null;
  final type = parts[0].toUpperCase();
  if (type != 'CLASS' && type != 'DOMAIN') return null;
  final out = <(String, int, String)>[];
  for (var i = 1; i + 1 < parts.length; i += 2) {
    final eq = parts[i].indexOf('=');
    if (eq < 0) return null;
    final level = _javaIntegerDecode(parts[i].substring(eq + 1));
    final names = parts[i].substring(0, eq);
    if (level == null || names.isEmpty || !GenericLoader.separatorsOk(names, ',')) return null;
    if (!GenericLoader.separatorsOk(parts[i + 1], ',')) return null;
    for (final n in names.split(',')) {
      for (final sp in parts[i + 1].split(',')) {
        out.add((n, level, sp));
      }
    }
  }
  return out;
}

/// FP-165: the PRExxx parts [spellLevelEntries] takes off the end of a
/// SPELLLEVEL [value], in the order written (Java SpelllevelLst collects
/// them from the end; the order does not matter, all must pass).
List<String> spellLevelPrereqs(String value) {
  final parts = value.split('|');
  var i = parts.length;
  while (i > 0 && RegExp(r'^!?PRE[A-Z]+:').hasMatch(parts[i - 1])) {
    i--;
  }
  return parts.sublist(i);
}

/// Java's Integer.decode: a sign, then decimal, 0x / 0X / # hex, or a
/// leading 0 for octal. Null when Java throws.
int? _javaIntegerDecode(String s) {
  final m = RegExp(r'^([+-]?)(0[xX]|#|0(?=[0-7]))?([0-9a-fA-F]+)$').firstMatch(s);
  if (m == null) return null;
  final radix = switch (m.group(2)) { null => 10, '0' => 8, _ => 16 };
  final n = int.tryParse(m.group(3)!, radix: radix);
  if (n == null || n > 0x7fffffff + (m.group(1) == '-' ? 1 : 0)) return null;
  return m.group(1) == '-' ? -n : n;
}

/// Java Vision.getVision's identity of a vision text: its type and its
/// distance ("Darkvision (60')" and "Darkvision (60)" are the same;
/// "Normal" has distance 0), as Vision.equals compares them.
///
/// FP-143 part 4 (review N1): the type ignores case, as Java's
/// VisionType.getVisionType (a CaseInsensitiveString key).
String visionIdentity(String text) {
  final t = text.trim();
  final open = t.indexOf('(');
  if (open < 0) return '${t.toUpperCase()}|0';
  var d = t.substring(open + 1);
  if (d.endsWith(')')) d = d.substring(0, d.length - 1);
  if (d.endsWith("'")) d = d.substring(0, d.length - 1);
  return '${t.substring(0, open).trim().toUpperCase()}|${d.trim()}';
}

/// FP-143 part 4 (review N2): whether Java's Vision.getVision accepts
/// [text] ("Darkvision (60')", "Darkvision (60)" or "Darkvision"). It
/// throws on a comma; with no '(' on a ')' or a quote; else when the first
/// ')' is not the last character, a quote is not just before it, the
/// distance is empty, or a distance with a quote is not a whole number.
bool isValidVisionText(String text) {
  if (text.contains(',')) return false;
  final quote = text.indexOf("'");
  final open = text.indexOf('(');
  if (open < 0) return !text.contains(')') && quote < 0;
  final length = text.length;
  if (text.indexOf(')') != length - 1) return false;
  var endDistance = length - 1;
  if (quote >= 0) {
    if (quote != length - 2) return false;
    endDistance--;
  }
  if (endDistance < open + 1) return false;
  final dist = text.substring(open + 1, endDistance);
  if (dist.isEmpty) return false;
  if (quote >= 0 && !RegExp(r'^[+-]?[0-9]+$').hasMatch(dist)) return false; // Integer.parseInt: no spaces
  return true;
}

/// FP-143 part 3: Java's race and pcclass LangbonusToken on [obj]'s
/// LANG_BONUS: each language added; `.CLEAR` (first only) empties the
/// list, `.CLEAR.x` removes x (`TYPE.x` and `TYPE=x` the same); ALL with a
/// named language, an empty part or a misplaced `.CLEAR` refuse the whole
/// token, which then changes nothing (Java's load rolls it back). Before,
/// `.CLEAR` and `.CLEAR.x` were kept as languages.
void applyLangBonus(CDOMObject obj, String value) {
  if (value.isEmpty || value.startsWith(',') || value.endsWith(',') || value.contains(',,')) return;
  // FP-143 part 4 (review N1): names ignore case, as Java finds language
  // references.
  String norm(String s) {
    final u = s.toUpperCase();
    return u.startsWith('TYPE.') ? 'TYPE=${u.substring(5)}' : u;
  }
  final key = ListKey.getConstant<String>('LANG_BONUS');
  final list = [...obj.getSafeListFor(key)];
  var any = false, other = false;
  final parts = [for (final p in value.split(',')) p.trim()];
  for (var i = 0; i < parts.length; i++) {
    final t = parts[i];
    if (t == '.CLEAR') {
      if (i > 0) return;
      list.clear();
    } else if (t.startsWith('.CLEAR.')) {
      final gone = norm(t.substring(7));
      if (gone.isEmpty) return;
      list.removeWhere((e) => norm(e) == gone);
    } else {
      if (t == 'ALL') {
        any = true;
      } else {
        other = true;
      }
      list.add(t);
    }
  }
  if (any && other) return;
  obj.removeListFor(key);
  for (final l in list) {
    obj.addToListFor(key, l);
  }
}
