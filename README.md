# flutter_pcgen

The app is called **PCGenApp** (its window, binary and folders); `flutter_pcgen` is the
name of this repository and its Dart package.

A Dart/Flutter port of [PCGen](https://github.com/PCGen/pcgen) 6.09, the open-source
character generator for tabletop role-playing games (D&D 3.0/3.5/5e, Pathfinder,
Modern, Deadlands and more).

PCGen itself is a Java desktop program ([pcgen.org](http://pcgen.org)). flutter_pcgen
keeps PCGen's rules engine, its data format (LST/PCC files) and its character files, and
moves them to Flutter, so the same characters can later be used on more platforms.

## Status

Work in progress. The first goal is **100% compatibility with PCGen 6.09.08**: every
data set loads, and every character file reads, exports and saves the same as Java
PCGen. Progress is measured against Java's own output on PCGen's sample characters and
on private character files (reported as counts only). Features beyond PCGen come after compatibility.

- Primary platform: Windows desktop (Linux and macOS build too; Android is planned).
- Character files: the app reads PCGen `.pcg` files and, until compatibility is
  complete, saves its own copies as `.pcgft` so that original files are never changed.

## Getting started

- Build, run, test and measure: [docs/BUILD.md](docs/BUILD.md)
- How the code is organised: [docs/DESIGN.md](docs/DESIGN.md)
- How the work is done, and how to help: [docs/CONTRIBUTING.md](docs/CONTRIBUTING.md)
- The team protocols, step by step: [docs/PROTOCOLS.md](docs/PROTOCOLS.md)
- PCGen's own README (Java installation, LST tutorial, links):
  [docs/PCGEN_ORIGINAL_README.md](docs/PCGEN_ORIGINAL_README.md)

## Licence and credits

- **Derived from PCGen.** flutter_pcgen is a port of
  [PCGen](https://github.com/PCGen/pcgen) ([pcgen.org](http://pcgen.org)), by the PCGen
  contributors. Each ported source file keeps the copyright lines of the Java file it
  was translated from, and names that file in a `Translation of ...` line.
- **Licence.** Like PCGen, the code is licensed under the
  [GNU Lesser General Public License 2.1](LICENSE), or (at your option) any later version.
- **Port.** Copyright 2026 (C) William de'Lara.
- **Co-authored with Claude.** The port is developed with the assistance of Claude
  (Anthropic). Commits it helped write carry a `Co-Authored-By: Claude` trailer.
- **Game data.** The `data/` folder is PCGen's data, released under the Open Game
  License 1.0a or under the licence its publisher granted to PCGen, as stated in each
  data set's `.pcc` file and `OGL.txt`. Product Identity, names and logos belong to
  their owners and are used as PCGen uses them.
- **Trademarks.** Dungeons & Dragons, Pathfinder and other game and publisher names are
  trademarks of their owners. flutter_pcgen is not affiliated with or endorsed by them,
  or by the PCGen project.
