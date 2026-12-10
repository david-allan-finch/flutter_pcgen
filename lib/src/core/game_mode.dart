// Copyright 2001 (C) Greg Bingleman <byngl@hotmail.com>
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
// Translation of pcgen.core.GameMode

import 'dart:typed_data';

import 'package:flutter_pcgen/src/cdom/base/constants.dart';
import 'package:flutter_pcgen/src/core/bio_set.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/type.dart';
import 'package:flutter_pcgen/src/core/level_info.dart';
import 'package:flutter_pcgen/src/core/system/load_info.dart';
import 'package:flutter_pcgen/src/rules/context/load_context.dart';
import 'package:flutter_pcgen/src/system/language_bundle.dart';
import 'package:flutter_pcgen/src/util/enumeration/tab.dart';

// ---------------------------------------------------------------------------
// XPTable — experience point table
// ---------------------------------------------------------------------------

class XPTable {
  final String name;
  final Map<int, int> levelXP;

  const XPTable(this.name, this.levelXP);

  int getXPForLevel(int level) => levelXP[level] ?? 0;
}

// ---------------------------------------------------------------------------
// ClassType — maps class type name to properties
// ---------------------------------------------------------------------------

class ClassType {
  String name;
  bool isMonster;
  bool xpPenalty;
  String crFormula;
  int crMod;
  int crModPriority;

  ClassType(this.name, {
    this.isMonster = false,
    this.xpPenalty = false,
    this.crFormula = 'CL',
    this.crMod = 0,
    this.crModPriority = 1,
  });

  String getName() => name;
}

// ---------------------------------------------------------------------------
// RollMethod — one dice rolling method for character creation
// ---------------------------------------------------------------------------

class RollMethod {
  final String name;
  final String sortKey;
  final String method;

  const RollMethod(this.name, this.sortKey, this.method);
}

// ---------------------------------------------------------------------------
// UnitSet — unit system (Imperial / Metric)
// ---------------------------------------------------------------------------

class UnitSet {
  final String name;
  final String heightUnit;
  final double heightFactor;
  final String heightPattern;
  final String distanceUnit;
  final double distanceFactor;
  final String distancePattern;
  final String weightUnit;
  final double weightFactor;
  final String weightPattern;

  const UnitSet({
    required this.name,
    this.heightUnit = 'ftin',
    this.heightFactor = 1.0,
    this.heightPattern = '#',
    this.distanceUnit = 'ft.',
    this.distanceFactor = 1.0,
    this.distancePattern = '#.##',
    this.weightUnit = 'lbs.',
    this.weightFactor = 1.0,
    this.weightPattern = '#.##',
  });

  /// Java UnitSet.getUnit: 'ftin' as it is; a unit starting with '~' without
  /// the '~' and with no space; any other unit after a space.
  static String shownUnit(String unit) =>
      unit == 'ftin' ? unit : unit.startsWith('~') ? unit.substring(1) : ' $unit';

  /// Java getDistanceUnit / getHeightUnit / getWeightUnit.
  String getDistanceUnit() => shownUnit(distanceUnit);
  String getHeightUnit() => shownUnit(heightUnit);
  String getWeightUnit() => shownUnit(weightUnit);

  /// Java displayDistanceInUnitSet: feet times the factor, in the pattern.
  String displayDistanceInUnitSet(num feet) => formatPattern(feet * distanceFactor, distancePattern);

  /// Java displayHeightInUnitSet: inches times the factor, in the pattern.
  String displayHeightInUnitSet(num inches) => formatPattern(inches * heightFactor, heightPattern);

  /// Java displayWeightInUnitSet: pounds times the factor, in the pattern.
  String displayWeightInUnitSet(num pounds) => formatPattern(pounds * weightFactor, weightPattern);

  /// [v] as java.text.DecimalFormat formats it with a UNITSET pattern such as
  /// "#", "#.#" or "#.###" (or with '0's): as many decimals as the pattern
  /// has after the '.', '#' ones dropped when zero, rounded half-even.
  static String formatPattern(num v, String pattern) {
    final dot = pattern.indexOf('.');
    final frac = dot < 0 ? '' : pattern.substring(dot + 1);
    final digits = frac.length, minDigits = '0'.allMatches(frac).length;
    final x = v.toDouble();
    if (x.isNaN || x.isInfinite) return '$x';
    // FP-186 R1 F2: as DecimalFormat (JDK 8+), HALF_EVEN on the double's
    // exact binary value: x = m * 2^e, so x * 10^digits is m * 10^digits / 2^-e
    // and only an exact half is a tie (0.075 is 0.07499999... and gives 0.07).
    final (m, e) = _exactBinary(x.abs());
    final n = m * BigInt.from(10).pow(digits);
    BigInt q;
    if (e >= 0) {
      q = n << e;
    } else {
      final den = BigInt.one << -e;
      q = n ~/ den;
      final twice = (n - q * den) * BigInt.two;
      if (twice > den || (twice == den && q.isOdd)) q += BigInt.one; // half-even
    }
    var s = q.toString();
    if (digits > 0) {
      s = s.padLeft(digits + 1, '0');
      s = '${s.substring(0, s.length - digits)}.${s.substring(s.length - digits)}';
      var end = s.length;
      while (end > s.length - digits + minDigits && s[end - 1] == '0') {
        end--;
      }
      s = s.substring(0, end);
      if (s.endsWith('.')) s = s.substring(0, s.length - 1);
    }
    // Java keeps the sign of a negative value that rounds to 0 ("-0").
    return x < 0 || (x == 0 && x.isNegative) ? '-$s' : s;
  }

