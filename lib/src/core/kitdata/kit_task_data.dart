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

// Data-only kit tasks (FP-18): what KitLoader reads from one kit line.
//
// Each class holds the load-time fields of the Java class in
// pcgen.core.kit (pcgen-java 798dca368e), with Java's field and setter names,
// and nothing else. Java's apply-time fields (theClass, actingQuantity,
// skillsToAdd, ...) and testApply/apply are not here: the port's translated
// apply classes in lib/src/core/kit do not compile yet and are excluded from
// analysis. Kit apply (FP-61) builds on these classes or merges them into
// the apply classes.
//
// References are by key (CDOMSimpleSingleRef) or by type (CDOMTypeRef) and
// are not resolved at load. PRExxx tokens are kept as ParsedPrereq, as the
// port does for other loaded objects (Java parses them into Prerequisites).
import 'package:flutter_pcgen/src/base/formula/formula.dart';
import 'package:flutter_pcgen/src/cdom/base/cdom_reference.dart';
import 'package:flutter_pcgen/src/cdom/reference/cdom_single_ref.dart';
import 'package:flutter_pcgen/src/core/ability.dart';
import 'package:flutter_pcgen/src/core/ability_category.dart';
import 'package:flutter_pcgen/src/core/deity.dart';
import 'package:flutter_pcgen/src/core/domain.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/core/equipment_modifier.dart';
import 'package:flutter_pcgen/src/core/kit.dart';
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
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';

/// Java BaseKit.OptionBound: OPTION:min,max, as formula text.
class KitOptionBound {
  final String min;
  final String max;
  KitOptionBound(this.min, this.max);
}

/// Java BaseKit: the fields every kit task has.
abstract class KitTaskData {
  String? sourceURI;

  /// Java `bounds` (OPTION).
  List<KitOptionBound>? bounds;

  /// Java's prerequisites (ConcretePrereqObject), as parsed PRExxx tokens.
  final List<ParsedPrereq> prereqs = [];

  void setSourceURI(String? uri) => sourceURI = uri;
  void setOptionBounds(String min, String max) => (bounds ??= []).add(KitOptionBound(min, max));
  bool isOptional() => bounds != null;
  void addParsedPrereq(ParsedPrereq p) => prereqs.add(p);

  /// Java getObjectName().
  String getObjectName();
}

/// Java KitAbilities (ABILITY:, FEAT: lines).
class KitAbilitiesData extends KitTaskData {
  bool? free;
  int? choiceCount;
  final List<CDOMReference<Ability>> abilities = [];
  CDOMSingleRef<AbilityCategory>? catRef;

  void setFree(bool v) => free = v;
  bool isFree() => free == true;
  void setCount(int v) => choiceCount = v;
  void addAbility(CDOMReference<Ability> ref) => abilities.add(ref);
  void setCategory(CDOMSingleRef<AbilityCategory> ref) => catRef = ref;
  @override
  String getObjectName() => 'Abilities';
}

/// Java KitAlignment (ALIGN:).
class KitAlignmentData extends KitTaskData {
  List<CDOMSingleRef<PCAlignment>>? alignments;
  void addAlignment(CDOMSingleRef<PCAlignment> ref) => (alignments ??= []).add(ref);
  @override
  String getObjectName() => 'Alignment';
}

/// Java KitBio (NAME:, GENDER:, AGE:).
class KitBioData extends KitTaskData {
  String? theCharacterName;
  int? theCharacterAge;

  /// Java keeps both theGenders (references) and theGenderNames; the port
  /// keeps the names.
  List<String>? theGenderNames;

  void setCharacterName(String v) => theCharacterName = v;
  void setCharacterAge(int v) => theCharacterAge = v;
  void addGender(String name) => (theGenderNames ??= []).add(name);
  @override
  String getObjectName() => 'Bio Settings';
}

/// Java KitClass (CLASS:).
class KitClassData extends KitTaskData {
  CDOMSingleRef<PCClass>? pcClass;
  Formula? levelFormula;
  CDOMReference<SubClass>? subClass;

