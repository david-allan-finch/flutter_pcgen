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
/// was loaded or made with, else the registry's set for its game mode,
/// else null. Never another character's data (FP-47).
DataSet? dataSetFor(CharacterFacade? character) {
  if (character is! CharacterFacadeImpl) return null;
  final own = character.dataSet;
  if (own != null) return own;
  return datasetRegistry[character.getGameMode().toLowerCase()];
}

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
