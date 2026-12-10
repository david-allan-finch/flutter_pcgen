// Copyright 2005 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.cdom.enumeration.StringKey

// Typesafe enumeration of legal String characteristics of a CDOMObject.
enum StringKey {
  name,
  keyName,
  masterHpFormula,
  masterCheckFormula,
  masterBabFormula,
  choiceString,
  destination,
  pageUsage,
  mindevver,
  minver,
  bio,
  description,
  genre,
  help,
  outputName,
  pubNameLong,
  cost,
  pubNameShort,
  pubNameWeb,
  setting,
  tempDescription,
  fileName,
  abbKr,
  targetArea,
  nameText,
  damage,
  damageOverride,
  fumbleRange,
  listtype,
  itemcreate,
  levelType,
  dataProducer,
  dataFormat,
  campaignSetting,
  sourceWeb,
  sourceShort,
  sourceLong,
  sourcePage,
  sourceLink,
  convertName,
  qualifiedKey,
  sortKey,
  icon,
  iconUri,
  displayName,
  tempvalue,
  sizeformula,
  subregion,
  hdFormula,
  classType,
  duration,
  spellRange,
  spellComponents,
  spellStat,
  knownSpellFormula,
  critMult,
  altName,       // base item name for EQMODs
  abbreviation,  // favored class for races
  altText,       // miscellaneous alternate text field
  benefit,       // feat/ability benefit text
  monsterClass,  // monster class type e.g. "Undead:8"
  keystatFormula, // key stat abbreviation for class skill points
  attackCycle,    // non-standard attack progression e.g. "5|5|2" for Monk
  bonusSpellStat, // stat that governs bonus spell slots (overrides spellStat)
}