  void setPcclass(CDOMSingleRef<PCClass> ref) => pcClass = ref;
  void setLevel(Formula f) => levelFormula = f;
  void setSubClass(CDOMReference<SubClass> ref) => subClass = ref;
  @override
  String getObjectName() => 'Classes';
}

/// Java KitDeity (DEITY:).
class KitDeityData extends KitTaskData {
  CDOMSingleRef<Deity>? theDeityRef;
  Formula? choiceCount;
  List<CDOMSingleRef<Domain>>? theDomains;

  void setDeity(CDOMSingleRef<Deity> ref) => theDeityRef = ref;
  void setCount(Formula f) => choiceCount = f;
  void addDomain(CDOMSingleRef<Domain> ref) => (theDomains ??= []).add(ref);
  @override
  String getObjectName() => 'Deity';
}

/// Java KitFunds (FUNDS:).
class KitFundsData extends KitTaskData {
  String? name;
  Formula? quantity;

  void setName(String v) => name = v;
  void setQuantity(Formula f) => quantity = f;
  @override
  String getObjectName() => 'Funds';
}

/// Java EqModRef: an equipment modifier and its associations (EQMOD:).
class KitEqModRef {
  final CDOMSingleRef<EquipmentModifier> eqMod;
  List<String>? choices;
  KitEqModRef(this.eqMod);
  void addChoice(String choice) => (choices ??= []).add(choice);
}

/// Java NamedFormula in KitGear.lookupList (LOOKUP:table,formula).
class KitNamedFormula {
  final String name;
  final Formula formula;
  KitNamedFormula(this.name, this.formula);
}

/// Java KitGear (GEAR:, and the entries of a TABLE).
class KitGearData extends KitTaskData {
  Formula? quantity;
  int? maxCost;
  CDOMReference<Equipment>? equip;
  List<KitEqModRef>? mods;
  String? theLocationStr;
  bool? sizeToPC;
  CDOMSingleRef<SizeAdjustment>? size;
  List<KitNamedFormula>? lookupList;

  void setQuantity(Formula f) => quantity = f;
  void setMaxCost(int v) => maxCost = v;
  void setEquipment(CDOMReference<Equipment> ref) => equip = ref;
  void addModRef(KitEqModRef ref) => (mods ??= []).add(ref);
  void setLocation(String v) => theLocationStr = v;
  void setSizeToPC(bool v) => sizeToPC = v;
  void setSize(CDOMSingleRef<SizeAdjustment> ref) => size = ref;
  void loadLookup(String table, Formula f) => (lookupList ??= []).add(KitNamedFormula(table, f));
  @override
  String getObjectName() => 'Gear';
}

/// Java KitKit (KIT:).
class KitKitData extends KitTaskData {
  final List<CDOMSingleRef<Kit>> availableKits = [];
  void addKit(CDOMSingleRef<Kit> ref) => availableKits.add(ref);
  @override
  String getObjectName() => 'Kit';
}

/// Java KitLangBonus (LANGBONUS:).
class KitLangBonusData extends KitTaskData {
  final List<CDOMSingleRef<Language>> langList = [];
  void addLanguage(CDOMSingleRef<Language> ref) => langList.add(ref);
  @override
  String getObjectName() => 'Languages';
}

/// Java KitLevelAbility (LEVELABILITY:).
class KitLevelAbilityData extends KitTaskData {
  CDOMSingleRef<PCClass>? theClassName;
  int theLevel = 0;

  /// Java `add`, a PersistentTransitionChoice made from the ADD type by
  /// Compatibility.processOldAdd; the port keeps the text (e.g. PROMPT:FEAT).
  String? add;
  final List<String> choiceList = [];

  void setClass(CDOMSingleRef<PCClass> ref) => theClassName = ref;
  void setLevel(int v) => theLevel = v;
  void setAdd(String v) => add = v;
  void addChoice(String v) => choiceList.add(v);
  @override
  String getObjectName() => 'Class Feature';
}

/// Java KitProf (PROF:).
class KitProfData extends KitTaskData {
  final List<CDOMSingleRef<WeaponProf>> profList = [];
  bool? racialProf;
  int? choiceCount;

