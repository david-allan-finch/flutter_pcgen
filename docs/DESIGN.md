# flutter_pcgen design

This document explains how the Flutter/Dart port of PCGen is put together, so that a newcomer can find their way around and change it safely. Read [CONTRIBUTING.md](CONTRIBUTING.md) for how the work itself is run.

The port follows Java PCGen 6.09.x. The reference for behaviour is the PCGen Java source at commit `798dca368e`. When this document says "Java", it means that commit.

## 1. The big picture

PCGen reads game data (LST files listed by PCC campaign files), builds a character from it, saves the character as a PCG file, and prints character sheets from FreeMarker templates. The port does the same four things:

| Step | Java | Port (where to look) |
| - | - | - |
| Load the game data | `pcgen.persistence.SourceFileLoader`, the LST loaders and `plugin.lsttokens.*` | `lib/src/persistence/source_file_loader.dart`, `lib/src/persistence/lst/` |
| Hold and work out the character | `pcgen.core.PlayerCharacter` and the facets in `pcgen.cdom.facet` | `lib/src/gui2/facade/character_facade_impl.dart` with `lib/src/rules/` |
| Read and write the PCG file | `pcgen.io.PCGVer2Parser`, `pcgen.io.PCGVer2Creator` | `lib/src/io/pcg_character_io.dart` |
| Print sheets | `pcgen.io.ExportHandler`, `plugin.exporttokens.*` | `lib/src/io/freemarker/` (engine and `pcgen_token_api.dart`) |

The user interface is Flutter (`lib/src/gui2/`, a few dialogs in `lib/src/gui3/`). It follows the layout of Java's `pcgen.gui2` tabs.

## 2. How the files map to Java

The source tree mirrors Java's package tree: `pcgen.cdom.enumeration` is `lib/src/cdom/enumeration/`, `pcgen.core` is `lib/src/core/`, and so on. File names are the Java class names in snake case (`PCClassLoader` is `p_c_class_loader.dart`).

Most files start with a header line that names the Java class they translate:

```dart
// Translation of pcgen.core.Domain
```

About 1,500 of the roughly 1,700 Dart files have such a line. Search for it to go from a Java class to its Dart file, or back.

**A translated file is not always on the live path.** The first pass of the port translated the Java classes file by file. The working program then grew along a shorter path, described in sections 3 to 7. So two kinds of code sit side by side:

- **Live code** runs when the app loads data, opens a character, shows a tab, saves or prints. The main files are listed in the table above.
- **Translated shells** keep Java's structure but are not called by the live code, or only in part. Examples: most of `lib/src/cdom/facet/` (Java's facets), `lib/src/core/player_character.dart`, `lib/src/io/p_c_g_ver2_parser.dart` and `p_c_g_ver2_creator.dart`, and `lib/src/io/exporttoken/`.

Before you change a translated file, check that something live calls it (search for the class name outside its own file). When you port a Java rule, put it on the live path, usually in the facade or `lib/src/rules/`. A comment that names the Java class and method it follows makes the next review much easier.

Comments in the live code often carry a ticket id such as `FP-123`. These name the piece of work that made or changed the code; the tickets themselves are kept by the team (see CONTRIBUTING.md).

## 3. Loading the game data

`SourceFileLoader(delegate, campaigns, gameModeName).run()` loads the chosen campaigns for a game mode and fills a `DataSet` (`lib/src/core/data_set.dart`): the classes, races, abilities, skills, equipment, spells, weapon proficiencies, templates, domains, deities and so on.