  /// [x] (not negative, finite) as m * 2^e exactly, from its IEEE 754 bits.
  static (BigInt, int) _exactBinary(double x) {
    final b = ByteData(8)..setFloat64(0, x);
    final hi = b.getUint32(0), lo = b.getUint32(4);
    final exp = (hi >> 20) & 0x7ff;
    final mant = (BigInt.from(hi & 0xfffff) << 32) | BigInt.from(lo);
    if (exp == 0) return (mant, -1074);
    return (mant | (BigInt.one << 52), exp - 1075);
  }
}

// ---------------------------------------------------------------------------
// WieldCategory — weapon wield category definition
// ---------------------------------------------------------------------------

class WieldCategory {
  final String name;
  int hands;
  bool finessable;
  int sizeDiff;
  List<String> switchRules;    // PREVARLTEQ/PREVARGTEQ → SWITCH:
  List<String> upCategories;   // UP: progressions
  List<String> downCategories; // DOWN: progressions

  WieldCategory(this.name, {
    this.hands = 1,
    this.finessable = false,
    this.sizeDiff = 0,
    List<String>? switchRules,
    List<String>? upCategories,
    List<String>? downCategories,
  })  : switchRules = switchRules ?? [],
        upCategories = upCategories ?? [],
        downCategories = downCategories ?? [];
}

// ---------------------------------------------------------------------------
// ACType — AC calculation type definition
// ---------------------------------------------------------------------------

class ACType {
  final String name;
  final List<String> add;    // bonus types to include
  final List<String> remove; // bonus types to exclude

  /// Each ADD: / REMOVE: token as Java's ACControl (FP-106): its bonus types
  /// and the PREs that must pass for it to count.
  final List<ACControl> addControls;
  final List<ACControl> removeControls;

  const ACType(this.name,
      {this.add = const [], this.remove = const [],
      this.addControls = const [], this.removeControls = const []});
}

/// One ADD: or REMOVE: token of an ACTYPE line (FP-106, Java ACControl):
/// `REMOVE:Ability|PRESTAT:1,DEX=10|!PREABILITY:1,...` is the type Ability
/// with two PREs.
class ACControl {
  final List<String> types;
  final List<String> pres;
  const ACControl(this.types, this.pres);
}

// ---------------------------------------------------------------------------
// PointBuyCost — one entry in a point-buy table
// ---------------------------------------------------------------------------

class PointBuyCost {
  final int stat;
  final int cost;

  const PointBuyCost(this.stat, this.cost);
}

// ---------------------------------------------------------------------------
// GameMode
// ---------------------------------------------------------------------------

/// Handles game mode configuration (D&D 3.5, Pathfinder, 5e, etc).
final class GameMode implements Comparable<Object> {
  /// FP-128: the game mode's bio set (its bio/biosettings.lst), as Java's
  /// GameMode.bioSet. A source load merges its BIOSET files into a copy
  /// (DataSet.bioSet).
  BioSet _bioSet = BioSet();
  BioSet getBioSet() => _bioSet;
  void setBioSet(BioSet bioSet) => _bioSet = bioSet;

  String _name = '';
  String _displayName = '';
  String _folderName = '';

  // Context for loading game-mode-specific LST data (set during data loading)
  LoadContext? _modeContext;

  // Allowed modes and collections
  List<String> allowedModes = [];
  List<String> bonusFeatLevels = [];
  List<String> bonusStackList = [];
  List<String> bonusStatLevels = [];
  List<String> defaultDataSetList = [];
  Map<String, XPTable> xpTableInfo = {};
  List<String> skillMultiplierLevels = [];
  Map<Type, String> plusCalcs = {};
  Map<String, String> spellRangeMap = {};
  List<Type> weaponCategories = [];
  final Map<Type, String> _weaponTypeAbbrev = {};
  final Map<int, int> _xpAwards = {};
  final Map<int, String> _crSteps = {};
  final List<dynamic> _wieldCategories = [];
  final List<PointBuyCost> _pointBuyStatCosts = [];
  final List<ClassType> _classTypes = [];
  List<int>? _dieSizes;

  // Text / display properties
  String _althpAbbrev = '';

  /// The game mode's load.lst (FP-105), as Java's GameMode.getLoadInfo.
  LoadInfo? loadInfo;