  void addProficiency(CDOMSingleRef<WeaponProf> ref) => profList.add(ref);
  void setRacialProf(bool v) => racialProf = v;
  void setCount(int v) => choiceCount = v;
  @override
  String getObjectName() => 'Proficiencies';
}

/// Java KitRace (RACE:).
class KitRaceData extends KitTaskData {
  CDOMSingleRef<Race>? theRace;
  void setRace(CDOMSingleRef<Race> ref) => theRace = ref;
  @override
  String getObjectName() => 'Race';
}

/// Java KitSelect (SELECT:).
class KitSelectData extends KitTaskData {
  Formula? theFormula;
  void setFormula(Formula f) => theFormula = f;
  @override
  String getObjectName() => 'Select';
}

/// Java KitSkill (SKILL:).
class KitSkillData extends KitTaskData {
  bool? free;
  double? rank;
  final List<CDOMReference<Skill>> skillList = [];
  CDOMSingleRef<PCClass>? className;
  int? choiceCount;
  final List<CDOMSingleRef<Language>> selection = [];

  void setFree(bool v) => free = v;
  bool isFree() => free == true;
  void setRank(double v) => rank = v;
  void addSkill(CDOMReference<Skill> ref) => skillList.add(ref);
  void setPcclass(CDOMSingleRef<PCClass> ref) => className = ref;
  void setCount(int v) => choiceCount = v;
  void addSelection(CDOMSingleRef<Language> ref) => selection.add(ref);
  @override
  String getObjectName() => 'Skills';
}

/// One entry of Java KitSpells.spells, a DoubleKeyMap of
/// KnownSpellIdentifier(spell, no level limit) and ability list to a count.
class KitSpellEntry {
  final CDOMReference<Spell> spell;
  final List<CDOMSingleRef<Ability>> abilities;
  final int count;
  KitSpellEntry(this.spell, this.abilities, this.count);
}

/// Java KitSpells (SPELLS:).
class KitSpellsData extends KitTaskData {
  /// Null until set: Java sets the game mode's default spell book at load
  /// when SPELLBOOK= is missing; the port leaves that to kit apply.
  String? spellBook;
  CDOMSingleRef<PCClass>? castingClass;
  final List<KitSpellEntry> spells = [];
  Formula? countFormula;

  void setSpellBook(String v) => spellBook = v;
  void setCastingClass(CDOMSingleRef<PCClass> ref) => castingClass = ref;
  void addSpell(CDOMReference<Spell> spell, List<CDOMSingleRef<Ability>> abilities, int count) =>
      spells.add(KitSpellEntry(spell, abilities, count));
  void setCount(Formula f) => countFormula = f;
  @override
  String getObjectName() => 'Spells';
}

/// Java KitStat (STAT:).
class KitStatData extends KitTaskData {
  final Map<CDOMSingleRef<PCStat>, Formula> statMap = {};
  void addStat(CDOMSingleRef<PCStat> stat, Formula f) => statMap[stat] = f;
  @override
  String getObjectName() => 'Stats';
}

/// Java KitTable.TableEntry.
class KitTableEntry {
  final KitGearData gear;
  final Formula lowRange;
  final Formula highRange;
  KitTableEntry(this.gear, this.lowRange, this.highRange);
}

/// Java KitTable (TABLE:).
class KitTableData extends KitTaskData {
  String? tableName;
  final List<KitTableEntry> list = [];

  void setTableName(String v) => tableName = v;
  void addGear(KitGearData gear, Formula min, Formula max) => list.add(KitTableEntry(gear, min, max));
  @override
  String getObjectName() => 'Table';
}

/// Java KitTemplate (TEMPLATE:): each template with the templates it owns.
class KitTemplateData extends KitTaskData {
  final Map<CDOMSingleRef<PCTemplate>, List<CDOMSingleRef<PCTemplate>>> templateList = {};
  void addTemplate(CDOMSingleRef<PCTemplate> ref, List<CDOMSingleRef<PCTemplate>> subList) =>
      (templateList[ref] ??= []).addAll(subList);
  @override
  String getObjectName() => 'Templates';
}
