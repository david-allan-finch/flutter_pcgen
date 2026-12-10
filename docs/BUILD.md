# Build, run, test and measure

This page is for anyone who wants to build flutter_pcgen, run it safely, and measure a
change against Java PCGen. The work method is in [CONTRIBUTING.md](CONTRIBUTING.md); the
code layout is in [DESIGN.md](DESIGN.md).

Paths in angle brackets, such as `<your-test-home>`, are placeholders for your own folders.

## What you need

| Tool | Version | Used for |
|---|---|---|
| Flutter | 3.47 or newer (the team uses 3.47.9) | everything |
| Dart | 3.13 or newer (comes with Flutter; 3.13.7 with Flutter 3.47.9) | everything |
| Visual Studio with "Desktop development with C++" | a version Flutter accepts (`flutter doctor`) | the Windows build |
| A checkout of [PCGen](https://github.com/PCGen/pcgen) at commit `798dca368e` (6.09.08) | exactly this commit | the comparison tools; reading the Java source |
| A JDK that builds and runs that PCGen checkout | as PCGen's own build asks | making Java exports of your own characters |

The minimum versions are in `pubspec.yaml`. Windows desktop is the main platform. Linux and
macOS build too, but the commands below are the ones the team runs on Windows.

## Build and run on Windows

```
flutter pub get
flutter build windows --debug
```

The program is then `build\windows\x64\runner\Debug\PCGenApp.exe`. `flutter run -d windows`
builds and starts it in one step.

**The program reads its game data from the folder it is started in.** It looks for `data`,
`system`, `preview` and `outputsheets` in this order: the working folder, then a `pcgen`
folder beside the working folder, then the folder of the executable. Start it from the root of
the repository (or from a folder that holds copies of those folders), or it finds no sources.
Each folder is looked up on its own, and the repository has no `outputsheets`: for export
sheets, keep a PCGen checkout in a `pcgen` folder beside the working folder, or copy its
`outputsheets` folder into the working folder. Without one, there are no export sheets.

**Running against a PCGen checkout (FP-195).** Set `FP_PCGEN_ROOT` to a PCGen checkout (or a
Java PCGen install): a folder with `system/gameModes` and `data`. A development run (`flutter
run`, `flutter test`, the compat and dd checks) then takes `system`, `data`, `outputsheets`,
`preview` and `docs` from it before anything else, also before the app's own data folder;
export then uses the checkout's `outputsheets`. A folder the checkout lacks is looked up in
the order above. A value without `system/gameModes` is reported once and not used. Unset (the
default), nothing changes. The checkout is only read: like a Java install it is a read-only
folder, so the app never writes into it (custom sources go to the app's own data folder).

```
$env:FP_PCGEN_ROOT = 'P:\path\to\pcgen'      # a PCGen checkout
flutter test --no-pub
```

**A release build never reads `FP_PCGEN_ROOT`.** It finds its data only in the app's own data
folder or next to the executable, or in the folders the Location settings name. To run a
release build on a PCGen checkout, choose it as a Java install in Preferences > Location (or
on the first-run screen); the app then reads it and never writes to it.

The dd comparison does not read `FP_PCGEN_ROOT`: its harness sets its own data folder, which
comes before the variable. It takes the checkout as an option instead: `python dd_compare.py
<worktree> --root <PCGen checkout>` copies the checkout's `data` and `system` into its data
root instead of the worktree's, in a work folder of its own (`work\<worktree>-root-<checkout>`).

**The app's name is PCGenApp (FP-207).** The program is `PCGenApp.exe` (Linux and macOS:
`PCGenApp`), its window says "PCGenApp", and it keeps its own data in `%LOCALAPPDATA%\PCGenApp`
(settings in `%APPDATA%\io.github.david_allan_finch\PCGenApp`). The app id is
`io.github.david_allan_finch.pcgenapp` (Apple: `io.github.david-allan-finch.pcgenapp`). The
Dart package and the repository keep the name `flutter_pcgen`. Builds from before FP-207 used
`flutter_pcgen` for these folders (and `com.example` for the settings folder); no release
shipped them, so the app does not move them. If you ran such a build, move what you want to
keep from the old folders by hand, or delete them.

### Keep it away from your real characters

The program keeps characters in `Documents\PCGen\characters`, the same folder Java PCGen
uses. A development build can write there: Save (which writes a `.pcgft` file beside the
`.pcg` without asking), Save As, and the import and archive tools. **Run every development build with the user folder
pointed at a test folder**, so that your own characters cannot be changed.

In PowerShell:

```
$env:USERPROFILE = '<your-test-home>'
Start-Process '<repo>\build\windows\x64\runner\Debug\PCGenApp.exe' -WorkingDirectory '<repo>'
```

Put copies of the characters you want to test with into the `Documents\PCGen\characters`
folder under `<your-test-home>`. Never point a test run at the originals.

Three checks that this worked, each time:

1. **Before the first save, look at the folder the Save As dialog opens in.** It must be
   under `<your-test-home>`. If your Documents folder is moved to another drive or to a
   cloud folder, Windows may not follow `USERPROFILE`, and the dialog will show your real
   folder. The app finds Documents through the Windows known folder, not through
   `USERPROFILE` itself, so this look is the real guard. If it is not under
   `<your-test-home>`, stop and do not save.
2. After a run, check that your real characters folder has the same number of files and
   the same newest date as before.
3. Do not use the program's migrate or import actions in a test run unless the test is
   about them.

The same redirect is needed when you run Java PCGen for a comparison. Java reads
`user.home`, so set both:

```
$env:USERPROFILE = '<your-test-home>'
$env:JAVA_TOOL_OPTIONS = '-Duser.home=<your-test-home>'
```

## Tests

```
flutter test
```

The last line reads like `+1600 ~300: All tests passed!`: the first number is tests passed,
the second is tests skipped. The skipped ones are the slow comparison tests (see below). A
change must leave the whole suite passing, and it adds tests that fail when the change is
undone (see CONTRIBUTING.md, "Breakage checks").

Tests never use your real Documents folder. `test/flutter_test_config.dart` gives every test
file a temporary one, and `UserFolders.documents()` throws under `flutter test` if a test
tries to reach the real one. Keep it that way: a new test that needs a user folder uses the
one the config sets.

Useful forms:

```
flutter test test/<one_file>_test.dart
flutter test --no-pub -j 1 <files>          # one at a time; steadier when other runs share the machine
```

## The analyzer rule

```
flutter analyze
```

The code base has a known list of warnings and infos. The rule is: **no error, no new
warning, no new info.** Since the list is not empty, "nothing new" is checked against the
base of your branch:

1. Run `flutter analyze` on the base commit and on your head, each into a file.
2. Remove the line and column numbers (they move when code is added) and compare the two
   lists. Every line that is only in the head's list is new and must be fixed.

Report the two counts (warnings, infos) for base and head.

## The tool-file trap

The Flutter tool rewrites some tracked files by itself when it builds or gets packages:

- `analysis_options.yaml`
- `windows/flutter/generated_plugin_registrant.cc`, `generated_plugin_registrant.h`,
  `generated_plugins.cmake` (and the same three under `linux/flutter`)

After a build, `git status` can show these as changed although you did not touch them.
**Do not commit them** unless your ticket is about them. Before you commit, put them back:

```
git checkout -- analysis_options.yaml windows/flutter linux/flutter
git status
```

Stage files by name (`git add <file>`), not with `git add -A`. A changed
`analysis_options.yaml` also changes the analyzer's list, so restore it before you count
warnings.

## Measuring against Java PCGen 6.09.08

"Compatible" is measured, not judged by eye. There are four measures. Each is run on the
base of a branch and on its head; nothing may be lower, or each lower number is explained.
Numbers are only comparable between runs with the same input files and the same Java
reference.

| Measure | Question it answers | Input | In this repository |
|---|---|---|---|
| Export lines | Is the port's export of a character the same text as Java's? | PCGen's own test characters and expected sheets | yes: `test/compat` |
| PCG round trip | Does the port write back the file it read, line for line? | PCGen's own test characters | yes: `test/compat` |
| Character comparison ("dd-compare") | For each of your characters, are the key numbers the same as Java's? | your own characters and your own Java exports | the method below; the team's script is not in the repository |
| Reload pass | Does a character survive save and read back with nothing lost? | your own characters | the method below |

### Export lines and PCG round trip (the `compat` tests)

These tests read the PCGen checkout in place and change nothing in it. They use PCGen's test
characters (`code/testsuite/PCGfiles`) and the sheets Java made from them
(`code/testsuite/csheets`).

```
$env:FP_PCGEN_JAVA  = '<your-pcgen-checkout>'     # default: a folder named pcgen-java beside the repository
$env:FP_COMPAT_OUT  = '<your-report-folder>'      # default: build\compat
flutter test --no-pub -j 1 --tags compat --run-skipped test/compat/pcg_roundtrip_test.dart
```

The run takes a few minutes. It writes `pcg_roundtrip.json` and a readable report into the
report folder, and prints the temporary folder that holds the files it wrote.

- **PCG round trip.** Each test character is loaded with the sources on its CAMPAIGN lines,
  read by the app's reader and written by the app's writer. The written file is compared
  with the original line by line. The report gives lines equal, changed, lost and added,
  and the lost and added lines by tag. Blank lines, line ends and the port's own
  `FLUTTERPCG_*` lines are ignored.
- **Export lines.** Each character is exported with PCGen's `base-xml.ftl` template, and the
  result is compared with Java's sheet for the same character. The report gives the lines
  equal to Java's out of all of Java's lines, and the lines the port adds that Java does
  not have. "Export lines equal" is the main progress number of the project.

`flutter test --tags compat --run-skipped` without a file runs every comparison test,
including many small ones that pin one number each against Java's sheets.

Two traps:

- A character with a companion or a master is only complete when the other file lies
  beside it. A single file copied alone into a folder loses its followers, in Java and in
  the port, and the comparison then shows false differences.
- Run from the root of the repository, so the data folders are found.

### Character comparison with your own characters

PCGen's test characters are few. The team also compares larger sets of real characters:
for each file, the port's numbers against Java's numbers, and a count of the files where
they are all the same. The script the team uses is wired to private characters and is not
part of this repository. The method is simple to repeat:

1. **Make the Java reference once.** With PCGen 6.09.08 (commit `798dca368e`), under a
   redirected user folder, export each character in batch mode with the `base-xml.ftl`
   template from `code/testsuite`:

   ```
   <pcgen start command> -s <your-settings-folder> -c <character.pcg> -E <your-pcgen-checkout>\code\testsuite\base-xml.ftl -o <your-java-exports>\<character>.xml
   ```

   `-s` must be an existing folder Java can read (it refuses the arguments otherwise), and
   `-o` a new file or one it can write. Work on copies in `<your-characters-folder>`, never the originals, and keep companion
   and master files together in one folder. A file Java refuses to load has no reference
   and is counted apart.
2. **Export the same files with the port.** A test that loads each file's sources, reads
   the file with `PCGCharacterIO.read` and exports it with the same template does this
   without the window; `test/compat/pcg_roundtrip_test.dart` shows every step.
3. **Compare field by field, not as text.** For each character compare at least: the six
   ability scores and modifiers, hit points, armor class (also touch and flat-footed), the
   three saves, base attack, every skill total and rank, and the spell lists. Count for
   each row the files that are equal, and count the files where every row is equal ("all").
4. **Keep known Java bugs apart.** Where Java is wrong and the port is right, the file
   differs on purpose. List such cases by character file and row, with the bug's number,
   and report them separately instead of making the port wrong.

Rules that keep the numbers honest:

- The Java exports are made once and then frozen. If you make them again, or change what the
  comparison counts, say so: runs from before and after are not comparable.
- Compare a branch with its own base, both run by you, on the same machine.
- Your characters, their exports and anything derived from them stay out of the repository
  and out of reports. Report counts and field names only.

### Reload pass

The round trip above asks whether the *file* is the same. The reload pass asks whether the
*character* is the same after a save:

1. Read the character and take its facts (the numbers of the comparison above) and its
   export.
2. Save it with the app's writer into a temporary folder, read that file back, and take
   facts and export again.
3. Count the files where both are the same, the files where a fact changed, the files where
   only an export line differs, and the fields the writer lost.

Pin the clock first. The export holds the date and time, so two exports made a moment apart
can differ in that one line. The clock is one settable function, `exportClock` in
`lib/src/io/freemarker/pcgen_token_api.dart`; a test sets it to a fixed time and gets the
same export every run. Without this the count moves by chance from run to run.

## What to report with a change

For the base and the head of your branch, from your own runs:

- `flutter test`: passed and skipped;
- `flutter analyze`: warnings and infos, and the new lines if any;
- export lines equal to Java's, and lines added by the port;
- PCG round trip: lines equal;
- if you have your own character set: the comparison's "all" count and any row that moved,
  and the reload pass.

Say which Java commit and which input set the numbers come from, and what you did not run.