  /// The rules its rules.lst defines, with their defaults (FP-105): Java's
  /// Globals.checkRule is false for a rule the game mode does not define.
  final Map<String, bool> ruleDefaults = {};
  String _althpName = '';
  String _acText = '';
  String _currencyUnit = 'gp';
  String _currencyUnitAbbrev = 'gp';
  String _damageResistanceText = '';
  String _defaultSpellbook = '';
  String _defaultUnitSet = Constants.standardUnitsetName;
  UnitSet? _selectedUnitSet; // Java GameMode.selectedUnitSet (FP-186)
  String _displayVariableText = '';
  bool _displayVariableName = false;
  bool _displayVariableValue = false;
  int _defaultMaxLevel = 20;
  bool _skillPointsPerLevelModified = true;
  // Java GameMode: Integer.MAX_VALUE when MAXNONEPICLEVEL is not set (only
  // 35e sets it, to 19). FP-132.
  int _maxNonEpicLevel = 0x7fffffff;
  String _levelUpMessage = '';
  String _hpAbbrev = 'HP';
  String _hpName = 'Hit Points';
  int _rollMethod = statMethodUser; // FP-153: Java's stat method (USER first)
  int _rollHP = 0;
  int _purchaseModeMethodNum = 0;
  String _qualifier = '';
  String _purchaseModeMethodName = '';
  String _defaultXPTableName = '';
  String _defaultCharacterType = '';
  String _spellBaseConcentration = '';
  String _spellBaseDC = '';
  String _spellRangeExpression = '';
  int _statMax = 18;
  int _statMin = 3;
  String _tabName = '';
  String _unitSetName = '';
  String _varPrefix = '';
  String _menuEntry = '';
  bool _allowFreeBooks = false;
  bool _multiHanded = false;
  String _spellListFmt = '';
  String _acformula = '';
  int _babMaxAtt = 4;
  int _babMinVal = 0;
  int _babAttCyc = 5;
  String _rollFormula = '';
  String _moveFormula = '';
  bool _xpEnabled = true;
  String _deityTerm = 'Deity';
  List<String> _gameModeDisplayNames = [];
  String _crThreshold = '';
  String _weaponReachFormula = '';
  int _shortRangeDistance = 30;
  String _rankModFormula = '';
  dynamic _featTemplate;
  int _displayOrder = 0x7fffffff; // Integer.MAX_VALUE default
  String _previewDir   = '';
  String _previewSheet = '';

  // Tokens added from miscinfo.lst
  bool _alignmentFeature = true;
  bool _domainFeature = true;
  final Map<String, bool> _tabVisible = {}; // TAB:key VISIBLE:NO
  final Map<String, String> _weaponTypeAbbrev2 = {}; // WEAPONTYPE:name|abbrev
  final List<String> _weaponCategoryNames = []; // WEAPONCATEGORY:name
  final Map<String, ACType> _acTypes = {}; // ACTYPE:name ADD/REMOVE
  final Map<String, UnitSet> _unitSets = {}; // UNITSET:name ...
  final List<WieldCategory> _wieldCategoryDefs = []; // WIELDCATEGORY: with HANDS/SIZEDIFF
  final List<String> _baseDice = []; // BASEDICE: raw entries
  int _rangepenalty = 0; // RANGEPENALTY:
  int _squareSize = 5;   // SQUARESIZE:
  String _acName = 'AC'; // ACNAME:
  String _bonusStacks = ''; // BONUSSTACKS:
  final List<String> _resizableEquipTypes = []; // RESIZABLEEQUIPTYPE:
  final List<String> _characterTypes2 = []; // CHARACTERTYPE:
  String _defaultDataset = ''; // DEFAULTDATASET:
  final List<RollMethod> _rollMethods = []; // ROLLMETHOD: with METHOD: subtoken
  final Map<String, String> _infoSheets = {}; // INFOSHEET:type|path
  final Map<String, String> _outputSheets = {}; // OUTPUTSHEET:type|path

  GameMode(String name) : _name = name, _folderName = name;

  // ---------------------------------------------------------------------------
  // Identity
  // ---------------------------------------------------------------------------

  String getName() => _name;
  void setName(String name) { _name = name; }

  String getDisplayName() => _displayName.isEmpty ? _name : _displayName;
  void setDisplayName(String name) { _displayName = name; }

  int getDisplayOrder() => _displayOrder;
  void setDisplayOrder(int order) { _displayOrder = order; }

  String getFolderName() => _folderName.isEmpty ? _name : _folderName;

  LoadContext getModeContext() =>
      _modeContext ?? (throw StateError('modeContext not initialised'));
  void setModeContext(LoadContext ctx) { _modeContext = ctx; }

  // ---------------------------------------------------------------------------
  // Die sizes
  // ---------------------------------------------------------------------------

  List<int>? getDieSizes() => _dieSizes == null ? null : List.unmodifiable(_dieSizes!);
  void setDieSizes(List<int> sizes) { _dieSizes = sizes; }

  // ---------------------------------------------------------------------------
  // Currency
  // ---------------------------------------------------------------------------

  String getCurrencyUnit() => _currencyUnit;
  void setCurrencyUnit(String unit) { _currencyUnit = unit; }
  String getCurrencyUnitAbbrev() => _currencyUnitAbbrev;
  void setCurrencyUnitAbbrev(String abbrev) { _currencyUnitAbbrev = abbrev; }

  // ---------------------------------------------------------------------------
  // Spells
  // ---------------------------------------------------------------------------

  String getDefaultSpellbook() => _defaultSpellbook;
  void setDefaultSpellBook(String book) { _defaultSpellbook = book; }

  String getSpellBaseDC() => _spellBaseDC;
  void setSpellBaseDC(String formula) { _spellBaseDC = formula; }

  String getSpellBaseConcentration() => _spellBaseConcentration;
  void setSpellBaseConcentration(String formula) { _spellBaseConcentration = formula; }

  void addSpellRange(String aRange, String aFormula) {
    spellRangeMap[aRange] = aFormula;
  }

  // ---------------------------------------------------------------------------
  // HP / levels
  // ---------------------------------------------------------------------------

  int getDefaultMaxLevel() => _defaultMaxLevel;
  void setDefaultMaxLevel(int level) { _defaultMaxLevel = level; }