- **Order.** File types load in Java's order (for example, weapon proficiencies before equipment). Where Java creates objects during the load, the port does the same at the same point. One example is the "Unarmed Strike" weapon proficiency, made after the proficiency files when the data has none.
- **Loaders.** `lib/src/persistence/lst/` holds one loader per kind of file. Most object files go through `GenericLoader<T>` (`generic_loader.dart`). Classes have `PCClassLoader` because of their level lines, and abilities, game mode files and a few others have their own.
- **Tokens.** Each LST line is split at tabs, and each `TOKEN:value` is handled by `GenericLoader.processToken`, a large `switch` on the token name. A token stores its value on the object (`CDOMObject`) under a key: `ListKey`, `StringKey`, `IntegerKey`, `FormulaKey` or `CDOMObjectKey` (`lib/src/cdom/enumeration/`). These are the same key names Java uses.
- **Class level lines.** As in Java, every token on a class level line goes on that level's object (`PCClassLevel`). The few class-only tokens on a level line follow Java's rules (Java's `ClassWrappedToken`: allowed on level 1, a failure on other levels).
- **Java's token rules count.** Each Java token (`plugin.lsttokens.*Token`, `*Lst`) decides what is valid, whether case matters, what separators are allowed, whether the last value wins or values add up, and whether a bad part fails the whole token. The port should match those rules for each token. A good port comment names the Java token class.
- **Token tests.** `test/token_it/` holds ports of Java's token integration tests (`code/src/itest/plugin/lsttokens/editcontext/*IntegrationTest.java`). Each Dart case names the Java test method it follows and checks the loaded result; Java's write-back half does not apply, because the port does not write LST files. A known difference is listed as a skip with a reason, so the list of skips is the list of known gaps.

## 4. The character: the facade

### 4.1 What the facade is

Java's GUI talks to the rules through `pcgen.facade.core.CharacterFacade`, implemented by `pcgen.gui2.facade.CharacterFacadeImpl`, which wraps a `PlayerCharacter`. In the port, `CharacterFacadeImpl` (`lib/src/gui2/facade/character_facade_impl.dart`) is both of those at once. It is the character model and the source of truth for every tab, the sheet and the save.

- **State.** The character's saved state is one map, `_data`, much like the PCG file: name, class levels, selected abilities with their choices, skills and ranks, gear, equip sets, spells, and so on. `toJson()` returns it.
- **Data.** `restoreFromDataset(dataSet)` links the character to the loaded `DataSet` (race, deity and other objects are looked up by key). Each open character keeps its own data set, as each Java `PlayerCharacter` does.
- **Worked-out values.** Totals (stats, saves, attack bonuses, armour class, skill totals, spell lists, proficiencies and so on) are computed on demand from `_data` and the data set. Expensive results are cached and the caches are cleared when the character changes.

### 4.2 Where Java's facets went

Java keeps most derived state in facets (`pcgen.cdom.facet.*`), wired together in `FacetInitialization` and `applicationContext.xml`. When an object is added to the character, the facets pass it along. For example, `CharacterConsolidationFacet` collects every object the character has, and many facets listen to it.

The port mostly does not run facets. The facade asks the same questions directly:

- **"Every object the character has"** (race, applied templates, deity, domains, classes and their levels up to the character's level, chosen and granted abilities, and so on) is a set of walks in the facade, such as the grant roots and `walkGrantedAbilities`. When you port a facet, check which objects feed it in `FacetInitialization`. The sources differ from facet to facet (for example, Java's consolidation includes classes and class levels but not the deity), and getting the source list right is most of the work.
- **Bonuses** are collected in one pass over those objects into a `BonusAccumulator` (`lib/src/rules/bonus_accumulator.dart`), which applies Java's stacking rules (`BonusManager`, `BonusUtilities`). `BONUS` text is parsed by `ParsedBonus` (`lib/src/rules/parsed_bonus.dart`).
- **Prerequisites** (`PRExxx`) are parsed and judged by `ParsedPrereq` (also in `parsed_bonus.dart`), following Java's `plugin.pretokens.test.*Tester` classes. The facade passes in a context with the character facts a test needs.
- **Formulas** (`CL/2+2`, `max(STR,0)`, variables) go through `lib/src/rules/formula_evaluator.dart`, with a fallback for the forms Java's older formula parser accepts.

### 4.3 No rules in widgets

**A widget shows the character and passes the user's choices to the facade. It never decides a rule.**

- Rules, calculations and character state belong in the facade or in `lib/src/rules/` (and `lib/src/core/` for data objects), never in a tab, dialog or sheet widget.
- A widget may format a value for display, choose what to show, and call facade methods. It should not compute a total, judge a prerequisite, filter a list by rule, or change `_data` directly.
- The reason: the same rule is needed by the tab, the character sheet export, the PCG writer and the tests. If it lives in a widget, the other three get it wrong or copy it. Tests also exercise the facade without building widgets.

Reviews check this rule on every change. Older code that breaks it is fixed when it is next touched.

## 5. The PCG file: reader and writer

`PCGCharacterIO` (`lib/src/io/pcg_character_io.dart`) reads a PCG file into the facade's `_data` map (`read`) and writes `_data` back as a PCG file (`write`). `lib/src/io/character_file_io.dart` wraps it for opening and saving files.

- **Java is the reference**, line by line: `PCGVer2Parser` for reading and `PCGVer2Creator` for writing. Each line kind (`CLASS:`, `ABILITY:`, `SKILL:`, `EQUIPSET:`, `WEAPONPROF:` and so on) should be read and written as Java does. That includes the order of the lines, the tags, `EntityEncoder` escaping (`&pipe;`, `&colon;` and so on), and what Java ignores on reading.
- **What is written comes from the character, not from the file read.** Where Java writes values from its facets (for example, the weapon proficiency lines), the port writes what the facade works out. A list copied from the old file would keep stale values.
- **Lines kept as read.** A few line kinds that the port cannot yet rebuild are kept as read and written back. Each such case is marked in the code. Watch for these when a file's version differs from Java's.
- **Round trip.** Tests read Java-made PCG files and write them back, and the comparison tools count the lines that differ from Java's own resave.
- **Saving rule.** Until reading and writing match Java fully, the app saves its own files rather than overwriting a Java PCG file.

## 6. Character sheets: export tokens

Sheets are FreeMarker templates (`.ftl`), the same files Java PCGen uses: `system/gameModes/*/base.xml.ftl` and the HTML sheets under `preview/`.

- **The engine.** `FtlEngine` (`lib/src/io/freemarker/ftl_engine.dart`) is a small FreeMarker interpreter: directives, loops, `pcstring`, `pcvar`, `pcboolean` and PCGen's own directives (equip set loops and so on).
- **The tokens.** `PcgenTokenContext` (`lib/src/io/freemarker/pcgen_token_api.dart`) answers each export token (`NAME`, `STAT.0.SCORE`, `WEAPON.0.TOTALHIT`, `SPELLMEM...`, `EXPORT.DATE` and so on) by asking the facade.
- **Java is the reference:** `plugin.exporttokens.*` and `pcgen.io.exporttoken.*`, with the same output text, ordering, number format and empty-value rules. A token that computes something should call a facade method rather than work it out itself (the rule in 4.3 applies here too).
- **The in-app sheet** (`lib/src/gui2/csheet/`) runs the same engine and turns its output into Flutter widgets.

## 7. Java bugs: be correct, not bug-compatible

Where Java is plainly wrong, the port does the correct thing rather than copy the bug. Each such case is recorded in the team's Java bug list for a later report to the PCGen project, and the comparison tools count those differences separately. A code comment at the place should say that it differs from Java on purpose, and why.

Where Java's behaviour is odd but defensible, follow Java and say so in a comment.

## 8. Tests

- `test/` holds the unit and widget tests, one file per piece of work in most cases.
- `test/token_it/` holds the ports of Java's token tests (see section 3).
- `test/compat/` holds the comparisons against Java's output. They need a Java PCGen checkout (read in place, not built) and data that are not in the repo; see BUILD.md.
- Tests build tiny data in memory or in a temporary folder. They never read or write a real user's character folder.

## 9. Where to start reading

1. **This file, then CONTRIBUTING.md and BUILD.md.**
2. **`lib/src/core/data_set.dart`**, to see what the loaded data looks like.
3. **`lib/src/persistence/source_file_loader.dart`**, then `GenericLoader.processToken` in `lib/src/persistence/lst/generic_loader.dart`. Pick one token you know (say `TYPE` or `BONUS`) and follow it from the LST line to the key it fills.
4. **`CharacterFacadeImpl`**: read the constructor and `restoreFromDataset`, then one value end to end, for example a skill total or a save, from the tab that shows it down to the bonus pass. The file is large. Search it by the Java method name you care about; comments name their Java counterparts.
5. **`PCGCharacterIO.read` and `write`** next to Java's `PCGVer2Parser` and `PCGVer2Creator`.
6. **`PcgenTokenContext._resolve`**, and one sheet template under `preview/`.
7. For any rule, open the Java class first, then search the port for its name.

### Tips

- Search the port for a Java class or method name. Comments and `Translation of` lines usually lead straight to the place.
- When something differs from Java, find the Java code path first (which objects, which order, which case rules), then compare. Most bugs are in the list of sources or in a small rule such as case or separators, not in the arithmetic.
- Keep changes on the live path, keep rules out of widgets, and add a test that would fail without your change.
