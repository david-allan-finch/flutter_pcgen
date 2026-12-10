// Copyright 2002 (C) Thomas Behr <ravenlock@gmx.de>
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

// FP-212: the names of Java 798's export tokens, the keys of
// ExportHandler.TOKEN_MAP (ExportHandler.java:339 addToTokenMap): the 13
// pcgen.io.exporttoken classes of populateTokenMap (1421) and every Token in
// plugin/exporttokens (loaded by the plugin loader, 348). A token whose first
// part is not one of these is written as its own text (replaceToken 1670).
// Made from the Java sources by their getTokenName(); one name per class.

const Set<String> javaTokenNames = {
  'ABILITY', // pcgen/io/exporttoken/AbilityToken.java
  'ABILITYALL', // plugin/exporttokens/AbilityAllToken.java
  'ABILITYALLLIST', // plugin/exporttokens/AbilityAllListToken.java
  'ABILITYAUTO', // plugin/exporttokens/AbilityAutoToken.java
  'ABILITYAUTOLIST', // plugin/exporttokens/AbilityAutoListToken.java
  'ABILITYLIST', // pcgen/io/exporttoken/AbilityListToken.java
  'AC', // plugin/exporttokens/ACToken.java
  'ACCHECK', // plugin/exporttokens/ACCheckToken.java
  'AGE', // plugin/exporttokens/deprecated/AgeToken.java
  'ALIGNMENT', // plugin/exporttokens/deprecated/AlignmentToken.java
  'ALTHP', // plugin/exporttokens/AltHPToken.java
  'ARMOR', // plugin/exporttokens/ArmorToken.java
  'ATTACK', // plugin/exporttokens/AttackToken.java
  'BASEMOVEMENT', // plugin/exporttokens/BaseMovementToken.java
  'BIO', // plugin/exporttokens/deprecated/BioToken.java
  'BIRTHDAY', // plugin/exporttokens/deprecated/BirthdayToken.java
  'BIRTHPLACE', // plugin/exporttokens/deprecated/BirthplaceToken.java
  'BONUS', // pcgen/io/exporttoken/BonusToken.java
  'BONUSLIST', // plugin/exporttokens/BonusListToken.java
  'BR', // plugin/exporttokens/deprecated/BRToken.java
  'CAMPAIGNHISTORY', // plugin/exporttokens/CampaignHistoryToken.java
  'CASTERLEVEL', // plugin/exporttokens/CasterLevelToken.java
  'CATCHPHRASE', // plugin/exporttokens/deprecated/CatchPhraseToken.java
  'CHARACTERTYPE', // plugin/exporttokens/deprecated/CharactertypeToken.java
  'CHECK', // plugin/exporttokens/deprecated/CheckToken.java
  'CLASS', // plugin/exporttokens/deprecated/ClassToken.java
  'CLASSABB', // plugin/exporttokens/deprecated/ClassAbbToken.java
  'CLASSLIST', // plugin/exporttokens/deprecated/ClassListToken.java
  'COLOR', // plugin/exporttokens/deprecated/ColorToken.java
  'CR', // plugin/exporttokens/CRToken.java
  'DAMAGE', // plugin/exporttokens/DamageToken.java
  'DEFENSE', // plugin/exporttokens/DefenseToken.java
  'DEITY', // plugin/exporttokens/deprecated/DeityToken.java
  'DESC', // plugin/exporttokens/deprecated/DescToken.java
  'DIR', // plugin/exporttokens/DirToken.java
  'DOMAIN', // plugin/exporttokens/deprecated/DomainToken.java
  'DR', // plugin/exporttokens/DRToken.java
  'ECL', // plugin/exporttokens/EclToken.java
  'ENDMANUALWHITESPACE', // plugin/exporttokens/deprecated/EndManualWhitespaceToken.java
  'EQ', // pcgen/io/exporttoken/EqToken.java
  'EQCONTAINER', // plugin/exporttokens/EqContainerToken.java
  'EQCONTAINERS', // plugin/exporttokens/EqContainersToken.java
  'EQCONTAINERW', // plugin/exporttokens/EqContainerwToken.java
  'EQSET', // plugin/exporttokens/EqSetToken.java
  'EQTYPE', // pcgen/io/exporttoken/EqTypeToken.java
  'EXP', // plugin/exporttokens/ExpToken.java
  'EXPORT', // plugin/exporttokens/deprecated/ExportToken.java
  'FACE', // plugin/exporttokens/deprecated/FaceToken.java
  'FAVOREDCLASS', // plugin/exporttokens/deprecated/FavoredClassToken.java
  'FAVOREDLIST', // plugin/exporttokens/deprecated/FavoredListToken.java
  'FEAT', // plugin/exporttokens/FeatToken.java
  'FEATALL', // plugin/exporttokens/FeatAllToken.java
  'FEATALLLIST', // plugin/exporttokens/FeatAllListToken.java
  'FEATAUTO', // plugin/exporttokens/FeatAutoToken.java
  'FEATAUTOLIST', // plugin/exporttokens/FeatAutoListToken.java
  'FEATLIST', // plugin/exporttokens/FeatListToken.java
  'FEATPOINTS', // plugin/exporttokens/FeatPointsToken.java
  'FOLLOWERLIST', // plugin/exporttokens/FollowerListToken.java
  'FOLLOWEROF', // plugin/exporttokens/FollowerOfToken.java
  'FOLLOWERTYPE', // plugin/exporttokens/FollowerTypeToken.java
  'GAMEMODE', // pcgen/io/exporttoken/GameModeToken.java
  'GENDER', // plugin/exporttokens/deprecated/GenderToken.java
  'GOLD', // plugin/exporttokens/deprecated/GoldToken.java
  'HANDED', // plugin/exporttokens/deprecated/HandedToken.java
  'HEIGHT', // plugin/exporttokens/deprecated/HeightToken.java
  'HITDICE', // plugin/exporttokens/HitDiceToken.java
  'HP', // plugin/exporttokens/HPToken.java
  'HPROLL', // plugin/exporttokens/HPRollToken.java
  'INITIATIVEBONUS', // plugin/exporttokens/InitiativeBonusToken.java
  'INITIATIVEMISC', // plugin/exporttokens/InitiativeMiscToken.java
  'INITIATIVEMOD', // plugin/exporttokens/InitiativeModToken.java
  'INTERESTS', // plugin/exporttokens/deprecated/InterestsToken.java
  'INVALIDTEXT', // plugin/exporttokens/deprecated/InvalidTextToken.java
  'LANGUAGES', // plugin/exporttokens/deprecated/LanguagesToken.java
  'LENGTH', // plugin/exporttokens/deprecated/LengthToken.java
  'LEVEL', // plugin/exporttokens/LevelToken.java
  'LOCATION', // plugin/exporttokens/deprecated/LocationToken.java
  'MANUALWHITESPACE', // plugin/exporttokens/deprecated/ManualWhitespaceToken.java
  'MAXCCSKILLLEVEL', // plugin/exporttokens/MaxCCSkillLevelToken.java
  'MAXDEX', // plugin/exporttokens/MaxDexToken.java
  'MAXSKILLLEVEL', // plugin/exporttokens/MaxSkillLevelToken.java
  'MAXSPELLLEVEL', // plugin/exporttokens/MaxSpellLevelToken.java
  'MISC', // plugin/exporttokens/deprecated/MiscToken.java
  'MOVE', // plugin/exporttokens/MoveToken.java
  'MOVEMENT', // pcgen/io/exporttoken/MovementToken.java
  'NAME', // plugin/exporttokens/NameToken.java
  'NOTE', // plugin/exporttokens/NoteToken.java
  'PAPERINFO', // plugin/exporttokens/PaperInfoToken.java
  'PERSONALITY1', // plugin/exporttokens/deprecated/Personality1Token.java
  'PERSONALITY2', // plugin/exporttokens/deprecated/Personality2Token.java
  'PHOBIAS', // plugin/exporttokens/deprecated/PhobiasToken.java
  'PIPE', // plugin/exporttokens/deprecated/PipeToken.java
  'PLAYERNAME', // plugin/exporttokens/deprecated/PlayerNameToken.java
  'POOL', // plugin/exporttokens/PoolToken.java
  'PORTRAIT', // plugin/exporttokens/PortraitToken.java
  'PROHIBITEDLIST', // plugin/exporttokens/ProhibitedListToken.java
  'RACE', // plugin/exporttokens/deprecated/RaceToken.java
  'RACESUBTYPE', // plugin/exporttokens/RaceSubTypeToken.java
  'RACETYPE', // plugin/exporttokens/RaceTypeToken.java
  'REACH', // plugin/exporttokens/deprecated/ReachToken.java
  'REGION', // plugin/exporttokens/RegionToken.java
  'RESIDENCE', // plugin/exporttokens/deprecated/ResidenceToken.java
  'SIZE', // plugin/exporttokens/deprecated/SizeToken.java
  'SIZELONG', // plugin/exporttokens/deprecated/SizeLongToken.java
  'SIZEMOD', // plugin/exporttokens/SizeModToken.java
  'SKILL', // pcgen/io/exporttoken/SkillToken.java
  'SKILLLEVEL', // plugin/exporttokens/SkillLevelToken.java
  'SKILLLISTMODS', // plugin/exporttokens/SkillListModsToken.java
  'SKILLPOINTS', // pcgen/io/exporttoken/SkillpointsToken.java
  'SKILLSIT', // plugin/exporttokens/SkillSitToken.java
  'SKILLSUBSET', // plugin/exporttokens/SkillSubsetToken.java
  'SKILLTYPE', // plugin/exporttokens/SkillTypeToken.java
  'SPACE', // plugin/exporttokens/deprecated/SpaceToken.java
  'SPECIALABILITY', // plugin/exporttokens/SpecialAbilityToken.java
  'SPECIALLIST', // plugin/exporttokens/SpecialListToken.java
  'SPEECHTENDENCY', // plugin/exporttokens/deprecated/SpeechTendancyToken.java
  'SPELLBOOK', // plugin/exporttokens/SpellBookToken.java
  'SPELLBOOKNAME', // plugin/exporttokens/SpellBookNameToken.java
  'SPELLFAILURE', // plugin/exporttokens/SpellFailureToken.java
  'SPELLLISTBOOK', // plugin/exporttokens/SpellListBookToken.java
  'SPELLLISTCAST', // plugin/exporttokens/SpellListCastToken.java
  'SPELLLISTCLASS', // plugin/exporttokens/SpellListClassToken.java
  'SPELLLISTDC', // plugin/exporttokens/SpellListDcToken.java
  'SPELLLISTDCSTAT', // plugin/exporttokens/SpellListDcStatToken.java
  'SPELLLISTKNOWN', // plugin/exporttokens/SpellListKnownToken.java
  'SPELLLISTMEMORIZE', // plugin/exporttokens/SpellListMemorizeToken.java
  'SPELLLISTTYPE', // plugin/exporttokens/SpellListTypeToken.java
  'SPELLMEM', // plugin/exporttokens/SpellMemToken.java
  'SR', // plugin/exporttokens/SRToken.java
  'STAT', // pcgen/io/exporttoken/StatToken.java
  'SUBREGION', // plugin/exporttokens/SubRegionToken.java
  'TABNAME', // plugin/exporttokens/deprecated/TabNameToken.java
  'TEMPBONUS', // plugin/exporttokens/TempBonusToken.java
  'TEMPLATE', // plugin/exporttokens/deprecated/TemplateToken.java
  'TEMPLATELIST', // plugin/exporttokens/deprecated/TemplateListToken.java
  'TEXT', // plugin/exporttokens/TextToken.java
  'TOTAL', // pcgen/io/exporttoken/TotalToken.java
  'TOTALLEVELS', // plugin/exporttokens/TotalLevelsToken.java
  'TYPE', // plugin/exporttokens/TypeToken.java
  'UNITSET', // plugin/exporttokens/deprecated/UnitSetToken.java
  'VABILITY', // plugin/exporttokens/VAbilityToken.java
  'VABILITYLIST', // plugin/exporttokens/VAbilityListToken.java
  'VAR', // plugin/exporttokens/VarToken.java
  'VFEAT', // plugin/exporttokens/VFeatToken.java
  'VFEATLIST', // plugin/exporttokens/VFeatListToken.java
  'VISION', // plugin/exporttokens/VisionToken.java
  'WEAPON', // pcgen/io/exporttoken/WeaponToken.java
  'WEAPONH', // pcgen/io/exporttoken/WeaponhToken.java
  'WEAPONO', // plugin/exporttokens/WeaponoToken.java
  'WEAPONP', // plugin/exporttokens/WeaponpToken.java
  'WEAPONPROFS', // plugin/exporttokens/deprecated/WeaponProfsToken.java
  'WEIGHT', // plugin/exporttokens/WeightToken.java
  'XPAWARD', // plugin/exporttokens/XPAwardToken.java
};