  int getMaxNonEpicLevel() => _maxNonEpicLevel;
  void setMaxNonEpicLevel(int level) { _maxNonEpicLevel = level; }

  String getHPAbbrev() => _hpAbbrev;
  void setHPAbbrev(String abbrev) { _hpAbbrev = abbrev; }
  String getHPName() => _hpName;
  void setHPName(String name) { _hpName = name; }

  int getRollMethod() => _rollMethod;
  void setRollMethod(int method) { _rollMethod = method; }

  String getLevelUpMessage() => _levelUpMessage;
  void setLevelUpMessage(String msg) { _levelUpMessage = msg; }

  // ---------------------------------------------------------------------------
  // Stats
  // ---------------------------------------------------------------------------

  int getStatMax() => _statMax;
  void setStatMax(int max) { _statMax = max; }
  int getStatMin() => _statMin;
  void setStatMin(int min) { _statMin = min; }

  // ---------------------------------------------------------------------------
  // BAB / attack
  // ---------------------------------------------------------------------------

  int getBabAttCyc() => _babAttCyc;
  void setBabAttCyc(int attCyc) { _babAttCyc = attCyc; }

  int getBabMaxAtt() => _babMaxAtt;
  void setBabMaxAtt(int maxAtt) { _babMaxAtt = maxAtt; }

  int getBabMinVal() => _babMinVal;
  void setBabMinVal(int minVal) { _babMinVal = minVal; }

  // ---------------------------------------------------------------------------
  // AC
  // ---------------------------------------------------------------------------

  String getACText() => _acText;
  void setACText(String s) { _acText = s; }
  String getACFormula() => _acformula;
  void setACFormula(String formula) { _acformula = formula; }

  bool isValidACType(String acType) => true; // TODO: check AC type registry
  void addACAdds(String acType, List<dynamic> controls) {} // TODO
  void addACRemoves(String acType, List<dynamic> controls) {} // TODO
  List<dynamic> getACTypeAddString(String acType) => [];
  List<dynamic> getACTypeRemoveString(String acType) => [];
  String getACTypeName(String acType) => acType;

  // ---------------------------------------------------------------------------
  // Skill multiplier
  // ---------------------------------------------------------------------------

  /// FP-84: as Java Globals.getSkillMultiplierForLevel: the level's entry
  /// of SKILLMULTIPLIER, 1 for a level past the list (3.5e's
  /// `SKILLMULTIPLIER:4` is x4 at level 1 only). Before, x2 at every later
  /// level.
  int getSkillMultiplierForLevel(int level) {
    if (level <= 0 || level > skillMultiplierLevels.length) return 1;
    return int.tryParse(skillMultiplierLevels[level - 1]) ?? 1;
  }

  void addSkillMultiplierLevel(String skillMult) {
    skillMultiplierLevels.add(skillMult);
  }

  void removeSkillMultiplierLevels() => skillMultiplierLevels.clear();

  // ---------------------------------------------------------------------------
  // Deity
  // ---------------------------------------------------------------------------

  // ---------------------------------------------------------------------------
  // Skill costs
  // ---------------------------------------------------------------------------

  int _skillCostClass = 1;
  int _skillCostCrossClass = 2;
  int _skillCostExclusive = 0;

  int get skillCostClass => _skillCostClass;
  void setSkillCostClass(int v) { _skillCostClass = v; }

  int get skillCostCrossClass => _skillCostCrossClass;
  void setSkillCostCrossClass(int v) { _skillCostCrossClass = v; }

  int get skillCostExclusive => _skillCostExclusive;
  void setSkillCostExclusive(int v) { _skillCostExclusive = v; }

  // ---------------------------------------------------------------------------
  // Deity
  // ---------------------------------------------------------------------------

  String getDeityTerm() => _deityTerm;
  void setDeityTerm(String term) { _deityTerm = term; }

  // ---------------------------------------------------------------------------
  // XP
  // ---------------------------------------------------------------------------

  final List<String> _xpTableNames = [];
  List<String> getXPTableNames() => List.unmodifiable(_xpTableNames);
  void addXPTableName(String name) {
    if (!_xpTableNames.contains(name)) _xpTableNames.add(name);
  }

  bool isXPEnabled() => _xpEnabled;
  void setXPEnabled(bool enabled) { _xpEnabled = enabled; }

  XPTable? getXPTableNamed(String name) => xpTableInfo[name];
  XPTable? getLevelInfo(String xpTableName) => xpTableInfo[xpTableName];

  /// FP-84: each XP table's level.lst lines by their LEVEL value, as Java
  /// XPTable's infoMap (the skill rank caps were dropped before).
  final Map<String, Map<String, LevelInfo>> levelInfoByTable = {};

  /// Java XPTable.getLevelInfo(int): the line for [level], else the
  /// `LEVEL:LEVEL` line; null below level 1.
  LevelInfo? getLevelInfoFor(String xpTableName, int level) {
    if (level < 1) return null;
    final m = levelInfoByTable[xpTableName];
    if (m == null) return null;
    return m['$level'] ?? m['LEVEL'];
  }

  void addLevelInfo(String xpTableName, LevelInfo levInfo) {
    levelInfoByTable.putIfAbsent(xpTableName, () => {})[levInfo.levelString] = levInfo;
    final levelNum = int.tryParse(levInfo.levelString) ?? 0;
    final xpMin = levInfo.getMinXP();
    xpTableInfo.putIfAbsent(xpTableName, () => XPTable(xpTableName, {}));
    xpTableInfo[xpTableName]!.levelXP[levelNum] = xpMin;
  }

