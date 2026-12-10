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

// Global application state notifiers.
//
// Using ValueNotifier rather than a full state management solution keeps
// the dependency graph simple. Tabs and widgets listen directly.

import 'package:flutter/foundation.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/facade/core/character_facade.dart';
import 'package:flutter_pcgen/src/gui2/facade/character_facade_impl.dart';

/// The dataset of the character being shown (FP-47).
///
/// While a character is current this is always that character's own data
/// set ([dataSetFor]); only selecting a character changes it
/// (PCGenFrame.setCharacter). Loading sources for another character fills
/// [datasetRegistry] and leaves this alone, so a shown character is never
/// redrawn with another game mode's data. With no character current it is
/// the sources the user loaded last ([lastLoadedDataSet]).
///
/// Code that works on a given character (save, export, sheets) asks
/// [dataSetFor] for that character instead of reading this.
final ValueNotifier<DataSet?> loadedDataSet = ValueNotifier(null);

/// The sources the user loaded last (source dialog or a character's
/// sources): what a new character is made with (FP-47).
DataSet? lastLoadedDataSet;

/// [character]'s own data set (Java: each PC holds its own): the one it
/// was loaded or made with, else null. Never another character's data, not
/// even of the same game mode (FP-47, review F1: no registry fallback).
DataSet? dataSetFor(CharacterFacade? character) =>
    character is CharacterFacadeImpl ? character.dataSet : null;

/// Select [character] (null: none): it becomes [currentCharacter], and the
/// shown data set becomes its own ([dataSetFor]), or with none selected the
/// sources loaded last. Never another character's data (FP-47).
void showCharacter(CharacterFacade? character) {
  currentCharacter.value = character;
  loadedDataSet.value = character == null ? lastLoadedDataSet : dataSetFor(character);
}

/// Record sources just loaded for [gameMode] from [campaignNames]: the
/// registry and [lastLoadedDataSet]. The shown data set changes only when no
/// character is selected; a selected character keeps its own (FP-47).
void registerLoadedSources(String gameMode, DataSet dataset, Iterable<String> campaignNames) {
  final key = gameMode.toLowerCase();
  datasetRegistry[key] = dataset;
  datasetRegistryCampaigns[key] = campaignNames.map((c) => c.toLowerCase()).toSet();
  lastLoadedDataSet = dataset;
  if (currentCharacter.value == null) loadedDataSet.value = dataset;
}

/// The loaded data set a file of [gameMode] may be opened with (FP-47,
/// review F1): the registry's set, only when it was built from exactly the
/// file's campaigns. [fileCampaigns] are the file's CAMPAIGN names and
/// [foundCampaigns] the display names of those found here. When one of the
/// file's campaigns is missing, or the cached set has other campaigns, this
/// is null: the caller loads sources for this file, or opens it with none,
/// rather than with another character's set. A file with no CAMPAIGN line
/// takes the game mode's loaded set, as before.
DataSet? cachedDataSetForFile(
    String gameMode, Iterable<String> fileCampaigns, Iterable<String> foundCampaigns) {
  final key = gameMode.toLowerCase();
  final cached = datasetRegistryCampaigns[key];
  final dataset = datasetRegistry[key];
  if (dataset == null || cached == null) return null;
  final wanted = fileCampaigns.map((c) => c.toLowerCase()).toSet();
  if (wanted.isEmpty) return dataset;
  final found = foundCampaigns.map((c) => c.toLowerCase()).toSet();
  if (found.length < wanted.length) return null; // some are missing here
  return setEquals(found, cached) ? dataset : null;
}

/// Registry of loaded DataSets keyed by game mode name (lower-case).
/// Once a game mode's sources are loaded they stay in memory so switching
/// between characters from different game modes is instant.
final Map<String, DataSet> datasetRegistry = {};

/// Tracks which campaign display names (lower-cased) were used to build
/// each entry in datasetRegistry.  Used to detect when a new character
/// needs a different source set within the same game mode.
final Map<String, Set<String>> datasetRegistryCampaigns = {};

/// Set to the currently active character when one is selected.
/// Null when no character is open/selected.
final ValueNotifier<CharacterFacade?> currentCharacter = ValueNotifier(null);