  Map<int, int> getXPAwards() => Map.unmodifiable(_xpAwards);
  void addXPaward(int crInteger, int value) { _xpAwards[crInteger] = value; }

  Map<int, String> getCRSteps() => Map.unmodifiable(_crSteps);
  void addCRstep(int index, String crstep) { _crSteps[index] = crstep; }

  String getCRThreshold() => _crThreshold;
  void setCRThreshold(String s) { _crThreshold = s; }

  int? getCRInteger(String cr) {
    for (final entry in _crSteps.entries) {
      if (entry.value == cr) return entry.key;
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Weapons
  // ---------------------------------------------------------------------------

  List<Type> getWeaponCategories() => List.unmodifiable(weaponCategories);
  void addWeaponCategory(Type category) { weaponCategories.add(category); }

  Set<Type> getWeaponTypes() => Set.unmodifiable(_weaponTypeAbbrev.keys);
  void addWeaponType(Type type, String abbrev) { _weaponTypeAbbrev[type] = abbrev; }
  String getWeaponTypeAbbrev(Type type) => _weaponTypeAbbrev[type] ?? '';

  String getWeaponReachFormula() => _weaponReachFormula;
  void setWeaponReachFormula(String formula) { _weaponReachFormula = formula; }

  int getShortRangeDistance() => _shortRangeDistance;
  void setShortRangeDistance(int d) { _shortRangeDistance = d; }

  // ---------------------------------------------------------------------------
  // Wield categories
  // ---------------------------------------------------------------------------

  List<dynamic> getWieldCategories() => List.unmodifiable(_wieldCategories);
  void addWieldCategory(dynamic wCat) { _wieldCategories.add(wCat); }

  // ---------------------------------------------------------------------------
  // Point buy
  // ---------------------------------------------------------------------------

  List<PointBuyCost> getPointBuyStatCosts() => List.unmodifiable(_pointBuyStatCosts);

  /// Java addPointBuyStatCost: one cost per score (a later line replaces).
  void addPointBuyStatCost(PointBuyCost pbc) {
    _pointBuyStatCosts.removeWhere((c) => c.stat == pbc.stat);
    _pointBuyStatCosts.add(pbc);
    _pointBuyStatCosts.sort((a, b) => a.stat.compareTo(b.stat));
  }

  // ---------------------------------------------------------------------------
  // FP-153 point 2: stat generation, as Java's GameMode (rollMethod,
  // purchaseMethodName, activeRollMethod, allStatsValue and the point-buy
  // table). The choice is kept here for the session (Java keeps it in the
  // game mode's preferences).
  // ---------------------------------------------------------------------------

  /// Java Constants.CHARACTER_STAT_METHOD_*.
  static const statMethodUser = 0, statMethodAllTheSame = 1, statMethodPurchase = 2, statMethodRolled = 3;

  /// FP-158: the keys of the ability categories in this game mode's
  /// miscinfo.lst, in order (Java GameMode.getAllAbilityCategories, with the
  /// data's added in DataSet.abilityCategories).
  final List<String> abilityCategoryKeys = [];

  final List<({String name, String points})> _purchaseMethods = [];
  RollMethod? _activeRollMethod;
  int _allStatsValue = 10;

  /// A METHOD line of pointbuymethods.lst (Java PointBuyMethod).
  void addPurchaseMethod(String name, String points) {
    _purchaseMethods.removeWhere((m) => m.name.toLowerCase() == name.toLowerCase());
    _purchaseMethods.add((name: name, points: points));
  }

  List<({String name, String points})> getPurchaseMethods() => List.unmodifiable(_purchaseMethods);

  ({String name, String points})? getPurchaseMethodByName(String name) {
    for (final m in _purchaseMethods) {
      if (m.name.toLowerCase() == name.toLowerCase()) return m;
    }
    return null;
  }

  /// Java setPurchaseMethodName: a name selects the purchase method.
  void setPurchaseMethodName(String name) {
    if (name.isNotEmpty) _rollMethod = statMethodPurchase;
    _purchaseModeMethodName = name;
  }

  /// Java setRollMethodExpressionByName: the roll method of that name, or
  /// back to user-entered when there is none.
  void setRollMethodExpressionByName(String name) {
    _activeRollMethod = null;
    for (final r in _rollMethods) {
      if (r.name == name) _activeRollMethod = r;
    }
    setRollMethod(_activeRollMethod == null ? statMethodUser : statMethodRolled);
  }

  RollMethod? getCurrentRollingMethod() => _activeRollMethod;

  int getAllStatsValue() => _allStatsValue;
  void setAllStatsValue(int v) => _allStatsValue = v;

  /// Java isPurchaseStatMode: costs, the purchase method chosen, and it exists.
  bool isPurchaseStatMode() =>
      _pointBuyStatCosts.isNotEmpty &&
      _rollMethod == statMethodPurchase &&
      _purchaseModeMethodName.isNotEmpty &&
      getPurchaseMethodByName(_purchaseModeMethodName) != null;

  /// Java getPurchaseModeMethodPoolFormula: "-1" when not in purchase mode.
  String getPurchaseModeMethodPoolFormula() =>
      isPurchaseStatMode() ? getPurchaseMethodByName(_purchaseModeMethodName)!.points : '-1';

  /// Java getPurchaseScoreMin / Max: the lowest and highest STAT of the table, -1 without one.
  int getPurchaseScoreMin() => _pointBuyStatCosts.isEmpty ? -1 : _pointBuyStatCosts.first.stat;
  int getPurchaseScoreMax() => _pointBuyStatCosts.isEmpty ? -1 : _pointBuyStatCosts.last.stat;

  /// Java getAbilityScoreCost(index): the cost of score min + index, a gap
  /// in the table taking the cost of the score below it. 0 without a table.
  int getAbilityScoreCost(int index) {
    if (_pointBuyStatCosts.isEmpty) return 0;
    final score = getPurchaseScoreMin() + index;
    var cost = 0;
    for (final c in _pointBuyStatCosts) {
      if (c.stat > score) break;
      cost = c.cost;
    }
    return cost;
  }

  /// Java getPurchaseModeBaseStatScore: the lowest free score (cost 0) of the
  /// table; else one below the table's lowest, at least the game mode's minimum.
  int getPurchaseModeBaseStatScore() {
    final min = getPurchaseScoreMin();
    for (var i = 0; i <= getPurchaseScoreMax() - min; i++) {
      if (getAbilityScoreCost(i) == 0) return min + i;
    }
    final v = min - 1;
    return v < _statMin ? _statMin : v;
  }

  // ---------------------------------------------------------------------------
  // Class types
  // ---------------------------------------------------------------------------

  ClassType? getClassTypeByName(String aClassKey) {
    // Java: the reference context, case ignored (FP-132 R2).
    final k = aClassKey.toUpperCase();
    for (final ct in _classTypes) {
      if (ct.name.toUpperCase() == k) return ct;
    }
    return null;
  }

  bool get hasClassTypes => _classTypes.isNotEmpty;

  void addClassType(ClassType ct) { _classTypes.add(ct); }

  // ---------------------------------------------------------------------------
  // Feat template (for FEAT category defaults per game mode)
  // ---------------------------------------------------------------------------

  dynamic getFeatTemplate() => _featTemplate;
  void setFeatTemplate(dynamic template) { _featTemplate = template; }

  // ---------------------------------------------------------------------------
  // Default datasets
  // ---------------------------------------------------------------------------

  void addDefaultDataSet(String dataSetKey) { defaultDataSetList.add(dataSetKey); }
  void clearDefaultDataSetList() { defaultDataSetList.clear(); }

  // ---------------------------------------------------------------------------
  // Misc setters from miscinfo.lst parsing
  // ---------------------------------------------------------------------------

  void setDamageResistanceText(String s) { _damageResistanceText = s; }
  void setDefaultUnitSet(String s) { _defaultUnitSet = s; }
  String getDefaultUnitSet() => _defaultUnitSet;
  String getPreviewDir()   => _previewDir;
  String getPreviewSheet() => _previewSheet;
  void setPreviewDir(String s)   { _previewDir   = s; }
  void setPreviewSheet(String s) { _previewSheet = s; }
  void setBonusFeatLevels(String s) { bonusFeatLevels.add(s); }
  void setBonusStatLevels(String s) { bonusStatLevels.add(s); }
  void setRankModFormula(String s) { _rankModFormula = s; }
  String getRankModFormula() => _rankModFormula;

  // ALT HP
  String getAltHPAbbrev() => _althpAbbrev;
  void setALTHPAbbrev(String s) { _althpAbbrev = s; }
  String getAltHPName() => _althpName;
  void setALTHPName(String s) { _althpName = s; }

  // Menu / roll / qualifier
  String getMenuEntry() => _menuEntry;
  void setMenuEntry(String s) { _menuEntry = s; }
  String getMoveFormula() => _moveFormula;
  void setMoveFormula(String s) { _moveFormula = s; }
  String getQualifier() => _qualifier;
  void setQualifier(String s) { _qualifier = s; }
  int getRollHP() => _rollHP;
  void setRollHP(int v) { _rollHP = v; }
  int getPurchaseModeMethodNum() => _purchaseModeMethodNum;
  void setPurchaseModeMethodNum(int v) { _purchaseModeMethodNum = v; }
  String getSpellListFmt() => _spellListFmt;
  void setSpellListFmt(String s) { _spellListFmt = s; }
  String getRollFormula() => _rollFormula;
  void setRollFormula(String s) { _rollFormula = s; }
  bool isAllowFreeBooks() => _allowFreeBooks;
  void setAllowFreeBooks(bool b) { _allowFreeBooks = b; }
  bool isMultiHanded() => _multiHanded;
  void setMultiHanded(bool b) { _multiHanded = b; }
  String getTabName() => _tabName;
  void setTabName(String s) { _tabName = s; }
  String getVarPrefix() => _varPrefix;
  void setVarPrefix(String s) { _varPrefix = s; }

  bool isSkillPointsPerLevelModified() => _skillPointsPerLevelModified;
  void setSkillPointsPerLevelModified(bool b) { _skillPointsPerLevelModified = b; }
  String getSpellRangeExpression() => _spellRangeExpression;
  void setSpellRangeExpression(String s) { _spellRangeExpression = s; }
  List<String> getGameModeDisplayNames() => List.unmodifiable(_gameModeDisplayNames);
  void addGameModeDisplayName(String s) { _gameModeDisplayNames.add(s); }

  void addAllowedMode(String modeName) { allowedModes.add(modeName); }
  void addPlusCalculation(Type type, String formula) { plusCalcs[type] = formula; }

  void applyPreferences() {
    // TODO: read from PCGenSettings and update fields
  }

  UnitSet? getUnitSet([String? name]) {
    final key = name ?? _defaultUnitSet;
    if (name != null) return _unitSets[key];
    // FP-186: the set SettingsHandler.setGame or Preferences selected.
    final selected = _selectedUnitSet;
    if (selected != null) return selected;
    // FP-117: Java's SettingsHandler.setGame selects the default unit set,
    // else "Imperial", which GameModeFileLoader.addDefaultUnitSet adds to
    // every game mode without one (distance ~' in #). Starfinder names
    // Imperial but defines only its own set, so Java shows 20'.
    return _unitSets[key] ?? _unitSets['Imperial'] ?? standardUnitSet;
  }

  /// Java's built-in "Imperial" unit set (Constants.STANDARD_UNITSET_*).
  static const standardUnitSet = UnitSet(
    name: 'Imperial',
    heightPattern: '#.#',
    distanceUnit: "~'",
    distancePattern: '#',
    weightPattern: '#.###',
  );

  String getPurchaseModeMethodName() => _purchaseModeMethodName;
  String getDefaultXPTableName() => _defaultXPTableName;
  String getDefaultCharacterType() => _defaultCharacterType;

  // ---------------------------------------------------------------------------
  // Code control (codeControl.lst)
  // ---------------------------------------------------------------------------

  bool isAlignmentFeatureEnabled() => _alignmentFeature;
  void setAlignmentFeature(bool v) { _alignmentFeature = v; }
  bool isDomainFeatureEnabled() => _domainFeature;
  void setDomainFeature(bool v) { _domainFeature = v; }

  // ---------------------------------------------------------------------------
  // Tab visibility (TAB: VISIBLE:NO in miscinfo.lst)
  // ---------------------------------------------------------------------------

  /// Returns true if the tab identified by [tabKey] should be shown.
  /// Defaults to true if not specified.
  bool isTabVisible(String tabKey) => _tabVisible[tabKey.toUpperCase()] ?? true;
  void setTabVisible(String tabKey, bool visible) {
    _tabVisible[tabKey.toUpperCase()] = visible;
  }

  /// FP-175a: each TAB line's NAME (`in_summary`), by tab key.
  final Map<String, String> _tabNames = {};
  void setTabInfoName(String tabKey, String name) => _tabNames[tabKey.toUpperCase()] = name;

  /// The tab's NAME as Java's TabInfo.getResolvedName gives it (an `in_`
  /// name read from LanguageBundle), or null when the game mode names none.
  String? getTabResolvedName(String tabKey) {
    final n = _tabNames[tabKey.toUpperCase()];
    return n == null ? null : LanguageBundle.resolve(n);
  }

  /// Java's GameMode.getTabName(Tab): the title of [tab]. A tab with no TAB
  /// line keeps the tab's own label (GameModeFileLoader.addDefaultTabInfo).
  String getTabTitle(Tab tab) =>
      getTabResolvedName(tab.text) ?? LanguageBundle.resolve(tab.label);

  // ---------------------------------------------------------------------------
  // ACNAME / ACTYPE
  // ---------------------------------------------------------------------------

  String getACName() => _acName;
  void setACName(String s) { _acName = s; }

  void addACType(ACType acType) { _acTypes[acType.name] = acType; }
  ACType? getACType(String name) => _acTypes[name];
  Map<String, ACType> getAllACTypes() => Map.unmodifiable(_acTypes);

  // ---------------------------------------------------------------------------
  // Weapon types / categories
  // ---------------------------------------------------------------------------

  void addWeaponTypeName(String name, String abbrev) {
    _weaponTypeAbbrev2[name] = abbrev;
  }
  Map<String, String> getWeaponTypeNames() => Map.unmodifiable(_weaponTypeAbbrev2);

  void addWeaponCategoryName(String name) { _weaponCategoryNames.add(name); }
  List<String> getWeaponCategoryNames() => List.unmodifiable(_weaponCategoryNames);

  /// FP-116: WEAPONNONPROFPENALTY (Java GameMode.getNonProfPenalty, -4 when
  /// not set).
  int nonProfPenalty = -4;

  // ---------------------------------------------------------------------------
  // Wield categories (named with HANDS/SIZEDIFF)
  // ---------------------------------------------------------------------------

  void addWieldCategoryDef(WieldCategory wc) { _wieldCategoryDefs.add(wc); }
  WieldCategory? getWieldCategoryDef(String name) {
    for (final wc in _wieldCategoryDefs) {
      if (wc.name == name) return wc;
    }
    return null;
  }
  List<WieldCategory> getAllWieldCategoryDefs() => List.unmodifiable(_wieldCategoryDefs);

  // ---------------------------------------------------------------------------
  // Unit sets
  // ---------------------------------------------------------------------------

  void addUnitSet(UnitSet us) { _unitSets[us.name] = us; }

  /// Java GameMode.selectUnitSet: selects the set named [unitSetName];
  /// false, and nothing changes, when the mode has no such set.
  bool selectUnitSet(String? unitSetName) {
    final us = unitSetName == null ? null : _unitSets[unitSetName];
    if (us == null) return false;
    _selectedUnitSet = us;
    return true;
  }

  /// Java GameMode.selectDefaultUnitSet: selects the mode's default set
  /// (miscinfo DEFAULTUNITSET); false when the mode has no such set.
  bool selectDefaultUnitSet() => selectUnitSet(_defaultUnitSet);

  /// The set selected by [selectUnitSet], or null when none was selected
  /// (Java getUnitSet before setGame).
  UnitSet? getSelectedUnitSet() => _selectedUnitSet;
  Map<String, UnitSet> getAllUnitSets() => Map.unmodifiable(_unitSets);

  // ---------------------------------------------------------------------------
  // Roll methods
  // ---------------------------------------------------------------------------

  void addRollMethod(RollMethod rm) { _rollMethods.add(rm); }
  List<RollMethod> getRollMethods() => List.unmodifiable(_rollMethods);

  // ---------------------------------------------------------------------------
  // Misc miscinfo tokens
  // ---------------------------------------------------------------------------

  int getRangePenalty() => _rangepenalty;
  void setRangePenalty(int v) { _rangepenalty = v; }

  int getSquareSize() => _squareSize;
  void setSquareSize(int v) { _squareSize = v; }

  String getBonusStacks() => _bonusStacks;
  void setBonusStacks(String v) { _bonusStacks = v; }

  void addResizableEquipType(String t) { _resizableEquipTypes.add(t); }
  List<String> getResizableEquipTypes() => List.unmodifiable(_resizableEquipTypes);

  void addCharacterType2(String t) { _characterTypes2.add(t); }
  List<String> getCharacterTypes2() => List.unmodifiable(_characterTypes2);

  String getDefaultDataset() => _defaultDataset;
  void setDefaultDataset(String s) { _defaultDataset = s; }

  // Display labels
  String _acAbbrev = 'AC';
  String getACAbrev() => _acAbbrev;
  void setACAbrev(String s) { _acAbbrev = s; }

  String _alignmentName = 'Alignment';
  String getAlignmentName() => _alignmentName;
  void setAlignmentName(String s) { _alignmentName = s; }

  // Types to hide from UI lists
  final Set<String> _hiddenFeatTypes = {};
  void addHiddenFeatType(String t) { _hiddenFeatTypes.add(t); }
  Set<String> getHiddenFeatTypes() => Set.unmodifiable(_hiddenFeatTypes);
  bool isFeatTypeHidden(String t) => _hiddenFeatTypes.contains(t);

  final Set<String> _hiddenEquipTypes = {};
  void addHiddenEquipType(String t) { _hiddenEquipTypes.add(t); }
  Set<String> getHiddenEquipTypes() => Set.unmodifiable(_hiddenEquipTypes);
  bool isEquipTypeHidden(String t) => _hiddenEquipTypes.contains(t);

  // codeControl.lst extras (Pathfinder/Starfinder)
  String _faceLabel = 'Face';
  String _statInput = 'STATSCORE';
  String _statModSave = '';
  String getFaceLabel() => _faceLabel;
  void setFaceLabel(String s) { _faceLabel = s; }
  String getStatInput() => _statInput;
  void setStatInput(String s) { _statInput = s; }
  String getStatModSave() => _statModSave;
  void setStatModSave(String s) { _statModSave = s; }

  /// FP-143 part 4 (review N3): the code controls codeControl.lst sets
  /// (Java's gamemode/codecontrol tokens, AbstractStringStoringToken on the
  /// CodeControl): the control's name, upper case, to its text. Only EDR is
  /// read so far (Java's equipment EdrToken).
  final Map<String, String> _codeControls = {};
  bool hasCodeControl(String name) => _codeControls.containsKey(name.toUpperCase());
  void setCodeControl(String name, String value) { _codeControls[name.toUpperCase()] = value; }

  // Alternate reference key for cross-mode PCC lookups (GAMEMODEKEY)
  String _gameModeKey = '';
  String getGameModeKey() => _gameModeKey.isEmpty ? _name : _gameModeKey;
  void setGameModeKey(String s) { _gameModeKey = s; }

  // Magic item enhancement cost formulas (PLUSCOST) keyed by equipment type
  final Map<String, String> _plusCosts = {};
  void addPlusCost(String equipType, String formula) { _plusCosts[equipType] = formula; }
  Map<String, String> getAllPlusCosts() => Map.unmodifiable(_plusCosts);

  void addBaseDice(String entry) { _baseDice.add(entry); }
  List<String> getBaseDice() => List.unmodifiable(_baseDice);

  // FP-121: EQSIZEPENALTY's BONUS fields (without "BONUS:"), Java's
  // EqSizePenalty: every item gets them while SYS_35WP is on.
  final List<String> _eqSizePenaltyBonuses = [];
  void addEqSizePenaltyBonus(String b) { _eqSizePenaltyBonuses.add(b); }
  List<String> getEqSizePenaltyBonuses() => List.unmodifiable(_eqSizePenaltyBonuses);

  void addInfoSheet(String type, String path) { _infoSheets[type] = path; }
  Map<String, String> getAllInfoSheets() => Map.unmodifiable(_infoSheets);

  void addOutputSheet(String type, String path) { _outputSheets[type] = path; }
  Map<String, String> getAllOutputSheets() => Map.unmodifiable(_outputSheets);

  // ---------------------------------------------------------------------------
  // Comparable / Object
  // ---------------------------------------------------------------------------

  @override
  int compareTo(Object other) {
    if (other is GameMode) return _name.compareTo(other._name);
    return 1;
  }

  @override
  String toString() => getDisplayName();
}
